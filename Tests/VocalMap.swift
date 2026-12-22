import Foundation
@main struct VocalMap {
    static func main() {
        let tracks=Crate.read().tracks
        var checked=0
        for var t in tracks where ["Risky","Move Your Body"].contains(t.title) {
            t.stems=nil
            precondition(!t.sections.contains{$0.label=="Groove" || $0.label.contains("Vocal")})
            t.stems=StemScan.precomputed(t)
            precondition(t.stems != nil)
            let map=Arrangement(t)
            print(t.title,t.bpm,map.sections.map{"\(Int($0.start)) \($0.label)"}.joined(separator:" | "))
            print("Break cues",map.vocalBreaks.map{$0.start})
            if t.title=="Risky" {
                precondition(map.vocalBreaks.contains{abs($0.start-51.929)<0.02})
                precondition(map.sections.contains{$0.start<44 && $0.end>44 && $0.label=="Vocal break"})
            }else{
                precondition(map.vocalBreaks.contains{abs($0.start-308.247)<0.02})
            }
            checked+=1
        }
        precondition(checked==2)
    }
}
