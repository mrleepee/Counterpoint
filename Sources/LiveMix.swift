import SwiftUI

extension Studio {
    func toggleSchedule() {
        tick()
        guard ready,!blocked,let p=plan else{return}
        if held && p.out<state.time {
            issue="OUT has passed. Pick a future bar or use Line up phrases."
            return
        }
        guard armMix(held ? 1:0) != 0 else{tick();return}
        held.toggle()
        crate.returnHeld=held
        issue=""
        persist();tick()
    }

    func alignPhrases() {
        tick()
        guard ready,!blocked,let a=current,let m=next,let x=liveMap,let y=idleMap,let p=plan else{return}
        let earliest=playing ? state.time+max(1.0,a.bar):0
        guard let pair=PhraseMatch(a,m.track,x,y,bars:p.bars,after:earliest,near:max(earliest,p.out),preferred:p.entry,composed:p.composed) else {
            issue="No compatible phrases left for this length.";return
        }
        var marks=points
        marks.out=pair.out;marks.entry=pair.entry
        if !playing && pair.out<state.time {seekTo(max(0,pair.out-4))}
        cue(m,using:marks)
    }

    func setLayers(_ layers:StemLayers?) {
        tick()
        guard ready,!blocked,let a=current,let m=next,TransitionMode.bridge.canCompose(a,m.track),let p=plan else{return}
        var marks=points
        marks.layers=layers
        if p.bars>0 {marks.bridgeBars=p.bars;marks.blendBars=p.bars}
        mode = .bridge
        cue(m,using:marks)
    }

}
