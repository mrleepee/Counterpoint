import SwiftUI

struct TransitionEditor:View {
    @ObservedObject var dj:Studio
    let a:Track
    let m:Match
    @State private var original:PairCues
    @State private var initialMode:TransitionMode
    @State private var initialPosition:Double
    @State private var dragging:PairCues?
    init(_ studio:Studio,_ track:Track,_ match:Match) {
        dj=studio;a=track;m=match
        _original=State(initialValue:studio.points)
        _initialMode=State(initialValue:studio.mode)
        _initialPosition=State(initialValue:studio.state.time)
    }
    var b:Track {m.track}
    var layout:CuePlan {CuePlan(a,m,dj.mode,dragging ?? dj.points)}
    var body:some View {
        VStack(alignment:.leading,spacing:10){
            HStack {
                Text("Edit transition").font(.title2.bold())
                if TransitionMode.bridge.canCompose(a,b),a.stems != nil,b.stems != nil,(dj.bridge?.separated ?? 2)==2 {BreakdownButton(dj:dj)}
                Spacer()
                Picker("Method",selection:Binding(get:{dj.mode},set:changeMode)){
                    ForEach(TransitionMode.allCases,id:\.self){v in
                        Text(v.label).tag(v).disabled(v != .auto && v != .blend && !TransitionMode.bridge.canCompose(a,b))
                    }
                }.frame(width:194)
            }
            lane(true,a)
            lane(false,b)
            HStack {
                if layout.composed || m.sync {
                    Picker(layout.composed ? "Bridge length":"Crossfade",selection:Binding(get:{layout.bars},set:changeBars)){
                        ForEach([2,4,6,8,16],id:\.self){n in
                            Text("\(n) bars").tag(n)
                                .disabled(Double(n)*a.bar+0.3>=a.duration || Double(n)*b.bar/(layout.composed ? 1:0.7)+0.1>=b.duration)
                        }
                    }.pickerStyle(.segmented).frame(width:450)
                } else {Text("Short fade · 3 seconds")}
                Spacer()
                Text(summary).font(.callout.monospacedDigit()).foregroundStyle(Color.dim)
            }
            TransitionMap(plan:layout,a:a,b:b,progress:dj.state.progress,preview:dj.previewing,report:dj.bridge,liveA:dj.liveA,style:dj.output.waiting?.effect?.choice ?? .clean,details:[dj.output.live?.detail,dj.output.waiting?.audio.detail])
            if layout.composed {
                Text(dj.bridge?.routing ?? "Preparing stem mix…").foregroundStyle(Color.ice)
                Text("Preview plays only the selected bars. No extra lead-in or tail.").font(.caption).foregroundStyle(Color.dim)
            }
            if !layout.composed && m.sync {
                EffectControls(dj:dj,match:m)
            }
            Text("Drag either orange band to move the cue. The arrows step by one bar on a steady grid, or one second on a free fade.").font(.caption).foregroundStyle(Color.dim)
            Divider()
            HStack {
                Button("Cancel"){finish(false)}.keyboardShortcut(.cancelAction)
                Button("Auto cues"){apply(PairCues(effect:dj.points.effect,intensity:dj.points.intensity,source:dj.points.source,layers:dj.points.layers,breakdown:dj.points.breakdown))}.disabled(dj.previewing)
                Spacer()
                if !dj.ready {ProgressView().controlSize(.small);Text("Preparing…")}
                else if let result=dj.bridge {Text(result.name+" · "+String(result.bars)+" bars").foregroundStyle(Color.dim)}
                Button(dj.previewing ? "Stop preview":"Preview"){dj.preview()}
                    .buttonStyle(Pill(fill:.ice,ink:.stage)).disabled(!dj.ready)
                Button("Apply"){finish(true)}.buttonStyle(Pill(fill:.lime,ink:.stage))
                    .disabled(!dj.ready || dj.previewing)
            }
            if !dj.issue.isEmpty {Text(dj.issue).font(.caption).foregroundStyle(.orange)}
        }.padding(20).frame(width:min(1230,max(832,(NSScreen.main?.visibleFrame.width ?? 1180)-110))).background(Color.stage).preferredColorScheme(.dark)
        .interactiveDismissDisabled()
    }
    var laneHeight:CGFloat {min(124,max(68,((NSScreen.main?.visibleFrame.height ?? 880)-675)/2))}
    var summary:String {
        let duration=layout.clear-layout.out
        return String(format:"%.1f → %.1f BPM   ·   %.2f s",a.bpm,b.bpm,duration)
    }
    func lane(_ first:Bool,_ t:Track)->some View {
        let start=first ? layout.out:layout.entry
        let end=first ? layout.clear:layout.full
        let color:Color=first==dj.liveA ? .lime:.ice
        return VStack(spacing:6){
            HStack(spacing:8){
                Text(first ? dj.liveName:dj.idleName).bold().foregroundStyle(color)
                Text(t.title).fontWeight(.semibold).lineLimit(1)
                Spacer()
                Button{step(first,-1)}label:{Image(systemName:"chevron.left")}
                Text((first ? "OUT  ":"IN  ")+clock(start)+(first ? "   →   OFF  ":"   →   FULL  ")+clock(end)).monospacedDigit().foregroundStyle(.orange)
                Button{step(first,1)}label:{Image(systemName:"chevron.right")}
            }
            GeometryReader{g in
                let x=start*g.size.width/t.duration
                let width=max(2,(end-start)*g.size.width/t.duration)
                ZStack(alignment:.leading){
                    Color.black.opacity(0.65)
                    Strip(track:t,start:0,span:t.duration,color:color).frame(height:laneHeight-14)
                    CueFlags(markers:dj.crate.pads?[t.id.path] ?? [:],duration:t.duration)
                    Rectangle().fill(Color.black.opacity(0.5)).frame(width:x)
                    Rectangle().fill(Color.orange.opacity(0.45)).overlay(Rectangle().stroke(.orange,lineWidth:2))
                        .frame(width:width).offset(x:x)
                    if dj.previewing {
                        let time=first ? dj.state.time:dj.state.other
                        Rectangle().fill(.white).frame(width:2).offset(x:time*g.size.width/t.duration)
                    }
                    LanePointer{fraction,done in move(first,fraction*t.duration,done)}
                }.clipped()
            }.frame(height:laneHeight)
        }.disabled(dj.previewing)
    }
    func step(_ first:Bool,_ sign:Double) {
        let increment=(layout.composed || m.sync) ? (first ? a.bar:b.bar):1
        move(first,(first ? layout.out:layout.entry)+increment*sign,true)
    }
    func move(_ first:Bool,_ time:Double,_ done:Bool){
        guard !dj.previewing else{return}
        let p=layout,track=first ? a:b
        let reserve=first ? p.clear-p.out+0.21:(p.composed ? p.full-p.entry+0.1:(p.full-p.entry)/0.7+0.05)
        let snapped=CuePlan.snap(p.composed || m.sync ? CuePlan.barStart(time,track):time,track,limit:track.duration-reserve,locked:p.composed || m.sync)
        var marks=dj.points
        if first {marks.out=snapped} else {marks.entry=snapped}
        if done {dragging=nil;apply(marks)} else {dragging=marks}
    }
    func changeMode(_ style:TransitionMode) {
        guard !dj.previewing else{return}
        dj.mode=style
        var marks=dj.points;marks.layers=nil
        apply(marks)
    }
    func changeBars(_ bars:Int){
        if dj.anchoring {
            guard let marks=dj.anchorMarks(layout.clear,layout.full,bars) else{
                dj.issue="Leave more room before both anchors for that length.";return
            }
            dj.applyAnchors(marks)
            return
        }
        var marks=dj.points
        marks.bridgeBars=bars
        marks.blendBars=bars
        apply(marks)
    }
    func apply(_ marks:PairCues){
        guard !dj.previewing else{return}
        dj.cue(m,using:marks)
    }
    func finish(_ keep:Bool) {
        if dj.previewing {dj.preview()}
        if !keep {
            dj.mode=initialMode
            apply(original)
            seekTo(initialPosition)
        } else {
            if let plan=dj.output.waiting?.effect,let style=dj.points.effect,style != .auto && style==plan.choice {
                StyleMemory.remember(plan)
            }
            if layout.out<dj.state.time {seekTo(max(0,layout.out-4))}
        }
        dj.tick()
        dj.editing=false
        if keep {
            dj.crate.lastCues=dj.points
            dj.crate.method=dj.mode.rawValue
            dj.crate.queued=m.id
            dj.persist()
        }
    }
}
