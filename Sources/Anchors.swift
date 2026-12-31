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
    case start="Mix start",anchors="Mix end",seek="Playhead"
}

extension Studio {
    var anchoring:Bool { waveTool == .anchors && draft==nil && !manual && (plan?.bars ?? 0)>0 }
    var pausedMix:Bool {mixing && !playing && !previewing}
    func unwind(){
        if pausedMix && resetOverlap() != 0 {held=false;tick()}
    }
    func anchorMarks(_ clear:Double,_ full:Double,_ bars:Int)->PairCues? {
        guard let a=current,let m=next,bars>0 else{return nil}
        var marks=points
        marks.out=clear-Double(bars)*a.bar
        marks.entry=full-Double(bars)*(plan?.incomingBar ?? m.track.bar)
        marks.bridgeBars=bars;marks.blendBars=bars
        let test=CuePlan(a,m,mode,marks)
        guard test.bars==bars,abs(test.clear-clear)<0.0001,abs(test.full-full)<0.0001,
              !playing || held || test.out>=state.time+0.75 else{return nil}
        return marks
    }
    func anchor(_ first:Bool,_ seconds:Double,snap:Bool=true){
        guard let p=plan,let a=current,let m=next,canMark else{return}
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
        guard let a=current,let m=next,!blocked else{return}
        let out=CuePlan(a,m,mode,marks).out
        if !playing && out<state.time {seekTo(max(0,out-4))}
        cue(m,using:marks)
    }
    // Each click moves on to the next idea for this pair.
    func chooseLanding(){
        tick()
        guard let a=current,let m=next,ready || draft != nil,!blocked else{return}
        guard m.sync else{
            issue="These two don't share a steady beat, so there is no safe suggestion. Drag across each large wave to choose the points.";return
        }
        // Only stems show where anyone sings. Separate first, then suggest.
        let bare=[a,m.track].filter{$0.stems==nil}
        if !bare.isEmpty,StemScan.enabled {
            awaitStems([a.id,m.id])
            return
        }
        // A paused deck can move, so look at the whole record.
        let list=Handoff.plans(a,m,after:playing ? state.time:0,bars:askedLength,lead:playing ? 8:2)
        guard !list.isEmpty else{
            issue=playing ? "Nothing ahead passes the mixing rules. Pause or seek earlier, or choose the points yourself.":"No place in this pair passes the mixing rules. Try another track, or choose the points yourself."
            return
        }
        let now=draft != nil ? nil:list.firstIndex{abs(($0.cues.out ?? -1)-(plan?.out ?? -9))<0.01 && abs(($0.cues.entry ?? -1)-(plan?.entry ?? -9))<0.01}
        if now==0,list.count==1,points==list[0].cues {issue="This is the only place in this pair that passes the mixing rules.";return}
        let k=((now ?? -1)+1)%list.count
        if !playing,let out=list[k].cues.out,out<state.time {seekTo(max(0,out-4))}
        useHandoff(list[k])
        if let asked=askedLength,list[k].clean,list[k].cues.blendBars != asked {suggestion+=", as no \(asked)-bar place passes"}
        if list.count>1 {suggestion+="  ·  \(k+1) of \(list.count)"}
    }
    func awaitStems(_ pair:[URL]){
        suggestWhenReady=pair
        suggestion=bareStems+" Separating, then suggesting"
        if scanning.isEmpty {scanVoices()}
        if scanning.isEmpty {suggestWhenReady=nil;suggestion=""}
    }
    // Called when separation ends, whichever button started it.
    func suggestAfterStems(){
        guard let pair=suggestWhenReady else{return}
        guard pair==[current?.id,next?.id].compactMap({$0}) else{suggestWhenReady=nil;return}
        if mixing || previewing {
            suggestWhenReady=nil
            if previewing {suggestion="Stems are ready. Click Suggest a mix"}
            return
        }
        if [current,next?.track].contains(where:{$0?.stems==nil}) {
            // Another pair was being separated. Its turn is over now.
            if !attemptedSuggestion {attemptedSuggestion=true;scanVoices();return}
            suggestWhenReady=nil;attemptedSuggestion=false
            return
        }
        suggestWhenReady=nil;attemptedSuggestion=false
        chooseLanding()
    }
    func useHandoff(_ h:Handoff){
        waveTool = .start
        mode=h.mode
        cue(h.match,using:h.cues,hold:false)
        suggestion=h.reason
    }
}

