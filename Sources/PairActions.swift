import Foundation
extension Studio {
    var previewing:Bool {state.preview != 0}
    var blocked:Bool {manual || mixing || previewing || working}
    var saved:[SavedPair] {
        let ids=Set(crate.tracks.map{$0.id})
        return (crate.pairs ?? []).filter{ids.contains($0.from) && ids.contains($0.to)}
    }
    var plan:CuePlan? {
        guard let a=current,let b=next else{return nil}
        return CuePlan(a,b,mode,points)
    }
    var actualStart:Double? {
        guard ready,let item=output.waiting else{return plan?.out}
        if !held && state.queued != 0 && (playing || mixing || previewing) {return state.scheduled}
        return item.start
    }
    var activeBlend:Blend? {
        guard let m=next,let p=plan else{return nil}
        let b=m.plan
        return Blend(start:actualStart ?? p.out,entry:p.entry,count:p.bars,quality:b.quality,
                     risk:points.changed ? nil:b.risk,options:b.options)
    }
    private func savedSettings(_ item:Prepared)->PairCues {
        var result=points
        result.out=item.start;result.entry=item.entry
        return result
    }
    var outgoing:DeckSetting {liveA ? leftDeck:rightDeck}
    var incoming:DeckSetting {liveA ? rightDeck:leftDeck}
    var savedHere:Bool {
        guard ready,let a=current,let b=next,let item=output.waiting else{return false}
        return saved.contains{$0.from==a.id && $0.to==b.id && $0.method==mode.rawValue &&
            $0.points==savedSettings(item) && ($0.outgoing ?? outgoing)==outgoing && ($0.incoming ?? incoming)==incoming && ($0.assist ?? assist)==assist}
    }
    func savePair(){
        guard ready,let a=current,let b=next,let item=output.waiting else{return}
        let pair=SavedPair(from:a.id,to:b.id,method:mode.rawValue,
                           points:savedSettings(item),outgoing:outgoing,incoming:incoming,assist:assist)
        remember("saving this pair")
        // Keep pairs whose tracks are offline.
        var list=(crate.pairs ?? []).filter{$0.id != pair.id}
        list.insert(pair,at:0)
        crate.pairs=list
        persist()
    }
    func recall(_ pair:SavedPair) {
        guard !blocked,!playing,let track=crate.tracks.first(where:{$0.id==pair.from}) else{return}
        mode=TransitionMode(rawValue:pair.method) ?? .auto
        if let settings=pair.assist {assist=settings}
        if let setting=pair.outgoing {adjust(liveA,setting)}
        if let setting=pair.incoming {adjust(!liveA,setting)}
        load(track,hold:true,restore:pair.to,using:pair.points)
    }
    func setPoint(_ isA:Bool,time:Double) {
        guard !blocked,ready,let a=current,let m=next,let p=plan else{return}
        let t=isA ? a:m.track
        let reserve=isA ? p.clear-p.out+0.21:(p.composed ? p.full-p.entry+0.1:(p.full-p.entry)/0.7+0.05)
        let locked=p.composed || m.sync
        let value=CuePlan.snap(locked ? CuePlan.barStart(time,t):time,t,limit:t.duration-reserve,locked:p.composed || m.sync)
        if isA && playing && !held && value<state.time+0.75 {
            issue="Choose an exit at least one second ahead, or pause to edit."
            return
        }
        var changed=points
        if isA {changed.out=value} else {changed.entry=value}
        if isA && !playing && value<state.time {seekTo(max(0,value-4))}
        cue(m,using:changed)
    }
    func preview(){
        tick()
        if previewing {stopPreview();tick();return}
        guard ready,!playing,!blocked else{return}
        do {try output.start()} catch {issue=error.localizedDescription;return}
        if startPreview()==0 {issue="Pause before the transition to preview."}
        tick()
    }
    func bridgeNow(_ match:Match) {
        tick()
        guard let a=current,playing,!blocked else{return}
        guard TransitionMode.bridge.canCompose(a,match.track) else {
            issue="No reliable bridge for this pair. Choose Blend instead.";return
        }
        guard let time=CuePlan.liveStart(a,state.time,bars:plan?.bars ?? 2) else{
            issue="Too little room for another bridge. Use the queued transition.";return
        }
        var live=match.id==next?.id ? points:PairCues()
        live.out=time
        if mode.force<0 {mode = .bridge}
        cue(match,using:live,live:true)
    }
    func dropTrack(_ url:URL,onA:Bool) {
        tick()
        guard !blocked else {issue="Finish the transition or stop Preview before loading a deck.";return}
        guard onA != liveA || !playing else{issue="Deck "+liveName+" is playing. Drop on "+idleName+".";return}
        guard let t=crate.tracks.first(where:{$0.id==url.standardizedFileURL}) else {
            guard progress.isEmpty, !url.hasDirectoryPath,Crate.expand([url]).count==1,
                  !["m3u","m3u8"].contains(url.pathExtension.lowercased()) else {
                issue="Drop one recording on a deck. Add playlists and folders to the library.";return
            }
            add([url],deck:onA)
            return
        }
        if current==nil {liveA=onA;load(t)}
        else if onA==liveA {
            guard t.id != next?.id else{issue="Already loaded on "+idleName+".";return}
            load(t,restore:next?.id)
        }
        else if let m=choices.first(where:{$0.id==t.id}) {cue(m)}
        else {issue="Already loaded on "+liveName+"."}
    }
}
