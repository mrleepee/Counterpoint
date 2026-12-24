import SwiftUI
import Combine
struct WindowContent: View {
    @ObservedObject var dj:Studio
    @AppStorage("WaveformBars08") var zoom=12
    @State var detail=true
    @State var confirm=false
    @State var dragging=false
    @State var routing=false
    let timer = Timer.publish(every:1.0/30.0,on:.main,in:.common).autoconnect()
    var body:some View {
        GeometryReader { geo in
        let compact=geo.size.height<800
        VStack(spacing:compact ? 4:9){
            header(narrow:geo.size.width<1280,wide:geo.size.width>=1480)
            if dj.performing {PerformView(dj:dj)}
            else {prepare(geo.size,compact:compact)}
            if !dj.issue.isEmpty {
                HStack{Text(dj.issue).lineLimit(2);Spacer();Button("Dismiss"){dj.issue=""}}.foregroundStyle(.orange)
            }
            if !dj.crateNotice.isEmpty {
                HStack{Text(dj.crateNotice).lineLimit(2);Spacer();Button("Dismiss"){dj.crateNotice=""}}.foregroundStyle(.orange)
            }
            if !dj.performing {
                Divider()
                Browser(dj:dj)
            }
        }.padding(.horizontal,18).padding(.vertical,compact ? 5:12)
        }
        .frame(minWidth:1080,minHeight:700).background(Color.stage)
        .background(JogResponder(dj:dj))
        .preferredColorScheme(.dark).onAppear {dj.resume()}
        .sheet(isPresented:$dj.editing) {
            if let a=dj.current,let m=dj.next {TransitionEditor(dj,a,m)}
        }
        .sheet(isPresented:$dj.mashing){MashSheet(dj)}
        .sheet(item:$dj.inspecting){t in StemInspector(dj:dj,track:t,first:t.id==dj.current?.id)}
        .sheet(isPresented:$dj.guide){QuickGuide()}
        .sheet(isPresented:$dj.showKeys){ShortcutSheet()}
        .sheet(isPresented:$dj.presenting){SetSheet(dj:dj)}
        .onReceive(timer){_ in dj.tick()}
        .onDrop(of:[.fileURL],isTargeted:$dragging){providers in
            let group=DispatchGroup()
            var paths=[URL]()
            for p in providers {
                group.enter()
                p.loadDataRepresentation(forTypeIdentifier:"public.file-url"){data,_ in
                    DispatchQueue.main.async {
                        if let data,let u=URL(dataRepresentation:data,relativeTo:nil){paths.append(u)}
                        group.leave()
                    }
                }
            }
            group.notify(queue:.main){dj.add(paths)}
            return true
        }
        .overlay {if dragging {RoundedRectangle(cornerRadius:14).stroke(Color.lime,lineWidth:3).allowsHitTesting(false)}}
        .alert("Clear this crate and its ratings?",isPresented:$confirm){
            Button("Cancel",role:.cancel){}
            Button("Clear",role:.destructive){dj.clear()}
        }message:{Text("Playback will stop. Your music files stay on disk.")}
    }
    // Every tool, for building a set or a mix. Perform keeps only what a set needs.
    @ViewBuilder func prepare(_ size:CGSize,compact:Bool)->some View {
        HStack(spacing:14) {
            Deck(dj:dj,sideA:true)
            Deck(dj:dj,sideA:false)
        }
        MixerBar(dj:dj)
        if detail,dj.current != nil {
            let budget=size.height-(dj.prefetch && !dj.marking ? 748:690)-(dj.issue.isEmpty ? 0:32)-(dj.crateNotice.isEmpty ? 0:32)-(dj.ending==nil ? 0:53)
            let laneHeight=min(220,max(dj.showStemDetail ? (compact ? 86:114):(compact ? 57:65),budget/2))
            WaveScope(dj:dj,bars:$zoom,height:dj.manual || dj.marking || dj.bridge==nil ? laneHeight:max(57,laneHeight-60),narrow:size.width<1180)
            if !dj.manual,!dj.marking,let report=dj.bridge,let a=dj.current,let m=dj.next {
                BridgeView(liveA:dj.liveA,report:report,a:a,b:m.track,progress:dj.state.progress,choose:dj.selectMode)
            } else if dj.draft==nil,!dj.ready,dj.plan?.composed==true {
                HStack {ProgressView().controlSize(.small);Text("Preparing bridge…").foregroundStyle(Color.dim)}.frame(height:28)
            }
        }
        if let left=dj.ending {EndWarning(dj:dj,left:left)}
        if !dj.manual {
            if let draft=dj.draft {Text(draft.prompt+"  ·  Mix on hold").foregroundStyle(Color.orange).frame(height:32)}
            else if dj.next != nil {LiveMix(dj:dj)}
            transport(narrow:size.width<1180)
        }
        if !detail && !dj.manual {HStack{BarSwitch(dj:dj);CueTools(dj:dj)}}
        if !dj.manual,!dj.marking,(!compact || !detail),dj.prefetch,dj.current != nil,(dj.bridge==nil || size.height>=835 || !detail) {BridgeShelf(dj:dj,pool:dj.pool)}
    }
    func header(narrow:Bool,wide:Bool)->some View {
        HStack(spacing:narrow ? 7:12) {
            Image(systemName:"waveform").font(.system(size:23,weight:.bold)).foregroundStyle(Color.lime)
            // The title bar has the name too, so it gives way to the tools first.
            if wide {Text("Counterpoint").font(.system(size:23,weight:.bold)).tracking(-0.6)}
            Picker("View",selection:$dj.performing){
                Text("Prepare").tag(false)
                Text("Perform").tag(true)
            }.labelsHidden().pickerStyle(.segmented).controlSize(.large).frame(width:170)
                .help("Prepare has every tool. Perform shows what a live set needs.")
            if dj.ready,!narrow,!dj.performing,let track=dj.current {
                Text(dj.lockedTempo ? String(format:"SYNC LOCK  ·  %.2f BPM",dj.desk.tempo):dj.manual ? "MANUAL":dj.synced ? String(format:"AUTO SYNC  %@ → %@  ·  %.2f BPM",dj.liveName,dj.idleName,dj.state.mixBPM>0 ? dj.state.mixBPM:dj.bpm(track,dj.liveA)):"MANUAL TIMING")
                    .font(.caption.bold().monospacedDigit()).foregroundStyle(dj.synced ? Color.ice:Color.orange)
                    .help("Keep sync holds the tempo beyond FULL. Otherwise the incoming deck takes its own speed. Manual timing uses the outgoing tempo to measure the fade.")
            }
            Spacer()
            UndoButtons(dj:dj)
            if dj.performing {stageHeader} else {prepareHeader(narrow:narrow)}
        }.lineLimit(1)
    }
    @ViewBuilder func prepareHeader(narrow:Bool)->some View {
        if !dj.exporting.isEmpty {
            ProgressView().controlSize(.small)
            Text(dj.exporting).foregroundStyle(Color.dim)
        } else if let url=dj.lastExport {
            Button("Show file"){NSWorkspace.shared.activateFileViewerSelecting([url]);dj.lastExport=nil}
        }
        if !dj.scanning.isEmpty {
            ProgressView().controlSize(.small)
            Text("Stems · "+dj.scanning).lineLimit(1).frame(maxWidth:170)
        } else if let a=dj.current,let m=dj.next {
            if a.stems != nil && m.track.stems != nil && (dj.bridge?.separated ?? 2)==2 && (dj.output.waiting?.effect?.hasParts ?? true) {
                Label(narrow ? "Stems":"Stems analysed",systemImage:"waveform.badge.checkmark").foregroundStyle(Color.lime)
            } else if StemScan.enabled {
                Button("Separate stems"){dj.scanVoices()}.disabled(dj.blocked)
                    .help("Run local Demucs on both tracks. This can take several minutes.")
            }
        }
        Menu {
            if dj.output.waiting != nil {
                Button("Export 20 s comparison…"){dj.exportReview()}
            }
            Menu("Export transition excerpt"){
                ForEach(MixFormat.allCases,id:\.self){f in Button(f.rawValue+"…"){dj.exportPair(f)}}
            }
            Button("Build a set…"){dj.showSet()}
        }label:{Label("Export",systemImage:"square.and.arrow.up")}.frame(width:98).disabled(dj.manual || !dj.ready || !dj.exporting.isEmpty)
        Button {detail.toggle()}label:{Label(detail ? "Hide waves":"Show waves",systemImage:"waveform.path").fixedSize().foregroundStyle(detail ? Color.ice:.white)}.help("Show or hide the scrolling waveforms")
        if !dj.progress.isEmpty {
            ProgressView().controlSize(.small)
            Text(dj.progress).foregroundStyle(Color.dim)
            Button("Stop"){dj.stopScan()}.buttonStyle(.plain)
        }
        Button {dj.refreshSolco();dj.mashing=true} label:{Label("Mashup",systemImage:"square.stack.3d.up.fill")}
            .buttonStyle(Pill(fill:.lime,ink:.stage)).disabled(dj.blocked || dj.playing || !dj.progress.isEmpty || !dj.scanning.isEmpty)
            .help("Pause to build a mashup from two to five tracks")
        if !narrow {Button("Quick guide"){dj.guide=true}.help("How to mix two tracks")}
        Button {dj.pick()}label:{Label("Add music",systemImage:"plus")}.buttonStyle(Pill()).keyboardShortcut("o").disabled(!dj.progress.isEmpty)
        Menu {
            Toggle("Auto-separate loaded decks",isOn:$dj.autoStems).disabled(!StemScan.enabled)
                .help("Run the local model in the background. Each track needs about 32 MB per minute of disk space.")
            Toggle("Prepare five bridges",isOn:$dj.prefetch)
            Toggle("Safety fade before a record ends",isOn:$dj.safetyFade)
            Button("Start a new round"){dj.history.removeAll();dj.refreshPool();if dj.next==nil {dj.chooseBest()}}
            Button("Reset learned preferences"){StyleMemory.reset();dj.crate.votes=[];dj.rank();dj.persist()}
            Button("Clear crate…"){confirm=true}
        }label:{Text("Library")}.frame(width:85).help("Play history, ratings and crate controls")
    }
    @ViewBuilder var stageHeader:some View {
        if !dj.progress.isEmpty {Text(dj.progress).foregroundStyle(Color.dim)}
        Button(dj.unlocked ? "Live deck unlocked":"Live deck locked",systemImage:dj.unlocked ? "lock.open.fill":"lock.fill"){dj.unlocked.toggle();dj.issue=""}
            .buttonStyle(StageButton(fill:.clear,ink:dj.unlocked ? .orange:.lime,line:dj.unlocked ? .orange:.lime.opacity(0.6)))
            .help("The playing deck ignores clicks while locked. Hold ⌘ for one action.")
        Button("Outputs",systemImage:"headphones"){routing.toggle()}
            .buttonStyle(StageButton(fill:.clear,ink:.white,line:.white.opacity(0.35)))
            .popover(isPresented:$routing){OutputPanel(dj:dj)}
        Button("Shortcuts",systemImage:"keyboard"){dj.showKeys=true}
            .buttonStyle(StageButton(fill:.clear,ink:.white,line:.white.opacity(0.35)))
    }
    func transport(narrow:Bool)->some View {
        VStack(spacing:12) {
            HStack(spacing:10) {
                Button {dj.toggle()}label:{Label(dj.playing ? "Pause":"Play",systemImage:dj.playing ? "pause.fill":"play.fill").lineLimit(1).frame(width:71)}
                    .buttonStyle(Pill(fill:.lime,ink:.stage)).keyboardShortcut(.space,modifiers:[]).disabled(dj.current==nil || dj.working || dj.previewing)
                LiveLock(dj:dj)
                Toggle(isOn:$dj.repeatRehearsal){
                    Image(systemName:"repeat").foregroundStyle(dj.repeatRehearsal ? Color.lime:Color.white)
                }.toggleStyle(.button).disabled(dj.previewing)
                    .accessibilityLabel("Repeat rehearsal")
                    .help("Repeat the approach, mix and landing until Stop. Only affects Rehearse.")
                Button(dj.previewing ? "Stop":"Rehearse"){dj.rehearse(loop:dj.repeatRehearsal)}
                    .buttonStyle(Pill(fill:dj.previewing ? .orange:.ice,ink:.stage))
                    .disabled(!dj.previewing && (!dj.ready || dj.working || (dj.mixing && !dj.pausedMix)))
                    .help("Pause playback, hear the approach, mix and landing, then return to the same position")
                Button("Mix now"){dj.mix()}.buttonStyle(Pill())
                    .disabled(!dj.ready || dj.blocked || !dj.playing)
                    .help("During playback, mix on the next bar or prepare a new bridge a few seconds ahead")
                Button(dj.pausedMix ? "Reset mix":"Go to mix"){dj.unwind();dj.jump()}.buttonStyle(Pill()).disabled(!dj.ready || (dj.blocked && !dj.pausedMix))
                    .help("Move the live deck to four seconds before the transition")
                TransitionPicker(dj:dj)
                Button("Edit mix"){dj.editing=true}
                    .disabled(dj.blocked || dj.playing || !dj.ready)
                    .help("Pause to edit the transition, move cues and adjust the overlap")
                PairMenu(dj:dj)
                if let m=dj.next {
                    // The row above repeats the schedule, so a small window can drop this.
                    if !narrow {
                        VStack(alignment:.leading,spacing:3){
                            Text(dj.previewing ? "Previewing mix" : dj.mixing ? "Transition   \(Int(dj.state.progress*100))%" : (dj.held && dj.ready ? "On hold" : dj.ready ? (dj.bridge.map{$0.name+" · "+String($0.bars)+" bars"} ?? dj.activeBlend?.label ?? m.plan.label)+"   ·   Mix in "+clock(dj.state.wait) : dj.draft != nil ? "Waiting for cues":"Preparing transition…")).fontWeight(.semibold)
                            Text(dj.mixSummary(m)).font(.caption).foregroundStyle(Color.dim)
                        }.lineLimit(1).frame(minWidth:110,maxWidth:260,alignment:.leading)
                    }
                    if dj.mixing { ProgressView(value:dj.state.progress).tint(.ice).frame(maxWidth:100) }
                    else {
                        ForEach([true,false],id:\.self){like in
                            let selected = dj.crate.votes.contains{$0.pair == [dj.current?.id,m.id].compactMap{$0} && $0.like == like}
                            Button{dj.vote(like)}label:{Image(systemName:(like ? "hand.thumbsup":"hand.thumbsdown")+(selected ? ".fill":""))}
                            .buttonStyle(.plain).disabled(!dj.ready || dj.previewing).foregroundStyle(selected ? Color.lime:Color.dim).help(like ? "Prefer similar transitions":"Learn from this and try another match")
                        }
                    }
                }
                Spacer()
                Toggle("Auto queue",isOn:$dj.automatic).toggleStyle(.switch).controlSize(.small).fixedSize().onChange(of:dj.automatic){_,on in if on && dj.next==nil {dj.chooseBest()}}
                    .help("Queue the highest-ranked unplayed track after each handoff. Turning this off keeps the current cue.")
            }
        }
    }
}

