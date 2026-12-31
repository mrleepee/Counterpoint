import SwiftUI

// Run with: bash Tests/walkthrough.sh Stage
@main struct Stage {
    @MainActor static func main()throws {
        _=NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        NSApp.appearance=NSAppearance(named:.darkAqua)
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent("Counterpoint-"+UUID().uuidString).resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        defer {try? FileManager.default.removeItem(at:folder)}
        Crate.folder=folder.appendingPathComponent("Crate")
        StemCache.local=folder.appendingPathComponent("Parts")
        let names=["First Light","Second Wind","Third Rail","Fourth Floor","Fifth Gear"]
        let tracks=try names.enumerated().map{i,name in
            try Synthetic.track(folder,"Test Artist - "+name,bpm:125+Double(i)*0.6,root:55*pow(2,Double(i%3)/12))
        }
        let a=tracks[0]
        Playback.silent=true
        let dj=Studio()
        let before=dj.performing
        defer {dj.performing=before}
        dj.crate=Crate(tracks:tracks)
        dj.prefetch=false;dj.safetyFade=false;dj.performing=true
        func wait(_ test:()->Bool){
            let limit=Date().addingTimeInterval(30)
            while !test() && Date()<limit {RunLoop.main.run(until:Date().addingTimeInterval(0.02))}
            precondition(test(),dj.issue)
        }
        func advance(_ seconds:Double){
            var l=[Float](repeating:0,count:4800),r=l
            for _ in 0..<Int((seconds*10).rounded()) {render(&l,&r,4800);dj.tick()}
        }
        let size=NSSize(width:1360,height:940)
        let host=NSHostingView(rootView:WindowContent(dj:dj))
        host.frame=NSRect(origin:.zero,size:size)
        let window=NSWindow(contentRect:host.frame,styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentView=host
        func capture(_ name:String,_ at:NSSize?=nil)throws {
            window.setContentSize(at ?? size)
            RunLoop.main.run(until:Date().addingTimeInterval(0.6))
            host.layoutSubtreeIfNeeded()
            let image=host.bitmapImageRepForCachingDisplay(in:host.bounds)!
            host.cacheDisplay(in:host.bounds,to:image)
            try image.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/"+name+".png"))
        }
        func key(_ code:UInt16,_ text:String="",_ flags:NSEvent.ModifierFlags=[]) {
            let e=NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:flags,timestamp:0,windowNumber:window.windowNumber,context:nil,
                                   characters:text,charactersIgnoringModifiers:text,isARepeat:false,keyCode:code)!
            precondition(dj.press(e),"Key \(code) \(text) was not handled")
        }
        try capture("stage-empty")
        precondition(dj.moment == .empty && dj.stageButton==nil)

        dj.output.current(a,try Audio(a.id));selectLiveSide(0)
        dj.current=a;dj.rank()
        precondition(dj.moment == .paused && dj.stageButton=="Play")
        setPlaying(1);advance(20)
        precondition(dj.moment == .open && dj.stageButton=="Find a match")
        // Arrow keys choose, L loads without scheduling.
        let list=dj.stageList
        precondition(list.count==4 && dj.chosen?.id==list[0].id)
        key(125);key(125);key(126)
        precondition(dj.chosen?.id==list[1].id)
        key(37,"l")
        wait{dj.ready}
        let first=list[1]
        precondition(dj.next?.id==first.id && dj.held && dj.moment == .open && dj.headline.hasPrefix("Nothing scheduled"))
        try capture("stage-open")
        key(36)
        wait{dj.ready}
        precondition(dj.moment == .scheduled && dj.stageButton=="Mix now")
        try capture("stage-far")
        advance(20)
        precondition(dj.moment == .scheduled)
        try capture("stage-scheduled")
        try capture("stage-small",NSSize(width:1080,height:700))
        dj.performing=false
        try capture("prepare-main")
        dj.tuning=true
        try capture("prepare-tune")
        dj.tuning=false
        // In Prepare a click jumps the playing record at once. The mix stays
        // scheduled unless the jump passes its start.
        let from=dj.state.time,start=dj.plan!.out
        dj.clickWave(true,from-8)
        precondition(abs(dj.state.time-from+8)<0.001 && dj.playing && !dj.held && dj.plan!.out==start && dj.issue.isEmpty,dj.issue)
        try capture("prepare-jumped")
        dj.clickWave(true,start+5)
        precondition(abs(dj.state.time-start-5)<0.001 && dj.playing && dj.held && !dj.issue.isEmpty)
        dj.browse(true,from)
        precondition(abs(dj.state.time-from)<0.001 && dj.held)
        dj.toggleSchedule();dj.clearBrowse()
        precondition(!dj.held && dj.plan!.out==start)
        dj.performing=true
        dj.browse(true,from-8)
        precondition(abs(dj.state.time-from)<0.001 && !dj.held && !dj.issue.isEmpty)
        dj.issue=""
        print("PASS a click jumps the playing record in Prepare and is refused in Perform")
        key(53)
        precondition(dj.held && dj.next?.id==first.id && dj.moment == .open)
        print("PASS choose, load, schedule and cancel from the keyboard")

        // Undo
        let entry=dj.plan!.entry
        key(124,"",.shift);wait{dj.ready}
        precondition(abs(dj.plan!.entry-entry-first.track.bar)<0.001)
        key(124,"",.option);wait{dj.ready}
        precondition(abs(dj.plan!.entry-entry-first.track.bar-0.01)<0.001)
        dj.undo();wait{dj.ready};dj.undo();wait{dj.ready}
        precondition(abs(dj.plan!.entry-entry)<0.001 && dj.held)
        dj.redo();wait{dj.ready}
        precondition(abs(dj.plan!.entry-entry-first.track.bar)<0.001)
        dj.undo();wait{dj.ready}
        dj.loadNext(list[2]);wait{dj.ready}
        precondition(dj.next?.id==list[2].id)
        dj.undo();wait{dj.ready}
        precondition(dj.next?.id==first.id && abs(dj.plan!.entry-entry)<0.001)
        dj.storeHot(first.track,2,24)
        dj.clearPads()
        precondition(dj.hot(first.track,2)==nil)
        dj.undo();precondition(dj.hot(first.track,2)==24)
        dj.undo();precondition(dj.hot(first.track,2)==nil)
        dj.redo();precondition(dj.hot(first.track,2)==24)
        dj.savePair();let pairs=dj.crate.pairs!.count
        dj.undo();precondition((dj.crate.pairs ?? []).count==pairs-1)
        dj.redo();precondition(dj.crate.pairs!.count==pairs)
        key(20,"3");wait{dj.ready}
        precondition(abs(dj.plan!.entry-24)<0.001)
        print("PASS undo and redo for cues, loaded records, hot cues and pairs")

        // During the mix
        dj.changeOverlap(8);wait{dj.ready}
        key(36);wait{dj.ready}
        precondition(dj.moment == .scheduled)
        let out=dj.plan!.out
        for _ in 0..<400 where !dj.mixing {advance(0.5)}
        advance(4)
        precondition(dj.moment == .mixing && dj.state.time>out)
        try capture("stage-mixing")
        key(53);advance(0.5)
        precondition(!dj.mixing && dj.held && dj.playing && dj.current?.id==a.id && dj.next?.id==first.id)
        // OUT has passed, so Schedule finds the next one and keeps IN.
        key(36);wait{dj.ready}
        precondition(dj.moment == .scheduled && dj.plan!.out>dj.state.time && abs(dj.plan!.entry-24)<0.001)
        for _ in 0..<400 where !dj.mixing {advance(0.5)}
        advance(3)
        key(36)
        precondition(dj.manual && dj.running(true) && dj.running(false) && dj.crossfade>0 && dj.crossfade<1)
        try capture("stage-by-hand")
        dj.crossfade=1;moveFader(1);advance(1)
        key(36)
        wait{dj.ready}
        precondition(!dj.manual && !dj.liveA && dj.playing && dj.current?.id==first.id && !dj.lockedTempo)
        print("PASS back out of a mix, schedule again, take over and finish by hand")

        // Ending, search and view switch
        dj.unlocked=true;dj.scrub(false,first.track.duration-26,true);dj.unlocked=false
        advance(1)
        try capture("stage-ending")
        dj.stageSearch="fifth"
        precondition(dj.stageList.count==1)
        dj.loadSelected();wait{dj.ready}
        precondition(dj.next?.track.title=="Fifth Gear")
        key(44,"/");precondition(dj.searchRequest==1)
        dj.stageSearch=""
        dj.performing=false
        try capture("stage-prepare")
        try capture("stage-prepare-small",NSSize(width:1080,height:700))
        dj.tuning=true
        for tab in TuneTab.allCases {
            dj.tuneTab=tab
            try capture("stage-tune-\(tab)-small",NSSize(width:1080,height:700))
            try capture("stage-tune-\(tab)")
        }
        dj.tuneTab = .points
        dj.showStemDetail=true
        try capture("stage-no-stems")
        dj.showStemDetail=false
        // Nothing above the list may move when Fine-tune, a message or a
        // change of deck position comes and goes.
        func places()->[NSRect] {
            RunLoop.main.run(until:Date().addingTimeInterval(0.3));host.layoutSubtreeIfNeeded()
            return [dj.zones.left!,dj.zones.right!].map{$0.convert($0.bounds,to:nil)}
        }
        for performing in [false,true] {
            dj.performing=performing;dj.tuning=false;dj.issue="";dj.crateNotice=""
            let still=places()
            dj.tuning=true;precondition(places()==still)
            dj.tuning=false
            dj.browse(dj.liveA,dj.state.time+4)
            dj.issue="Test message";precondition(places()==still)
            dj.crateNotice="Test notice";precondition(places()==still)
            dj.issue="";dj.crateNotice=""
            dj.browse(!dj.liveA,40);precondition(places()==still)
            dj.clearBrowse()
        }
        dj.performing=false
        print("PASS nothing moves when a deck is clicked, a message appears or Fine-tune opens")
        dj.toggleManual();dj.tick()
        precondition(dj.manual)
        try capture("stage-prepare-manual")
        dj.finishByHand()
        wait{dj.ready}
        precondition(dj.playing && dj.next?.track.title=="Fifth Gear")
        // Suggestions leave inside the break, on a phrase, and keep the length
        // that was picked. Bars 32 to 40 are the only break in these records.
        StemScan.paused=true
        setPlaying(0);dj.tick()
        dj.changeOverlap(4);wait{dj.ready}
        func inBreak(_ p:CuePlan,_ t:Track)->Bool {
            p.out>=t.downbeat+32*t.bar-0.01 && p.clear<=t.downbeat+40*t.bar+0.01
        }
        func onPhrase(_ seconds:Double,_ t:Track)->Bool {
            let n=(seconds-t.downbeat)/t.bar/8
            return abs(n-n.rounded())<0.01
        }
        var ideas=[[Double]]()
        for _ in 0..<4 {
            dj.chooseLanding();wait{dj.ready}
            let p=dj.plan!,from=dj.current!,to=dj.next!.track
            precondition(p.bars==4 && inBreak(p,from) && onPhrase(p.full,to) && p.full<=0.6*to.duration+0.01,"\(p.out) \(p.full)")
            precondition(dj.padEffect==PadEffect.none && dj.suggestion.contains("Vocals not checked") && dj.issue.isEmpty,dj.issue)
            if !ideas.contains([p.out,p.entry]) {ideas.append([p.out,p.entry])}
        }
        precondition(ideas.count>1)
        // It also fills in points that were cleared.
        dj.clearMixCues();precondition(dj.draft != nil && !dj.ready)
        dj.chooseLanding();wait{dj.ready}
        precondition(dj.draft==nil && dj.issue.isEmpty)
        try capture("stage-suggest")
        print("PASS suggestions leave in the break, land on a phrase and change:",ideas.count,dj.suggestion)
        // Two records with stems: lanes on both decks, and a mix made of parts.
        let sung=try ["Sixth Sense","Seventh Wave"].enumerated().map{i,name in
            try Synthetic.track(folder,"Test Artist - "+name,bpm:125+Double(i),root:55,sung:true)
        }
        dj.stopCue();dj.eject(true);dj.eject(false)
        precondition(dj.current==nil && dj.next==nil)
        dj.crate.tracks+=sung
        dj.output.current(sung[0],try Audio(sung[0].id))
        dj.current=sung[0];dj.rank()
        dj.loadNext(dj.choices.first{$0.id==sung[1].id}!);wait{dj.ready}
        // Both sing in their break, so A's break never meets B's.
        var landings=Set<Double>()
        for _ in 0..<4 {
            dj.chooseLanding();wait{dj.ready}
            let p=dj.plan!
            precondition(p.bars==8 && inBreak(p,sung[0]) && onPhrase(p.full,sung[1]) && p.full<=sung[1].downbeat+32*sung[1].bar+0.01,"\(p.out) \(p.full)")
            precondition(!dj.vocalsClash && dj.padEffect==PadEffect.none && !dj.suggestion.contains("not checked"),dj.suggestion)
            landings.insert(p.full)
        }
        precondition(landings.count>1)
        // Set by hand, two breaks together are allowed but marked.
        dj.mode = .blend
        dj.cue(dj.next!,using:PairCues(out:sung[0].downbeat+32*sung[0].bar,entry:sung[1].downbeat+32*sung[1].bar,blendBars:8,effect:.clean))
        wait{dj.ready}
        precondition(dj.vocalsClash)
        try capture("stage-two-vocals")
        // Stems that arrive after a click finish the suggestion.
        dj.suggestWhenReady=[sung[0].id,sung[1].id]
        dj.suggestAfterStems();wait{dj.ready}
        precondition(!dj.vocalsClash && dj.suggestWhenReady==nil && !dj.suggestion.isEmpty)
        try capture("stage-suggest-stems")
        // No break at all: a two-bar effect. Two voices throughout: nothing.
        func busy(_ t:Track,voice:Bool)->Track {
            var t=t
            let n=Int(t.duration*4)
            t.stems=Stems(vocals:.init(repeating:voice ? 0.2:0,count:n),drums:.init(repeating:0.2,count:n),bass:.init(repeating:0.15,count:n))
            return t
        }
        let full=busy(sung[0],voice:true)
        let ways=Handoff.plans(full,Match(full,sung[1],.hold,[]),after:0,lead:2)
        precondition(ways.count>1 && ways.allSatisfy{!$0.clean && $0.mode == .bridge && $0.cues.bridgeBars==2 && $0.cues.breakdown?.count==1})
        precondition(Handoff.plans(full,Match(full,busy(sung[1],voice:true),.hold,[]),after:0,lead:2).isEmpty)
        print("PASS rule book: breaks only, never two vocals, an effect when nothing is clean")
        dj.setLayers(nil);wait{dj.ready}
        precondition(dj.mode == .bridge && dj.bridge?.separated==2)
        dj.tuning=true;dj.tuneTab = .sound;dj.showStemDetail=true
        try capture("stage-tune-stems-small",NSSize(width:1080,height:700))
        try capture("stage-tune-stems")
        var route=dj.bridge!.layers
        route.hats.toggle()
        dj.setLayers(route);wait{dj.ready}
        precondition(dj.bridge?.layers==route && dj.points.layers==route)
        dj.setLayers(nil);wait{dj.ready}
        precondition(dj.mode == .bridge && dj.points.layers==nil)
        dj.showStemDetail=false;dj.tuning=false
        print("PASS stems on both decks, choose parts by hand and automatically")
        // Effects are one press away. Paused, the mix is heard at once.
        precondition(!dj.playing && !dj.previewing)
        for effect in PadEffect.allCases where effect != .none {
            dj.pressEffect(effect)
            wait{dj.ready && dj.previewing}
            precondition(dj.padEffect==effect && dj.padProblem(effect)==nil && dj.issue.isEmpty,effect.rawValue+" "+dj.issue)
        }
        try capture("stage-effects")
        try capture("stage-effects-small",NSSize(width:1080,height:700))
        dj.pressEffect(.riser);wait{dj.ready && dj.previewing}
        precondition(dj.padEffect==PadEffect.none && dj.points.breakdown==nil)
        stopPreview();dj.tick()
        dj.performing=true
        dj.pressEffect(.echo);wait{dj.ready}
        precondition(dj.padEffect == .echo && !dj.previewing)
        try capture("stage-effects-perform")
        try capture("stage-effects-perform-small",NSSize(width:1080,height:700))
        dj.performing=false
        // Without stems the last four say why, and leave the mix alone.
        let kept=dj.next!
        dj.loadNext(dj.choices.first{$0.track.stems==nil && $0.sync}!);wait{dj.ready}
        let plain=dj.points
        dj.pressEffect(.spin)
        precondition(dj.issue.contains("stems") && dj.points==plain && !dj.previewing)
        dj.issue=""
        dj.loadNext(kept);wait{dj.ready}
        print("PASS every effect works from its pad and is heard at once")
        let sheet=NSHostingView(rootView:ShortcutSheet())
        sheet.frame=NSRect(origin:.zero,size:sheet.fittingSize)
        window.contentView=sheet
        RunLoop.main.run(until:Date().addingTimeInterval(0.3))
        let image=sheet.bitmapImageRepForCachingDisplay(in:sheet.bounds)!
        sheet.cacheDisplay(in:sheet.bounds,to:image)
        try image.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/stage-keys.png"))
        setPlaying(0)
        precondition(!dj.output.engine.isRunning && !dj.output.stopped)
        dj.output.reset()
        print("PASS last-minute warning, search and switching views without touching playback")
    }
}
