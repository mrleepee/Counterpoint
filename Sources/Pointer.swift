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
    var scrub:((Double,Bool)->Void)?=nil
    let action:(Double,Bool)->Void
    final class Input:NSView {
        var choose:((Double,Bool)->Void)?
        var option=false,dragging=false
        var scrub:((Double,Bool)->Void)?
        var origin=0.0,scale=1.0
        override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
        override func resetCursorRects(){addCursorRect(bounds,cursor:.crosshair)}
        override func mouseDown(with event:NSEvent){
            option=event.modifierFlags.contains(.option)
            origin=convert(event.locationInWindow,from:nil).x
            scale=event.modifierFlags.contains(.shift) ? 0.1:1
            dragging=false
            if let scrub,bounds.width>0 {
                option=false;dragging=true
                scrub(min(1,max(0,origin/bounds.width)),false)
            }
        }
        func drag(_ event:NSEvent,_ done:Bool){
            guard let scrub,!option,bounds.width>0 else{return}
            let delta=convert(event.locationInWindow,from:nil).x-origin
            guard dragging || abs(delta)>3 else{return}
            dragging=true
            scrub(min(1,max(0,(origin+delta*scale)/bounds.width)),done)
        }
        override func mouseDragged(with event:NSEvent){drag(event,false)}
        override func mouseUp(with event:NSEvent){
            if dragging {drag(event,true);dragging=false;return}
            let p=convert(event.locationInWindow,from:nil)
            guard bounds.contains(p),bounds.width>0 else{return}
            choose?(min(1,max(0,p.x/bounds.width)),option)
        }
    }
    func makeNSView(context:Context)->Input {Input()}
    func updateNSView(_ v:Input,context:Context) {
        v.choose=action;v.scrub=scrub
        v.toolTip=scrub != nil ? "Drag to scrub. Hold Shift for fine movement. With Phones on, only the headphones move." : isA ? "Click to seek. Option-click to set OUT.":"Click to set IN."
    }
}
