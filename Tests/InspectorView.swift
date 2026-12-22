import SwiftUI
@main struct InspectViewTest {
    @MainActor static func main()throws{
        _=NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        NSApp.appearance=NSAppearance(named:.darkAqua)
        let dj=Studio()
        var t=dj.crate.tracks.first{$0.title=="Risky"}!
        t.stems=StemScan.precomputed(t)
        dj.current=t
        let rect=NSRect(x:0,y:0,width:900,height:630)
        let host=NSHostingView(rootView:StemInspector(dj:dj,track:t,first:true))
        let window=NSWindow(contentRect:rect,styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentView=host
        RunLoop.main.run(until:Date().addingTimeInterval(4))
        host.layoutSubtreeIfNeeded()
        let image=host.bitmapImageRepForCachingDisplay(in:rect)!
        host.cacheDisplay(in:rect,to:image)
        try image.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/inspector18.png"))
    }
}
