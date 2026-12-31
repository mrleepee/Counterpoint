import Foundation
import AVFoundation

extension Studio {
    var manual:Bool {desk.manual != 0}
    var lockedTempo:Bool {desk.tempo>0}
    var finishLeft:Bool {crossfade==0.5 ? liveA:crossfade<0.5}
    func running(_ left:Bool)->Bool {left==liveA ? playing : manual && desk.secondPlaying != 0}
    func deckTime(_ left:Bool)->Double {
        if left==liveA {return state.time}
        if mixing || previewing {return state.other}
        if !manual,let dragTime{return dragTime}
        if manual || desk.following != 0 {return desk.other}
        return draft?.entry ?? draft?.oldEntry ?? plan?.entry ?? 0
    }
    func toggleManual(){
        tick()
        let entering = !manual
        guard manual || (ready && !blocked),manualMode(entering ? 1:0) != 0 else{return}
        clearBrowse()
        if entering {
            held=true;crate.returnHeld=true;crossfade=liveA ? 0:1
            persist()
        }
        tick()
    }
    func setLock(_ on:Bool){
        if !on && assist.bars>=0 && !manual {restoreTempo();return}
        if latchTempo(on ? 1:0)==0 {issue="Keep sync needs two prepared tracks with a reliable beat grid."}
        tick()
    }
    func scrub(_ left:Bool,_ seconds:Double,_ done:Bool){
        if auditionSide==left {
            monitorPosition(seconds);phonePosition=seconds
            return
        }
        if done {dragTime=nil}
        guard !working,!previewing,!mixing else{return}
        if manual || left==liveA {
            guard left != liveA || allowSeek("move the playhead") else{return}
            if !manual && ready && !held && armMix(0) != 0 {
                held=true;crate.returnHeld=true;persist()
            }
            scrubDeck(left==liveA ? 1:0,seconds);tick()
        } else if ready || draft != nil {
            if done {
                if marking {markWave(false,seconds)} else {setPoint(false,time:seconds)}
            } else {dragTime=seconds}
        }
    }
    var masterID:AudioDeviceID {
        output.engine.isRunning ? Routes.device(output.engine.outputNode.audioUnit):Routes.master
    }
    func canMonitor(_ id:AudioDeviceID)->Bool {
        Routes.separate(id,defaultID:Routes.master,active:masterID)
    }
    func stopCue(){
        headphones.stop()
        auditionSide=nil
    }
    func listen(_ left:Bool){
        if auditionSide==left {stopCue();return}
        let live=left==liveA
        guard let audio=live ? output.live:cueAudio,let t=live ? current:next?.track else{return}
        guard canMonitor(cueDevice) else {
            issue="Choose separate headphones in Outputs. Set speakers as the Mac sound output."
            return
        }
        stopCue()
        do {
            let time=deckTime(left)
            monitorVolume(Float(headphoneLevel))
            let rate=t.bpm>0 ? bpm(t,left)/t.bpm:1
            monitorKey(assist.key ? 1:0)
            try headphones.start(cueDevice,audio:audio,clip:audio.clip(t),time:time,speed:rate)
            phonePosition=time;auditionSide=left;issue=""
        } catch {
            stopCue();issue="Cue stopped. Check the headphones and select a separate device in Outputs."
        }
    }
    func checkCue(){
        guard let left=auditionSide else{return}
        phonePosition=monitorTime()
        if phonePosition >= ((left==liveA ? current:next?.track)?.duration ?? 0) {stopCue();return}
        let now=ProcessInfo.processInfo.systemUptime
        guard now>=nextRouteCheck else{return}
        nextRouteCheck=now+0.2
        if !canMonitor(cueDevice) || !headphones.valid(cueDevice) {
            stopCue();cueDevice=0
            issue="Headphone routing changed. Cue stopped. Choose a separate output."
        }
    }
    func markCue(){
        guard let left=auditionSide else{return}
        let at=monitorTime()
        stopCue()
        if manual {scrub(left,at,true)} else if marking {markWave(left==liveA,at)} else {setPoint(left==liveA,time:at)}
    }
}
