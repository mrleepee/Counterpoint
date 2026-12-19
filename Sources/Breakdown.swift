import Foundation

// Stable raw values are shared by saved pairs and the DSP renderer.
enum BreakKind:Int, Codable, CaseIterable, Identifiable {
    case spinback, riser, echo, tape, stutter, bloom, snare, gap
    var id:Int { rawValue }
    var name:String {
        ["Spinback","Riser","Echo Freeze","Tape Stop","Stutter","Reverb Bloom","Snare Build","Fake Drop"][rawValue]
    }
    var generated:Bool { self == .riser || self == .snare || self == .gap }
    var lengths:[Double] {
        switch self {
        case .gap:return [0.25,0.5,1,2,4]
        case .spinback,.tape:return [0.5,1,2,3,4,8]
        default:return [1,2,4,8,12,16,24,32,64]
        }
    }
    var defaults:BreakSlot {
        let beats:[Double]=[3,8,8,2,16,8,8,0.5]
        let levels:[Double]=[0.87,0.82,0.73,0.92,0.94,0.80,0.81,1]
        return BreakSlot(kind:self,beats:beats[id],amount:levels[id],
                         target:generated ? .mix : (self == .spinback || self == .tape ? .record:.voice))
    }
}
enum BreakTarget:Int,Codable,CaseIterable {
    case record,voice,drums,mix,outgoing,incoming
    var label:String { ["Record","Vocal","Drums","Mix","Outgoing","Incoming"][rawValue] }
}
struct BreakSlot:Codable,Equatable,Identifiable {
    let kind:BreakKind
    var beats:Double
    var amount:Double
    var target:BreakTarget
    var id:Int {kind.id}
    var native:CPBreak {
        CPBreak(kind:Int32(id),target:Int32(target.rawValue),beats:Float(beats),amount:Float(amount))
    }
}
enum BreakPreset:String,CaseIterable {
    case rush="Vocal rush", spin="Spin out", space="Big room", brake="Power down"
    var slots:[BreakSlot] {
        let types:[BreakKind]
        switch self {
        case .rush:types=[.stutter,.riser,.gap]
        case .spin:types=[.snare,.spinback]
        case .space:types=[.echo,.bloom,.riser]
        case .brake:types=[.tape,.gap]
        }
        return types.map{$0.defaults}
    }
}
