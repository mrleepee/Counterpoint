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

    func drawBars(_ first:Bool,_ start:Double,_ n:Int) {
        tick()
        guard ready,!blocked,let a=current,let m=next,let p=plan,p.bars>0 else{return}
        let out=first ? start:p.out,entry=first ? p.entry:start
        guard out>=0,entry>=0,out+Double(n)*a.bar+0.21<a.duration,
              entry+Double(n)*m.track.bar/(p.composed ? 1:0.7)+0.1<m.track.duration else{
            issue="That mix would run past the end. Choose an earlier bar.";return
        }
        if playing && !held && out<state.time+0.75 {
            issue="Choose an OUT bar at least one second ahead.";return
        }
        var marks=points
        marks.out=out;marks.entry=entry;marks.blendBars=n;marks.bridgeBars=n
        if !playing && first && out<state.time {seekTo(max(0,out-4))}
        cue(m,using:marks)
    }
}

struct LiveMix:View {
    @ObservedObject var dj:Studio
    var body:some View {
        HStack(spacing:9) {
            Button(dj.anchoring ? "Suggest mix":"Align phrases"){if dj.anchoring {dj.chooseLanding()} else {dj.alignPhrases()}}.disabled(dj.plan?.bars==0)
                .help("Suggest a future handoff and effects for this pair from the bass, vocals and phrase changes.")
            Button(dj.held ? "Schedule":"Scheduled ✓"){dj.toggleSchedule()}
                .foregroundStyle(dj.held ? Color.white:Color.lime)
                .help(dj.held ? "Arm the mix at OUT":"Click to hold the incoming deck and cancel the automatic handoff")
            if let p=dj.plan {
                Text(dj.held ? "On hold":"OUT "+clock(p.out)+"  ·  "+clock(dj.state.wait)+" left")
                    .font(.caption.monospacedDigit()).foregroundStyle(Color.dim)
            }
            if let pass=dj.lastPass {
                Button("Retry "+pass.direction){dj.retryPass()}.foregroundStyle(Color.ice)
                    .help("Pause and restore the previous mix four seconds before OUT, including both cues and effects")
            }
            Spacer(minLength:0)
            if let a=dj.current,let b=dj.next?.track,TransitionMode.bridge.canCompose(a,b) {
                if a.stems != nil && b.stems != nil && dj.bridge?.separated != 1 && dj.bridge?.separated != 0 {
                    BreakdownButton(dj:dj)
                    Button("Auto stems"){dj.setLayers(nil)}
                        .foregroundStyle(dj.mode == .bridge && dj.points.layers==nil ? Color.lime:.white)
                        .help("Choose layers from vocal activity at the cues. The full incoming record returns by FULL.")
                    if let report=dj.bridge {
                        StemButtons(dj:dj,route:report.layers)
                    } else {
                        Text("Keep voice or hats over the incoming rhythm").font(.caption).foregroundStyle(Color.dim)
                    }
                } else {Text("Separate both tracks for stem controls").foregroundStyle(Color.dim)}
            } else {Text("Use tracks with steady, similar tempos for stems").foregroundStyle(Color.dim)}
        }.controlSize(.small).lineLimit(1).disabled(dj.blocked || !dj.ready)
        .padding(.horizontal,10).frame(height:32).background(Color.card,in:RoundedRectangle(cornerRadius:8))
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
