import SwiftUI
@main struct HouseSync {
    @MainActor static func main()throws {
        _=NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        let dj=Studio()
        dj.prefetch=false
        var a=dj.crate.tracks.first{$0.title=="Move Your Body"}!
        var b=dj.crate.tracks.first{$0.title=="Risky"}!
        a.stems=StemScan.precomputed(a)
        b.stems=StemScan.precomputed(b)
        let m=Match(a,b,.hold,[])
        precondition(m.sync)
        dj.crate=Crate(tracks:[a,b])
        dj.liveA=true
        dj.output.current(a,try Audio(a.id))
        selectLiveSide(0)
        dj.current=a
        dj.rank()
        dj.mode = .blend
        dj.waveTool = .anchors
        let full=Arrangement(b).vocalBreaks.first{$0.start>50}!.start
        let out=Arrangement(a).vocalBreaks.first!.start
        dj.cue(m,using:PairCues(out:out,entry:full-4*b.bar,blendBars:4),hold:true,reuse:try Audio(b.id))
        let deadline=Date().addingTimeInterval(30)
        while !dj.ready && Date()<deadline {RunLoop.main.run(until:Date().addingTimeInterval(0.02))}
        precondition(dj.ready && abs(dj.plan!.full-51.929)<0.001)
        precondition(startRehearsal()==1)
        dj.tick()
        print("Rehearsal",dj.displayedBPM(a,true),dj.displayedBPM(b,false),dj.plan!.out,dj.plan!.full)
        precondition(abs(dj.displayedBPM(b,false)-a.bpm)<0.001)
        stopPreview();dj.tick()
        precondition(dj.displayedBPM(b,false)==b.bpm)
        dj.output.reset()
        print("PASS native deck tempo after Stop")
    }
}
