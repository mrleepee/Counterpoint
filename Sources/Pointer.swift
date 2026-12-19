import AppKit
import SwiftUI

// Finder drops use the system file URL destination. Library drags stay in
// this window so dragging to a deck cannot move a music file in Finder.
@MainActor final class DeckZones {
    weak var left:NSView?
    weak var right:NSView?
    func deck(at event:NSEvent)->Bool? {
        for (isA,view) in [(true,left),(false,right)] {
            guard let view,view.window===event.window else{continue}
            if view.bounds.contains(view.convert(event.locationInWindow,from:nil)) {return isA}
        }
        return nil
    }
}
struct DeckBounds:NSViewRepresentable {
    let zones:DeckZones
    let isA:Bool
    final class BoundsView:NSView {
        override func hitTest(_ point:NSPoint)->NSView? {nil}
    }
    func makeNSView(context:Context)->BoundsView {
        let v=BoundsView()
        if isA {zones.left=v} else {zones.right=v}
        return v
    }
    func updateNSView(_ nsView:BoundsView,context:Context){}
}
struct LibraryDrag:NSViewRepresentable {
    let dj:Studio
    let url:URL
    let title:String
    final class Handle:NSView {
        weak var dj:Studio?
        var url:URL?
        var origin=NSPoint.zero
        var dragging=false
        override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
        override func resetCursorRects(){addCursorRect(bounds,cursor:.openHand)}
        override func mouseDown(with event:NSEvent){
            origin=event.locationInWindow
            dragging=false
        }
        override func mouseDragged(with event:NSEvent) {
            let point=event.locationInWindow
            if !dragging && hypot(point.x-origin.x,point.y-origin.y)>4 {
                dragging=true
                NSCursor.closedHand.push()
            }
            if dragging {dj?.targetDeck=dj?.zones.deck(at:event)}
        }
        override func mouseUp(with event:NSEvent) {
            guard dragging else{return}
            NSCursor.pop()
            dragging=false
            dj?.targetDeck=nil
            if let url,let dest=dj?.zones.deck(at:event) {dj?.dropTrack(url,onA:dest)}
        }
        override func rightMouseDown(with event:NSEvent){nextResponder?.rightMouseDown(with:event)}
    }
    func makeNSView(context:Context)->Handle {Handle()}
    func updateNSView(_ v:Handle,context:Context) {
        v.dj=dj;v.url=url;v.toolTip="Drag "+title+" to deck A or B"
    }
}
struct WaveformInput:NSViewRepresentable {
    let isA:Bool
    let action:(Double,Bool)->Void
    final class Input:NSView {
        var choose:((Double,Bool)->Void)?
        var option=false
        override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
        override func resetCursorRects(){addCursorRect(bounds,cursor:.crosshair)}
        override func mouseDown(with event:NSEvent){option=event.modifierFlags.contains(.option)}
        override func mouseDragged(with event:NSEvent){}
        override func mouseUp(with event:NSEvent){
            let p=convert(event.locationInWindow,from:nil)
            guard bounds.contains(p),bounds.width>0 else{return}
            choose?(min(1,max(0,p.x/bounds.width)),option)
        }
    }
    func makeNSView(context:Context)->Input {Input()}
    func updateNSView(_ v:Input,context:Context) {
        v.choose=action
        v.toolTip=isA ? "Click to seek. Option-click to set OUT.":"Click to set IN."
    }
}
