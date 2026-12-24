import SwiftUI

// Prepare follows the order of the job: two records, where they meet, then
// Rehearse and Save. Everything else is one click away in Fine-tune, which
// takes the place of the track list so that nothing above it moves.
struct PrepareView:View {
    @ObservedObject var dj:Studio
    @Binding var bars:Int
    let waves:Bool
    let size:CGSize
    var compact:Bool {size.height<800}
    // Leaves the list about 280 points, or what is left in a small window.
    var lane:CGFloat {min(190,max(dj.showStemDetail ? 80:57,(size.height-730)/2))}
    var body:some View {
        VStack(spacing:compact ? 6:10) {
            HStack(spacing:14) {
                Deck(dj:dj,sideA:true)
                Deck(dj:dj,sideA:false)
            }
            if dj.current != nil {MixCard(dj:dj,bars:$bars,waves:waves,lane:lane)}
            if let left=dj.ending {EndWarning(dj:dj,left:left)}
            if dj.tuning,dj.current != nil {FineTune(dj:dj)} else {Browser(dj:dj)}
        }
    }
}

struct MixCard:View {
    @ObservedObject var dj:Studio
    @Binding var bars:Int
    let waves:Bool
    let lane:CGFloat
    var title:String {
        guard let a=dj.current else{return ""}
        return dj.next.map{a.title+" into "+$0.track.title} ?? "What comes after "+a.title+"?"
    }
    var status:(String,Color) {
        if dj.manual {return ("Mixing by hand. Click a waveform to move that deck",.lime)}
        if let draft=dj.draft {return (draft.prompt,.orange)}
        guard let m=dj.next else{return ("Choose a track from the list, or click Find best",.dim)}
        if dj.previewing {return ("Rehearsing",.ice)}
        if dj.mixing {return (dj.headline,.white)}
        if !dj.ready {return ("Preparing the mix",.dim)}
        if dj.playing && !dj.held {return ("Mix in "+clock(dj.state.wait),.lime)}
        return (dj.suggestion.isEmpty ? dj.mixSummary(m):dj.suggestion,.dim)
    }
    var body:some View {
        VStack(spacing:8) {
            HStack(spacing:12) {
                Text(title).font(.system(size:17,weight:.bold)).truncationMode(.middle).help(title)
                Text(status.0).font(.system(size:13)).monospacedDigit().foregroundStyle(status.1).layoutPriority(1).help(status.0)
                Spacer(minLength:0)
                if waves {zoom}
            }.lineLimit(1).frame(height:24)
            if waves {WaveScope(dj:dj,bars:$bars,height:lane)}
            if dj.manual {byHand} else {actions}
        }.padding(12).background(Color.card,in:RoundedRectangle(cornerRadius:12))
    }
    var zoom:some View {
        HStack(spacing:6) {
            Button{step(1)}label:{Image(systemName:"minus.magnifyingglass")}.disabled(bars>=32).accessibilityLabel("Zoom out").help("Show more of both tracks")
            Text("\(bars) "+(bars==1 ? "bar":"bars")).font(.caption.monospacedDigit()).foregroundStyle(Color.dim).frame(width:46)
            Button{step(-1)}label:{Image(systemName:"plus.magnifyingglass")}.disabled(bars<=1).accessibilityLabel("Zoom in").help("Show less of both tracks")
        }.fixedSize()
    }
    func step(_ by:Int){
        let scales=WaveScope.scales
        let index=scales.firstIndex(of:bars) ?? 4
        bars=scales[min(scales.count-1,max(0,index+by))]
    }
    var actions:some View {
        HStack(spacing:8) {
            BarSwitch(dj:dj)
            TransitionPicker(dj:dj)
            Spacer(minLength:0)
            Button{dj.rehearse(loop:dj.repeatRehearsal)}label:{Text(dj.previewing ? "Stop":"Rehearse").frame(width:64)}
                .buttonStyle(Pill(fill:dj.previewing ? .orange:.ice,ink:.stage))
                .disabled(!dj.previewing && (!dj.ready || dj.working || (dj.mixing && !dj.pausedMix)))
                .help("Pause playback, hear the approach, mix and landing, then return to the same position")
            Button{dj.toggleSchedule()}label:{Text(dj.next != nil && !dj.held ? "Scheduled ✓":"Schedule").frame(width:88)}
                .buttonStyle(Pill(ink:dj.next != nil && !dj.held ? .lime:.white)).disabled(!dj.ready || dj.blocked)
                .help(dj.held ? "Mix at OUT during playback":"Cancel the automatic mix and keep the incoming deck on hold")
            Button{dj.savePair()}label:{Text(dj.savedHere ? "Saved ✓":"Save pair").frame(width:64)}
                .buttonStyle(Pill(fill:.lime,ink:.stage)).disabled(!dj.ready || dj.blocked || dj.savedHere)
                .help("Save both cues, mix length, transition, effects and deck settings in Pairs.")
            PairMenu(dj:dj)
            tune
        }.frame(height:36)
    }
    var tune:some View {
        Button{dj.tuning.toggle()}label:{Label(dj.tuning ? "Tracks":"Fine-tune",systemImage:dj.tuning ? "music.note.list":"slider.horizontal.3").frame(width:88)}
            .buttonStyle(Pill(ink:dj.tuning ? .lime:.white))
            .help(dj.tuning ? "Go back to the track list":"Cue tools, stems, effects, tempo, levels and manual mix")
    }
    var byHand:some View {
        HStack(spacing:12) {
            Text("A").bold().foregroundStyle(Color.lime)
            Slider(value:Binding(get:{dj.crossfade},set:{dj.crossfade=$0;moveFader($0)}),in:0...1).tint(.white)
                .accessibilityLabel("Crossfader").help("Start both decks, then slide between A and B.")
            Text("B").bold().foregroundStyle(Color.ice)
            Button("Finish on "+(dj.finishLeft ? "A":"B")){dj.finishByHand()}.buttonStyle(Pill(fill:.lime,ink:.stage))
                .help("Go back to scheduled mixes and keep the nearer deck")
            tune
        }.frame(height:36)
    }
}

