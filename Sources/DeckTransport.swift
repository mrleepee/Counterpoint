import Foundation

// One in-memory undo slot. No second decode or re-analysis when returning
// to the same transition, even if Auto queue has already loaded a third song.
struct LastPass {
    let a:Track
    let m:Match
    let source:Audio
    let item:Prepared
    var liveA:Bool
    let mode:TransitionMode
    let marks:PairCues
    var direction:String {liveA ? "A → B":"B → A"}
}

extension Studio {
    var canFlip:Bool {ready && !blocked && current != nil && next != nil}
    func flipDecks() {
        tick()
        guard canFlip,flipDeckSides() != 0 else{return}
        let oldLeft=leftDeck
        leftDeck=rightDeck;rightDeck=oldLeft
        liveA.toggle()
        lastPass?.liveA.toggle()
        jogLeft?.toggle()
        auditionSide?.toggle()
        crossfade=liveA ? 0:1
        crate.liveOnB = !liveA
        persist()
    }
    func adjust(_ left:Bool,_ setting:DeckSetting) {
        if left {leftDeck=setting} else {rightDeck=setting}
        setDeckControls(left ? 0:1,Float(setting.volume),1+setting.pitch/100)
    }
    func displayedBPM(_ t:Track,_ left:Bool)->Double {
        if state.mixBPM>0 && (left != liveA || state.progress<1) {return state.mixBPM}
        return bpm(t,left)
    }
    func bpm(_ t:Track,_ left:Bool)->Double {
        if left==liveA,drive.returning != 0 {return t.bpm*drive.speed}
        return lockedTempo ? desk.tempo:t.bpm*(1+(left ? leftDeck:rightDeck).pitch/100)
    }
    var synced:Bool {ready && (bridge != nil || next?.sync==true)}
    func rememberPass(actual:Double?=nil) {
        guard let a=current,let m=next,let source=output.live,let item=output.waiting else{return}
        var marks=points
        marks.out=actual ?? item.start;marks.entry=item.entry
        lastPass=LastPass(a:a,m:m,source:source,item:item,liveA:liveA,mode:mode,marks:marks)
    }
    func retryPass() {
        tick()
        guard !blocked,let p=lastPass,allowLive("retry the last mix") else{return}
        // Pause before rechecking the native transport so a concurrent
        // downbeat cannot invalidate the active and queued owners.
        setPlaying(0);tick()
        guard !mixing else {setPlaying(1);return}
        stopCue();cancelPreparation();draft=nil;preparingAudio=nil
        pool.reset()
        output.current(p.a,p.source)
        liveA=p.liveA;selectLiveSide(liveA ? 0:1)
        current=p.a;next=p.m;mode=p.mode;points=p.marks
        held=false;ready=false;issue="";suggestion=""
        crate.last=p.a.id;crate.liveOnB = !liveA
        history.remove(p.a.id);history.remove(p.m.id)
        rank()
        let out=p.marks.out ?? p.item.start
        seekTo(max(0,out-4))
        if abs(out-p.item.start)<0.0001 {
            install(p.item,p.m,p.mode,p.marks)
        }else{
            cue(p.m,using:p.marks,hold:false,reuse:p.item.audio)
        }
        lastPass=nil
    }
    func playDeck(_ left:Bool) {
        tick()
        guard !previewing,!working else{return}
        if manual {
            let play = !running(left)
            if play {do {try output.start()} catch {issue=error.localizedDescription;return}}
            playManual(left==liveA ? 1:0,play ? 1:0)
            tick();return
        }
        if left==liveA {toggle();return}
        guard ready,!mixing else{return}
        do {try output.start()} catch {issue=error.localizedDescription;return}
        switchToQueued()
    }
    func switchToQueued() {
        guard ready,!blocked,let a=current,let m=next,let source=output.live,
              takeQueuedDeckAt(dragTime ?? -1) != 0 else{tick();return}
        stopCue();unlocked=false
        let park=state.time
        rememberPass()
        pool.reset();output.advance()
        liveA.toggle();crate.liveOnB = !liveA
        current=m.track;crate.last=m.id;bridge=nil;ready=false;mode = .auto
        held=true;points=PairCues()
        let back=Match(m.track,a,direction,crate.votes)
        next=back
        rank()
        let position=back.sync ? CuePlan.barStart(park,a):park
        cue(back,using:PairCues(entry:position),hold:true,reuse:source)
    }
    func rehearse(loop:Bool=false) {
        tick()
        if previewing {stopPreview();tick();return}
        unwind()
        guard !manual,ready,!mixing,!working,allowLive("rehearse") else{return}
        do {try output.start()} catch {issue=error.localizedDescription;return}
        if playing {setPlaying(0)}
        clearBrowse()
        if (loop ? loopRehearsal():startRehearsal())==0 {issue="Wait for the handoff to finish, then use Retry."}
        tick()
    }
}
