import SwiftUI
struct BridgeView:View {
    let liveA:Bool
    let report:BridgeReport
    let a:Track
    let b:Track
    let progress:Double
    let choose:(TransitionMode)->Void
    var body:some View {
        VStack(spacing:6) {
            HStack(spacing:14){
                Text("STEM MIX").tracking(1.4).fontWeight(.bold).foregroundStyle(Color.orange)
                Text(String(format:"%.0f → %.0f BPM   ·   %.2f s",a.bpm,b.bpm,report.seconds)).monospacedDigit()
                if report.separated>0 {Text("Stems \(report.separated)/2").foregroundStyle(Color.dim)}
                Spacer()
                Text(report.routing).foregroundStyle(Color.dim).lineLimit(1)
                ForEach(0..<3,id:\.self){i in
                    let style=[TransitionMode.dub,.pulse,.orbit][i]
                    Button {
                        choose(style)
                    } label:{
                        Text(style.label).fontWeight(.semibold)
                            .padding(.horizontal,10).padding(.vertical,4)
                            .foregroundStyle(i==report.chosen ? Color.stage:Color.white)
                            .background(i==report.chosen ? Color.orange:Color.card,in:Capsule())
                    }.buttonStyle(.plain).disabled(progress>0)
                        .help(style.hint)
                }
            }.font(.system(size:12))
            Canvas{ctx,size in
                let w=size.width,h=size.height,mid=h/2
                let x1=0.36,x2=0.72
                let gradient=Gradient(stops:[.init(color:.lime,location:0),.init(color:.orange,location:x1),.init(color:.orange,location:x2),.init(color:.ice,location:1)])
                var shape=Path()
                for (i,v) in report.overview.enumerated(){
                    let amount=max(0.5,min(1,Double(v)*1.28)*mid)
                    shape.addRect(CGRect(x:Double(i)*w/1280,y:mid-amount,width:w/1280,height:amount*2))
                }
                ctx.fill(shape,with:.linearGradient(gradient,startPoint:.zero,endPoint:CGPoint(x:w,y:0)))
                for i in 0..<report.bars {
                    let fraction=Double(i)/Double(report.bars)
                    ctx.fill(Path(CGRect(x:fraction*w,y:0,width:1,height:h)),with:.color(.black.opacity(0.5)))
                }
                if progress>0 {
                    ctx.fill(Path(CGRect(x:0,y:0,width:w*progress,height:h)),with:.color(.black.opacity(0.48)))
                    ctx.fill(Path(CGRect(x:w*progress,y:0,width:2,height:h)),with:.color(.white))
                }
            }.frame(height:58)
            HStack {
                Text((liveA ? "A   ":"B   ")+clock(report.start)).foregroundStyle(Color.lime)
                Spacer()
                Text(String(report.bars)+" bars · "+report.name).foregroundStyle(Color.dim)
                Spacer()
                Text((liveA ? "B   ":"A   ")+clock(report.entry)+"  →  "+clock(report.entry+Double(report.bars)*b.bar)).foregroundStyle(Color.ice)
            }.font(.caption.monospacedDigit())
        }.padding(10).background(.black.opacity(0.36),in:RoundedRectangle(cornerRadius:10))
    }
}
