import Foundation
@main struct StructureTests {
    static func main() {
        let tracks=Crate.read().tracks
        precondition(!tracks.isEmpty)
        for t in tracks {
            let a=Arrangement(t)
            for s in a.sections {
                precondition(s.start>=0 && s.start<s.end && s.end<=t.duration)
            }
            for (p,q) in zip(a.sections,a.sections.dropFirst()) {precondition(p.end==q.start && p.label != q.label)}
            for (p,q) in zip(a.boundaries,a.boundaries.dropFirst()) {
                precondition(q>p && a.remaining(at:p,bar:t.bar)>0)
                precondition(a.remaining(at:q-0.1,bar:t.bar)==1)
            }
            precondition(a.remaining(at:t.duration,bar:t.bar)==0)
            if t.stems != nil {
                print(t.title,Int(t.duration),a.sections.count,a.cues.map{"\($0.label) \(Int($0.start))"}.joined(separator:", "))
                if ["At Night","Anthem"].contains(t.title) {
                    print(a.sections.map{"\(Int($0.start)) \($0.label)"}.joined(separator:" | "))
                }
            }
            var plain=t
            plain.stems=nil
            precondition(!plain.sections.contains{$0.label.contains("Vocal")})
        }
        print("Checked",tracks.count,"tracks")
    }
}
