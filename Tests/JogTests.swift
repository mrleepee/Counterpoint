import SwiftUI
@main struct JogTests {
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
        precondition(dj.waveTool == .start)
        let full=Arrangement(b).vocalBreaks.first{$0.start>50}!.start
        let out=Arrangement(a).vocalBreaks.first!.start
        dj.cue(m,using:PairCues(out:out,entry:full-4*b.bar,blendBars:4),hold:true,reuse:try Audio(b.id))
        let deadline=Date().addingTimeInterval(30)
        while !dj.ready && Date()<deadline {RunLoop.main.run(until:Date().addingTimeInterval(0.02))}
        precondition(dj.ready && abs(dj.plan!.full-51.929)<0.001)
        dj.snapUnit = .free
        dj.markWave(true,300)
        waitReady()
        dj.markWave(false,41.989)
        waitReady()
        let p=dj.plan!
        precondition(p.out==300 && p.entry==41.989 && p.bars==4)
        precondition(abs(p.clear-300-4*a.bar)<0.0001 && abs(p.full-41.989-4*b.bar)<0.0001)
        dj.snapUnit = .bar
        print("PASS default click sets OUT and IN and extends four bars forward")
        let before=dj.points
        let rect=NSRect(x:0,y:0,width:1420,height:955)
        NSApp.appearance=NSAppearance(named:.darkAqua)
        dj.showStemDetail=true
        let host=NSHostingView(rootView:WindowContent(dj:dj).frame(width:1420,height:955))
        let window=NSWindow(contentRect:rect,styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentView=host
        RunLoop.main.run(until:Date().addingTimeInterval(2))
        dj.browse(true,300.125)
        precondition(abs(dj.deckTime(true)-300.125)<0.001)
        dj.browse(false,41.989)
        precondition(dj.deckTime(false)==41.989 && dj.waveCenter(false,12)==41.989)
        precondition(dj.jogResponder != nil && window.firstResponder===dj.jogResponder)
        let right=NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:.option,timestamp:0,windowNumber:window.windowNumber,context:nil,characters:"",charactersIgnoringModifiers:"",isARepeat:false,keyCode:124)!
        dj.jogResponder?.keyDown(with:right)
        precondition(abs(dj.deckTime(false)-41.999)<0.0001)
        precondition(dj.jog(1,.shift) && dj.jog(-1,[]) && dj.jog(-1,.option))
        precondition(abs(dj.deckTime(false)-41.989-b.bar*0.75)<0.00001)
        precondition(dj.ready && dj.points==before)
        dj.browse(false,41.989)
        dj.waveTool = .start
        dj.placeBrowsedCue(false)
        func waitReady(){
            let limit=Date().addingTimeInterval(25)
            while !dj.ready && Date()<limit {RunLoop.main.run(until:Date().addingTimeInterval(0.02))}
            precondition(dj.ready)
        }
        waitReady()
        precondition(dj.jog(1,.option))
        waitReady()
        precondition(abs(dj.plan!.entry-41.999)<0.00001 && dj.plan!.out==300)
        RunLoop.main.run(until:Date().addingTimeInterval(1))
        host.layoutSubtreeIfNeeded()
        let image=host.bitmapImageRepForCachingDisplay(in:rect)!
        host.cacheDisplay(in:rect,to:image)
        try image.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/jog19.png"))
        dj.browse(false,68.123)
        dj.switchToQueued()
        waitReady()
        precondition(!dj.liveA && dj.current?.id==b.id)
        let back=dj.points
        dj.flipDecks()
        precondition(dj.liveA && dj.current?.id==b.id && dj.next?.id==a.id)
        precondition(dj.playing && dj.points==back && dj.crate.liveOnB==false)
        dj.flipDecks()
        precondition(!dj.liveA && dj.playing && dj.points==back)
        precondition(abs(readState().time-68.123)<0.001)
        setPlaying(0)
        dj.output.reset()
        print("PASS browse, separate points, keyboard focus, 10 ms/beat/bar, cue edit and direct take")
    }
}