#if !SCREENSHOTS
@main struct CounterpointApp: App {
    @StateObject private var dj=Studio()
    // Text being typed has its own undo.
    @MainActor static func edit(_ action:String,_ otherwise:()->Void) {
        if NSApp.keyWindow?.firstResponder is NSText {NSApp.sendAction(Selector(action),to:nil,from:nil)} else {otherwise()}
    }
    var body:some Scene {
        Window("Counterpoint",id:"studio"){WindowContent(dj:dj)}.defaultSize(width:1340,height:935)
            .commands {
                CommandGroup(replacing:.undoRedo) {
                    Button("Undo"+(dj.undoStack.last.map{" "+$0.label} ?? "")){Self.edit("undo:"){dj.undo()}}.keyboardShortcut("z")
                    Button("Redo"+(dj.redoStack.last.map{" "+$0.label} ?? "")){Self.edit("redo:"){dj.redo()}}.keyboardShortcut("z",modifiers:[.command,.shift])
                }
                CommandGroup(before:.toolbar) {
                    Button(dj.performing ? "Prepare":"Perform"){dj.performing.toggle()}.keyboardShortcut("p",modifiers:[.command,.shift])
                    Button("Perform Shortcuts"){dj.showKeys=true}
                }
                CommandGroup(replacing:.help) {
                    Button("Counterpoint Quick Guide"){dj.guide=true}.keyboardShortcut("?",modifiers:.command)
                }
            }
    }
}

#endif
