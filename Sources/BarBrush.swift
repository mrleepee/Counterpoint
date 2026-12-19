import SwiftUI

struct BarBrush:View {
    @ObservedObject var dj:Studio
    let track:Track
    let first:Bool
    let from,span:Double
    @State private var anchor:Double?
    @State private var pointer:Double?
    @State private var origin:Double?
    private func selection(_ point:Double,_ width:Double)->(Double,Int) {
        let start=origin ?? from
        let now=CuePlan.barStart(start+point/width*span,track)
        guard let anchor,abs(point-anchor)>5 else{return (CuePlan.barStart(start+(anchor ?? point)/width*span,track),dj.plan?.bars ?? 2)}
        let initial=CuePlan.barStart(start+anchor/width*span,track)
        let count=Int((abs(initial-now)/track.bar).rounded())+1
        return (min(initial,now),min(8,max(2,((count+1)/2)*2)))
    }
    var body:some View {
        GeometryReader { geo in
            let w=max(1,geo.size.width)
            ZStack(alignment:.topLeading) {
                Color.black.opacity(0.06)
                if let pointer {
                    let (at,n)=selection(pointer,w)
                    let x=(at-from)/span*w
                    let length=Double(n)*track.bar/span*w
                    Rectangle().fill(.orange.opacity(0.26)).overlay(Rectangle().stroke(.orange,lineWidth:2))
                        .frame(width:length,height:geo.size.height).offset(x:x)
                    Text((first ? "OUT ":"IN ")+clock(at)+"  ·  \(n) bars")
                        .font(.caption.bold().monospacedDigit()).foregroundStyle(Color.stage)
                        .padding(4).background(.orange,in:RoundedRectangle(cornerRadius:4))
                        .offset(x:min(w-125,max(0,x)),y:18)
                }
            }.contentShape(Rectangle())
            .onContinuousHover{phase in
                guard anchor==nil else{return}
                if case let .active(p)=phase {pointer=p.x} else {pointer=nil}
            }
            .gesture(DragGesture(minimumDistance:0).onChanged{v in
                if anchor==nil {anchor=v.startLocation.x;origin=from}
                pointer=v.location.x
            }.onEnded{v in
                let (at,n)=selection(v.location.x,w)
                anchor=nil;origin=nil;pointer=nil
                guard geo.frame(in:.local).contains(v.location) else{return}
                dj.drawBars(first,at,n)
            })
        }.help("Click a bar for OUT or IN. Drag across bars for a 2, 4, 6 or 8 bar mix.")
    }
}
