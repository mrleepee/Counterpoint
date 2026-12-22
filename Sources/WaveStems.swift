import SwiftUI

struct WavePeaks {
    let rows:[[Float]]
    static let colors:[Color]=[.orange,.mint,.pink,.yellow,.ice,.purple]
    static let names=["Drums","Bass","Voice","Piano","Guitar","Other"]
    func paint(_ ctx:inout GraphicsContext,_ size:CGSize,from:Double,span:Double,duration:Double){
        let h=(size.height-20)/Double(rows.count)
        guard h>0 else{return}
        for (index,data) in rows.enumerated(){
            let y=17+(Double(index)+0.5)*h
            let scale=Double(data.count)/duration
            var path=Path()
            for col in 0..<Int(size.width) {
                let t=from+Double(col)/size.width*span
                guard t>=0,t<duration else{continue}
                let a=Int(t*scale),b=min(data.count,max(a+1,Int((t+span/size.width)*scale)))
                let peak=Double(data[a..<b].max() ?? 0)
                guard peak>0.0001 else{continue}
                let height=max(0.5,sqrt(peak)*h*0.49)
                path.move(to:.init(x:Double(col),y:y-height))
                path.addLine(to:.init(x:Double(col),y:y+height))
            }
            ctx.stroke(path,with:.color(Self.colors[index]),lineWidth:1)
            ctx.fill(Path(CGRect(x:0,y:y-h/2,width:47,height:h)),with:.color(.stage.opacity(0.87)))
            let title=Text(Self.names[index]).font(.system(size:min(10,h),weight:.bold)).foregroundColor(Self.colors[index])
            ctx.draw(title,at:CGPoint(x:4,y:y),anchor:.leading)
        }
    }
}

struct WavePeakSource:Hashable {
    let first:Bool
    let url:URL
    let modified:Date?
    let enabled:Bool
    let analysed:Bool
    let refreshing:Bool
}
