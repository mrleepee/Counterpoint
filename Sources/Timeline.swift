import SwiftUI

struct Strip: View {
    let track: Track
    let start,span: Double
    let color: Color
    var body: some View {
        Canvas {ctx,size in
            guard let data=track.grid?.samples,span>0 else{return}
            let w=size.width,mid=size.height/2
            var layers=[Path(),Path(),Path()]
            let steps=max(1,Int(w*1.25))
            for x in 0..<steps {
                let time=start+span*Double(x)/Double(steps)
                guard time>=0 && time<track.duration else {continue}
                let first=Int(time*40),last=min(data.count/4,max(first+1,Int((time+span/Double(steps))*40)))
                guard first<last else {continue}
                var lo=0.0,m=0.0,hi=0.0
                for i in first..<last {
                    lo=max(lo,Double(data[4*i]));m=max(m,Double(data[4*i+1]));hi=max(hi,Double(data[4*i+2]))
                }
                let base=max(lo,m,hi)/255
                let levels=[base,base*(0.32+0.62*m/(max(m,hi,lo)+1)),base*0.78*lo/(max(m,hi,lo)+1)]
                for k in 0..<3 {
                    let h=max(0.25,levels[k]*mid)
                    layers[k].addRect(CGRect(x:Double(x)*w/Double(steps),y:mid-h,width:1,height:2*h))
                }
            }
            ctx.fill(layers[0],with:.color(color.opacity(0.52)))
            ctx.fill(layers[1],with:.color(color))
            ctx.fill(layers[2],with:.color(.white.opacity(0.55)))
        }
    }
}
