import SwiftUI

// Capture real controls with the same recordings and planner as BreakdownRender.
@main struct GuideScenes {
    @MainActor static func main() throws {
        _=NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        NSApp.appearance=NSAppearance(named:.darkAqua)
        let catalogue=try Solco.catalogue()
        let cached=Crate.read().tracks
        func load(_ prefix:String)throws ->(Track,Audio) {
            guard let item=catalogue.first(where:{$0.title.hasPrefix(prefix) && $0.url.path.contains("House Party")}) else {throw CocoaError(.fileNoSuchFile)}
            let source=try Audio(item.url)
            var t=try cached.first(where:{$0.id==item.url}) ?? Track(item.url,source)
            t.solco=item
            t.stems=StemScan.precomputed(t)
            t.crateName="House Party"
            precondition(t.stems != nil,"Separate "+prefix)
            return (t,source)
        }
        let rect=NSRect(x:0,y:0,width:1360,height:940)
        let window=NSWindow(contentRect:rect,styleMask:[.borderless],backing:.buffered,defer:false)
        func wait(_ test:()->Bool){
            let limit=Date().addingTimeInterval(40)
            while !test() && Date()<limit {RunLoop.main.run(until:Date().addingTimeInterval(0.03))}
            precondition(test())
        }
        func shot(_ host:NSView,_ name:String) throws {
            window.contentView=host
            let time=Date().addingTimeInterval(0.35)
            wait{Date()>=time}
            host.layoutSubtreeIfNeeded()
            let image=host.bitmapImageRepForCachingDisplay(in:host.bounds)!
            host.cacheDisplay(in:host.bounds,to:image)
            try image.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/"+name+".png"))
        }
        for (first,second,preset,name) in [("At Night","Big Fun",BreakPreset.rush,"rush"),("Big Love","Digital Love",.space,"room")] {
            let dj=Studio()
            dj.prefetch=false
            let (a,source)=try load(first),(b,dest)=try load(second)
            let tracks=[a,b]
            dj.crate=Crate(tracks:tracks)
            dj.scope="House Party"
            let m=Match(a,b,.hold,[])
            dj.output.current(a,source)
            dj.current=a;dj.next=m;dj.choices=ranked(a,tracks,direction:.hold,votes:[])
            dj.mode = .bridge
            let host=NSHostingView(rootView:WindowContent(dj:dj).frame(width:1360,height:940))
            dj.cue(m,using:PairCues(bridgeBars:4),hold:true,reuse:dest)
            wait{dj.ready}
            dj.alignPhrases();wait{dj.ready}
            dj.jump()
            print(name,dj.plan!.out,dj.plan!.entry,dj.plan!.full,dj.bridge!.routing)
            try shot(host,name+"-cues")
            dj.applyBreakdown(preset.slots);wait{dj.ready}
            precondition(dj.bridge!.hasHook && dj.bridge!.separated==2)
            dj.toggleSchedule()
            try shot(host,name+"-ready")
            let panel=NSHostingView(rootView:BreakdownPanel(dj:dj,from:a.id,to:b.id,slots:preset.slots))
            panel.frame=NSRect(origin:.zero,size:panel.fittingSize)
            let panelWindow=NSWindow(contentRect:panel.frame,styleMask:[.borderless],backing:.buffered,defer:false)
            panelWindow.contentView=panel
            let when=Date().addingTimeInterval(0.3)
            wait{Date()>=when}
            panel.layoutSubtreeIfNeeded()
            let image=panel.bitmapImageRepForCachingDisplay(in:panel.bounds)!
            panel.cacheDisplay(in:panel.bounds,to:image)
            try image.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"build/"+name+"-panel.png"))
            dj.output.reset()
            window.contentView=nil
        }
    }
}
