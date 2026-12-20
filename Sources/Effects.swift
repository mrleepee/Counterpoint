import Foundation

enum EffectSource:String,Codable,CaseIterable {
    case auto="Auto",vocal="Vocal",drums="Drums",music="Music"
}

enum MixStyle:String, Codable, CaseIterable {
    case auto="Auto", clean="Clean", classic="Classic 50/50", echo="Echo Out", wash="Wash", sweep="Sweep"
    case carry="Vocal Carry", drop="Drop", roll="Roll"
    var hint:String {
        switch self {
        case .auto: return "Choose from the activity at these cues."
        case .clean: return "Equal-power fade with a bass swap. Both faders reach 71% halfway."
        case .classic: return "Start at 100/50, meet at 50/50, finish at 0/100. Bass swaps in the middle."
        case .echo: return "Repeat a short piece of the phrase every half beat."
        case .wash: return "Let the phrase dissolve into a filtered stereo room."
        case .sweep: return "Thin the outgoing track and open the incoming highs."
        case .carry: return "Keep the isolated singer above the new rhythm."
        case .drop: return "Clear space before the new track hits on the last bar."
        case .roll: return "Repeat a percussion hit in shorter and shorter bursts."
        }
    }
    var code:Int32 {
        switch self {
        case .echo:return 1
        case .wash:return 2
        case .sweep:return 3
        case .carry:return 4
        case .drop:return 5
        case .roll:return 6
        default:return 0
        }
    }
}

struct EffectPlan {
    let choice,suggestion:MixStyle
    let reason:String
    let layer:Int32
    let amount:Double
    let hasParts,canCarry:Bool
    let context:String
    var target:String {
        switch choice {
        case .echo,.wash,.roll:
            switch layer {
            case 2:return "Vocal stem"
            case 0:return "Drum stem"
            case 3:return "Music stem"
            default:return "Filtered track"
            }
        case .carry:return "Vocal stem"
        case .clean:return "EQ + faders"
        case .classic:return "50/50 + bass swap"
        case .sweep:return "Both decks"
        case .drop:return "Bass cut"
        default:return ""
        }
    }

    init(_ a:Track,_ b:Track,_ p:CuePlan,_ marks:PairCues,parts:Bool) {
        let v=a.stems.map{$0.level($0.vocals,p.out,p.clear)} ?? 0
        let w=b.stems.map{$0.level($0.vocals,p.entry,p.full)} ?? 0
        let kick=b.stems.map{$0.level($0.drums,p.entry,p.full)} ?? 0
        let bass=a.stems.map{$0.level($0.bass,p.out,p.clear)} ?? 1
        let prior=a.stems.map{$0.level($0.bass,max(0,p.out-a.bar),p.out)} ?? 0
        let vocal=parts && v>0.08
        hasParts=parts
        canCarry=vocal && !p.manualTiming && p.bars>0
        let fallback:MixStyle
        let why:String
        if p.manualTiming || p.bars==0 {
            fallback = .clean;why="No beat lock. Check alignment by ear."
            context="free"
        } else if w>0.12 {
            fallback = .clean;why="Incoming vocal. Keep its entrance clear."
            context="busy"
        } else if vocal && bass<max(0.06,prior*0.48) && kick>0.16 && b.stems != nil {
            fallback = .carry;why="Bass drops under the vocal. Incoming drums leave room for singing."
            context="break"
        } else if vocal && w<0.06 && b.stems != nil {
            fallback = .echo;why="The incoming track leaves room for a vocal repeat."
            context="voice"
        } else if parts && kick<0.18 && b.stems != nil && bass<0.15 {
            fallback = .wash;why="Sparse rhythm with room for a short reverb."
            context="sparse"
        } else if p.bars>=4 && w<0.08 && b.stems != nil {
            fallback = .sweep;why="Long overlap. Open the incoming track gradually."
            context="long"
        } else {
            fallback = .clean;why="Keep the groove clear with a bass exchange."
            context="groove"
        }
        let preferred=StyleMemory.favorite(context)
        let learned=preferred != nil && (preferred != .carry || canCarry) && !["busy","free"].contains(context)
        suggestion=learned ? preferred! : fallback
        reason=learned ? "Your usual choice for this kind of mix. "+why : why
        let ask=marks.effect ?? .auto
        if p.manualTiming {choice=ask == .classic ? .classic:.clean}
        else {choice=p.bars==0 || (ask == .carry && !canCarry) ? .clean : (ask == .auto ? suggestion:ask)}
        if !parts {layer = -1}
        else if choice == .roll {layer=0}
        else if choice == .carry {layer=2}
        else {
            switch marks.source ?? .auto {
            case .vocal:layer=2
            case .drums:layer=0
            case .music:layer=3
            case .auto:layer=vocal ? 2:0
            }
        }
        amount=min(1,max(0,marks.intensity ?? 0.72))
    }
}

enum StyleMemory {
    static func key(_ context:String)->String {"MixChoices.08."+context}
    static func favorite(_ context:String)->MixStyle? {
        let recent=UserDefaults.standard.stringArray(forKey:key(context)) ?? []
        guard let last=recent.last,recent.filter({$0==last}).count>=3 else{return nil}
        return MixStyle(rawValue:last)
    }
    static func remember(_ plan:EffectPlan) {
        let k=key(plan.context),recent=UserDefaults.standard.stringArray(forKey:k) ?? []
        UserDefaults.standard.set(Array((recent+[plan.choice.rawValue]).suffix(5)),forKey:k)
    }
    static func reset() {
        for k in UserDefaults.standard.dictionaryRepresentation().keys where k.hasPrefix("MixChoices.08.") {
            UserDefaults.standard.removeObject(forKey:k)
        }
    }
}
