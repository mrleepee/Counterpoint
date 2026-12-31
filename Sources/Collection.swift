import Foundation
extension Studio {
    func refreshSolco() {
        do {
            catalogue=try Solco.catalogue()
            solcoIssue=""
        } catch {catalogue=[];solcoIssue="Solco library unavailable or incompatible."}
    }
    func rebuild(_ urls:[URL]) {
        add(urls,group:nil)
    }
    func scheduleStemScan(){
        guard autoStems,StemScan.enabled else{return}
        let request=UUID()
        stemRequest=request
        DispatchQueue.main.asyncAfter(deadline:.now()+2){
            guard self.stemRequest==request,self.autoStems,self.ready,!self.editing,
                  self.scanning.isEmpty,!self.mashing,self.inspecting==nil else{return}
            if self.blocked {self.scheduleStemScan();return}
            self.scanVoices(automatic:true)
        }
    }
    func scanVoices(automatic:Bool=false) {
        guard let a=current,!mixing,scanning.isEmpty else{return}
        let tracks=[a,next?.track].compactMap{$0}.filter{t in
            if automatic {return t.stems==nil && !attemptedStems.contains(t.id)}
            return t.stems == nil || StemCache.file(t,"stems")==nil
        }
        guard !tracks.isEmpty else{return}
        if automatic {attemptedStems.formUnion(tracks.map{$0.id})}
        scanning=tracks[0].title
        issue=""
        let generation=stemGeneration
        DispatchQueue.global(qos:.utility).async {
            do {
                for t in tracks {
                    guard DispatchQueue.main.sync(execute:{self.stemGeneration==generation}) else {return}
                    DispatchQueue.main.async {self.scanning=t.title}
                    let curves:Stems
                    if let cached=StemScan.precomputed(t),StemCache.file(t,"stems") != nil {curves=cached}
                    else {curves=try StemScan.analyse(t)}
                    DispatchQueue.main.async {
                        guard self.stemGeneration==generation,let i=self.crate.tracks.firstIndex(where:{$0.id==t.id}),
                              self.crate.tracks[i].modified==t.modified else{return}
                        self.crate.tracks[i].stems=curves
                        if self.current?.id==t.id {self.current=self.crate.tracks[i]}
                        self.persist()
                        self.pool.reset();self.rank(allowAuto:false)
                        if let fresh=self.choices.first(where:{$0.id==self.next?.id}) {self.next=fresh}
                    }
                }
                DispatchQueue.main.async {
                    guard self.stemGeneration==generation else {return}
                    self.scanning=""
                    if self.suggestWhenReady != nil {self.suggestAfterStems()}
                    else if let fresh=self.next,self.ready,self.draft==nil,!self.blocked,!self.playing,!self.editing,
                       tracks.contains(where:{$0.id==fresh.id || $0.id==self.current?.id}){
                        var kept=self.points
                        kept.out=self.output.waiting?.start
                        kept.entry=self.output.waiting?.entry
                        // New stems refresh the same cues. Nothing for the DJ to undo.
                        self.restoring=true
                        self.cue(fresh,using:kept)
                        self.restoring=false
                    }
                    self.scheduleStemScan()
                }
            } catch {
                DispatchQueue.main.async {
                    guard self.stemGeneration==generation else{return}
                    self.scanning="";self.suggestWhenReady=nil;self.suggestion=""
                    self.issue="Stem scan unavailable. Check the StemDeck six-stem installation and uv. The beat grid is still usable."
                }
            }
        }
    }
    func jump() {
        guard ready,!mixing,let m=next,allowLive("jump to the mix") else{return}
        clearBrowse()
        seekTo(max(0,(output.waiting?.start ?? m.plan.start)-4))
        tick()
    }
    var groups:[String] {
        Array(Set(crate.tracks.compactMap{$0.crateName})).sorted()
    }
    func filter(_ match:Match)->Bool {
        switch scope {
        case "All tracks":return true
        case "Beatmatched":return match.sync
        case "Unplayed":return !history.contains(match.id)
        case "Stem analysed":return match.track.stems != nil
        default:return match.track.crateName==scope
        }
    }
}
