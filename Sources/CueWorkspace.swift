import SwiftUI

// A blank pair has no queued native transition. Keep decoded audio available
// for zooming, even while the first cue is waiting for its partner.
struct CueDraft {
    let audio:Audio
    let oldStart,oldEntry:Double
    var out:Double?
    var entry:Double?
    var bars:Int
    var prompt:String {
        if out==nil && entry==nil {return "Drag a window on each wave or click to set OUT and IN"}
        return out==nil ? "Drag or click the outgoing wave to set OUT":"Drag or click the incoming wave to set IN"
    }
}

extension Studio {
    var cueAudio:Audio? {draft?.audio ?? output.waiting?.audio ?? preparingAudio}
    var marking:Bool { !manual && next != nil && (draft != nil || waveTool != .seek) }
    var cueLength:Int {draft?.bars ?? plan?.bars ?? 0}
    func windowDuration(_ first:Bool,_ n:Int)->Double {
        guard let p=plan,let a=current else{return 3}
        return p.span(first,n,a)
    }
    var canMark:Bool {(!blocked || pausedMix) && current != nil && next != nil && cueAudio != nil}
    func startCue(_ first:Bool)->Double? {
        if let draft {return first ? draft.out:draft.entry}
        return first ? actualStart:plan?.entry
    }
    func cueCenter(_ first:Bool)->Double {
        if let draft {return first ? draft.out ?? draft.oldStart:draft.entry ?? draft.oldEntry}
        guard let p=plan else{return 0}
        return anchoring ? (first ? p.clear:p.full):(first ? p.out:p.entry)
    }
    func clearMixCues(){
        tick()
        guard canMark,let p=plan,let audio=cueAudio else{return}
        let entry=draft?.entry ?? draft?.oldEntry ?? p.entry
        unwind()
        remember("clearing the mix cues")
        guard output.clearNext() else{tick();return}
        cancelPreparation()
        stopCue()
        clearBrowse();drawnViews.removeAll()
        draft=CueDraft(audio:audio,oldStart:state.time,oldEntry:entry,bars:cueLength)
        preparingAudio=nil
        waveTool = .start
        held=true;ready=false;bridge=nil;issue="";suggestion=""
        points.out=nil;points.entry=nil
        crate.returnHeld=true;crate.lastCues=nil;crate.queued=nil
        persist();tick()
    }
    func resetMixCues(){
        guard canMark,let a=current,let m=next else{return}
        unwind()
        clearBrowse();drawnViews.removeAll()
        var marks=points
        marks.out=nil;marks.entry=nil
        marks.bridgeBars=nil;marks.blendBars=nil
        let p=CuePlan(a,m,mode,marks)
        if !playing && p.out<state.time {seekTo(max(0,p.out-4))}
        cue(m,using:marks,hold:true)
    }
    func finishBrowse(_ first:Bool){
        if first {browsingLive=false} else {dragTime=nil}
    }
    func markWave(_ first:Bool,_ seconds:Double,snap:Bool=true){
        guard canMark else{return}
        finishBrowse(first)
        if anchoring {anchor(first,seconds,snap:snap);return}
        guard canMark,let a=current,let m=next else{return}
        let t=first ? a:m.track
        let time=snap ? max(0,snapUnit.snap(seconds,t,first ? liveMap:idleMap)):seconds
        let n=cueLength
        let length=windowDuration(first,n)
        let reserve=first ? length+0.21:plan?.composed==true ? length+0.1:length/0.7+0.05
        guard time>=0,time+reserve<=t.duration else {
            issue="Choose a point inside the track with room for the whole mix.";return
        }
        guard !first || held || !playing || time>=state.time+0.75 else {
            issue="Pick a future OUT or pause before setting it.";return
        }
        unwind()
        var marks=points
        if var d=draft {
            if first {d.out=time} else {d.entry=time}
            draft=d;issue=""
            guard let out=d.out,let entry=d.entry else{return}
            marks.out=out;marks.entry=entry
            if n>0 {marks.blendBars=n;marks.bridgeBars=n}
        } else {
            if first {marks.out=time} else {marks.entry=time}
        }
        if let out=marks.out,!playing,out<state.time {seekTo(max(0,out-4))}
        cue(m,using:marks)
    }
    func clearPads(){
        guard !blocked else{return}
        remember("clearing hot cues")
        for t in [current,next?.track].compactMap({$0}) {crate.pads?[t.id.path]=nil}
        persist()
    }
}

struct CueTools:View {
    @ObservedObject var dj:Studio
    var body:some View {
        HStack(spacing:6){
            Button("Clear cues"){dj.clearMixCues()}.disabled(!dj.canMark)
                .help("Clear OUT and IN. The live deck keeps playing and the transition goes on hold. Hot cues and saved pairs stay intact.")
            Button("Reset"){dj.resetMixCues()}.disabled(!dj.canMark)
                .help("Restore the suggested OUT, IN and length. Keep the transition style.")
            Button(dj.savedHere ? "Saved ✓":"Save"){dj.savePair()}
                .disabled(!dj.ready || dj.blocked || dj.savedHere)
                .foregroundStyle(Color.lime)
                .help("Save both cues, mix length, transition, effects and deck settings in Pairs.")
        }.controlSize(.small).fixedSize()
    }
}
