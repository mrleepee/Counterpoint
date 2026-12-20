import SwiftUI

// A Shift-drag draws a bar range without changing the zoom or playhead.
struct BarBrush {
    let start:Double
    let count:Int
    init(_ track:Track,_ a:Double,_ b:Double) {
        let initial=CuePlan.barStart(a,track),end=CuePlan.barStart(b,track)
        start=min(initial,end)
        let bars=Int((abs(initial-end)/track.bar).rounded())+1
        count=min(8,max(2,((bars+1)/2)*2))
    }
    func overlay(_ track:Track,_ from:Double,_ span:Double,_ width:Double)->some View {
        let length=Double(count)*track.bar/span*width
        return Rectangle().fill(.orange.opacity(0.26)).overlay(Rectangle().stroke(.orange,lineWidth:2))
            .frame(width:length)
            .overlay(Text("\(count) bars").bold().padding(4).background(.black,in:Capsule()))
            .offset(x:(start-from)/span*width)
    }
}
