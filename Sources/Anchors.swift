import SwiftUI

enum SnapUnit:String,CaseIterable {
    case phrase="Phrase",bar="Bar",beat="Beat",free="Free"
    func snap(_ seconds:Double,_ track:Track,_ map:Arrangement?)->Double{
        if self == .free {return seconds}
        if self == .phrase,let near=map?.boundaries.min(by:{abs($0-seconds)<abs($1-seconds)}) {return near}
        let grid=track.bar/(self == .beat ? 4:1)
        return track.downbeat+((seconds-track.downbeat)/grid).rounded()*grid
    }
}
enum WaveTool:String,CaseIterable {
    case anchors="Anchors",start="Set bars",seek="Seek"
}

extension Studio {
    var anchoring:Bool { waveTool == .anchors && !manual && (plan?.bars ?? 0)>0 }
    var pausedMix:Bool {mixing && !playing && !previewing}
    func unwind(){
        if pausedMix && resetOverlap() != 0 {held=false;tick()}
    }
    func anchorMarks(_ clear:Double,_ full:Double,_ bars:Int)->PairCues? {
        guard let a=current,let m=next,bars>0 else{return nil}
        var marks=points
        marks.out=clear-Double(bars)*a.bar
        marks.entry=full-Double(bars)*m.track.bar
        marks.bridgeBars=bars;marks.blendBars=bars
        let test=CuePlan(a,m,mode,marks)
        guard test.bars==bars,abs(test.clear-clear)<0.0001,abs(test.full-full)<0.0001,
              !playing || held || test.out>=state.time+0.75 else{return nil}
        return marks
    }
    func anchor(_ first:Bool,_ seconds:Double,snap:Bool=true){
        guard let p=plan,let a=current,let m=next,ready,!blocked || pausedMix else{return}
        let t=first ? a:m.track
        let target=snap ? snapUnit.snap(seconds,t,first ? liveMap:idleMap):seconds
        guard let marks=anchorMarks(first ? target:p.clear,first ? p.full:target,p.bars) else{
            issue="Leave room before both anchors for the full mix. During playback choose a future exit."
            return
        }
        applyAnchors(marks)
    }
    func applyAnchors(_ marks:PairCues){
        unwind()
        guard let m=next,let out=marks.out,!blocked else{return}
        if !playing && out<state.time {seekTo(max(0,out-4))}
        cue(m,using:marks)
    }
    func chooseLanding(){
        tick()
        guard let a=current,let m=next,ready,!blocked,let plan else{return}
        guard let h=Handoff.plan(a,m,after:state.time,bars:plan.bars,lead:playing ? 8:2) else{
            issue="No future handoff fits. Seek earlier or shorten the mix.";return
        }
        useHandoff(h)
    }
    func useHandoff(_ h:Handoff){
        waveTool = .anchors
        mode=h.mode
        cue(h.match,using:h.cues,hold:false)
        suggestion=h.reason
    }
}

struct AnchorLane:View {
    @ObservedObject var dj:Studio
    let track:Track
    let first:Bool
    let audio:Audio?
    let bars:Int
    let endpoint:Double
    let count:Int
    @State private var offset=0.0
    @State private var hover:Double?
    var tint:Color {first==dj.liveA ? .lime:.ice}
    var map:Arrangement? {first ? dj.liveMap:dj.idleMap}
    var tag:String {(first ? dj.liveName:dj.idleName)+(first ? "  OFF":"  FULL")}
    var body:some View {
        GeometryReader { geo in
            let w=max(1,geo.size.width),span=track.bar*Double(bars)
            let center=endpoint+offset
            let from=center-span/2
            let start=endpoint-Double(count)*track.bar
            let active=dj.playing || dj.previewing || dj.mixing
            let position=first ? dj.state.time:dj.state.other
            ZStack(alignment:.topLeading){
                if let audio {
                    ScopePlot(data:audio.detail,track:track,tint:tint,from:from,span:span,
                              first:first,mark:start,finish:endpoint,pads:dj.crate.pads?[track.id.path] ?? [:],arrangement:map)
                }
                if active && (first || dj.previewing || dj.mixing) && position>=from && position<=from+span {
                    Rectangle().fill(tint).frame(width:3).offset(x:(position-from)/span*w)
                }
                if let hover,offset==0 {
                    let at=dj.snapUnit.snap(from+span*hover/w,track,map)
                    let x=(at-from)/span*w
                    Rectangle().fill(.orange).frame(width:1).offset(x:x)
                    Text(stamp(at)).monospacedDigit().foregroundStyle(.orange).padding(4).background(.black,in:Capsule()).offset(x:min(w-90,max(0,x+5)),y:21)
                }
                Rectangle().fill(.white).frame(width:2).offset(x:w/2-1)
                HStack(spacing:6){
                    Text(tag).bold().foregroundStyle(tint)
                    Text(stamp(center)).monospacedDigit()
                }.padding(5).background(.black.opacity(0.9),in:RoundedRectangle(cornerRadius:5)).padding(4)
                beatControls.frame(maxWidth:.infinity,alignment:.trailing).padding(.top,3)
            }.clipped().contentShape(Rectangle())
            .onContinuousHover{phase in
                if case let .active(p)=phase {hover=p.x} else{hover=nil}
            }
            .gesture(DragGesture(minimumDistance:0).onChanged{v in
                if abs(v.translation.width)>4 {offset = -v.translation.width/w*span}
            }.onEnded{v in
                let seconds=abs(v.translation.width)>4 ? endpoint-v.translation.width/w*span:endpoint+(v.location.x/w-0.5)*span
                offset=0;hover=nil
                if v.location.y<32 && v.location.x>w-146 {return}
                dj.anchor(first,seconds)
            })
            .allowsHitTesting(dj.ready && (!dj.blocked || dj.pausedMix))
        }.clipped().background(Color.card.opacity(0.46))
    }
    var beatControls:some View {
        HStack(spacing:5) {
            ForEach([-1,1],id:\.self){ sign in
                Button(sign<0 ? "−1 beat":"+1 beat"){dj.anchor(first,endpoint+Double(sign)*track.bar/4,snap:false)}
                    .buttonStyle(.bordered).controlSize(.small)
                    .accessibilityLabel(tag+(sign<0 ? " earlier":" later")+" by one beat")
            }
        }.padding(3).background(Color.stage.opacity(0.9),in:RoundedRectangle(cornerRadius:5))
    }
    func stamp(_ t:Double)->String{
        let ms=max(0,Int((t*1000).rounded()))
        return String(format:"%d:%02d.%03d",ms/60000,(ms/1000)%60,ms%1000)
    }
}
