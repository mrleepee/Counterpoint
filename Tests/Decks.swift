import SwiftUI
@main struct DeckTest {
    @MainActor static func main() throws {
        _=NSApplication.shared
        let dj=Studio()
        let tracks=try CommandLine.arguments.dropFirst().map { path in
            let url=URL(fileURLWithPath:path)
            var t=try Track(url,Audio(url))
            t.stems=StemScan.precomputed(t)
            return t
        }
        let a=tracks[0],b=tracks[1],c=tracks[2]
        dj.crate=Crate(tracks:tracks)
        dj.mode = .blend
        func waitFor(_ condition:()->Bool,line:Int = #line) {
            let deadline=Date(timeIntervalSinceNow:60)
            while !condition() && Date()<deadline {RunLoop.main.run(until:Date(timeIntervalSinceNow:0.03))}
            precondition(condition(),"Not ready on line "+String(line)+" "+dj.issue)
        }
        func play(_ seconds:Double){
            var l=[Float](repeating:0,count:4800),r=l
            for _ in 0..<Int(seconds*10) {render(&l,&r,4800);dj.tick()}
        }
        dj.dropTrack(a.id,onA:true)
        waitFor{!dj.working}
        dj.dropTrack(b.id,onA:false)
        waitFor{dj.ready}
        precondition(dj.liveMap?.sections.count==a.sections.count)
        precondition(dj.idleMap?.sections.count==b.sections.count)
        let saved=dj.crate.pads
        if let out=dj.liveMap?.cues.first(where:{$0.label=="Vocal break"}),let entry=dj.idleMap?.cues.first(where:{$0.label=="Drop"}) {
            dj.setPoint(true,time:out.start);waitFor{dj.ready}
            dj.setPoint(false,time:entry.start);waitFor{dj.ready}
            precondition(abs(dj.plan!.out-out.start)<0.001 && abs(dj.plan!.entry-entry.start)<0.001)
            precondition(saved==dj.crate.pads)
            print("Smart cues OK",out.start,entry.start)
        }
        for bars in [4,6,8,2] {
            dj.changeOverlap(bars)
            waitFor{dj.ready}
            precondition(dj.output.waiting?.bars==bars)
        }
        setPlaying(1);dj.tick()
        dj.dropTrack(c.id,onA:true)
        precondition(dj.current?.id==a.id && !dj.issue.isEmpty)
        dj.mix();play(2.4)
        precondition(dj.mixing)
        dj.dropTrack(c.id,onA:false)
        precondition(dj.next?.id==b.id)
        play(4)
        waitFor{dj.ready}
        precondition(!dj.liveA && dj.current?.id==b.id && dj.next?.id==a.id && dj.held)
        dj.dropTrack(c.id,onA:false)
        precondition(dj.current?.id==b.id && !dj.issue.isEmpty)
        seekTo(dj.plan!.out-1);play(6)
        precondition(dj.current?.id==b.id && !dj.mixing && dj.held)
        seekTo(20);dj.tick();dj.mix();waitFor{dj.ready};play(7)
        waitFor{dj.ready}
        precondition(dj.liveA && dj.current?.id==a.id && dj.next?.id==b.id && dj.held)
        dj.dropTrack(c.id,onA:false);waitFor{dj.ready}
        precondition(dj.next?.id==c.id && !dj.held)
        dj.mix();waitFor{dj.ready};play(7);waitFor{dj.ready}
        precondition(!dj.liveA && dj.current?.id==c.id)
        dj.dropTrack(b.id,onA:true);waitFor{dj.ready}
        precondition(dj.next?.id==b.id && !dj.held)
        dj.output.reset()
        print("PASS A → B → A, held exit, both locks, both idle drops, 2/4/6/8 bars")
    }
}
