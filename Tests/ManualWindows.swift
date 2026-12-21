import SwiftUI

// Runs offscreen with Tests/walkthrough.sh ManualWindows. All writes go to
// the test crate. The recordings and timing metadata come from the local crate.
@main struct ManualWindows {
    @MainActor static func main()throws {
        _=NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        NSApp.appearance=NSAppearance(named:.darkAqua)
        let dj=Studio()
        dj.prefetch=false
        let outgoing=dj.crate.tracks.first{$0.title.hasPrefix("The Bomb!")}!
        let incoming=dj.crate.tracks.first{$0.title.hasPrefix("Your Love (Director")}!
        let m=Match(outgoing,incoming,.hold,[])
        precondition(!m.sync && incoming.solco?.tempo=="dynamic")
        dj.crate=Crate(tracks:[outgoing,incoming])
        dj.liveA=false
        dj.output.current(outgoing,try Audio(outgoing.id))
        selectLiveSide(1)
        dj.current=outgoing
        dj.rank()
        let entry=381.647882858048
        dj.cue(m,using:PairCues(entry:entry),hold:true,reuse:try Audio(incoming.id))
        func wait(_ check:()->Bool,line:Int = #line) {
            let limit=Date().addingTimeInterval(30)
            while !check() && Date()<limit {RunLoop.main.run(until:Date().addingTimeInterval(0.02))}
            precondition(check(),"Line \(line) "+dj.issue)
        }
        wait{dj.ready}
        precondition(dj.plan!.manualTiming && dj.cueLength==0 && !dj.synced)
        precondition(dj.waveCenter(true,12)==0)
        precondition(printFrames(dj.output.waiting!.ptr)==144000)
        for n in [2,4,6,8,16,4] {
            precondition(dj.canChangeOverlap(n),"Disabled \(n)")
            dj.changeOverlap(n);wait{dj.ready}
            let p=dj.plan!,item=dj.output.waiting!
            let expected=Double(n)*outgoing.bar
            precondition(p.bars==n && abs(p.full-p.entry-expected)<0.00001)
            precondition(abs(cueEnd(item.ptr)-p.full)<1/48000.0)
            precondition(abs(Double(printFrames(item.ptr))-48000*expected)<1)
            precondition(!dj.synced && latchTempo(1)==0)
        }
        print("PASS all manual lengths, matching render and FULL, no forced sync")
        dj.resetMixCues();wait{dj.ready}
        precondition(dj.drawBars(false,entry,4,viewCenter:entry))
        wait{dj.ready}
        precondition(dj.waveCenter(true,12)==0 && dj.plan!.entry==entry && dj.canChangeOverlap(16))
        precondition(dj.drawBars(true,20,4))
        wait{dj.ready}
        precondition(dj.plan!.out==20 && dj.plan!.entry==entry)
        seekTo(0);dj.tick()
        dj.clearMixCues()
        let x=outgoing.downbeat+outgoing.bar,y=incoming.downbeat+incoming.bar*200
        let b=dj.range(true,x,x+4*outgoing.bar,outgoing)
        let a=dj.range(false,y+4*incoming.bar,y,incoming)
        precondition(a.count==4 && b.count==4)
        precondition(dj.drawBars(true,b.start,b.count,viewCenter:0))
        precondition(dj.draft?.entry==nil && !dj.ready)
        precondition(dj.drawBars(false,a.start,a.count,viewCenter:entry))
        wait{dj.ready}
        precondition(dj.held && dj.plan!.out==x && dj.plan!.entry==y && dj.plan!.bars==4)
        precondition(dj.waveCenter(true,12)==0 && dj.waveCenter(false,12)==entry)
        dj.chooseStyle(.classic);wait{dj.ready}
        precondition(dj.output.waiting?.effect?.choice == .classic)
        dj.savePair()
        let saved=try JSONDecoder().decode(SavedPair.self,from:JSONEncoder().encode(dj.saved.first!))
        precondition(saved.points.out==x && saved.points.entry==y && saved.points.blendBars==4)
        let rect=NSRect(x:0,y:0,width:1420,height:955)
        let host=NSHostingView(rootView:WindowContent(dj:dj).frame(width:1420,height:955))
        let window=NSWindow(contentRect:rect,styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentView=host
        let settle=Date().addingTimeInterval(0.4)
        wait{Date()>=settle}
        host.layoutSubtreeIfNeeded()
        let image=host.bitmapImageRepForCachingDisplay(in:rect)!
        host.cacheDisplay(in:rect,to:image)
        try image.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/windows16.png"))
        // Check both directions with Bar snap still selected.
        dj.snapUnit = .bar
        dj.markWave(false,y+CueStep.fine.duration(incoming),snap:false)
        wait{dj.ready}
        precondition(abs(dj.plan!.entry-y-0.01)<1e-7 && dj.plan!.out==x && dj.plan!.bars==4)
        dj.waveTool = .anchors
        dj.markWave(true,dj.cueCenter(true)+CueStep.bar.duration(outgoing),snap:false)
        wait{dj.ready}
        precondition(abs(dj.plan!.out-x-outgoing.bar)<1e-7 && abs(dj.plan!.entry-y-0.01)<1e-7)
        dj.waveTool = .start
        dj.markWave(true,x,snap:false);wait{dj.ready}
        print("PASS independent 10 ms IN and one-bar OFF with snap enabled")
        dj.snapUnit = .free
        let redo=dj.range(false,381.123,381.123+6*outgoing.bar,incoming)
        precondition(dj.drawBars(false,redo.start,redo.count))
        wait{dj.ready}
        precondition(dj.plan!.out==x && dj.plan!.entry==381.123 && dj.plan!.bars==6)
        precondition(!dj.drawBars(true,outgoing.duration-1,4) && dj.plan!.out==x)
        dj.resetMixCues();wait{dj.ready}
        precondition(dj.plan!.bars==0 && printFrames(dj.output.waiting!.ptr)==144000)
        dj.output.reset()
        print("PASS B then A, backwards selection, saved cues, Free, length change, end guard, reset")
    }
}
