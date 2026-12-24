import SwiftUI

extension Studio {
    func toggleSchedule() {
        tick()
        guard ready,!blocked,let p=plan else{return}
        if held && p.out<state.time {
            issue="OUT has passed. Pick a future bar or use Align phrases."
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

struct StemButtons:View {
    @ObservedObject var dj:Studio
    let route:StemLayers
    var body:some View {
        HStack(spacing:5) {
            Text("Keep "+dj.liveName).foregroundStyle(Color.dim)
            chip("Voice",\.voice)
            chip("Loop",\.loop).disabled(!route.voice)
            chip("Hats",\.hats)
            Text("Bring "+dj.idleName).foregroundStyle(Color.dim)
            chip("Drums",\.drums).disabled(!route.bass)
            chip("Bass",\.bass).disabled(!route.drums)
        }.font(.caption.bold())
    }
    func chip(_ title:String,_ key:WritableKeyPath<StemLayers,Bool>)->some View {
        let on=route[keyPath:key]
        let incoming=key == \.bass || key == \.drums
        let color:Color=(incoming != dj.liveA) ? .lime:.ice
        return Button {
            var changed=route
            changed[keyPath:key].toggle()
            if !changed.voice {changed.loop=false}
            dj.setLayers(changed)
        } label:{
            Text(title).padding(.horizontal,8).frame(height:22)
                .foregroundStyle(on ? Color.stage:Color.dim)
                .background(on ? color:Color.stage,in:RoundedRectangle(cornerRadius:5))
        }.buttonStyle(.plain).help(title+(on ? " on":" off")+" during the overlap. FULL restores the entire incoming track.")
    }
}
