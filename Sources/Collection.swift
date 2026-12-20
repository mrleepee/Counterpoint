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
    func scanVoices() {
        guard let a=current,let b=next,!mixing,scanning.isEmpty else{return}
        let tracks=[a,b.track].filter{$0.stems == nil || StemCache.file($0,"stems")==nil}
        guard !tracks.isEmpty else{return}
        scanning=tracks[0].title
        issue=""
        let generation=stemGeneration
        DispatchQueue.global(qos:.utility).async {
            do {
                for t in tracks {
                    guard DispatchQueue.main.sync(execute:{self.stemGeneration==generation}) else {return}
                    DispatchQueue.main.async {self.scanning=t.title}
                    let curves=try StemScan.analyse(t)
                    DispatchQueue.main.async {
                        guard self.stemGeneration==generation,let i=self.crate.tracks.firstIndex(where:{$0.id==t.id}),
                              self.crate.tracks[i].modified==t.modified else{return}
                        self.crate.tracks[i].stems=curves
                        if self.current?.id==t.id {self.current=self.crate.tracks[i]}
                        self.persist()
                        self.pool.reset();self.rank()
                    }
                }
                DispatchQueue.main.async {
                    guard self.stemGeneration==generation else {return}
                    self.scanning=""
                    if let id=self.next?.id,self.draft==nil,!self.mixing,!self.playing,let fresh=self.choices.first(where:{$0.id==id}){self.cue(fresh)}
                }
            } catch {
                DispatchQueue.main.async {
                    guard self.stemGeneration==generation else{return}
                    self.scanning=""
                    self.issue="Stem scan unavailable. Check the StemDeck six-stem installation and uv. The beat grid is still usable."
                }
            }
        }
    }
    func jump() {
        guard ready,!mixing,let m=next else{return}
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
