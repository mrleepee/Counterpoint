import SwiftUI

extension Section {
    var tint:Color {
        switch label {
        case "Unanalysed","Intro","Outro":return .dim
        case "Vocal break":return .pink
        case "Vocal":return Color(red:0.79,green:0.66,blue:1)
        case "Build":return .yellow
        case "Break":return .ice
        case "Drop":return .lime
        default:return .mint
        }
    }
}

struct SectionStrip:View {
    let map:Arrangement
    let track:Track
    let position:Double
    let live:Bool
    let choose:(Double,Bool)->Void
    @State private var hovered:Double?
    var body:some View {
        GeometryReader { geo in
            let scale=geo.size.width/track.duration
            Canvas {ctx,size in
                for s in map.sections {
                    let x=s.start*scale,w=(s.end-s.start)*scale
                    let active=s.start<=position && position<s.end
                    let focus=hovered==s.start
                    let box=CGRect(x:x,y:0,width:max(0,w-1),height:size.height)
                    ctx.fill(Path(roundedRect:box,cornerRadius:3),with:.color(s.tint.opacity(focus ? 1:active ? 0.83:0.22)))
                    let short=s.label=="Vocal break" ? "V break":s.label
                    let name=w>Double(short.count)*6+6 ? short:String(short.prefix(1))
                    if w>13 {
                        ctx.draw(Text(name).font(.system(size:10,weight:.bold)).foregroundColor(active || focus ? .stage:s.tint),
                                 at:CGPoint(x:x+w/2,y:size.height/2))
                    }
                }
            }
            .onContinuousHover { phase in
                if case let .active(p)=phase {hovered=map.sections.last{$0.start*scale<=p.x}?.start}
                else {hovered=nil}
            }
            .overlay {
                WaveformInput(isA:live){fraction,edit in
                    if let s=map.sections.last(where:{$0.start<=track.duration*fraction}) {choose(s.start,edit)}
                }
            }
            .overlay(alignment:.topLeading) {
                if let hovered,let s=map.sections.first(where:{$0.start==hovered}){
                    Text(s.label+"  "+clock(s.start)+" – "+clock(s.end))
                        .font(.caption.bold().monospacedDigit()).foregroundStyle(s.tint)
                        .padding(5).background(.black,in:RoundedRectangle(cornerRadius:5))
                        .offset(x:max(0,min(geo.size.width-156,s.start*scale)),y:21).allowsHitTesting(false)
                }
            }
        }.frame(height:18).zIndex(2)
    }
}

struct ActivityStrip:View {
    let map:Arrangement
    let track:Track
    var body:some View {
        Canvas {ctx,size in
            let scale=size.width/track.duration
            for b in map.bars {
                let x=b.time*scale
                func meter(_ value:Double,_ y:Double,_ color:Color) {
                    let v=min(1,value)
                    guard v>0.10 else{return}
                    let r=CGRect(x:x,y:y,width:max(1,track.bar*scale),height:4)
                    ctx.fill(Path(r),with:.color(color.opacity(v)))
                }
                meter(b.vocal/map.voiceScale,0,.pink)
                meter(b.bass/map.bassScale,5,.mint)
            }
        }.frame(height:9).allowsHitTesting(false)
    }
}

struct PhraseStatus:View {
    let map:Arrangement
    let track:Track
    let position:Double
    var body:some View {
        let n=map.remaining(at:position,bar:track.bar)
        let here=map.sections.last{$0.start<=position}
        let next=map.sections.first{$0.start>position}
        HStack(spacing:5){
            if track.stems==nil {Text("No stems").foregroundStyle(Color.orange)}
            Text(here?.label ?? "Lead-in").bold().foregroundStyle(here?.tint ?? .dim)
            Text((map.estimated ? "≈":"")+"\(n) "+(n==1 ? "bar":"bars")).monospacedDigit().foregroundStyle(.white)
            if let next,let end=map.boundaries.first(where:{$0>position+0.00001}),abs(next.start-end)<0.001 {
                Text("→ "+next.label).foregroundStyle(next.tint)
            }
        }.font(.caption).fixedSize()
        .help("Bars left in this phrase. An arrow marks a change of section. ≈ indicates uncertain timing.")
    }
}
