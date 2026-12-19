import SwiftUI
@main struct Walkthrough {
    @MainActor static func main()throws {
        _=NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        NSApp.appearance=NSAppearance(named:.darkAqua)
        let dj=Studio()
        dj.prefetch=false
        let tracks=dj.crate.tracks.filter{$0.crateName=="House Party"}
        let a=tracks.first{$0.title=="Anthem"}!,b=tracks.first{$0.title.hasPrefix("Big Love")}!
        dj.crate=Crate(tracks:tracks)
        dj.scope="House Party"
        let m=Match(a,b,.hold,[])
        let source=try Audio(a.url),dest=try Audio(b.url)
        dj.output.current(a,source)
        dj.current=a;dj.next=m;dj.choices=ranked(a,tracks,direction:.hold,votes:[])
        func wait(_ test:()->Bool){
            let limit=Date().addingTimeInterval(30)
            while !test() && Date()<limit {RunLoop.main.run(until:Date().addingTimeInterval(0.03))}
            precondition(test(),dj.issue)
        }
        let rect=NSRect(x:0,y:0,width:1360,height:940)
        let window=NSWindow(contentRect:rect,styleMask:[.borderless],backing:.buffered,defer:false)
        let host=NSHostingView(rootView:WindowContent(dj:dj).frame(width:1360,height:940))
        func capture(_ name:String) throws {
            let time=Date().addingTimeInterval(0.35)
            wait{Date()>=time}
            host.layoutSubtreeIfNeeded()
            let image=host.bitmapImageRepForCachingDisplay(in:rect)!
            host.cacheDisplay(in:rect,to:image)
            try image.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/"+name+".png"))
        }
        dj.cue(m,using:PairCues(blendBars:2),hold:true,reuse:dest)
        wait{dj.ready}
        dj.jump()
        window.contentView=host
        try capture("pair")
        let endpoints=dj.plan!
        dj.changeOverlap(4)
        wait{dj.ready}
        precondition(dj.plan!.bars==4 && abs(dj.plan!.clear-endpoints.clear)<0.00001 && abs(dj.plan!.full-endpoints.full)<0.00001)
        dj.anchor(false,endpoints.full+b.bar/4,snap:false)
        wait{dj.ready}
        precondition(abs(dj.plan!.full-endpoints.full-b.bar/4)<0.00001 && abs(dj.plan!.clear-endpoints.clear)<0.00001)
        dj.anchor(false,endpoints.full,snap:false)
        wait{dj.ready}
        dj.changeOverlap(2);wait{dj.ready}
        print("PASS anchors survive length changes and independent beat nudges")
        let time=CuePlan.barStart(m.plan.start+0.9*a.bar,a)
        precondition(abs(time-m.plan.start)<0.001)
        dj.drawBars(true,time,6);wait{dj.ready}
        precondition(dj.plan!.bars==6 && dj.held)
        try capture("draw")
        dj.setLayers(nil);wait{dj.ready}
        dj.alignPhrases();wait{dj.ready}
        precondition(dj.liveMap!.boundaries.contains(dj.plan!.out))
        precondition(dj.idleMap!.boundaries.contains(dj.plan!.entry))
        precondition(dj.bridge!.separated==2)
        try capture("auto")
        dj.setLayers(StemLayers(hats:false));wait{dj.ready}
        precondition(!dj.bridge!.layers.hats && dj.bridge!.layers.voice)
        try capture("manual")
        dj.setLayers(nil);wait{dj.ready}
        dj.toggleSchedule();precondition(!dj.held)
        try capture("scheduled")
        dj.changeOverlap(4);wait{dj.ready}
        precondition(dj.plan?.bars==4)
        let preset=BreakPreset.rush.slots
        dj.applyBreakdown(preset);wait{dj.ready}
        dj.savePair()
        precondition(dj.savedHere && dj.saved.first?.points.breakdown==preset)
        let panel=NSHostingView(rootView:BreakdownPanel(dj:dj,from:a.id,to:b.id,slots:preset))
        let size=panel.fittingSize
        panel.frame=NSRect(origin:.zero,size:size)
        window.contentView=panel
        let now=Date().addingTimeInterval(0.35)
        wait{Date()>=now}
        panel.layoutSubtreeIfNeeded()
        let bitmap=panel.bitmapImageRepForCachingDisplay(in:panel.bounds)!
        panel.cacheDisplay(in:panel.bounds,to:bitmap)
        try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/breakdown-panel.png"))
        window.contentView=host
        let start=dj.plan!.out
        dj.toggleSchedule();precondition(dj.held)
        func advance(_ frames:Int){
            var l=[Float](repeating:0,count:frames),r=l
            render(&l,&r,Int32(frames));dj.tick()
        }
        seekTo(start-0.1);setPlaying(1);advance(9600)
        precondition(!dj.mixing && dj.held)
        seekTo(start-1);dj.tick();dj.toggleSchedule()
        advance(48000);precondition(!dj.mixing)
        advance(1);precondition(dj.mixing)
        setPlaying(0);dj.tick()
        precondition(dj.pausedMix)
        dj.unwind()
        precondition(!dj.mixing && abs(dj.state.time-start+4)<0.0001)
        seekTo(start);setPlaying(1);advance(1)
        advance(Int(printFrames(dj.output.waiting!.ptr))-1)
        precondition(dj.current?.id==b.id && !dj.liveA)
        wait{dj.ready}
        try capture("after-pass")
        dj.retryPass()
        precondition(dj.liveA && !dj.playing && dj.current?.id==a.id && dj.next?.id==b.id)
        precondition(dj.savedHere && dj.points.breakdown==preset && abs(dj.state.time-start+4)<0.001)
        try capture("retry-pass")
        let position=dj.state.time
        precondition(startRehearsal()==1)
        advance(48000)
        precondition(dj.previewing && abs(dj.state.time-position-1)<0.001)
        advance(Int(printFrames(dj.output.waiting!.ptr))+10*48000)
        precondition(!dj.previewing && dj.liveA && abs(dj.state.time-position)<0.001)
        dj.adjust(true,DeckSetting(volume:0,pitch:8))
        setPlaying(1);advance(48000)
        precondition(abs(dj.state.time-position-1.08)<0.0001)
        var silent=[Float](repeating:0,count:1024),other=silent
        render(&silent,&other,1024)
        precondition(silent.allSatisfy{$0==0})
        let entry=dj.plan!.entry
        dj.switchToQueued();wait{dj.ready}
        precondition(!dj.liveA && dj.playing && dj.held && dj.current?.id==b.id && dj.next?.id==a.id)
        precondition(abs(dj.state.time-entry)<0.0001)
        render(&silent,&other,1024)
        precondition(silent.contains{abs($0)>0.001})
        dj.switchToQueued();wait{dj.ready}
        precondition(dj.liveA && dj.playing && dj.current?.id==a.id && dj.next?.id==b.id)
        dj.adjust(true,DeckSetting())
        print("PASS retry restores cues and FX, rehearsal returns, +8% speed, mute, manual A/B take")
        precondition(!Routes.separate(2,defaultID:2,active:1))
        precondition(!Routes.separate(2,defaultID:1,active:2))
        precondition(!Routes.separate(2,defaultID:0,active:1))
        precondition(Routes.separate(2,defaultID:1,active:1))
        dj.setLock(true)
        precondition(dj.lockedTempo)
        dj.toggleManual()
        precondition(dj.manual && dj.running(true) && !dj.running(false))
        dj.scrub(false,34,true)
        playManual(0,1)
        dj.crossfade=0.4;moveFader(0.4)
        advance(48000)
        precondition(dj.running(false) && dj.deckTime(false)>32)
        try capture("manual-mix")
        dj.crossfade=1;moveFader(1)
        advance(4800)
        dj.toggleManual()
        wait{dj.ready}
        precondition(!dj.liveA && dj.playing && dj.next?.id==a.id && dj.lockedTempo)
        precondition(dj.desk.following==1)
        let at=dj.deckTime(true)
        advance(48000)
        precondition(dj.deckTime(true)>at+0.9)
        dj.toggleManual()
        precondition(dj.running(true) && dj.running(false))
        dj.toggleManual()
        dj.setLock(false)
        dj.scrub(false,12,true)
        precondition(!dj.lockedTempo && dj.held && abs(dj.state.time-12)<0.001)
        print("PASS private route exclusion, manual handoff and return, silent follow, live scrub")
        setPlaying(0);dj.tick()
        dj.history=[]
        dj.chooseBest()
        wait{dj.ready}
        precondition(dj.plan!.out>dj.state.time && !dj.suggestion.isEmpty)
        try capture("find-best14")
        print("PASS future suggestion",dj.suggestion)
        dj.output.reset()
        print("PASS bar selection, six bars, alignment, layers, saved four-bar FX stack, cancellation, sample-accurate schedule and handoff")
    }
}
