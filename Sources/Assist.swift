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

struct AssistControls:View {
    @ObservedObject var dj:Studio
    var body:some View {
        HStack(spacing:10){
            Toggle("Key lock",isOn:$dj.assist.key)
                .help("Preserve pitch as deck speed changes. Turn off for turntable pitch.")
            Toggle("Auto gain",isOn:$dj.assist.gain)
                .help("Compare six seconds before and after the mix. Trim the incoming level independently of VOL.")
            if dj.assist.gain && dj.ready {
                Text(String(format:"%@ %+.1f dB",dj.idleName,20*log10(max(0.01,dj.drive.gain))))
                    .monospacedDigit().foregroundStyle(Color.ice)
            }
            Menu {
                Picker("After the mix",selection:$dj.assist.bars){
                    ForEach([-1,0,2,4,6,8,16],id:\.self){value in
                        Text(Assist(bars:value).duration).tag(value)
                    }
                }
                Divider()
                Button("Return to original tempo now"){dj.restoreTempo()}.disabled(dj.manual || dj.current==nil)
            }label:{Text(dj.drive.returning != 0 ? String(format:"Return  %.1fs",dj.drive.remaining):"Return · "+(dj.lockedTempo ? "Held":dj.assist.duration))}
            .frame(width:128)
            .help("Ease to original BPM after FULL. Keep sync holds the tempo until released. Auto chooses 2–16 bars.")
        }.toggleStyle(.checkbox).controlSize(.small)
        .disabled(dj.mixing || dj.previewing)
    }
}
