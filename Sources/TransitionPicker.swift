import SwiftUI

extension Studio {
    static func transitionName(_ mode:TransitionMode,_ cues:PairCues)->String {
        switch mode {
        case .auto,.blend:
            return (cues.effect ?? (mode == .blend ? MixStyle.clean:.auto)).rawValue
        default:return mode.label
        }
    }
    var transitionName:String {
        if plan?.manualTiming==true {return points.effect == .classic ? MixStyle.classic.rawValue:MixStyle.clean.rawValue}
        return Self.transitionName(mode,points)
    }
    func mixSummary(_ match:Match)->String {
        if let draft {return draft.prompt}
        guard ready else{return transitionName}
        if let bridge {return bridge.routing}
        guard let fx=output.waiting?.effect else{return match.explanation}
        if plan?.manualTiming==true {return (cueLength==0 ? "3 s":"~"+String(cueLength)+" bars")+" · no sync"}
        return "\(cueLength) bars · "+(transitionName==fx.choice.rawValue ? fx.target:fx.choice.rawValue)
    }
    func supportsStyle(_ style:MixStyle)->Bool {
        next?.sync==true || style == .clean || style == .classic
    }
    func chooseStyle(_ style:MixStyle,amount:Double?=nil,listen:Bool=false) {
        guard let m=next,supportsStyle(style),ready,!blocked else{return}
        var marks=points
        marks.layers=nil
        marks.breakdown=nil
        marks.effect=style
        marks.intensity=amount ?? marks.intensity
        if let p=plan {
            marks.blendBars=p.bars>0 ? p.bars:nil
            if !p.manualTiming {marks.out=p.out;marks.entry=p.entry}
        }
        mode = style == .auto ? .auto:.blend
        cue(m,using:marks,compare:listen)
    }
}

struct TransitionPicker:View {
    @ObservedObject var dj:Studio
    var body:some View {
        Menu {
            ForEach(MixStyle.allCases,id:\.self){ style in
                Button {dj.chooseStyle(style)} label:{
                    if dj.transitionName==style.rawValue {Label(style.rawValue,systemImage:"checkmark")}
                    else {Text(style.rawValue)}
                }.disabled(!dj.supportsStyle(style) || (style == .carry && !canCarry))
                .help(dj.plan?.manualTiming==true ? "Manual fade without beat lock.":style.hint)
            }
            Divider()
            ForEach([TransitionMode.bridge,.dub,.pulse,.orbit],id:\.self){ mode in
                Button {dj.selectMode(mode)} label:{
                    if dj.mode==mode {Label(mode.label,systemImage:"checkmark")}
                    else {Text(mode.label)}
                }.disabled(!canCompose).help(mode.hint)
            }
        } label:{Text(dj.transitionName)}
        .frame(width:137,alignment:.leading).disabled(!dj.ready || dj.blocked)
        .accessibilityLabel("Transition "+dj.transitionName)
        .help(dj.plan?.manualTiming==true ? "Manual fade without beat lock or bass EQ.":dj.output.waiting?.effect?.choice.hint ?? dj.mode.hint)
    }
    var canCompose:Bool {
        guard let a=dj.current,let b=dj.next?.track else{return false}
        return TransitionMode.bridge.canCompose(a,b)
    }
    var canCarry:Bool {
        if let fx=dj.output.waiting?.effect {return fx.canCarry}
        guard let parts=dj.current?.stems,let plan=dj.plan else{return false}
        return parts.level(parts.vocals,plan.out,plan.clear)>0.08
    }
}