// Tools for changing a mix by hand, in one row per job.
struct FineTune:View {
    @ObservedObject var dj:Studio
    var ready:Bool {dj.ready && !dj.blocked}
    var body:some View {
        ScrollView {
            VStack(spacing:6) {
                row("Cue points") {cues}
                row("Stems and FX") {stems}
                row("Playing") {playing}
                row("Tempo") {tempo}
                row("Levels") {
                    if dj.current != nil || dj.next != nil {
                        level(true);level(false)
                    }
                }
                row("Decks") {decks}
                if let report=dj.bridge,let a=dj.current,let m=dj.next {
                    BridgeView(liveA:dj.liveA,report:report,a:a,b:m.track,progress:dj.state.progress,choose:dj.selectMode).disabled(!ready)
                }
                if dj.prefetch {BridgeShelf(dj:dj,pool:dj.pool)}
            }
        }.frame(maxHeight:.infinity)
    }
    func row<Content:View>(_ name:String,@ViewBuilder _ content:()->Content)->some View {
        HStack(spacing:9) {
            Text(name).font(.system(size:13,weight:.bold)).frame(width:92,alignment:.leading)
            content()
            Spacer(minLength:0)
        }.lineLimit(1).padding(.horizontal,12).frame(height:38).background(Color.card,in:RoundedRectangle(cornerRadius:8))
    }
    @ViewBuilder var cues:some View {
        Picker("Wave action",selection:$dj.waveTool){
            ForEach(WaveTool.allCases,id:\.self){v in Text(v.rawValue).tag(v)}
        }.labelsHidden().pickerStyle(.segmented).frame(width:220).disabled(dj.draft != nil || dj.manual)
            .help("What a click on the large waves does. Start cues and End cues place the mix. Seek moves playback.")
        Picker("Snap",selection:$dj.snapUnit){
            ForEach(SnapUnit.allCases,id:\.self){v in Text(v.rawValue).tag(v)}
        }.frame(width:125).help("Snap cues to this step")
        Button("Suggest mix"){dj.chooseLanding()}.disabled(!ready || dj.plan?.bars==0 || dj.plan?.manualTiming==true)
            .help("Suggest a future handoff and effects for this pair from the bass, vocals and phrase changes.")
        Button("Align phrases"){dj.alignPhrases()}.disabled(!ready || dj.plan?.bars==0 || dj.plan?.manualTiming==true)
            .help("Move both cues to matching phrase starts near where they are now.")
        Button("Clear cues"){dj.clearMixCues()}.disabled(!dj.canMark)
            .help("Clear OUT and IN. The live deck keeps playing and the transition goes on hold. Hot cues and saved pairs stay intact.")
        Button("Reset cues"){dj.resetMixCues()}.disabled(!dj.canMark)
            .help("Restore the suggested OUT, IN and length. Keep the transition style.")
    }
    @ViewBuilder var stems:some View {
        Button("Edit mix…"){dj.editing=true}.disabled(!ready || dj.playing)
            .help("Pause to compare styles, move cues and adjust the overlap")
        Toggle("Stem lanes",isOn:$dj.showStemDetail).toggleStyle(.checkbox).help("Draw the separated parts in the large waves")
        if let a=dj.current,let b=dj.next?.track,TransitionMode.bridge.canCompose(a,b) {
            if a.stems != nil && b.stems != nil && dj.bridge?.separated != 1 && dj.bridge?.separated != 0 {
                BreakdownButton(dj:dj)
                Button("Auto stems"){dj.setLayers(nil)}.disabled(!ready)
                    .foregroundStyle(dj.mode == .bridge && dj.points.layers==nil ? Color.lime:.white)
                    .help("Choose layers from vocal activity at the cues. The full incoming record returns by FULL.")
                if let report=dj.bridge {StemButtons(dj:dj,route:report.layers).disabled(!ready)}
            } else {
                if StemScan.enabled {Button("Separate stems"){dj.scanVoices()}.disabled(dj.blocked || !dj.scanning.isEmpty)
                    .help("Run local Demucs on both tracks. This can take several minutes.")}
                Text("Separate both tracks for stem controls").foregroundStyle(Color.dim)
            }
        } else {Text("Stem controls need two tracks with a steady beat").foregroundStyle(Color.dim)}
    }
    @ViewBuilder var playing:some View {
        LiveLock(dj:dj)
        Button(dj.pausedMix ? "Reset mix":"Go to mix"){dj.unwind();dj.jump()}.disabled(!dj.ready || (dj.blocked && !dj.pausedMix))
            .help("Move the live deck to four seconds before the transition")
        Button("Mix now"){dj.mix()}.disabled(!ready || !dj.playing)
            .help("During playback, mix on the next bar or prepare a new bridge a few seconds ahead")
        if let pass=dj.lastPass {
            Button("Retry "+pass.direction){dj.retryPass()}.foregroundStyle(Color.ice).disabled(!ready)
                .help("Pause and restore the previous mix four seconds before OUT, including both cues and effects")
        }
        Toggle("Repeat rehearsal",isOn:$dj.repeatRehearsal).toggleStyle(.checkbox).disabled(dj.previewing)
            .help("Repeat the approach, mix and landing until Stop. Only affects Rehearse.")
        Toggle("Auto queue",isOn:$dj.automatic).toggleStyle(.checkbox).onChange(of:dj.automatic){_,on in if on && dj.next==nil {dj.chooseBest()}}
            .help("Queue the highest-ranked unplayed track after each handoff. Turning this off keeps the current cue.")
        if let m=dj.next {
            Text("Rate this mix").foregroundStyle(Color.dim)
            ForEach([true,false],id:\.self){like in
                let selected=dj.crate.votes.contains{$0.pair == [dj.current?.id,m.id].compactMap{$0} && $0.like == like}
                Button{dj.vote(like)}label:{Image(systemName:(like ? "hand.thumbsup":"hand.thumbsdown")+(selected ? ".fill":""))}
                    .buttonStyle(.plain).disabled(!dj.ready || dj.previewing || dj.mixing).foregroundStyle(selected ? Color.lime:Color.dim)
                    .accessibilityLabel(like ? "Like this mix":"Dislike this mix")
                    .help(like ? "Prefer similar transitions":"Learn from this and try another match")
            }
        }
    }
    @ViewBuilder var tempo:some View {
        Toggle("Keep sync",isOn:Binding(get:{dj.lockedTempo},set:dj.setLock))
            .toggleStyle(.checkbox)
            .disabled(dj.previewing || dj.mixing || (!dj.synced && !dj.lockedTempo))
            .help("Lock both decks to the live tempo, including after FULL. Key lock preserves pitch. Keeps this pair instead of auto-queuing a third track.")
        AssistControls(dj:dj).fixedSize()
        if dj.ready,let track=dj.current {
            Text(dj.lockedTempo ? String(format:"Locked at %.2f BPM",dj.desk.tempo):dj.manual ? "Manual":dj.synced ? String(format:"%@ follows %@ at %.2f BPM",dj.idleName,dj.liveName,dj.state.mixBPM>0 ? dj.state.mixBPM:dj.bpm(track,dj.liveA)):"No beat lock. Check by ear")
                .font(.caption.monospacedDigit()).foregroundStyle(dj.synced ? Color.ice:Color.orange)
        }
    }
    func level(_ left:Bool)->some View {
        HStack(spacing:8) {
            Text(left ? "A":"B").bold().foregroundStyle(left ? Color.lime:.ice)
            DeckControls(dj:dj,left:left)
        }.frame(maxWidth:.infinity)
    }
    @ViewBuilder var decks:some View {
        Button(dj.manual ? "Finish on "+(dj.finishLeft ? "A":"B"):"Manual mix"){if dj.manual {dj.finishByHand()} else {dj.toggleManual()}}
            .disabled(!dj.manual && !ready)
            .help("Take control of both players and hold the schedule. A crossfader appears under the waves.")
        Button("Flip A and B"){dj.flipDecks()}.disabled(!dj.canFlip)
            .help("Swap A and B while keeping the same track playing. Available between mixes with both decks ready.")
        Text("Manual mix gives you a crossfader and runs both decks separately.").foregroundStyle(Color.dim)
    }
}

// Messages float over the bottom of the window. In the layout they pushed the
// waveforms aside each time one came or went.
struct Notices:View {
    @ObservedObject var dj:Studio
    var body:some View {
        VStack(spacing:6) {
            if !dj.issue.isEmpty {note(dj.issue){dj.issue=""}}
            if !dj.crateNotice.isEmpty {note(dj.crateNotice){dj.crateNotice=""}}
        }.padding(.horizontal,18).padding(.bottom,12)
    }
    func note(_ text:String,_ close:@escaping ()->Void)->some View {
        HStack(spacing:14) {
            Text(text).font(.system(size:14,weight:.semibold)).lineLimit(2)
            Button("Dismiss",action:close)
        }.foregroundStyle(.orange).padding(.horizontal,16).padding(.vertical,10)
        .background(Color.stage,in:RoundedRectangle(cornerRadius:10))
        .overlay(RoundedRectangle(cornerRadius:10).stroke(Color.orange.opacity(0.7)))
        .shadow(color:.black.opacity(0.5),radius:10)
    }
}
