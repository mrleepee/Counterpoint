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
    var lane:CGFloat {min(190,max(dj.showStemDetail ? 80:57,(size.height-768)/2))}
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
        guard let m=dj.next else{return ("Choose a track from the list, or click Suggest a mix",.dim)}
        if dj.previewing {return ("Rehearsing",.ice)}
        if dj.mixing {return (dj.headline,.white)}
        if !dj.ready {return ("Preparing the mix",.dim)}
        // The singing in a mix set by hand is the DJ's choice, but never hidden.
        if dj.vocalsClash {
            return ((dj.playing && !dj.held ? "Mix in "+clock(dj.state.wait)+"  ·  ":"")+"Both tracks sing in this mix",.orange)
        }
        if dj.playing && !dj.held {return ("Mix in "+clock(dj.state.wait)+(dj.suggestion.isEmpty ? "":"  ·  "+dj.suggestion),.lime)}
        return (dj.suggestion.isEmpty ? dj.mixSummary(m):dj.suggestion,.dim)
    }
    var body:some View {
        VStack(spacing:8) {
            HStack(spacing:12) {
                Text(title).font(.system(size:17,weight:.bold)).truncationMode(.middle).frame(minWidth:160,alignment:.leading).help(title)
                Text(status.0).font(.system(size:13)).monospacedDigit().foregroundStyle(status.1).minimumScaleFactor(0.85).layoutPriority(1).help(status.0)
                Spacer(minLength:0)
                suggest
                if waves {zoom}
            }.lineLimit(1).frame(height:24)
            if waves {WaveScope(dj:dj,bars:$bars,height:lane)}
            if dj.manual {byHand} else {actions}
            EffectPad(dj:dj)
        }.padding(12).background(Color.card,in:RoundedRectangle(cornerRadius:12))
    }
    var suggest:some View {
        // Same place and same name in every state, so it can always be found.
        let off=dj.manual || dj.blocked || dj.working || (dj.next != nil && !dj.ready && dj.draft==nil)
        return Button{if dj.next==nil {dj.chooseBest()} else {dj.chooseLanding()}}label:{
            Label("Suggest a mix",systemImage:"wand.and.stars").fontWeight(.semibold).foregroundStyle(off ? Color.dim.opacity(0.6):.lime)
        }.disabled(off).fixedSize()
            .help(dj.manual ? "Finish mixing by hand first.":dj.next==nil ? "Finds the best next track and where to mix it.":"Finds a break in "+dj.liveName+" to bring in "+dj.idleName+", without two vocals at once. Click again to leave from a different break.")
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
            .help(dj.tuning ? "Go back to the track list":"Mix points, stems and effects, tempo and level, and practice")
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

// One job at a time, each control beside a sentence that says what it does.
enum TuneTab:String,CaseIterable {
    case points="Mix points",sound="Stems and effects",tempo="Tempo and level",practise="Practise"
}

struct FineTune:View {
    @ObservedObject var dj:Studio
    var ready:Bool {dj.ready && !dj.blocked}
    var steady:Bool {dj.mixing || dj.previewing}
    var body:some View {
        VStack(alignment:.leading,spacing:8) {
            Picker("Fine-tune",selection:$dj.tuneTab){
                ForEach(TuneTab.allCases,id:\.self){t in Text(t.rawValue).tag(t)}
            }.labelsHidden().pickerStyle(.segmented).controlSize(.large).fixedSize()
            ScrollView {
                VStack(alignment:.leading,spacing:2) {
                    switch dj.tuneTab {
                    case .points:points
                    case .sound:sound
                    case .tempo:tempo
                    case .practise:practise
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
        }.padding(12).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        .background(Color.card,in:RoundedRectangle(cornerRadius:12))
    }
    func row<Control:View>(_ words:String,@ViewBuilder _ control:()->Control)->some View {
        HStack(spacing:18) {
            HStack(spacing:8){control()}.frame(width:350,alignment:.leading)
            Text(words).font(.system(size:14)).foregroundStyle(Color.dim).lineLimit(2).frame(maxWidth:.infinity,alignment:.leading)
        }.frame(minHeight:36)
    }
    func label(_ text:String)->some View {
        Text(text).font(.system(size:13,weight:.semibold)).frame(width:84,alignment:.leading)
    }

    @ViewBuilder var points:some View {
        row(clickWords) {
            label("A click sets")
            Picker("A click on a wave sets",selection:$dj.waveTool){
                ForEach(WaveTool.allCases,id:\.self){v in Text(v.rawValue).tag(v)}
            }.labelsHidden().pickerStyle(.segmented).fixedSize().disabled(dj.draft != nil || dj.manual)
        }
        row(snapWords) {
            label("Snap to")
            Picker("Snap to",selection:$dj.snapUnit){
                ForEach(SnapUnit.allCases,id:\.self){v in Text(v.rawValue).tag(v)}
            }.labelsHidden().pickerStyle(.segmented).fixedSize()
        }
        row("Moves both points to the nearest place where a new phrase begins.") {
            Button("Line up phrases"){dj.alignPhrases()}.disabled(!ready || dj.plan?.bars==0 || dj.plan?.manualTiming==true)
        }
        row("Goes back to the automatic points and length, and keeps your style.") {
            Button("Start again"){dj.resetMixCues()}.disabled(!dj.canMark)
        }
    }
    var clickWords:String {
        if dj.playing,dj.waveTool != .seek {
            return "While "+dj.liveName+" plays, a click on its wave jumps there. Drag across it to draw the mix. A click on "+dj.idleName+" sets its point."
        }
        switch dj.waveTool {
        case .start:return "Click each large wave where the mix should start. Drag across a wave to draw the whole mix."
        case .anchors:return "Click where "+dj.liveName+" should be silent, and where "+dj.idleName+" should be at full level."
        case .seek:return "Click to move playback. The mix points stay where they are."
        }
    }
    var snapWords:String {
        switch dj.snapUnit {
        case .phrase:return "Clicks move to the nearest phrase, usually 8 or 16 bars."
        case .bar:return "Clicks move to the nearest bar."
        case .beat:return "Clicks move to the nearest beat."
        case .free:return "Points stay exactly where you click."
        }
    }

    var pair:[Track] {[dj.current,dj.next?.track].compactMap{$0}}
    @ViewBuilder var sound:some View {
        row("Draws drums, bass and voice separately in the large waves.") {
            Toggle("Show stems in the waves",isOn:$dj.showStemDetail).toggleStyle(.checkbox)
        }
        if let a=dj.current,let b=dj.next?.track,!TransitionMode.bridge.canCompose(a,b) {
            row("These two don't share a steady beat, so their stems can't be layered.") {Text("No stem mix for this pair")}
        } else if pair.contains(where:{$0.stems==nil}) || (dj.bridge?.separated ?? 2)<2 {
            row(StemScan.enabled ? dj.bareStems+" Splitting a track into drums, bass and voice takes a few minutes. You can keep working.":"Stem separation isn't set up on this Mac.") {
                SeparateButton(dj:dj)
            }
        } else {
            row("Picks the parts for you from what is playing at the mix points.") {
                Button("Choose parts for me"){dj.setLayers(nil)}.disabled(!ready)
                    .foregroundStyle(dj.mode == .bridge && dj.points.layers==nil ? Color.lime:.white)
            }
            if let route=dj.bridge?.layers {
                row("What you still hear of "+dj.liveName+" during the mix.") {
                    label("Keep from "+dj.liveName)
                    chip("Voice",\.voice,route);chip("Loop voice",\.loop,route).disabled(!route.voice);chip("Hats",\.hats,route)
                }
                row("What you hear of "+dj.idleName+" during the mix. All of it plays once the mix ends.") {
                    label("Bring in "+dj.idleName)
                    chip("Drums",\.drums,route).disabled(!route.bass);chip("Bass",\.bass,route).disabled(!route.drums)
                }
            }
            row("Adds stutters, echoes and risers that finish as "+dj.idleName+" takes over.") {BreakdownButton(dj:dj)}
        }
        row("Hear this mix done in different styles, one after the other. Pause first.") {
            Button("Compare styles…"){dj.editing=true}.disabled(!ready || dj.playing)
        }
    }
    func chip(_ title:String,_ key:WritableKeyPath<StemLayers,Bool>,_ route:StemLayers)->some View {
        let on=route[keyPath:key]
        let incoming=key == \.bass || key == \.drums
        let color:Color=(incoming != dj.liveA) ? .lime:.ice
        return Button {
            var changed=route
            changed[keyPath:key].toggle()
            if !changed.voice {changed.loop=false}
            dj.setLayers(changed)
        } label:{
            Text(title).font(.system(size:13,weight:.semibold)).padding(.horizontal,10).frame(height:26)
                .foregroundStyle(on ? Color.stage:.white)
                .background(on ? color:Color.white.opacity(0.09),in:RoundedRectangle(cornerRadius:6))
        }.buttonStyle(.plain).disabled(!ready).accessibilityAddTraits(on ? .isSelected:[])
    }

    @ViewBuilder var tempo:some View {
        HStack(spacing:24) {
            ForEach([true,false],id:\.self){left in
                HStack(spacing:8) {
                    Text(left ? "A":"B").bold().foregroundStyle(left ? Color.lime:.ice)
                    DeckControls(dj:dj,left:left)
                }.frame(maxWidth:.infinity)
            }
        }.frame(height:38)
        row("Both tracks stay at one tempo, even after the mix ends.") {
            Toggle("Keep sync",isOn:Binding(get:{dj.lockedTempo},set:dj.setLock)).toggleStyle(.checkbox)
                .disabled(steady || (!dj.synced && !dj.lockedTempo))
        }
        row("Changing the tempo doesn't change the pitch.") {
            Toggle("Key lock",isOn:$dj.assist.key).toggleStyle(.checkbox).disabled(steady)
        }
        row("Matches the loudness of "+dj.idleName+" to "+dj.liveName+" around the mix.") {
            Toggle("Auto gain",isOn:$dj.assist.gain).toggleStyle(.checkbox).disabled(steady)
            if dj.assist.gain && dj.ready {
                Text(String(format:"%@ %+.1f dB",dj.idleName,20*log10(max(0.01,dj.drive.gain)))).font(.callout.monospacedDigit()).foregroundStyle(Color.ice)
            }
        }
        row("How long the new track takes to ease back to its own tempo after the mix.") {
            label("Ease back")
            Menu {
                Picker("After the mix",selection:$dj.assist.bars){
                    ForEach([-1,0,2,4,6,8,16],id:\.self){n in Text(Assist(bars:n).duration).tag(n)}
                }
                Divider()
                Button("Ease back now"){dj.restoreTempo()}.disabled(dj.manual || dj.current==nil)
            }label:{Text(dj.drive.returning != 0 ? String(format:"%.1f s left",dj.drive.remaining):dj.lockedTempo ? "Held by Keep sync":dj.assist.duration)}
            .frame(width:150,alignment:.leading).fixedSize().disabled(steady)
        }
    }

    @ViewBuilder var practise:some View {
        row("Moves "+dj.liveName+" to four seconds before the mix. Then press Play.") {
            Button(dj.pausedMix ? "Reset mix":"Go to the mix"){dj.unwind();dj.jump()}.disabled(!dj.ready || (dj.blocked && !dj.pausedMix))
        }
        row("Rehearse plays the mix again and again until you press Stop.") {
            Toggle("Loop Rehearse",isOn:$dj.repeatRehearsal).toggleStyle(.checkbox).disabled(dj.previewing)
        }
        row("Gives you the crossfader and lets you run each deck yourself.") {
            Button(dj.manual ? "Finish on "+(dj.finishLeft ? "A":"B"):"Mix by hand"){if dj.manual {dj.finishByHand()} else {dj.toggleManual()}}
                .disabled(!dj.manual && !ready)
        }
        if let pass=dj.lastPass {
            row("Pauses, and puts the last mix back so you can try it again.") {
                Button("Retry "+pass.direction){dj.retryPass()}.disabled(!ready)
            }
        }
        row("Loads the next best track each time a mix ends.") {
            Toggle("Auto queue",isOn:$dj.automatic).toggleStyle(.checkbox)
                .onChange(of:dj.automatic){_,on in if on && dj.next==nil {dj.chooseBest()}}
        }
        if let m=dj.next {
            row("Your ratings change which tracks are suggested. Thumbs down also loads another one.") {
                label("Rate this")
                ForEach([true,false],id:\.self){like in
                    let selected=dj.crate.votes.contains{$0.pair == [dj.current?.id,m.id].compactMap{$0} && $0.like == like}
                    Button{dj.vote(like)}label:{Image(systemName:(like ? "hand.thumbsup":"hand.thumbsdown")+(selected ? ".fill":"")).font(.system(size:16))}
                        .buttonStyle(.plain).disabled(!dj.ready || steady).foregroundStyle(selected ? Color.lime:.white)
                        .accessibilityLabel(like ? "Like this mix":"Dislike this mix")
                }
            }
        }
    }
}

extension Studio {
    // Names the loaded tracks that still need stems.
    var bareStems:String {
        let names=[current,next?.track].compactMap{$0}.filter{$0.stems==nil}.map{$0.title}
        if names.isEmpty {return "Some saved stems are missing."}
        return names.count==1 ? names[0]+" has no stems yet.":"Neither track has stems yet."
    }
}

struct SeparateButton:View {
    @ObservedObject var dj:Studio
    var body:some View {
        if dj.scanning.isEmpty {
            Button("Separate stems"){dj.scanVoices()}.disabled(!StemScan.enabled || dj.mixing)
        } else {
            ProgressView().controlSize(.small)
            Text("Separating "+dj.scanning).lineLimit(1)
        }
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
