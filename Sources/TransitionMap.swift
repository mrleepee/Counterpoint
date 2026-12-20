import SwiftUI

struct LanePointer:NSViewRepresentable {
    let move:(Double,Bool)->Void
    final class Scrubber:NSView {
        var update:((Double,Bool)->Void)?
        override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
        override func resetCursorRects(){addCursorRect(bounds,cursor:.resizeLeftRight)}
        private func position(_ event:NSEvent,_ end:Bool){
            let x=convert(event.locationInWindow,from:nil).x
            update?(min(1,max(0,x/max(1,bounds.width))),end)
        }
        override func mouseDown(with event:NSEvent){position(event,false)}
        override func mouseDragged(with event:NSEvent){position(event,false)}
        override func mouseUp(with event:NSEvent){position(event,true)}
    }
    func makeNSView(context:Context)->Scrubber {Scrubber()}
    func updateNSView(_ v:Scrubber,context:Context){v.update=move}
}

// Two source lanes share the same transition clock. B advances at A's tempo
// for a blend and at its native tempo for the last bars of a bridge.
struct TransitionMap:View {
    let plan:CuePlan
    let a,b:Track
    let progress:Double
    let preview:Bool
    let report:BridgeReport?
    let liveA:Bool
    let style:MixStyle
    let details:[[Float]?]
    @ViewBuilder func source(_ t:Track,_ first:Bool)->some View {
        let start=first ? plan.out:plan.entry
        let span=(first ? plan.clear:plan.full)-start
        let tint:Color=first==liveA ? .lime:.ice
        if let data=details[first ? 0:1] {
            ScopePlot(data:data,track:t,tint:tint,from:start,span:span,first:first,mark:nil,finish:nil,pads:[:],audioOnly:true)
        } else {Strip(track:t,start:start,span:span,color:tint)}
    }
    var body:some View {
        GeometryReader { geo in
            let w=geo.size.width
            let left=w,right=w
            ZStack(alignment:.topLeading){
                Color.black.opacity(0.55)
                source(a,true)
                    .frame(width:left,height:40).offset(y:24)
                source(b,false)
                    .frame(width:right,height:40).offset(x:w-right,y:76)
                Canvas{ctx,size in
                    let n=max(1,plan.bars)
                    for i in 0...n {
                        let x=w*Double(i)/Double(n)
                        ctx.fill(Path(CGRect(x:x,y:18,width:1,height:102)),with:.color(.white.opacity(0.23)))
                        if i<n {ctx.draw(Text("\(i+1)").font(.caption2).foregroundColor(.dim),at:CGPoint(x:x+5,y:9),anchor:.leading)}
                    }
                    if plan.composed {
                        ctx.draw(Text(report?.name ?? "Bridge").font(.caption.bold()).foregroundColor(.orange),at:CGPoint(x:w-5,y:9),anchor:.trailing)
                        return
                    }
                    if style != .clean && style != .classic {
                        let label=Text(style.rawValue.uppercased()).font(.system(size:10,weight:.bold)).foregroundColor(.orange)
                        ctx.draw(label,at:CGPoint(x:w-7,y:9),anchor:.trailing)
                        return
                    }
                    var line=Path()
                    for row in 0...1 {
                        for j in 0...64 {
                            let t=Double(j)/64
                            let f=style == .classic ? 1-t:cos(t * .pi/2)
                            let g=style == .classic ? max(0.5,t):sin(t * .pi/2)
                            let pt=CGPoint(x:t*w,y:row==0 ? 65-42*f:116-41*g)
                            if j==0 {line.move(to:pt)} else {line.addLine(to:pt)}
                        }
                    }
                    ctx.stroke(line,with:.color(.white.opacity(0.9)),lineWidth:1.5)
                }
                if preview {Rectangle().fill(.white).frame(width:2).offset(x:w*progress)}
            }.clipped()
        }.frame(height:126)
    }
}
