import SwiftUI

extension Studio {
    func canEject(_ left:Bool)->Bool {
        guard !blocked,!editing,!running(left) else{return false}
        return left==liveA ? current != nil && (next==nil || cueAudio != nil):
            next != nil && desk.following==0
    }
    func eject(_ left:Bool){
        tick()
        guard canEject(left) else{issue="Pause that deck and finish any active transition before ejecting.";return}
        let live=left==liveA
        let other=next?.track, audio=cueAudio, position=deckTime(!liveA)
        guard output.clearNext() else{tick();return}
        stopCue();cancelPreparation();pool.reset();comparisons.reset()
        lastPass=nil;draft=nil;preparingAudio=nil;dragTime=nil
        next=nil;bridge=nil;ready=false;held=false;automatic=false
        points=PairCues();mode = .auto;suggestion="";issue=""
        if live {
            if let other,let audio {
                liveA.toggle()
                output.current(other,audio);selectLiveSide(liveA ? 0:1)
                current=other;seekTo(position)
            }else{output.reset();current=nil}
        }else if lockedTempo {restoreTempo()}
        crate.last=current?.id;crate.liveOnB = !liveA;crate.queued=nil
        crate.method=nil;crate.lastCues=nil;crate.returnHeld=false
        crate.emptyDecks=current==nil
        tick();rank(allowAuto:false);persist()
    }
}

struct EjectButton:View {
    @ObservedObject var dj:Studio
    let left:Bool
    var body:some View {
        Button{dj.eject(left)}label:{
            Image(systemName:"eject.fill").frame(width:23,height:23)
        }.buttonStyle(.plain).disabled(!dj.canEject(left))
        .foregroundStyle(Color.dim)
        .accessibilityLabel(left ? "Eject A":"Eject B")
        .help(dj.canEject(left) ? "Unload this deck. Keep the recording in the library.":"Pause the deck and finish the mix before ejecting.")
    }
}
