import SwiftUI
import AppKit
import UniformTypeIdentifiers

@MainActor final class Studio: ObservableObject {
    @Published var crate = Crate.read()
    private(set) var liveMap:Arrangement?
    private(set) var idleMap:Arrangement?
    @Published var current: Track? {didSet { if current?.id != oldValue?.id {clearBrowse()};liveMap=current.map(Arrangement.init) }}
    @Published var next: Match? {didSet { if next?.id != oldValue?.id {dragTime=nil};idleMap=next.map{Arrangement($0.track)} }}
    @Published var state = CPState()
    @Published var desk=CPDesk()
    @Published var drive=CPDrive()
    @Published var assist=Assist(){didSet{assist.apply();updateAssist()}}
    @Published var repeatRehearsal=false
    @Published var tuning=false
    @Published var tuneTab=TuneTab.points
    @Published var draft:CueDraft?
    @Published var drawnViews=[Bool:DrawnView]()
    @Published var preparingAudio:Audio?
    @Published var waveTool=WaveTool.start
    @Published var snapUnit=SnapUnit.bar
    @Published var suggestion=""
    @Published var unlocked=false
    @Published var crateNotice=Crate.warning
    @Published var safetyFade=UserDefaults.standard.bool(forKey:"SafetyFade") {
        didSet {UserDefaults.standard.set(safetyFade,forKey:"SafetyFade")}
    }
    var rescued:URL?
    @Published var performing=UserDefaults.standard.bool(forKey:"Performing") {
        didSet {UserDefaults.standard.set(performing,forKey:"Performing");if performing {stageChoice=nil;clearBrowse()}}
    }
    @Published var showKeys=false
    @Published var stageSearch=""
    @Published var stageChoice:URL?
    @Published var searchRequest=0
    @Published var undoStack=[EditState]()
    @Published var redoStack=[EditState]()
    var settled:EditState.Mix?
    var restoring=false
    var handedOver=false
    var keyMonitor:Any?
    var outputLost=false
    var nextOutputCheck=0.0
    init(){
        assist.apply();updateAssist()
        output.onChange={[weak self] in self?.outputChanged()}
        watchDrives();watchKeys()
    }
    @Published var crossfade=0.0
    weak var jogResponder:NSView?
    @Published var jogLeft:Bool?
    @Published var jogCue=false
    @Published var browsingLive=false
    @Published var showStemDetail=false
    @Published var dragTime:Double?
    @Published var auditionSide:Bool?
    @Published var phonePosition=0.0
    @Published var headphoneLevel=0.35 {didSet {monitorVolume(Float(headphoneLevel))}}
    @Published var cueDevice:UInt32=0 {willSet {if cueDevice != newValue {stopCue()}}}
    let headphones=Headphones()
    var nextRouteCheck=0.0
    @Published var choices: [Match] = []
    @Published var direction: Direction = .hold
    @Published var automatic = false
    @Published var liveA=true
    @Published var leftDeck=DeckSetting()
    @Published var rightDeck=DeckSetting()
    @Published var lastPass:LastPass?
    @Published var held=false
    var liveName:String {liveA ? "A":"B"}
    var idleName:String {liveA ? "B":"A"}
    @Published var ready = false
    @Published var working = false
    @Published var progress = ""
    @Published var issue = ""
    @Published var history: Set<URL> = []
    @Published var mode:TransitionMode = .auto
    @Published var bridge:BridgeReport?
    @Published var points=PairCues()
    @Published var guide=false
    @Published var targetDeck:Bool?
    let zones=DeckZones()
    @Published var slots=[SetSlot]()
    @Published var presenting=false
    @Published var exporting=""
    @Published var lastExport:URL?
    @Published var catalogue=[SolcoTrack]()
    @Published var solcoIssue=""
    @Published var inspecting:Track?
    @Published var scanning=""
    @Published var autoStems=UserDefaults.standard.bool(forKey:"AutoDeckStems") {
        didSet {
            UserDefaults.standard.set(autoStems,forKey:"AutoDeckStems")
            scheduleStemScan()
        }
    }
    @Published var gentleStems = !StemScan.fullSpeed {didSet {StemScan.fullSpeed = !gentleStems}}
    var stemRequest=UUID()
    var attemptedStems=Set<URL>()
    let pool=BridgePool()
    let comparisons=Comparisons()
    @Published var editing=false {
        didSet {if editing {warmComparisons()} else {comparisons.reset()}}
    }
    @Published var mashing=false
    @Published var prefetch = !UserDefaults.standard.bool(forKey:"DisableBridgePreparation") {
        didSet {UserDefaults.standard.set(!prefetch,forKey:"DisableBridgePreparation");refreshPool()}
    }
    @Published var scope="All tracks" {didSet {refreshPool()}}
    var stemGeneration=UUID()
    private(set) var token = UUID()
    func cancelPreparation(){token=UUID()}
    private var scan = UUID()
    let output = Playback()
    private let loader = DispatchQueue(label:"Counterpoint.playback",qos:.userInitiated)
    private let scanner = DispatchQueue(label:"Counterpoint.analysis",qos:.userInitiated)
    private let storage = DispatchQueue(label:"Counterpoint.storage")
    var mixing: Bool { state.progress > 0 }
    var playing: Bool { state.playing != 0 }

