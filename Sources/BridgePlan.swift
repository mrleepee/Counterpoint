import Foundation
enum TransitionMode:String, CaseIterable {
    case auto="Auto", blend="Blend", bridge="Bridge", dub="Dub", pulse="Pulse", orbit="Orbit"
    var label:String {
        switch self {case .dub:return "Hook";case .pulse:return "Hats";case .orbit:return "Phrase";default:return rawValue}
    }
    var force:Int32 { switch self {case .dub:return 0;case .pulse:return 1;case .orbit:return 2;default:return -1} }
    func canCompose(_ a:Track,_ b:Track)->Bool {
        guard self != .blend, min(a.duration,b.duration)>56,
              a.solco?.tempo != "dynamic", b.solco?.tempo != "dynamic",
              min(a.confidence,b.confidence)>0.42, abs(a.bpm/b.bpm-1) <= 0.15 else {return false}
        return self != .auto
    }
}
extension Track {
    var tone:Int32 {
        if let name=solco?.camelot, let n=Int(name.dropLast()),(1...12).contains(n) {
            let root=((n-1)*7+8)%12
            return Int32(name.hasSuffix("A") ? root : (root+3)%12+12)
        }
        let index=["C","D♭","D","E♭","E","F","F♯","G","A♭","A","B♭","B"].firstIndex(of:key.replacingOccurrences(of:"m",with:"")) ?? 0
        return Int32(index+(key.hasSuffix("m") ? 0:12))
    }
    func phrase(_ seconds:Double,group:Int=4)->Double {
        let len=bar*Double(group)
        return max(0,downbeat+((seconds-downbeat)/len).rounded()*len)
    }
    func exit(after entry:Double=0,playBars:Int?=nil)->Double {
        let last=downbeat+max(0,floor(((duration-downbeat)/bar-7.8)/4))*4*bar
        let ideal=playBars.map{phrase(entry+Double($0)*bar)} ?? last
        return max(0,min(last,ideal))
    }
    var pickup:Double {
        let earliest=4.0*bar+downbeat
        if let d=sections.first(where:{$0.label=="Drop" && $0.start>=earliest-0.2 && $0.start<min(duration*0.6,120)}) {
            return max(0,phrase(d.start)-4*bar)
        }
        return downbeat
    }
}
struct BridgeReport {
    let start,entry,seconds:Double
    let bars:Int
    let chosen:Int
    let overview:[Float]
    let separated:Int
    var routing:String {
        ["Loop vocal + hats → drums + bass","Hats → drums + bass","Live vocal + hats → drums + bass","Separate both tracks for stem mixing"][chosen]
    }
    var name:String {["Hook","Hats","Phrase","Filtered fade"][chosen]}
}