extension Studio {
    // Both records sing at some point in the mix as it is set up now.
    var vocalsClash:Bool {
        guard let a=current,let b=next?.track,let p=plan,!p.composed,!p.manualTiming,p.bars>0,
              a.stems != nil,b.stems != nil else{return false}
        let key="\(a.id.path)|\(b.id.path)|\(p.out)|\(p.entry)|\(p.bars)"
        if let kept=clashCheck,kept.key==key {return kept.clash}
        let x=Reading(a,liveMap),y=Reading(b,idleMap)
        let clash=Reading.clash(x,x.beatIndex(p.out),y,y.beatIndex(p.entry),4*p.bars)
        clashCheck=(key,clash)
        return clash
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
    var peaks:WavePeaks?=nil
    @State private var offset=0.0
    @State private var hover:Double?
    @State private var brush:BarBrush?
    @State private var sliding=false
    private var visibleCenter:Double {dj.waveCenter(first,bars)}
    var tint:Color {first==dj.liveA ? .lime:.ice}
    var map:Arrangement? {first ? dj.liveMap:dj.idleMap}
    var tag:String {
        let name=first ? dj.liveName:dj.idleName
        return name+"  "+(dj.anchoring ? (first ? "OFF":"FULL"):(first ? "OUT":"IN"))
    }
    // After a jump the lane follows the playhead, so its label does too.
    var follows:Bool {first && dj.browsingLive && !dj.previewing && !dj.mixing}
    var caption:String {
        if follows {return dj.liveName+"  "+(dj.playing ? "playing at":"paused at")}
        return (first ? dj.liveName:dj.idleName)+"  "+(dj.anchoring ? (first ? "silent from":"full from"):"mix starts")
    }
    // The record people hear follows clicks. The other one takes a mix point.
    var jumps:Bool {first && (dj.playing || dj.previewing)}
    var marked:Bool {dj.startCue(first) != nil}
    var body:some View {
        GeometryReader { geo in
            let w=max(1,geo.size.width),span=track.bar*Double(bars)
            let center=visibleCenter+offset
            let from=center-span/2
            let length=dj.windowDuration(first,count)
            let start=dj.anchoring ? endpoint-length:endpoint
            let active=dj.playing || dj.previewing || dj.mixing
            let position=first ? dj.state.time:dj.state.other
            ZStack(alignment:.topLeading){
                if let audio {
                    ScopePlot(data:audio.detail,track:track,tint:tint,from:from,span:span,
                              first:first,mark:marked ? start:nil,finish:marked ? start+length:nil,pads:dj.crate.pads?[track.id.path] ?? [:],arrangement:map,peaks:peaks)
                }
                if active && (first || dj.previewing || dj.mixing) && position>=from && position<=from+span {
                    Rectangle().fill(tint).frame(width:3).offset(x:(position-from)/span*w)
                }
                if let brush {brush.overlay(from,span,w)}
                else if let hover,offset==0 {
                    pointer(hover,from:from,span:span,width:w)
                }
                Rectangle().fill(.white).frame(width:2).offset(x:w/2-1)
                HStack(spacing:6){
                    Text(caption).bold().foregroundStyle(tint)
                    Text(label(center)).monospacedDigit()
                }.padding(5).background(.black.opacity(0.9),in:RoundedRectangle(cornerRadius:5)).padding(4).padding(.leading,peaks==nil ? 0:46)
            }.clipped().contentShape(Rectangle())
            .onContinuousHover{phase in
                if case let .active(p)=phase {hover=p.x} else{hover=nil}
            }
            .gesture(DragGesture(minimumDistance:0).onChanged{v in
                guard abs(v.translation.width)>4 || brush != nil || sliding else{return}
                if sliding || (brush==nil && NSEvent.modifierFlags.contains(.option)) {
                    sliding=true
                    offset = -v.translation.width/w*span
                } else {
                    let left=visibleCenter-span/2
                    brush=dj.range(first,left+span*v.startLocation.x/w,left+span*v.location.x/w,track)
                }
            }.onEnded{v in
                defer {brush=nil;sliding=false;offset=0;hover=nil}
                released(v,span:span,width:w)
            })
            .overlay(Rectangle().stroke(dj.jogCue && dj.jogLeft==(first==dj.liveA) ? tint:.clear,lineWidth:2).allowsHitTesting(false))
            .allowsHitTesting(dj.canMark || jumps)
            .overlay(alignment:.topTrailing){
                HStack(spacing:4){
                    if first ? dj.browsingLive:dj.dragTime != nil {
                        Button("Set "+tag+" here"){dj.placeBrowsedCue(first)}
                            .controlSize(.small).disabled(!dj.canMark)
                            .help("Use the exact overview position without snapping. Return sets the focused deck.")
                    }
                    CueNudges(dj:dj,first:first,track:track,endpoint:endpoint,tag:tag)
                }.padding(3)
            }
            .help(hint)
        }.clipped().background(Color.card.opacity(0.46))
    }
    // Kept apart from the body, which is too long for the compiler otherwise.
    var hint:String {
        let click=jumps ? "Click to jump there now.":"Click to set "+tag+"."
        return "Drag across the music to select a window. "+click+" Option-drag slides the music under the line."
    }
    func released(_ v:DragGesture.Value,span:Double,width w:Double) {
        if sliding || brush != nil || !jumps {dj.focusJog(first==dj.liveA,edit:true)}
        if brush != nil {
            let base=visibleCenter,left=base-span/2
            let range=dj.range(first,left+span*v.startLocation.x/w,left+span*v.location.x/w,track)
            dj.drawBars(first,range.start,range.count,viewCenter:base,zoom:bars)
            return
        }
        if sliding {dj.markWave(first,visibleCenter-v.translation.width/w*span)}
        else {dj.clickWave(first,visibleCenter+(v.location.x/w-0.5)*span)}
    }
    func pointer(_ hover:Double,from:Double,span:Double,width w:Double)->some View {
        let raw=from+span*hover/w
        let at=jumps ? raw:dj.snapUnit.snap(raw,track,map)
        let x=(at-from)/span*w
        let color:Color=jumps ? .white:.orange
        let room:Double=jumps ? 150:90
        return ZStack(alignment:.topLeading){
            Rectangle().fill(color).frame(width:1).offset(x:x)
            Text((jumps ? "Jump to ":"")+stamp(at)).monospacedDigit().fixedSize().foregroundStyle(color)
                .padding(4).background(.black,in:Capsule()).offset(x:min(w-room,max(0,x+5)),y:21)
        }
    }
    func label(_ center:Double)->String {
        if sliding {return stamp(center)}
        if follows {return stamp(dj.state.time)}
        return marked ? stamp(endpoint):"Drag to set"
    }
    func stamp(_ t:Double)->String{
        let ms=max(0,Int((t*1000).rounded()))
        return String(format:"%d:%02d.%03d",ms/60000,(ms/1000)%60,ms%1000)
    }
}
