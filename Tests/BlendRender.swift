import Foundation
import CryptoKit
@main struct BlendRender {
    static func main() throws {
        let files=CommandLine.arguments.dropFirst().map{URL(fileURLWithPath:$0)}
        precondition(files.count==2)
        let audio=try files.map { try Audio($0) }
        let tracks=try files.indices.map{i -> Track in
            var t=try Track(files[i],audio[i])
            let cache=URL(fileURLWithPath:"build/Analysis")
            if FileManager.default.fileExists(atPath:cache.path) {
                let hash=SHA256.hash(data:try Data(contentsOf:t.id)).map{String(format:"%02x",$0)}.joined()
                if let raw=try? Data(contentsOf:cache.appendingPathComponent(hash+".json")) {
                    t.stems=try StemScan.validated(raw,t.duration)
                }
            }
            return t
        }
        let m=ranked(tracks[0],tracks)[0]
        print(m.plan)
        try withExtendedLifetime(audio) {
            let a=audio[0].clip(tracks[0])
            var b=audio[1].clip(tracks[1]);b.anchor=m.plan.entry
            let intro=prepareIntro(b,a.bpm,Int32(m.plan.count),m.sync ? 1:0)
            defer {loadA(CPClip());freeIntro(intro)}
            loadA(a);loadB(b,intro);setBlendStart(m.plan.start)
            let lead=min(8,m.plan.start)
            seekTo(m.plan.start-lead)
            precondition(abs(readState().wait-lead)<0.003)
            setPlaying(1)
            var l=[Float](repeating:0,count:480),r=l,out=[Float]()
            var swapped=0,peak=0.0
            for j in 0..<4000 {
                render(&l,&r,480)
                let s=readState()
                if s.swapped==1 {
                    let expected=lead+(m.sync ? Double(m.plan.count)*240/a.bpm:3)
                    precondition(abs(Double(j+1)/100-expected)<0.011)
                    swapped+=1
                }
                for k in l.indices {
                    precondition(l[k].isFinite && r[k].isFinite)
                    peak=max(peak,Double(abs(l[k])),Double(abs(r[k])))
                    out.append(l[k]);out.append(r[k])
                }
            }
            precondition(swapped==1 && peak>0.01 && peak<1)
            try out.withUnsafeBytes{try Data($0).write(to:URL(fileURLWithPath:"build/blend.raw"))}
        }
    }
}
