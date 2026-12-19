import CryptoKit
import Foundation

@main struct Checks {
    static func main() throws {
        if let list=try? Solco.catalogue() { print("Solco records",list.count) }
        let library=try CommandLine.arguments.dropFirst().map{ path in
            try autoreleasepool { () -> Track in
                let url=URL(fileURLWithPath:path)
                var t=try Track(url,Audio(url))
                let hash=SHA256.hash(data:try Data(contentsOf:url)).map{String(format:"%02x",$0)}.joined()
                let cached=URL(fileURLWithPath:"build/Analysis/").appendingPathComponent(hash+".json")
                if let data=try? Data(contentsOf:cached) {
                    t.stems=try StemScan.validated(data,t.duration)
                }
                print(t.title,t.bpm,t.cue,t.confidence,"phase",t.grid!.phase,"stems",t.stems != nil)
                print(t.sections.map{"\($0.label) \(Int($0.start))"}.joined(separator:", "))
                return t
            }
        }
        if ProcessInfo.processInfo.environment["CHECK_HOUSE"]=="1" {
            precondition(library.count==2)
            for (track,bpm) in zip(library,[126.0,128.0]) {
                precondition(abs(track.bpm-bpm)<0.05 && track.cue<0.035)
                let bar=240/bpm
                precondition(track.sections.contains{$0.label=="Break" && abs($0.start-16*bar)<0.04})
                precondition(track.sections.contains{$0.label=="Drop" && abs($0.start-24*bar)<0.04})
            }
        }
        guard let current=library.first else {return}
        for m in ranked(current,library) {print(m.track.title,m.plan)}
    }
}
