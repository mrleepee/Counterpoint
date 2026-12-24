import SwiftUI

struct WaveScope:View {
    @ObservedObject var dj:Studio
    @Binding var bars:Int
    let height:CGFloat
    var narrow=false

    @State private var leftPeaks:WavePeaks?
    @State private var rightPeaks:WavePeaks?
    func source(_ t:Track)->WavePeakSource {
        WavePeakSource(first:t.id==dj.current?.id,url:t.id,modified:t.modified,enabled:dj.showStemDetail,analysed:t.stems != nil,refreshing:!dj.scanning.isEmpty)
    }
    func loadPeaks(_ track:Track,_ first:Bool)async{
        if first {leftPeaks=nil} else {rightPeaks=nil}
        guard dj.showStemDetail else{return}
        let peaks=await Task.detached(priority:.utility){ ()->WavePeaks? in
            guard let audio=try? InspectorAudio.cached(track) else{return nil}
            return WavePeaks(rows:audio.peaks)
        }.value
        guard !Task.isCancelled else{return}
        if first {leftPeaks=peaks} else {rightPeaks=peaks}
    }
    static let scales=[1,2,4,8,12,16,24,32]
    var body:some View {
        VStack(spacing:3) {
            HStack(spacing:6){
                if dj.manual {
                    Label("Manual mix",systemImage:"slider.horizontal.3").foregroundStyle(Color.lime)
                    Text("Click a waveform to seek  ·  Scheduled mix on hold").foregroundStyle(Color.dim)
                } else {
                BarSwitch(dj:dj,narrow:narrow)
                Picker("Wave action",selection:$dj.waveTool){
                    ForEach(WaveTool.allCases,id:\.self){v in Text(v.rawValue).tag(v)}
                }.labelsHidden().pickerStyle(.segmented).frame(width:220).disabled(dj.draft != nil)
                .help("Drag on either wave to draw the mix. Click to set the selected cue. Seek moves playback.")
                if dj.marking {
                    let snap=Picker("Snap",selection:$dj.snapUnit){
                        ForEach(SnapUnit.allCases,id:\.self){v in Text(v.rawValue).tag(v)}
                    }.help("Snap cues to this step")
                    if narrow {snap.labelsHidden().frame(width:76)} else {snap.frame(width:112)}
                }
                }
                Divider().frame(height:17)
                if !dj.manual,dj.next != nil {CueTools(dj:dj)}
                Button{dj.showStemDetail.toggle()}label:{
                    Text(dj.showStemDetail ? "Full mix":"Stems").foregroundStyle(dj.showStemDetail ? Color.lime:.white).fixedSize()
                }.accessibilityLabel("Show stem lanes").help("Switch between full waveform and cached stem lanes. Open Stems on a deck to separate it.")
                if !dj.suggestion.isEmpty && dj.draft==nil {
                    Text(dj.suggestion).font(.caption).foregroundStyle(Color.lime).lineLimit(1).help(dj.suggestion)
                }
                Spacer(minLength:0)
                Button{zoom(1)}label:{Image(systemName:"minus.magnifyingglass")}.disabled(bars>=32).help("Zoom out")
                Menu {
                    ForEach(Self.scales,id:\.self){n in Button("\(n) "+(n==1 ? "bar":"bars")){bars=n}}
                }label:{Text("\(bars) "+(bars==1 ? "bar":"bars")).monospacedDigit()}.frame(width:78)
                Button{zoom(-1)}label:{Image(systemName:"plus.magnifyingglass")}.disabled(bars<=1).help("Zoom in")
                Button{bars=12}label:{Image(systemName:"arrow.counterclockwise")}.help("Six bars either side of the playhead")
            }.font(.callout).padding(.bottom,3)
            if let a=dj.current {
                ForEach([true,false],id:\.self){side in
                    let pos=dj.auditionSide==side ? dj.phonePosition:dj.deckTime(side)
                    Group {
                    if dj.marking,let b=dj.next?.track,dj.auditionSide != side {
                        let first=dj.liveA==side
                        AnchorLane(dj:dj,track:first ? a:b,first:first,audio:first ? dj.output.live:dj.cueAudio,
                                   bars:bars,endpoint:dj.cueCenter(first),count:dj.cueLength,peaks:first ? leftPeaks:rightPeaks)
                            .id(first ? a.id:b.id)
                            .frame(height:height)
                    } else if dj.liveA==side {lane(a,true,dj.output.live,pos,dj.manual ? nil:dj.actualStart)}
                    else if let b=dj.next?.track {
                        lane(b,false,dj.cueAudio,pos,dj.manual ? nil:dj.plan?.entry)
                    }
                    }.task(id:source(side==dj.liveA ? a:dj.next?.track ?? a)){
                        if let t=side==dj.liveA ? a:dj.next?.track {await loadPeaks(t,side==dj.liveA)}
                    }
                }
            }
        }.padding(.horizontal,10).padding(.vertical,7)
        .background(.black.opacity(0.47),in:RoundedRectangle(cornerRadius:10))
    }
    func zoom(_ by:Int){
        let index=Self.scales.firstIndex(of:bars) ?? 4
        bars=Self.scales[min(Self.scales.count-1,max(0,index+by))]
    }
    func lane(_ t:Track,_ first:Bool,_ audio:Audio?,_ pos:Double,_ mark:Double?)->some View {
        let span=t.bar*Double(bars)
        let from=pos-span/2
        let color:Color=first==dj.liveA ? .lime:.ice
        let cued=dj.auditionSide==(first==dj.liveA)
        let finish=first ? mark.map{$0+((dj.plan?.clear ?? 0)-(dj.plan?.out ?? 0))}:dj.plan?.full
        return ZStack(alignment:.topLeading){
            if let audio {
                ScopePlot(data:audio.detail,track:t,tint:color,from:from,span:span,
                          first:first,mark:mark,finish:finish,pads:dj.crate.pads?[t.id.path] ?? [:],arrangement:first ? dj.liveMap:dj.idleMap,peaks:first ? leftPeaks:rightPeaks)
            }
            Text((first ? dj.liveName:dj.idleName)+(cued ? "   CUE":"")).font(.caption.bold()).padding(.horizontal,6).padding(.vertical,2)
                .foregroundStyle(Color.stage).background(cued ? Color.pink:color,in:RoundedRectangle(cornerRadius:4)).padding(4)
            WaveformInput(isA:first){fraction,edit in
                let at=from+fraction*span
                if cued || dj.manual {dj.scrub(first==dj.liveA,max(0,min(at,t.duration)),true);return}
                guard !dj.blocked else{return}
                guard at>=0,at<t.duration else{return}
                dj.browse(first==dj.liveA,at)
            }
        }.frame(height:height).clipped().background(Color.card.opacity(0.46))
    }
}

