import SwiftUI

// One press picks how the playing record leaves. The first group works on any
// steady pair. The second is made from stems, so it needs them on both tracks.
enum PadEffect:String,CaseIterable {
    case none="No effect"
    case echo="Echo Out",wash="Wash",sweep="Sweep",drop="Drop",roll="Roll"
    case spin="Spinback",brake="Tape Stop",stutter="Stutter",riser="Riser"
    var style:MixStyle? {
        switch self {
        case .none:return .clean
        case .echo:return .echo
        case .wash:return .wash
        case .sweep:return .sweep
        case .drop:return .drop
        case .roll:return .roll
        default:return nil
        }
    }
    var kind:BreakKind? {
        switch self {
        case .spin:return .spinback
        case .brake:return .tape
        case .stutter:return .stutter
        case .riser:return .riser
        default:return nil
        }
    }
    var hint:String {
        switch self {
        case .none:return "A clean fade with a bass swap."
        case .echo:return "The last phrase repeats and fades as the next track comes in."
        case .wash:return "The outgoing track melts into reverb."
        case .sweep:return "The outgoing track thins out while the next one opens up."
        case .drop:return "The outgoing track cuts, and the next one hits on the last bar."
        case .roll:return "A drum hit repeats faster and faster into the next track."
        case .spin:return "The outgoing record spins backwards, then the next track lands."
        case .brake:return "The outgoing record slows to a stop, then the next track lands."
        case .stutter:return "A short piece repeats faster and faster until the next track lands."
        case .riser:return "Noise rises over the mix until the next track lands."
        }
    }
}

extension Studio {
    // What the prepared mix really does, also when Auto chose it.
    var padEffect:PadEffect? {
        guard ready else{return nil}
        if let bridge {
            guard bridge.chosen != 3 else{return nil}
            let kinds=points.breakdown?.map{$0.kind} ?? []
            if kinds.isEmpty {return PadEffect.none}
            return kinds.count==1 ? PadEffect.allCases.first{$0.kind==kinds[0]}:nil
        }
        guard let choice=output.waiting?.effect?.choice else{return nil}
        return PadEffect.allCases.first{$0.style==choice}
    }
    // Why a pad can't work for this pair, in words the DJ can act on.
    func padProblem(_ effect:PadEffect)->String? {
        guard let a=current,let m=next else{return "Load a track on each deck first, then choose an effect."}
        if manual {return "Finish mixing by hand first, then choose an effect."}
        if mixing {return "This mix has already started. Choose the effect before it starts."}
        if !ready && draft != nil {return "Set where the mix happens first, then choose an effect."}
        if !supportsStyle(effect.style ?? .echo) {return "These two don't share a steady beat, so effects can't lock to it."}
        guard effect.kind != nil else{return nil}
        if !TransitionMode.bridge.canCompose(a,m.track) {return "These two don't share a steady enough beat for "+effect.rawValue+"."}
        let bare=[a,m.track].filter{$0.stems==nil}
        guard bare.isEmpty else {
            return effect.rawValue+" is made from stems. "+bareStems+" Separate stems in Fine-tune, or use one of the first five effects."
        }
        return nil
    }
    func pressEffect(_ effect:PadEffect) {
        tick()
        if let problem=padProblem(effect) {issue=problem;return}
        // Flip through the pads while listening.
        if previewing {stopPreview();tick()}
        guard ready,!blocked,let a=current,let p=plan else{return}
        issue=""
        let off=effect == .none || padEffect==effect
        if let kind=effect.kind,!off {
            var slot=kind.defaults
            if slot.target == .voice,let s=a.stems,s.level(s.vocals,p.out,p.out+2*a.bar)<0.085 {slot.target = .record}
            applyBreakdown([slot])
        } else if off,points.breakdown != nil,points.layers != nil {
            // Keep parts that were chosen by hand.
            applyBreakdown([])
        } else {
            chooseStyle(off ? .clean:effect.style ?? .clean)
        }
        // When nothing is playing, hear it straight away.
        guard !performing,!playing else{return}
        if ready {rehearse(loop:repeatRehearsal)} else {hearing=token}
    }
}

struct EffectPad:View {
    @ObservedObject var dj:Studio
    var large=false
    var body:some View {
        HStack(spacing:large ? 8:6) {
            Text(large ? "Effect":"EFFECT").font(large ? .system(size:15,weight:.semibold):.caption.bold())
                .foregroundStyle(large ? Color.white:.dim).fixedSize().padding(.trailing,2)
            ForEach(PadEffect.allCases,id:\.self){pad($0)}
        }.frame(height:large ? 46:30).accessibilityElement(children:.contain)
    }
    func pad(_ effect:PadEffect)->some View {
        let on=dj.padEffect==effect
        let problem=dj.padProblem(effect)
        // Unavailable pads still answer a press, with the reason.
        return Button{dj.pressEffect(effect)}label:{
            Text(effect.rawValue).font(.system(size:large ? 15:12.5,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                .padding(.horizontal,4).frame(maxWidth:.infinity,maxHeight:.infinity)
                .foregroundStyle(on ? Color.stage:.white)
                .background(on ? Color.orange:Color.white.opacity(0.09),in:RoundedRectangle(cornerRadius:large ? 9:7))
                .opacity(problem==nil ? 1:0.4)
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected:[])
            .help(problem ?? effect.hint+(on && effect != .none ? " Press again to take it off.":""))
    }
}
