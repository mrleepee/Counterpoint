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
        VStack(spacing:compact ? 6:10){
            header(wide:geo.size.width>=1480)
            if dj.performing {PerformView(dj:dj)}
            else {PrepareView(dj:dj,bars:$zoom,waves:detail,size:geo.size)}
        }.padding(.horizontal,18).padding(.vertical,compact ? 5:12)
        }
        .overlay(alignment:.bottom){Notices(dj:dj)}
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
    func header(wide:Bool)->some View {
        HStack(spacing:12) {
            Image(systemName:"waveform").font(.system(size:23,weight:.bold)).foregroundStyle(Color.lime)
            // The title bar has the name too, so it gives way to the tools first.
            if wide {Text("Counterpoint").font(.system(size:23,weight:.bold)).tracking(-0.6)}
            Picker("View",selection:$dj.performing){
                Text("Prepare").tag(false)
                Text("Perform").tag(true)
            }.labelsHidden().pickerStyle(.segmented).controlSize(.large).frame(width:170)
                .help("Prepare builds mixes and pairs. Perform shows what a live set needs.")
            Spacer()
            UndoButtons(dj:dj)
            if dj.performing {stageHeader} else {prepareHeader}
        }.lineLimit(1)
    }
    @ViewBuilder var prepareHeader:some View {
        if !dj.exporting.isEmpty {
            ProgressView().controlSize(.small)
            Text(dj.exporting).foregroundStyle(Color.dim)
        } else if let url=dj.lastExport {
            Button("Show file"){NSWorkspace.shared.activateFileViewerSelecting([url]);dj.lastExport=nil}
        }
        if !dj.scanning.isEmpty {
            ProgressView().controlSize(.small)
            Text("Stems · "+dj.scanning).lineLimit(1).frame(maxWidth:170)
        }
        if !dj.progress.isEmpty {
            ProgressView().controlSize(.small)
            Text(dj.progress).foregroundStyle(Color.dim)
            Button("Stop"){dj.stopScan()}.buttonStyle(.plain)
        }
        Button("Add music",systemImage:"plus"){dj.pick()}
            .buttonStyle(StageButton(fill:.clear,ink:.white,line:.white.opacity(0.35))).keyboardShortcut("o").disabled(!dj.progress.isEmpty).fixedSize()
        outputs
        more
    }
    var outputs:some View {
        Button("Outputs",systemImage:"headphones"){routing.toggle()}
            .buttonStyle(StageButton(fill:.clear,ink:.white,line:.white.opacity(0.35))).fixedSize()
            .popover(isPresented:$routing){OutputPanel(dj:dj)}
    }
    // Jobs that are done once in a while, not for every mix.
    var more:some View {
        Menu {
            Button("Build a mashup…"){dj.refreshSolco();dj.mashing=true}
                .disabled(dj.blocked || dj.playing || !dj.progress.isEmpty || !dj.scanning.isEmpty)
            Button("Separate stems for both decks"){dj.scanVoices()}
                .disabled(!StemScan.enabled || dj.blocked || !dj.scanning.isEmpty || dj.current==nil || dj.next==nil)
            Divider()
            Group {
                Menu("Export transition excerpt"){
                    ForEach(MixFormat.allCases,id:\.self){f in Button(f.rawValue+"…"){dj.exportPair(f)}}
                }
                Button("Export 20 s comparison…"){dj.exportReview()}.disabled(dj.output.waiting==nil)
                Button("Build a set…"){dj.showSet()}
            }.disabled(dj.manual || !dj.ready || !dj.exporting.isEmpty)
            Divider()
            Toggle("Show waves",isOn:$detail)
            Toggle("Auto-separate loaded decks",isOn:$dj.autoStems).disabled(!StemScan.enabled)
            Toggle("Go easy on the Mac while separating stems",isOn:$dj.gentleStems).disabled(!StemScan.enabled)
            Toggle("Pre-build mixes for the top five",isOn:$dj.prefetch)
            Toggle("Safety fade before a record ends",isOn:$dj.safetyFade)
            Divider()
            Button("Start a new round"){dj.history.removeAll();dj.refreshPool();if dj.next==nil {dj.chooseBest()}}
            Button("Reset learned preferences"){StyleMemory.reset();dj.crate.votes=[];dj.rank();dj.persist()}
            Button("Clear crate…"){confirm=true}
            Divider()
            Button("Quick guide"){dj.guide=true}
        }label:{HStack(spacing:7){Text("More");Image(systemName:"chevron.down").font(.system(size:10,weight:.bold))}}
        .menuStyle(.button).menuIndicator(.hidden).buttonStyle(StageButton(fill:.clear,ink:.white,line:.white.opacity(0.35))).fixedSize()
        .help("Mashups, exports, library settings and the guide")
    }
    @ViewBuilder var stageHeader:some View {
        if !dj.progress.isEmpty {Text(dj.progress).foregroundStyle(Color.dim)}
        Button(dj.unlocked ? "Live deck unlocked":"Live deck locked",systemImage:dj.unlocked ? "lock.open.fill":"lock.fill"){dj.unlocked.toggle();dj.issue=""}
            .buttonStyle(StageButton(fill:.clear,ink:dj.unlocked ? .orange:.lime,line:dj.unlocked ? .orange:.lime.opacity(0.6)))
            .help("The playing deck ignores clicks while locked. Hold ⌘ for one action.")
        outputs
        Button("Shortcuts",systemImage:"keyboard"){dj.showKeys=true}
            .buttonStyle(StageButton(fill:.clear,ink:.white,line:.white.opacity(0.35)))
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
