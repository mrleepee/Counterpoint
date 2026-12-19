import Foundation
enum TransitionMode:String, CaseIterable {
    case auto="Auto", blend="Blend", bridge="Bridge", dub="Dub", pulse="Pulse", orbit="Orbit"
    var label:String {
        switch self {case .bridge:return "Stems";case .dub:return "Hook";case .pulse:return "Hats";case .orbit:return "Phrase";default:return rawValue}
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
    let hasHook:Bool
    let chosen:Int
    let overview:[Float]
    let separated:Int
    let layers:StemLayers
    var routing:String {
        if chosen==3 {return "Separate both tracks for stem mixing"}
        return layers.description
    }
    var name:String {if chosen != 3 && !layers.hats && !layers.voice {return "Rhythm"};return ["Hook","Hats","Phrase","Filtered fade"][chosen]}
}

struct StemLayers:Codable,Equatable {
    var voice=true,hats=true,drums=true,bass=true,loop=false
    var mask:Int32 {(voice ? 1:0) | (hats ? 2:0) | (drums ? 4:0) | (bass ? 8:0)}
    var style:Int32 {voice ? (loop ? 0:2):1}
    var description:String {
        let keep=[voice ? (loop ? "Loop":"Vocal"):nil,hats ? "Hats":nil].compactMap{$0}
        let bring=[drums ? "Drums":nil,bass ? "Bass":nil].compactMap{$0}
        return (keep.isEmpty ? "Cut":keep.joined(separator:" + "))+" → "+bring.joined(separator:" + ")
    }
    static func resolve(_ mode:TransitionMode,_ marks:PairCues,_ a:Track,_ b:Track,_ p:CuePlan)->StemLayers {
        if mode == .bridge,let manual=marks.layers,manual.drums || manual.bass {return manual}
        if mode == .pulse {return StemLayers(voice:false)}
        if mode == .orbit {return StemLayers()}
        if mode == .dub {return StemLayers(loop:true)}
        guard let source=a.stems,let dest=b.stems else{return StemLayers(voice:false)}
        let voice=source.level(source.vocals,p.out,p.out+min(2*a.bar,p.clear-p.out))
        let previous=source.level(source.vocals,p.out-a.bar,p.out)
        let clash=dest.level(dest.vocals,p.entry+0.6*(p.full-p.entry),p.full)
        let sustained=voice>0.085 && clash<0.14
        let repeatTail = !sustained && previous>0.11 && clash<0.1
        return StemLayers(voice:sustained || repeatTail,hats:source.level(source.drums,p.out,p.clear)>0.045,loop:repeatTail)
    }
}