struct ScopePlot:View {
    let data:[Float]
    let track:Track
    let tint:Color
    let from,span:Double
    let first:Bool
    let mark,finish:Double?
    let pads:[Int:Double]
    var arrangement:Arrangement?=nil
    var peaks:WavePeaks?=nil
    var audioOnly=false
    // Where the playhead sits across the plot.
    var now=0.5
    var body:some View {
        Canvas {ctx,size in
            if audioOnly {plot(&ctx,size);return}
            let w=Double(size.width),h=Double(size.height)
            func x(_ sec:Double)->Double {(sec-from)*w/span}
            func rect(_ x:Double,_ y:Double,_ width:Double,_ height:Double,_ color:Color) {
                ctx.fill(Path(CGRect(x:x,y:y,width:width,height:height)),with:.color(color))
            }
            if let map=arrangement {
                for s in map.sections where s.end>from && s.start<from+span {
                    rect(x(s.start),0,x(s.end)-x(s.start),h,s.tint.opacity(0.08))
                    rect(x(s.start),0,2,h,s.tint.opacity(0.76))
                }
                for time in map.boundaries where time>from && time<from+span {rect(x(time),0,2,16,.white.opacity(0.65))}
            }
            let anchor=track.downbeat,bar=track.bar
            let start=Int(floor((from-anchor)/bar))
            if let mark,let finish {
                let left=x(mark),length=x(finish)-left
                rect(left,0,length,h,.orange.opacity(0.21))
                rect(left,0,length,3,.orange)
                rect(left,h-3,length,3,.orange)
            }
            for j in start...(start+Int(ceil(span/bar))) {
                let t=anchor+Double(j)*bar
                if j%2==0 {rect(x(t),0,w*bar/span,h,.white.opacity(0.026))}
                for k in 0..<4 {
                    let at=t+Double(k)*bar/4
                    guard at>=0,at<=track.duration else{continue}
                    rect(x(at),0,1,h,.white.opacity(k==0 ? 0.32:0.095))
                    if k==0 && j>=0 {
                        ctx.draw(Text("\(j+1)").font(.system(size:10,weight:.medium,design:.monospaced)).foregroundColor(.dim),
                                 at:CGPoint(x:x(t)+4,y:9),anchor:.leading)
                    }
                }
            }
            if let peaks {peaks.paint(&ctx,size,from:from,span:span,duration:track.duration)}
            else {plot(&ctx,size)}
            rect(0,0,w*now,h,.black.opacity(0.20))
            for (index,time) in pads where (0..<8).contains(index) {
                let c=HotCues.color(index)
                // Sit above IN, OUT, OFF and FULL when a cue shares their place.
                let crowded=[mark,finish].contains{$0.map{abs(x($0)-x(time))<30}==true}
                rect(x(time),h-(crowded ? 25:12),2,12,c)
                ctx.draw(Text("\(index+1)").font(.caption2.bold()).foregroundColor(c),at:CGPoint(x:x(time)+7,y:h-(crowded ? 20:7)))
            }
            if let mark,let finish {
                for (time,label) in [(mark,first ? "OUT":"IN"),(finish,first ? "OFF":"FULL")] {
                    rect(x(time),0,2,h,.orange)
                    ctx.draw(Text(label).font(.system(size:10,weight:.heavy)).foregroundColor(.orange),
                             at:CGPoint(x:x(time)+5,y:h-8),anchor:.leading)
                }
            }
            rect(w*now-2,0,4,h,.black.opacity(0.6))
            rect(w*now-0.8,0,1.6,h,.white)
        }
    }

