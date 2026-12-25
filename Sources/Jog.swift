import SwiftUI
import AppKit

func preciseClock(_ seconds:Double)->String {
    let ms=Int((max(0,seconds)*1000).rounded())
    return String(format:"%d:%02d.%03d",ms/60000,ms/1000%60,ms%1000)
}

extension Studio {
    func focusJog(_ left:Bool,edit:Bool) {
        jogLeft=left
        jogCue=edit
        jogResponder?.window?.makeFirstResponder(jogResponder)
    }
    func browse(_ left:Bool,_ seconds:Double) {
        guard let t=left==liveA ? current:next?.track else{return}
        let at=min(t.duration-0.01,max(0,seconds))
        focusJog(left,edit:false)
        if auditionSide==left {scrub(left,at,true);return}
        if left==liveA,previewing || mixing {
            issue=previewing ? "Stop Rehearse first, then click to jump.":pausedMix ? "The mix is paused partway. Play it to the end, then click to jump.":"Wait until the mix has finished, then click to jump."
            return
        }
        guard !working,!previewing,!mixing else{return}
        if manual || left==liveA {
            guard left != liveA || allowSeek("move the playhead") else{return}
            let scheduled=left==liveA && ready && !held && !manual
            scrub(left,at,true)
            if !manual {browsingLive=true}
            if scheduled {keepSchedule()}
        }else{
            dragTime=at
        }
    }
    // A seek puts the mix on hold. A jump to anywhere before OUT need not.
    private func keepSchedule() {
        guard held,playing,let p=plan else{return}
        if p.out>state.time+0.75,armMix(1) != 0 {
            held=false;crate.returnHeld=false;issue=""
            persist();tick()
        } else {issue="You jumped past where the mix starts, so the mix is on hold. Choose a later start to schedule it again."}
    }
    // Clicks move a playing record. When it is paused they place the mix.
    func clickWave(_ first:Bool,_ seconds:Double) {
        tick()
        if first,playing || previewing {browse(liveA,seconds)}
        else {markWave(first,seconds)}
    }
    func placeBrowsedCue(_ first:Bool){
        guard marking,canMark,!previewing,!mixing else{return}
        let at=deckTime(first==liveA)
        focusJog(first==liveA,edit:true)
        markWave(first,at,snap:false)
    }
    func clearBrowse(){
        browsingLive=false;dragTime=nil
    }
    func jog(_ sign:Double,_ modifiers:NSEvent.ModifierFlags)->Bool {
        let left=jogLeft ?? liveA,first=left==liveA
        guard let t=first ? current:next?.track,!previewing,!mixing,!working else{return false}
        let step:Double=modifiers.contains(.option) ? 0.01:modifiers.contains(.shift) ? t.bar:t.bar/4
        if jogCue && marking && auditionSide != left {
            guard canMark,startCue(first) != nil else{return false}
            markWave(first,cueCenter(first)+sign*step,snap:false)
        }else{
            browse(left,(auditionSide==left ? phonePosition:deckTime(left))+sign*step)
        }
        return true
    }
}

struct JogResponder:NSViewRepresentable {
    let dj:Studio
    final class Keys:NSView {
        weak var dj:Studio?
        override var acceptsFirstResponder:Bool {true}
        override func hitTest(_ point:NSPoint)->NSView? {nil}
        override func keyDown(with event:NSEvent){
            let flags=event.modifierFlags
            if let dj,flags.intersection([.command,.control,.option,.shift]).isEmpty,
               event.keyCode==36,!dj.jogCue,dj.marking,let left=dj.jogLeft,dj.auditionSide==nil {
                dj.placeBrowsedCue(left==dj.liveA);return
            }
            if !flags.contains(.command),!flags.contains(.control),event.keyCode==123 || event.keyCode==124,
               dj?.jog(event.keyCode==123 ? -1:1,flags)==true {return}
            super.keyDown(with:event)
        }
    }
    func makeNSView(context:Context)->Keys {
        let v=Keys();v.dj=dj;dj.jogResponder=v;return v
    }
    func updateNSView(_ v:Keys,context:Context){}
}
