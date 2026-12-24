import SwiftUI
import AppKit

// Guards for a deck that people are listening to.
extension Studio {
    // Manual mix is already a decision to take both players by hand.
    var liveLocked:Bool {playing && !manual && !unlocked}
    func allowLive(_ action:String)->Bool {
        guard liveLocked,!NSEvent.modifierFlags.contains(.command) else{return true}
        let text="Deck "+liveName+" is playing. Hold ⌘ to "+action+", or unlock it "+(performing ? "at the top.":"in Fine-tune.")
        if issue != text {
            issue=text
            DispatchQueue.main.asyncAfter(deadline:.now()+6){if self.issue==text {self.issue=""}}
        }
        return false
    }

    // Seconds until the live record runs out, at the speed it is playing.
    var timeLeft:Double? {
        guard playing,!manual,!previewing,let a=current else{return nil}
        return max(0,a.duration-state.time)/max(0.5,drive.speed)
    }
    var unscheduled:Bool {playing && !manual && !mixing && (next==nil || !ready || held)}
    var ending:Double? {
        guard unscheduled,let left=timeLeft,left<=60 else{return nil}
        return left
    }
    func startMix() {
        held=false;crate.returnHeld=false
        mixSoon();tick()
    }
    // Optional. Leaves every cue alone until the last moment that a fade fits.
    func fadeIfEnding() {
        guard safetyFade,!blocked,let left=ending,let a=current else{return}
        if next==nil || draft != nil {
            guard left<=(draft==nil ? 45:20),rescued != a.id else{return}
            rescued=a.id
            guard let m=next ?? choices.first(where:{!history.contains($0.id)}) ?? choices.first else{return}
            mode = .blend
            cue(m,using:PairCues(blendBars:2),hold:true)
            return
        }
        guard ready,let item=output.waiting else{return}
        let length=item.bars>0 ? Double(item.bars)*a.bar:3
        guard left<=(length+2*a.bar)/max(0.5,drive.speed)+1 else{return}
        startMix()
        issue="Safety fade. Mixing into "+idleName+" before "+liveName+" runs out."
    }

    func outputChanged() {
        guard output.wanted else{return}
        nextOutputCheck=ProcessInfo.processInfo.systemUptime+1
        do {
            try output.restart()
            let name=Routes.name(Routes.master)
            if playing || previewing || outputLost {issue="Sound output is now "+name+". Playback carries on from the same place."}
            outputLost=false
        } catch {
            outputLost=true
            issue="No sound output. Connect speakers or an interface. Counterpoint will carry on when it finds one."
        }
    }
    func checkOutput() {
        guard output.stopped,ProcessInfo.processInfo.systemUptime>=nextOutputCheck else{return}
        outputChanged()
    }

    // A drive can leave or return at any time. Loaded records are already in
    // memory, so they stay on their decks.
    func watchDrives() {
        for name in [NSWorkspace.didMountNotification,NSWorkspace.didUnmountNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName:name,object:nil,queue:.main){[weak self] _ in
                DispatchQueue.main.async {self?.checkFiles()}
            }
        }
    }
    func checkFiles() {
        let ids=(crate.tracks+(crate.offline ?? [])).map{$0.id}
        DispatchQueue.global(qos:.utility).async {
            let missing=Set(ids.filter{!FileManager.default.fileExists(atPath:$0.path)})
            DispatchQueue.main.async {self.setOffline(missing)}
        }
    }
    func setOffline(_ missing:Set<URL>) {
        let before=crate.offline?.count ?? 0
        guard crate.sort(missing,keeping:[current?.id,next?.id].compactMap{$0}) else{return}
        let after=crate.offline?.count ?? 0
        if after>before {issue="\(after) "+(after==1 ? "track is":"tracks are")+" offline. Cues and pairs are kept. Reconnect the drive to use them."}
        else if after<before {issue="\(before-after) "+(before-after==1 ? "track is":"tracks are")+" back."}
        rank(allowAuto:false);persist()
    }
}

struct LiveLock:View {
    @ObservedObject var dj:Studio
    var body:some View {
        Button{dj.unlocked.toggle();dj.issue=""}label:{
            Label(dj.unlocked ? "Unlocked":"Locked",systemImage:dj.unlocked ? "lock.open.fill":"lock.fill").foregroundStyle(dj.unlocked ? Color.orange:.white)
        }
        .accessibilityLabel(dj.unlocked ? "Lock live deck":"Unlock live deck")
        .help(dj.unlocked ? "The playing deck can be moved by a click. Click to lock it.":"The playing deck ignores seeks, hot cues, Rehearse, Retry and Go to mix. Hold ⌘ for one action, or click to unlock until the next handoff.")
    }
}

struct EndWarning:View {
    @ObservedObject var dj:Studio
    let left:Double
    var urgent:Bool {left<=30}
    var body:some View {
        HStack(spacing:12) {
            Image(systemName:"exclamationmark.triangle.fill")
            Text("Nothing scheduled").fontWeight(.bold)
            Text(clock(left)+" left on "+dj.liveName).monospacedDigit().fontWeight(.semibold)
            Spacer()
            // A system checkbox disappears on solid orange.
            Button{dj.safetyFade.toggle()}label:{
                Label("Safety fade",systemImage:dj.safetyFade ? "checkmark.square.fill":"square").fontWeight(.semibold)
            }.buttonStyle(.plain).accessibilityAddTraits(dj.safetyFade ? .isSelected:[])
                .help("If nothing is scheduled, fade into the other deck just before this record ends. With an empty deck, use the best match.")
            if dj.next==nil {
                Button("Find best"){dj.chooseBest()}.buttonStyle(Pill(fill:.stage,ink:.white)).disabled(dj.blocked || dj.choices.isEmpty)
            } else {
                Button("Mix now"){dj.mix()}.buttonStyle(Pill(fill:.stage)).disabled(!dj.ready || dj.blocked)
            }
        }.font(.system(size:urgent ? 16:14)).foregroundStyle(urgent ? Color.stage:Color.orange)
        .padding(.horizontal,14).frame(height:44)
        .background(urgent ? Color.orange:Color.orange.opacity(0.16),in:RoundedRectangle(cornerRadius:9))
        .accessibilityElement(children:.contain)
    }
}
