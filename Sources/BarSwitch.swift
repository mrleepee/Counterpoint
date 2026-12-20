import SwiftUI

struct BarSwitch:View {
    @ObservedObject var dj:Studio
    var body:some View {
        HStack(spacing:5) {
            Text("MIX BARS").font(.caption.bold()).tracking(0.6).foregroundStyle(Color.dim)
            if dj.next != nil && dj.cueLength==0 {
                Text("Free fade · 3 s").font(.caption).foregroundStyle(.orange)
                    .help("No reliable shared beat grid. You can still click both waves to set cues.")
            } else {
                ForEach([2,4,6,8,16],id:\.self) { n in
                    let selected=dj.cueLength==n
                    Button {dj.changeOverlap(n)} label:{
                        Text(String(n)).font(.callout.bold()).frame(width:29,height:23)
                            .foregroundStyle(selected ? Color.stage:Color.white)
                            .background(selected ? Color.orange:Color.card,in:RoundedRectangle(cornerRadius:5))
                    }.buttonStyle(.plain).disabled(!dj.canChangeOverlap(n))
                    .opacity(dj.canChangeOverlap(n) ? 1:0.48)
                    .help(dj.lengthHint(n))
                }
            }
        }.fixedSize()
    }
}

extension Studio {
    func fittingMarks(_ n:Int)->PairCues? {
        guard let a=current,let m=next,let p=plan,[2,4,6,8,16].contains(n),m.sync || p.composed else{return nil}
        var marks=points
        marks.blendBars=n;marks.bridgeBars=n
        if let d=draft {
            marks.out=d.out ?? 0;marks.entry=d.entry ?? 0
        }else{
            marks.out=p.out;marks.entry=p.entry
        }
        let check=CuePlan(a,m,mode,marks)
        guard check.bars==n,check.out==marks.out,check.entry==marks.entry,
              draft != nil || held || !playing || check.out>state.time+0.75 else{return nil}
        return marks
    }
    func canChangeOverlap(_ n:Int)->Bool {
        guard canMark,let p=plan else{return false}
        return (anchoring && anchorMarks(p.clear,p.full,n) != nil) || fittingMarks(n) != nil
    }
    func lengthHint(_ n:Int)->String {
        guard canChangeOverlap(n) else{return "Leave enough music for the full mix on both decks."}
        if anchoring,let p=plan,anchorMarks(p.clear,p.full,n) != nil {return "Keep OFF and FULL fixed."}
        return "Keep OUT and IN fixed. Move the ends of the mix."
    }
    func changeOverlap(_ n:Int) {
        tick()
        guard canChangeOverlap(n),let p=plan else{return}
        if draft != nil {draft?.bars=n;return}
        if anchoring,let marks=anchorMarks(p.clear,p.full,n){applyAnchors(marks);return}
        guard let marks=fittingMarks(n) else{return}
        let shifted=anchoring
        applyAnchors(marks)
        if shifted {suggestion="Kept OUT and IN · too little room before the end cues"}
    }
}