    private var compareOnLoad:URL?
    // The request that a pressed effect is waiting to be heard on.
    var hearing:UUID?
    // The mix length the DJ picked for this pair, if any. Suggestions keep it.
    var askedLength:Int?
    // The pair waiting for its stems before a suggestion is made.
    var suggestWhenReady:[URL]?
    var attemptedSuggestion=false
    var clashCheck:(key:String,clash:Bool)?
    func resume() {
        refreshSolco()
        discoverParts()
        let currentInfo=Dictionary(uniqueKeysWithValues:catalogue.map{($0.id,$0)})
        for i in crate.tracks.indices {
            if let info=currentInfo[crate.tracks[i].id] {crate.tracks[i].solco=info}
        }
        let stale=crate.tracks.filter{$0.grid==nil || $0.modified != (try? $0.id.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate)}
        if !stale.isEmpty && progress.isEmpty {rebuild(stale.map{$0.id})}
        let args=CommandLine.arguments
        if current==nil,!working,let flag=args.firstIndex(of:"--compare"),args.count>flag+2,
           let a=crate.tracks.first(where:{$0.id.path==args[flag+1]}),
           let b=crate.tracks.first(where:{$0.id.path==args[flag+2]}),a.id != b.id {
            compareOnLoad=b.id
            mode = .auto
            load(a,restore:b.id,using:PairCues(blendBars:2))
            return
        }
        if current == nil, crate.emptyDecks != true, !working, let start = crate.tracks.first(where:{$0.id == crate.last}) ?? crate.tracks.first {
            if start.id==crate.last {mode=TransitionMode(rawValue:crate.method ?? "") ?? .auto}
            liveA=crate.liveOnB != true
            load(start,hold:crate.returnHeld==true,restore:start.id==crate.last ? crate.queued:nil,using:crate.lastCues)
        }
    }
    func persist() {
        let copy = crate
        storage.async {
            do {try copy.save()}
            catch { DispatchQueue.main.async {self.issue = "Could not save the crate. " + error.localizedDescription} }
        }
    }
    func pick() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.folder,.audio] + ["m3u","m3u8","flac","m4a"].compactMap{UTType(filenameExtension:$0)}
        panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Music")
        panel.begin { if $0 == .OK { self.add(panel.urls) } }
    }
    func add(_ urls: [URL],group: String? = "",deck:Bool?=nil) {
        guard progress.isEmpty else {issue = "Finish or stop the current import first.";return}
        issue = ""
        progress = "Reading selection…"
        let request = UUID(), cache = Dictionary((crate.tracks+(crate.offline ?? [])).map{($0.id,$0)},uniquingKeysWith:{a,_ in a})
        let metadata=Dictionary(uniqueKeysWithValues:catalogue.map{($0.url,$0)})
        let automaticName=urls.count==1 && (urls[0].hasDirectoryPath || ["m3u","m3u8"].contains(urls[0].pathExtension.lowercased())) ? urls[0].deletingPathExtension().lastPathComponent:nil
        scan = request
        scanner.async {
            let token=ProcessInfo.processInfo.beginActivity(options:.userInitiatedAllowingIdleSystemSleep,reason:"Analyse selected music")
            defer {ProcessInfo.processInfo.endActivity(token)}
            let files = Crate.expand(urls)
            let sheet = PlaylistCues.read(urls)
            var failures = [String]()
            for (i,url) in files.enumerated() {
                guard DispatchQueue.main.sync(execute:{self.scan == request}) else {return}
                let count="\(i+1) of \(files.count)"
                DispatchQueue.main.async { if self.scan==request {self.progress = "Decoding "+count} }
                if let t = cache[url],t.grid != nil,t.modified == (try? url.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate) {continue}
                do {
                    var analysed = try autoreleasepool { () -> Track in
                        let audio=try Audio(url)
                        DispatchQueue.main.async {if self.scan==request {self.progress="Beat grid "+count}}
                        return try Track(url,audio)
                    }
                    analysed.solco=metadata[url]
                    analysed.crateName=group==nil ? cache[url]?.crateName ?? "Starter" : (group=="" ? automaticName ?? url.deletingLastPathComponent().lastPathComponent : group)
                    DispatchQueue.main.async {if self.scan==request {self.progress="Stem cache "+count}}
                    analysed.stems=StemScan.precomputed(analysed)
                    let track=analysed
                    DispatchQueue.main.async {
                        guard self.scan == request else {return}
                        if let index=self.crate.tracks.firstIndex(where:{$0.id==url}) {
                            self.crate.tracks[index]=track
                            if self.current?.id==url {self.current=track}
                        } else {self.crate.tracks.append(track)}
                        self.crate.offline?.removeAll{$0.id==url}
                        if deck==nil && self.current == nil && !self.working {self.load(track)}
                        self.rank()
                        if i%12 == 0 {self.persist()}
                    }
                } catch {failures.append(url.lastPathComponent+" — "+error.localizedDescription)}
            }
            let report = failures.isEmpty ? "" : "Skipped \(failures.count). " + failures[0]
            DispatchQueue.main.async {
                guard self.scan == request else {return}
                self.progress = ""
                self.pool.reset();self.refreshPool()
                if files.isEmpty {self.issue = "No supported local tracks in this selection."}
                else if !report.isEmpty {self.issue = report}
                else {sheet?.merge(into: &self.crate,files:files)}
                self.persist()
                if self.crate.offline != nil {self.checkFiles()}
                if let deck,let file=files.first,report.isEmpty {
                    if self.current?.id != file {self.dropTrack(file,onA:deck)}
                } else if !self.blocked && !self.playing && self.automatic && self.next==nil {
                    self.chooseBest()
                }
            }
        }
    }
    func stopScan() { scan = UUID(); progress = "";persist();refreshPool() }
    func rank(allowAuto:Bool=true) {
        guard let a = current else {choices=[];return}
        choices = ranked(a,crate.tracks,direction:direction,votes:crate.votes)
        if allowAuto && automatic && next == nil && !working {chooseBest()}
        refreshPool()
    }
    func chooseBest() {
        guard !blocked,let a=current else{return}
        let options=choices.filter{!history.contains($0.id) && filter($0)}
        let lead=playing ? 8.0:2.0
        if let h=Handoff.best(a,options,after:state.time,lead:lead){
            useHandoff(h)
            // Keep the guess scheduled until stems can settle it.
            if a.stems==nil || h.match.track.stems==nil,StemScan.enabled {awaitStems([a.id,h.match.id])}
        }else if let m=options.first(where:{!$0.sync && $0.plan.start>state.time+lead}) {
            mode = .blend;cue(m,using:PairCues(),hold:false)
            suggestion="Unsteady grid · short fade"
        }else{issue="No unplayed track has a place ahead that passes the mixing rules. Seek earlier or change the crate."}
    }
    func vote(_ like: Bool) {
        guard let a=current,let b=next else {return}
        let pair=[a.id,b.id]
        crate.votes.removeAll{$0.pair == pair}
        crate.votes.append(Vote(pair:pair,input:b.features,like:like))
        crate.votes=Array(crate.votes.suffix(160))
        rank();persist()
        if !like,let alternative=choices.first(where:{$0.id != b.id && !history.contains($0.id)}){cue(alternative)}
        else {next=choices.first{$0.id==b.id}}
    }
    func load(_ t: Track, play: Bool=false, hold:Bool=false,restore:URL?=nil,using edits:PairCues?=nil) {
        guard !manual,!previewing,!mixing,!playing else{return}
        stopCue();dragTime=nil;suggestion="";draft=nil;preparingAudio=nil;crate.emptyDecks=false
        held=false;crate.liveOnB = !liveA;crate.returnHeld=false
        let request = UUID()
        token=request;working=true;issue=""
        pool.reset();output.reset()
        points=PairCues();bridge=nil;current=t;next=nil;ready=false;state=CPState()
        history.removeAll()
        rank()
        loader.async {
            do {
                let sound = try Audio(t.id)
                DispatchQueue.main.async {
                    guard self.token == request else {return}
                    self.output.current(t,sound)
                    selectLiveSide(self.liveA ? 0:1)
                    self.working=false;self.crate.last=t.id;self.crate.queued=nil;self.persist()
                    self.refreshPool()
                    if play {self.toggle()}
                    if let restore,let m=self.choices.first(where:{$0.id==restore}) {self.cue(m,using:edits,hold:hold)}
                    else {self.rank()}
                }
            } catch {DispatchQueue.main.async {
                guard self.token==request else{return}
                self.issue="Could not load \(t.title). "+error.localizedDescription
                self.current=nil;self.working=false;self.choices=[]
            }}
        }
    }
    func cue(_ m: Match,using edits:PairCues?=nil,live:Bool=false,compare:Bool=false,hold:Bool?=nil,reuse:Audio?=nil) {
        tick()
        guard let a=current, let source=output.live,!blocked,m.id != a.id else{return}
        if auditionSide == !liveA {stopCue()}
        if next != nil,!live,!compare,reuse==nil {remember(next?.id==m.id ? "cue change":"loading "+m.track.title)}
        suggestion=""
        let style=mode
        if next?.id != m.id {drawnViews.removeAll();askedLength=nil}
        suggestWhenReady=nil
        var requested=edits ?? (next?.id==m.id ? points:PairCues())
        if !style.canCompose(a,m.track) {requested.breakdown=nil}
        if style == .blend && edits==nil && m.id != next?.id {requested.effect=points.effect}
        if hold != true && playing && m.sync && requested.out==nil && m.plan.start<state.time+2,
           let upcoming=QuickMix.plan(a,m.track,after:state.time+2) {
            requested.out=upcoming.start
        }
        let marks=requested
        let cached=pool.lookup(source,m.id)
        let retained=reuse ?? (next?.id==m.id ? cueAudio:nil) ?? cached?.audio
        let request=UUID()
        guard output.clearNext() else {tick();return}
        token=request;ready=false;issue="";preparingAudio=retained;draft=nil

        held=hold ?? (held && next?.id==m.id && !live)
        points=marks;bridge=nil;next=m
        if compare,editing,let variant=comparisons.lookup(marks) {
            install(variant,m,style,marks)
            playComparison()
            return
        }
        if let cached,!compare,!marks.changed,style.force<0,style.canCompose(a,m.track) {
            install(cached,m,style,marks)
            return
        }
        loader.async {
            guard DispatchQueue.main.sync(execute:{self.token==request}) else{return}
            do {
                let item=try Prepared(a,m,source,mode:style,loaded:retained,settings:marks)
                if compare && item.bridge==nil {
                    prepareComparison(item.ptr,source.clip(a),item.audio.clip(m.track),item.start)
                    withExtendedLifetime(source) {}
                }
                DispatchQueue.main.async {
                    guard self.token==request else{return}
                    self.tick()
                    if !self.held && self.playing && self.state.time>=item.start-0.08 {
                        if !self.suggestion.isEmpty,let later=Handoff.plan(a,m,after:self.state.time,bars:self.askedLength,lead:6) {
                            self.mode=later.mode
                            self.cue(m,using:later.cues,hold:false,reuse:item.audio)
                            self.suggestion=later.reason
                            return
                        }
                        self.held=true
                        self.issue="OUT is too close or has passed. The mix is on hold. Set a new OUT and schedule it."
                    }
                    self.install(item,m,style,marks)
                    if compare {self.playComparison()}
                }
            } catch {DispatchQueue.main.async {
                guard self.token==request else{return}
                self.issue="Could not prepare \(m.track.title). "+error.localizedDescription
                self.next=nil;self.preparingAudio=nil
                self.checkFiles()
            }}
        }
    }
    func install(_ item:Prepared,_ match:Match,_ style:TransitionMode,_ marks:PairCues) {
        if playing && !held && state.time>item.start {held=true;issue="OUT has passed. Choose another bar and schedule it."}
        output.queue(match,item,hold:held)
        settled=EditState.Mix(next:match.id,mode:style,points:marks,held:held)
        preparingAudio=nil;draft=nil
        crate.returnHeld=held
        bridge=item.bridge
        if bridge?.chosen==3 {
            suggestion="Filtered fade · Separate both tracks for stems"
            if marks.breakdown != nil {issue="That effect needs the separated audio of both tracks. Separate stems in Fine-tune."}
        } else if let report=bridge,!report.hasHook,marks.breakdown?.contains(where:{$0.target == .voice && $0.amount>0})==true {
            suggestion=""
            issue="No vocal found near OUT. Vocal FX skipped. Move OUT or choose Record in Breakdown FX."
        }
        ready=true
        if editing {warmComparisons();tick();return}
        scheduleStemScan()
        crate.lastCues=marks
        crate.queued=match.id
        crate.method=style.rawValue
        persist()
        tick()
        if let requested=compareOnLoad {
            compareOnLoad=nil
            if requested==match.id && !playing && !mixing {jump()}
        }
        if hearing==token,!playing,!mixing {hearing=nil;rehearse(loop:repeatRehearsal)}
    }
    func toggle() {
        tick()
        if previewing {stopPreview();tick();return}
        guard !manual,current != nil && !working else {return}
        if !playing {
            do {try output.start()} catch {issue="Audio output unavailable. "+error.localizedDescription;return}
        }
        setPlaying(playing ? 0:1)
        tick()
    }
    func mix() {
        tick()
        guard !blocked else{return}
        // Near the end there may be no room for a fresh bridge. Use the prepared mix.
        if playing,bridge != nil,let m=next,let a=current,
           CuePlan.liveStart(a,state.time,bars:plan?.bars ?? 2) != nil {bridgeNow(m);return}
        if !playing {toggle()}
        if playing && ready {
            if let a=current,let m=next,let prepared=output.waiting,let fx=prepared.effect,fx.choice != .clean,fx.choice != .classic {
                let t=a.downbeat+ceil((state.time+0.45-a.downbeat)/a.bar)*a.bar
                if t+Double(prepared.bars)*a.bar+0.22<a.duration {
                    var updated=points
                    updated.out=t
                    cue(m,using:updated,live:true)
                    return
                }
            }
            startMix()
        }
    }
    func tick(){
        let s = readState()
        let d=deskState()
        updateAssist();checkOutput()
        if d.other != desk.other || d.tempo != desk.tempo || d.manual != desk.manual || d.secondPlaying != desk.secondPlaying || d.following != desk.following || s.swapped != 0 {desk=d}
        checkCue()
        if s.queued != 0 && s.onHold != 0 && !held {held=true;crate.returnHeld=true;issue="OUT has passed. Set a new OUT and schedule the mix."}
        if s.swapped != 0,let m=next {
            stopCue();dragTime=nil;unlocked=false
            rememberPass(actual:d.manualSwap != 0 ? nil:s.scheduled)
            let previous=current, sound=output.live
            let span=output.waiting?.bars
            let stopped=d.manualSwap != 0 ? d.parked:(s.scheduled)+(plan.map{$0.clear-$0.out} ?? 0)
            let wasSynced=synced
            state=s;pool.reset();output.advance();bridge=nil;suggestion=""
            liveA.toggle()
            if d.manualSwap==0 && !lockedTempo && assist.bars>=0 && wasSynced {
                if liveA {leftDeck.pitch=0} else {rightDeck.pitch=0}
            }
            crate.liveOnB = !liveA;held=false;crate.returnHeld=false
            if let a=current {history.insert(a.id)}
            points=PairCues();current=m.track;crate.last=m.id;crate.queued=nil;next=nil;ready=false
            persist()
            // A latched pair takes priority over an automatic third track.
            rank(allowAuto:!lockedTempo && d.manualSwap==0)
            if next==nil,let previous,let back=choices.first(where:{$0.id==previous.id}) {
                mode = .auto
                var marks=PairCues()
                if back.sync {
                    let n=span.flatMap{[2,4,6,8,16].contains($0) ? $0:nil} ?? 2
                    marks.blendBars=n
                    if stopped>0 && stopped+Double(n)*previous.bar/0.7+0.1<previous.duration {
                        marks.entry=CuePlan.snap(stopped,previous,limit:previous.duration,locked:true)
                    }
                }
                cue(back,using:marks,hold:true,reuse:sound)
                return
            }
        }
        if s.mixBPM != state.mixBPM || s.time != state.time || s.playing != state.playing || s.wait != state.wait || s.queued != state.queued || s.progress != state.progress || s.preview != state.preview || s.scheduled != state.scheduled || s.other != state.other {state=s}
        fadeIfEnding()
    }
    func remove(_ t: Track){
        guard !blocked, t.id != current?.id else{return}
        if next?.id==t.id {stopCue();guard output.clearNext() else {tick();return};token=UUID();draft=nil;preparingAudio=nil;bridge=nil;next=nil;ready=false}
        if lastPass?.a.id==t.id || lastPass?.m.id==t.id {lastPass=nil}
        crate.tracks.removeAll{$0.id==t.id};crate.offline?.removeAll{$0.id==t.id}
        rank();persist()
    }
    func clear(){
        stopCue();dragTime=nil;stopScan();token=UUID();stemGeneration=UUID();scanning="";scope="All tracks";pool.reset();output.reset()
        lastPass=nil;draft=nil;preparingAudio=nil;held=false;liveA=true;bridge=nil;current=nil;next=nil;working=false;ready=false;history=[];choices=[]
        Crate.backup("Cleared-"+Crate.stamp("yyyy-MM-dd-HHmmss"))
        undoStack=[];redoStack=[];settled=nil
        crate=Crate();issue="";state=CPState();persist()
    }
}
