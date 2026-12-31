import SwiftUI

// Run with: bash Tests/walkthrough.sh Safety
@main struct Safety {
    @MainActor static func main()throws {
        _=NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        NSApp.appearance=NSAppearance(named:.darkAqua)
        let fm=FileManager.default
        let folder=fm.temporaryDirectory.appendingPathComponent("Counterpoint-"+UUID().uuidString).resolvingSymlinksInPath()
        let music=folder.appendingPathComponent("Music"),drive=folder.appendingPathComponent("Drive")
        for url in [music,drive] {try fm.createDirectory(at:url,withIntermediateDirectories:true)}
        defer {try? fm.removeItem(at:folder)}
        Crate.folder=folder.appendingPathComponent("Crate")

        let a=try Synthetic.track(music,"Test Artist - First Light",bpm:126,root:55)
        let b=try Synthetic.track(music,"Test Artist - Second Wind",bpm:127,root:55)
        let c=try Synthetic.track(music,"Test Artist - Third Rail",bpm:125,root:58.27)
        let d=try Synthetic.track(drive,"Test Artist - Away Day",bpm:126,root:61.74)

        // Library
        var crate=Crate(tracks:[a,b,c,d])
        let pair=SavedPair(from:a.id,to:d.id,method:"Blend",points:PairCues(out:40,entry:10))
        crate.pairs=[pair]
        crate.pads=[d.id.path:[0:12.5]]
        try crate.save()
        let away=folder.appendingPathComponent("Unplugged")
        try fm.moveItem(at:drive,to:away)
        var opened=Crate.read()
        precondition(opened.tracks.count==3 && opened.offline?.map{$0.id}==[d.id])
        try opened.save()
        opened=Crate.read()
        precondition(opened.offline?.count==1 && opened.pairs?.count==1 && opened.pads?[d.id.path]?[0]==12.5)
        try fm.moveItem(at:away,to:drive)
        opened=Crate.read()
        precondition(opened.tracks.count==4 && opened.offline==nil && Crate.warning.isEmpty)
        try opened.save()
        let backups=try fm.contentsOfDirectory(atPath:Crate.backups.path)
        precondition(backups.count==1)
        try Data("not a crate".utf8).write(to:Crate.location)
        opened=Crate.read()
        precondition(opened.tracks.count==4 && Crate.warning.contains("backup") && Crate.writable)
        let kept=try fm.contentsOfDirectory(atPath:Crate.folder.path).filter{$0.hasPrefix("Crate-unreadable-")}
        precondition(kept.count==1)
        try fm.removeItem(at:Crate.backups)
        opened=Crate.read()
        precondition(opened.tracks.isEmpty && Crate.warning.contains("no backup"))
        print("PASS offline tracks keep cues and pairs, daily backup, damaged crate kept")

        // Decks
        try crate.save()
        Playback.silent=true
        let dj=Studio()
        dj.prefetch=false
        dj.safetyFade=false
        dj.output.current(a,try Audio(a.id))
        selectLiveSide(0)
        dj.current=a
        dj.rank()
        precondition(dj.choices.count==3)
        func wait(_ test:()->Bool){
            let limit=Date().addingTimeInterval(30)
            while !test() && Date()<limit {RunLoop.main.run(until:Date().addingTimeInterval(0.02))}
            precondition(test(),dj.issue)
        }
        func advance(_ seconds:Double){
            var l=[Float](repeating:0,count:4800),r=l
            for _ in 0..<Int(seconds*10) {render(&l,&r,4800);dj.tick()}
        }
        let size=NSSize(width:1360,height:940)
        let host=NSHostingView(rootView:WindowContent(dj:dj).frame(width:size.width,height:size.height))
        let window=NSWindow(contentRect:NSRect(origin:.zero,size:size),styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentView=host
        func capture(_ name:String)throws {
            RunLoop.main.run(until:Date().addingTimeInterval(0.6))
            host.layoutSubtreeIfNeeded()
            let image=host.bitmapImageRepForCachingDisplay(in:host.bounds)!
            host.cacheDisplay(in:host.bounds,to:image)
            try image.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/"+name+".png"))
        }
        let picked=dj.choices.last!
        dj.mode = .blend
        dj.cue(picked,using:PairCues(out:60,entry:picked.track.downbeat,blendBars:4),hold:true)
        wait{dj.ready}
        let marks=dj.points
        for way in [Direction.lift,.ease,.hold] {
            dj.direction=way
            RunLoop.main.run(until:Date().addingTimeInterval(0.1))
            precondition(dj.next?.id==picked.id && dj.points==marks && dj.ready)
        }
        print("PASS energy choice reorders the list and keeps the cued record")

        let view=dj.performing
        dj.performing=true
        dj.storeHot(a,0,5)
        setPlaying(1);advance(10)
        let at=dj.state.time
        dj.triggerHot(a,0,isA:true)
        dj.browse(true,30)
        dj.scrub(true,30,true)
        dj.jump()
        dj.rehearse()
        precondition(dj.playing && !dj.previewing && dj.state.time==at && dj.next?.id==picked.id && dj.points==marks)
        precondition(dj.issue.contains("⌘"))
        try capture("safety-locked")
        dj.unlocked=true
        dj.triggerHot(a,0,isA:true)
        precondition(abs(dj.state.time-5)<0.001)
        dj.unlocked=false
        dj.browse(false,20)
        precondition(dj.deckTime(false)==20)
        dj.clearBrowse()
        dj.performing=view
        print("PASS live deck ignores seeks, hot cues, Rehearse and Go to mix until unlocked")

        // Ending
        dj.unlocked=true
        dj.scrub(true,a.duration-70,true)
        dj.unlocked=false
        precondition(dj.held && dj.ending==nil)
        advance(12)
        precondition(dj.ending != nil && dj.ending!<=60)
        try capture("safety-ending60")
        advance(32)
        precondition(dj.ending!<=30)
        try capture("safety-ending30")
        dj.safetyFade=true
        for _ in 0..<60 where dj.current?.id==a.id {advance(1)}
        precondition(dj.current?.id==picked.id && dj.playing && !dj.liveA)
        wait{dj.ready}
        // An empty deck gets the best match.
        dj.unlocked=true
        dj.eject(true)
        precondition(dj.next==nil)
        dj.scrub(false,dj.current!.duration-50,true)
        dj.unlocked=false
        let second=dj.current!.id
        advance(6)
        wait{dj.ready}
        for _ in 0..<60 where dj.current?.id==second {advance(1)}
        precondition(dj.current?.id != second && dj.playing)
        dj.safetyFade=false
        print("PASS warnings at 60 and 30 seconds, safety fade from a held and an empty deck")

        // Drives
        wait{dj.ready}
        setPlaying(0);dj.tick()
        dj.savePair()
        let count=dj.crate.pairs!.count
        let loaded=[dj.current!.id,dj.next!.id]
        let idle=dj.crate.tracks.map{$0.id}.filter{!loaded.contains($0)}
        dj.setOffline(Set(idle+[dj.current!.id]))
        precondition(idle.count==2 && Set(dj.crate.offline!.map{$0.id})==Set(idle))
        precondition(!dj.choices.contains{idle.contains($0.id)})
        precondition(dj.crate.offline?.contains{$0.id==dj.current!.id} != true)
        dj.savePair()
        precondition(dj.crate.pairs!.count==count)
        dj.scope="Offline"
        try capture("safety-offline")
        dj.setOffline([])
        precondition(dj.crate.offline==nil && dj.crate.tracks.count==4)
        precondition(!dj.output.engine.isRunning && !dj.output.stopped)
        dj.output.reset()
        print("PASS loaded records stay on their decks when a drive leaves")
    }
}
