import SwiftUI

// Run with: bash Tests/walkthrough.sh Separation. Needs the StemDeck installation.
@main struct Separation {
    @MainActor static func main()throws {
        let fm=FileManager.default
        let folder=fm.temporaryDirectory.appendingPathComponent("Counterpoint-"+UUID().uuidString).resolvingSymlinksInPath()
        try fm.createDirectory(at:folder,withIntermediateDirectories:true)
        let before=StemScan.fullSpeed
        defer {StemScan.fullSpeed=before;try? fm.removeItem(at:folder)}
        Crate.folder=folder.appendingPathComponent("Crate")
        StemCache.local=folder.appendingPathComponent("Parts")
        // The app finds the worker in its resources; a bare test finds it beside itself.
        for name in ["voices.py","run-voices.sh"] {
            let copy=Bundle.main.bundleURL.appendingPathComponent(name)
            try? fm.removeItem(at:copy)
            try fm.copyItem(at:URL(fileURLWithPath:"Tools/"+name),to:copy)
        }
        StemScan.fullSpeed=false
        let dj=Studio()
        precondition(dj.gentleStems)
        dj.gentleStems=false
        precondition(StemScan.fullSpeed && !Studio().gentleStems)
        let track=try Synthetic.track(folder,"Test Artist - Short Loop",bpm:125,root:55,bars:16)
        for gentle in [false,true] {
            dj.gentleStems=gentle
            let start=Date()
            let curves=try StemScan.analyse(track)
            precondition(curves.drums.max()!>0.02 && StemCache.parts(track,seconds:track.duration) != nil && StemScan.precomputed(track) != nil)
            print(gentle ? "gentle":"full speed",Int(Date().timeIntervalSince(start)),"s")
            for file in try fm.contentsOfDirectory(at:StemCache.local,includingPropertiesForKeys:nil) {try fm.removeItem(at:file)}
        }
        // Stopping has to end the worker, not only stop waiting for it.
        let start=Date()
        do {
            _=try StemScan.analyse(track,stop:{Date().timeIntervalSince(start)>4})
            preconditionFailure("Separation ignored Stop")
        } catch is CancellationError {}
        precondition(StemScan.precomputed(track)==nil)
        let find=Process()
        find.executableURL=URL(fileURLWithPath:"/usr/bin/pgrep")
        find.arguments=["-f",folder.lastPathComponent]
        find.standardOutput=FileHandle.nullDevice
        try find.run();find.waitUntilExit()
        precondition(find.terminationStatus==1,"The worker is still running")
        print("PASS separation at both speeds, the setting and Stop")
    }
}