    private func plot(_ ctx:inout GraphicsContext,_ size:CGSize) {
        let steps=max(1,Int(size.width*1.6)),dx=size.width/Double(steps)
        let dy=max(1,(size.height-(audioOnly ? 1:29))*0.5),mid=size.height/2+1
        var peaks=Path(),body=Path(),bass=Path(),high=Path()
        let normal=Float(1/max(track.rms,0.0001))
        let step=span*500/Double(steps)
        for i in 0..<steps {
            let time=from*500+Double(i)*step
            let begin=Int(floor(time)),end=min(data.count/4,max(begin+1,Int(time+step)))
            guard begin>=0,begin<end else{continue}
            var peak:Float=0,rms:Float=0,lo:Float=0,hi:Float=0
            for k in begin..<end {
                let j=4*k
                peak=max(peak,data[j]);rms+=data[j+1];lo+=data[j+2];hi=max(hi,data[j+3])
            }
            let scale=normal/Float(end-begin)
            func column(_ level:Float)->CGRect {
                let amp=dy*min(1,Double(level))
                return CGRect(x:Double(i)*dx,y:mid-amp,width:dx+0.15,height:amp*2)
            }
            let top=peak*normal*0.185
            peaks.addRect(column(top))
            body.addRect(column(min(top,rms*scale*0.51)))
            bass.addRect(column(min(top,lo*scale*0.39)))
            high.addRect(column(min(top,hi*normal*0.85)))
        }
        ctx.fill(peaks,with:.color(tint.opacity(0.55)))
        ctx.fill(body,with:.color(tint))
        ctx.fill(bass,with:.color(.black.opacity(0.25)))
        ctx.fill(high,with:.color(.white.opacity(0.74)))
    }
}
