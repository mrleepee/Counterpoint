import SwiftUI

extension Studio {
    func restoreTempo(){
        guard !manual,!mixing,!previewing,returnTempo(Int32(max(0,assist.bars))) != 0 else{return}
        if liveA {leftDeck.pitch=0} else {rightDeck.pitch=0}
        tick()
    }
    func updateAssist(){
        let d=driveState()
        if d.speed != drive.speed || d.gain != drive.gain || d.returning != drive.returning || d.remaining != drive.remaining {drive=d}
    }
    func discoverParts(){
        let tracks=crate.tracks.filter{$0.stems==nil}
        guard !tracks.isEmpty else{return}
        DispatchQueue.global(qos:.utility).async {
            for t in tracks {
                guard let parts=StemScan.precomputed(t) else{continue}
                DispatchQueue.main.async {
                    guard let i=self.crate.tracks.firstIndex(where:{$0.id==t.id && $0.modified==t.modified && $0.stems==nil}) else{return}
                    self.crate.tracks[i].stems=parts
                    if self.current?.id==t.id {self.current=self.crate.tracks[i]}
                    self.rank(allowAuto:false)
                    if (self.current?.id==t.id || self.next?.id==t.id),
                       let match=self.choices.first(where:{$0.id==self.next?.id}),!self.editing {
                        // Only refresh metadata. Never reset a pending mix or reschedule the live deck.
                        self.next=match
                    }
                    self.persist()
                }
            }
        }
    }
}
