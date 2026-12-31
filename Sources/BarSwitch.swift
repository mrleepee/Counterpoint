import SwiftUI

struct BarSwitch:View {
    @ObservedObject var dj:Studio
    var body:some View {
        HStack(spacing:5) {
            Text("MIX BARS").font(.caption.bold()).tracking(0.6).foregroundStyle(Color.dim)
            ForEach(CuePlan.lengths,id:\.self) { n in
                let selected=dj.cueLength==n
                let enabled=dj.canChangeOverlap(n)
                Button {dj.changeOverlap(n)} label:{
                    Text(String(n)).font(.callout.bold()).frame(width:29,height:23)
                        .foregroundStyle(selected ? Color.stage:Color.white)
                        .background(selected ? Color.orange:Color.white.opacity(0.075),in:RoundedRectangle(cornerRadius:5))
                }.buttonStyle(.plain).disabled(!enabled)
                .opacity(enabled ? 1:0.48)
                .help(dj.lengthHint(n))
            }
        }.fixedSize()
    }
}

extension Studio {
    // An untouched automatic exit may be only 3 seconds from the end. Let
    // that default move earlier. Never silently move a hand-placed start.
    func fittingMarks(_ n:Int,placing first:Bool?=nil,at start:Double?=nil)->PairCues? {
        guard let a=current,let m=next,CuePlan.lengths.contains(n) else{return nil}
        var marks=points
        marks.blendBars=n;marks.bridgeBars=n
        if let d=draft {marks.out=d.out;marks.entry=d.entry}
        if first==true {marks.out=start}
        if first==false {marks.entry=start}
        let check=CuePlan(a,m,mode,marks)
        guard check.bars==n,marks.out==nil || check.out==marks.out,
              marks.entry==nil || check.entry==marks.entry,
              draft != nil || held || !playing || check.out>state.time+0.75 else{return nil}
        return marks
    }
    func canChangeOverlap(_ n:Int)->Bool {
        guard canMark,let p=plan else{return false}
        return (anchoring && anchorMarks(p.clear,p.full,n) != nil) || fittingMarks(n) != nil
    }
    func lengthHint(_ n:Int)->String {
        guard canChangeOverlap(n) else{return "Leave enough music for the full mix on both decks."}
        if plan?.manualTiming==true {return "Measure the fade in bars of "+liveName+". Beat lock stays off."}
        if anchoring,let p=plan,anchorMarks(p.clear,p.full,n) != nil {return "Keep OFF and FULL fixed."}
        return "Keep OUT and IN fixed. Move the ends of the mix."
    }
    func changeOverlap(_ n:Int) {
        tick()
        guard canChangeOverlap(n),let p=plan else{return}
        askedLength=n
        if draft != nil {draft?.bars=n;return}
        if anchoring,let marks=anchorMarks(p.clear,p.full,n){applyAnchors(marks);return}
        guard let marks=fittingMarks(n) else{return}
        let shifted=anchoring
        if p.manualTiming && p.bars==0 {waveTool = .start}
        applyAnchors(marks)
        if shifted {suggestion="Kept OUT and IN · too little room before the end cues"}
    }
}
