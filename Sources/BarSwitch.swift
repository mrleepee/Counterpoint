import SwiftUI

struct BarSwitch:View {
    @ObservedObject var dj:Studio
    var body:some View {
        HStack(spacing:6) {
            Text("MIX BARS").font(.caption.bold()).tracking(0.7).foregroundStyle(Color.dim)
            ForEach([2,4,6,8],id:\.self) { n in
                let selected=dj.plan?.bars==n
                Button {dj.changeOverlap(n)} label:{
                    Text(String(n)).font(.callout.bold()).frame(width:34,height:23)
                        .foregroundStyle(selected ? Color.stage:Color.white)
                        .background(selected ? Color.orange:Color.card,in:RoundedRectangle(cornerRadius:5))
                }.buttonStyle(.plain).disabled(!dj.canChangeOverlap(n))
                .opacity(dj.canChangeOverlap(n) ? 1:0.48)
                .help("Mix over \(n) bars. Waveform zoom stays the same.")
            }
        }.fixedSize()
    }
}
extension Studio {
    func canChangeOverlap(_ n:Int)->Bool {
        guard ready,(!blocked || pausedMix),let a=current,let m=next,let p=plan,m.sync || p.composed else{return false}
        if anchoring {return anchorMarks(p.clear,p.full,n) != nil}
        return (held || !playing || p.out>state.time+0.75) && Double(n)*a.bar+0.3<a.duration-p.out
            && Double(n)*m.track.bar/(p.composed ? 1:0.7)+0.1<m.track.duration-p.entry
    }
    func changeOverlap(_ n:Int) {
        tick()
        guard canChangeOverlap(n),let m=next else{return}
        if anchoring,let p=plan,let marks=anchorMarks(p.clear,p.full,n){applyAnchors(marks);return}
        unwind()
        var marks=points
        marks.blendBars=n;marks.bridgeBars=n
        cue(m,using:marks)
    }
}
