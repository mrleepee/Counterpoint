import SwiftUI

// What the set is doing now, in one line, with one main action.
enum StageMoment {
    case empty,opening,paused,manual,rehearsing,mixing,preparing,scheduled,open
}

extension Studio {
    var moment:StageMoment {
        if current==nil {return .empty}
        if working {return .opening}
        if manual {return .manual}
        if previewing {return .rehearsing}
        if !playing {return .paused}
        if mixing {return .mixing}
        if next != nil && draft==nil && !ready {return .preparing}
        return ready && !held ? .scheduled:.open
    }
    // Remaining bars of the live record, or of the overlap once it starts.
    var barsToMix:Int {
        guard let a=current else{return 0}
        if mixing {return max(1,Int(ceil((1-state.progress)*Double(max(1,cueLength)))))}
        return max(1,Int(ceil(state.wait/a.bar-0.02)))
    }
    private func count(_ n:Int)->String {"\(n) "+(n==1 ? "bar":"bars")}
    var headline:String {
        switch moment {
        case .empty:return "Load a record to begin"
        case .opening:return "Opening "+(current?.title ?? "")
        case .paused:return mixing ? "Paused during the mix":"Paused"
        case .manual:return "Mixing by hand"
        case .rehearsing:return "Rehearsing"
        case .mixing:return "Mixing, "+count(barsToMix)+" to go"
        case .preparing:return "Preparing the mix"
        case .scheduled:return "Mixing in "+count(barsToMix)
        case .open:return "Nothing scheduled, "+clock(timeLeft ?? 0)+" left"
        }
    }
    var detail:String {
        let title=next?.track.title ?? ""
        switch moment {
        case .empty:return "Choose one from the list below, or drop a file on the window"
        case .opening,.rehearsing:return ""
        case .paused:return next==nil ? "Nothing is loaded on "+idleName:title+" is on "+idleName+(held ? ", not scheduled":", scheduled")
        case .manual:return "Move the crossfader, then finish on the deck you want to keep"
        case .mixing,.scheduled:return next.map{title+" on "+idleName+" · "+mixSummary($0)} ?? ""
        case .preparing:return title+" is loading on "+idleName
        case .open:return next==nil ? "The music stops when "+liveName+" ends. Load a record on "+idleName:title+" is on "+idleName+". Schedule it, or the music stops when "+liveName+" ends"
        }
    }
    var stageButton:String? {
        switch moment {
        case .empty,.opening,.preparing:return nil
        case .paused:return "Play"
        case .manual:return "Finish on "+(finishLeft ? "A":"B")
        case .rehearsing:return "Stop"
        case .mixing:return "Take over"
        case .scheduled:return "Mix now"
        case .open:return next==nil ? "Find a match":"Schedule"
        }
    }
    var stageCancelTitle:String? {
        switch moment {
        case .mixing:return "Back to "+liveName
        case .scheduled:return "Cancel"
        case .open:return ready ? "Mix now":nil
        default:return nil
        }
    }
    func stageAction() {
        tick()
        switch moment {
        case .empty,.opening,.preparing:return
        case .paused:toggle()
        case .manual:finishByHand()
        case .rehearsing:stopPreview();tick()
        case .mixing:takeOver()
        case .scheduled:mix()
        case .open:if next==nil {chooseBest()} else {scheduleNext()}
        }
    }
    // Escape only ever backs out. It never starts a mix.
    func stageCancel() {
        tick()
        switch moment {
        case .mixing:backOut()
        case .scheduled:toggleSchedule()
        case .rehearsing:stopPreview();tick()
        default:stopCue()
        }
    }
    func scheduleNext() {
        guard ready,!blocked,held,let a=current,let m=next,let p=plan else{return}
        if p.out>state.time+0.75 {toggleSchedule();return}
        // OUT has gone by. Keep the chosen start of the next record and take
        // the next phrase of this one that leaves room for the whole mix.
        let earliest=state.time+max(2,a.bar),length=p.clear-p.out
        let phrases=(liveMap?.boundaries ?? []).filter{$0>=earliest}
        let bar=CuePlan.barStart(earliest,a)+a.bar
        guard let out=(phrases+[bar]).first(where:{$0+length+0.22<a.duration}) else {
            issue="No room left for this mix. Use Mix now.";return
        }
        var marks=points
        marks.out=out;marks.entry=p.entry
        cue(m,using:marks,hold:false)
    }
    func takeOver() {
        guard mixing,playing,!manual else{return}
        crossfade=liveA ? state.progress:1-state.progress
        guard takeOverMix() != 0 else{return}
        held=true;crate.returnHeld=true;handedOver = !lockedTempo
        tick()
    }
    func backOut() {
        guard mixing,playing,!manual,leaveMix() != 0 else{return}
        held=true;crate.returnHeld=true;issue=""
        tick()
    }
    func finishByHand() {
        guard manual else{return}
        toggleManual()
        // Taking over holds both decks at one tempo. Let it go once one is left.
        if handedOver {handedOver=false;setLock(false)}
    }

    var stageList:[Match] {
        let text=stageSearch.trimmingCharacters(in:.whitespaces)
        return choices.filter{m in
            text.isEmpty ? filter(m) && (!history.contains(m.id) || m.id==next?.id):m.track.name.localizedCaseInsensitiveContains(text) || m.track.title.localizedCaseInsensitiveContains(text)
        }
    }
    var chosen:Match? {
        let list=stageList
        return list.first{$0.id==stageChoice} ?? list.first{$0.id != next?.id}
    }
    func moveSelection(_ by:Int) {
        let list=stageList
        guard !list.isEmpty else{return}
        let at=list.firstIndex{$0.id==chosen?.id} ?? 0
        stageChoice=list[min(list.count-1,max(0,at+by))].id
    }
    func loadSelected() {
        guard current != nil else{
            if let t=stageStarters.first(where:{$0.id==stageChoice}) ?? stageStarters.first {dropTrack(t.id,onA:liveA)}
            return
        }
        if let m=chosen {loadNext(m)}
    }
    // Load without scheduling, so the main button stays the only thing that
    // commits to a mix.
    func loadNext(_ m:Match) {
        guard !blocked,m.id != next?.id else{return}
        cue(m,using:PairCues(),hold:true)
        stageChoice=nil
    }
    var stageStarters:[Track] {
        let text=stageSearch.trimmingCharacters(in:.whitespaces)
        return crate.tracks.filter{text.isEmpty || $0.name.localizedCaseInsensitiveContains(text) || $0.title.localizedCaseInsensitiveContains(text)}
    }
}

struct PerformView:View {
    @ObservedObject var dj:Studio
    var body:some View {
        VStack(spacing:14) {
            StageStatus(dj:dj)
            StageWaves(dj:dj)
            EffectPad(dj:dj,large:true)
            HStack(alignment:.top,spacing:18) {
                VStack(spacing:12) {
                    if dj.manual {StageFader(dj:dj)}
                    StagePads(dj:dj)
                }.frame(maxWidth:.infinity)
                StageNext(dj:dj).frame(maxWidth:.infinity)
            }.frame(maxHeight:.infinity,alignment:.top)
        }
    }
}

struct StageStatus:View {
    @ObservedObject var dj:Studio
    // The last half minute with nothing scheduled should be visible across a room.
    var urgent:Bool {(dj.ending ?? 99)<=30}
    var tone:Color {
        switch dj.moment {
        case .open:return .orange
        case .scheduled:return dj.liveA ? .lime:.ice
        default:return .white
        }
    }
    var body:some View {
        HStack(spacing:20) {
            VStack(alignment:.leading,spacing:3) {
                Text(dj.headline).font(.system(size:36,weight:.heavy)).monospacedDigit().foregroundStyle(urgent ? .stage:tone).minimumScaleFactor(0.6)
                Text(dj.detail).font(.system(size:16)).foregroundStyle(urgent ? Color.stage:.white.opacity(0.78))
            }.lineLimit(1).frame(maxWidth:.infinity,alignment:.leading)
            if dj.moment == .scheduled || dj.moment == .mixing {ticks}
            if dj.moment == .open {
                Button{dj.safetyFade.toggle()}label:{Label("Safety fade",systemImage:dj.safetyFade ? "checkmark.square.fill":"square")}
                    .buttonStyle(.plain).font(.system(size:15,weight:.semibold)).foregroundStyle(urgent ? Color.stage:.white)
                    .help("If nothing is scheduled, fade into the other deck just before this record ends.")
            }
            if let cancel=dj.stageCancelTitle {
                Button(cancel){if dj.moment == .open {dj.mix()} else {dj.stageCancel()}}
                    .buttonStyle(StageButton(fill:.clear,ink:urgent ? .stage:.white,line:urgent ? .stage:.white.opacity(0.35),size:17))
            }
            if let title=dj.stageButton {
                Button(title){dj.stageAction()}.buttonStyle(StageButton(fill:urgent ? .stage:tone,ink:urgent ? .orange:.stage,size:22)).frame(width:200)
                    .disabled(dj.moment == .open && dj.next != nil && !dj.ready)
            }
        }.padding(.horizontal,20).frame(height:92).background(urgent ? Color.orange:.card,in:RoundedRectangle(cornerRadius:14))
        .accessibilityElement(children:.contain)
    }
    // One mark for each of the last bars before the mix, or of the overlap.
    var ticks:some View {
        let total=dj.moment == .mixing ? max(1,dj.cueLength):16
        let left=min(total,dj.barsToMix)
        return HStack(alignment:.bottom,spacing:4) {
            ForEach(0..<total,id:\.self){i in
                RoundedRectangle(cornerRadius:2).fill(i<total-left ? Color.white.opacity(0.18):tone)
                    .frame(width:8,height:i%4==0 ? 34:22)
            }
        }.accessibilityHidden(true)
    }
}

struct StageButton:ButtonStyle {
    var fill:Color
    var ink:Color
    var line=Color.clear
    var size=15.0
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:size,weight:size>16 ? .heavy:.semibold)).lineLimit(1)
            .padding(.horizontal,size>16 ? 24:14).frame(maxWidth:size>20 ? .infinity:nil).frame(height:size>16 ? 60:40)
            .foregroundStyle(ink).background(fill,in:RoundedRectangle(cornerRadius:size>16 ? 12:8))
            .overlay(RoundedRectangle(cornerRadius:size>16 ? 12:8).stroke(line))
            .contentShape(Rectangle())
            .opacity(enabled ? (configuration.isPressed ? 0.6:1):0.4)
    }
}

// Both lanes use one clock, so the two orange windows line up and reach the
// white line together.
struct StageWaves:View {
    @ObservedObject var dj:Studio
    static let now=0.28
    static let bars=24.0
    var body:some View {
        VStack(spacing:8) {
            head(true)
            lane(true)
            lane(false)
            head(false)
        }
    }
    func track(_ left:Bool)->Track? {left==dj.liveA ? dj.current:dj.next?.track}
    func color(_ left:Bool)->Color {left ? .lime:.ice}
    // Where the next record will be if it is lined up with the live one.
    var lined:Double? {
        guard let a=dj.current,let b=dj.next?.track,let p=dj.plan,dj.ready,!dj.held,!dj.mixing,!dj.manual,!dj.previewing else{return nil}
        return p.entry-dj.state.wait/a.bar*(p.manualTiming ? a.bar:b.bar)
    }
    func position(_ left:Bool)->Double {
        if left != dj.liveA,dj.dragTime==nil,let lined {return lined}
        return dj.deckTime(left)
    }
    func lane(_ left:Bool)->some View {
        let live=left==dj.liveA
        return GeometryReader {geo in
            if let t=track(left),let audio=live ? dj.output.live:dj.cueAudio {
                let span=(live ? t.bar:(dj.plan?.manualTiming==true ? dj.current?.bar ?? t.bar:t.bar))*Self.bars
                let from=position(left)-Self.now*span
                let shown=dj.next != nil && dj.ready && !dj.manual
                let mark=shown ? (live ? dj.actualStart:dj.plan?.entry):nil
                let finish=live ? mark.map{$0+(dj.plan?.clear ?? 0)-(dj.plan?.out ?? 0)}:dj.plan?.full
                ZStack(alignment:.topLeading) {
                    ScopePlot(data:audio.detail,track:t,tint:color(left),from:from,span:span,first:live,mark:mark,finish:mark==nil ? nil:finish,
                              pads:dj.crate.pads?[t.id.path] ?? [:],arrangement:live ? dj.liveMap:dj.idleMap,now:Self.now)
                    WaveformInput(isA:live){fraction,_ in
                        let at=from+fraction*span
                        guard at>=0,at<t.duration,!dj.blocked || dj.manual else{return}
                        dj.browse(left,at)
                    }
                    if !live,shown,dj.moment == .scheduled,from+span<=0 {
                        Text("Comes in after \(dj.barsToMix) bars").font(.system(size:16)).foregroundStyle(Color.dim)
                            .frame(maxWidth:.infinity,maxHeight:.infinity).allowsHitTesting(false)
                    }
                }
            } else if track(left) != nil || dj.working {
                HStack {ProgressView().controlSize(.small);Text("Loading").foregroundStyle(Color.dim)}.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                Text("Deck "+(left ? "A":"B")+" is empty").font(.system(size:16)).foregroundStyle(Color.dim).frame(maxWidth:.infinity,maxHeight:.infinity)
            }
        }.frame(minHeight:80,maxHeight:150).background(.black.opacity(0.4)).clipShape(RoundedRectangle(cornerRadius:10))
        .background(DeckBounds(zones:dj.zones,isA:left))
    }
    func head(_ left:Bool)->some View {
        let live=left==dj.liveA
        return HStack(spacing:12) {
            Text(left ? "A":"B").font(.system(size:18,weight:.heavy)).foregroundStyle(Color.stage)
                .frame(width:34,height:34).background(color(left),in:RoundedRectangle(cornerRadius:8))
            if let t=track(left) {
                Text(t.title).font(.system(size:23,weight:.bold)).layoutPriority(1)
                Text(t.artist).font(.system(size:16)).foregroundStyle(Color.dim)
                Button{dj.playDeck(left)}label:{Text(dj.running(left) ? "Pause":"Play").frame(width:46)}
                    .buttonStyle(StageButton(fill:.clear,ink:.white,line:.white.opacity(0.35)))
                    .disabled(dj.previewing || dj.working || (!live && (!dj.ready || dj.mixing)))
                    .help(live || dj.manual ? "Play or pause this deck":"Cut straight to this deck")
                Button{dj.listen(left)}label:{Label("Phones",systemImage:"headphones")}
                    .buttonStyle(StageButton(fill:dj.auditionSide==left ? .pink:.clear,ink:dj.auditionSide==left ? .stage:.white,line:.white.opacity(0.35)))
                    .disabled(dj.working || (!live && dj.cueAudio==nil))
                Spacer(minLength:8)
                Text(t.key).font(.system(size:16)).foregroundStyle(Color.dim)
                Text(String(format:"%.2f",dj.displayedBPM(t,left))).font(.system(size:20,weight:.semibold)).foregroundStyle(color(left))
                if live || dj.manual {
                    Text("left").foregroundStyle(Color.dim)
                    Text(clock((t.duration-dj.deckTime(left))/max(0.5,dj.bpm(t,left)/t.bpm))).font(.system(size:28,weight:.bold))
                        .foregroundStyle(live && (dj.ending ?? 61)<=60 ? Color.orange:.white)
                } else {
                    Text(dj.mixing ? "now at":"starts at").foregroundStyle(Color.dim)
                    Text(clock(dj.mixing ? dj.state.other:dj.dragTime ?? dj.plan?.entry ?? 0)).font(.system(size:28,weight:.bold))
                }
            } else {Spacer()}
        }.lineLimit(1).monospacedDigit().frame(height:40)
    }
}

struct StageFader:View {
    @ObservedObject var dj:Studio
    var body:some View {
        HStack(spacing:14) {
            Text("Crossfader").font(.system(size:15,weight:.semibold))
            Text("A").bold().foregroundStyle(Color.lime)
            Slider(value:Binding(get:{dj.crossfade},set:{dj.crossfade=$0;moveFader($0)}),in:0...1).tint(.white).controlSize(.large)
                .accessibilityLabel("Crossfader")
            Text("B").bold().foregroundStyle(Color.ice)
        }.padding(.horizontal,16).frame(height:56).background(Color.card,in:RoundedRectangle(cornerRadius:12))
    }
}

struct StagePads:View {
    @ObservedObject var dj:Studio
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            row(true);row(false)
            HStack(spacing:10) {
                level(true);level(false)
            }
            Text("1–8 set where "+dj.idleName+" starts. Hold ⌘ to jump "+dj.liveName+".").font(.system(size:13)).foregroundStyle(Color.dim)
        }.padding(16).frame(maxWidth:.infinity,alignment:.leading).background(Color.card,in:RoundedRectangle(cornerRadius:14))
    }
    @ViewBuilder func row(_ left:Bool)->some View {
        let live=left==dj.liveA
        HStack(spacing:8) {
            Text(left ? "A":"B").font(.system(size:18,weight:.heavy)).foregroundStyle(left ? Color.lime:.ice).frame(width:20)
            if let t=live ? dj.current:dj.next?.track {
                ForEach(0..<8,id:\.self){i in
                    pad(t,i,left,live)
                }
            } else {Text("Empty").foregroundStyle(Color.dim).frame(maxWidth:.infinity,minHeight:44,alignment:.leading)}
        }
    }
    func pad(_ t:Track,_ i:Int,_ left:Bool,_ live:Bool)->some View {
        let saved=dj.hot(t,i)
        let time=saved.map{clock($0)}
        let ink=saved==nil ? Color.dim:HotCues.color(i)
        let fill=saved==nil ? Color.white.opacity(0.05):HotCues.color(i).opacity(0.15)
        let name="Deck "+(left ? "A":"B")+" hot cue \(i+1), "+(time ?? "empty")
        let hint=saved==nil ? "Store the current position":live ? "Hold ⌘ to jump the live deck here":"Start the mix from here"
        return Button{dj.triggerHot(t,i,isA:live)}label:{
            VStack(spacing:1) {
                Text("\(i+1)").font(.system(size:15,weight:.bold))
                Text(time ?? "Set").font(.system(size:12)).monospacedDigit()
            }.frame(maxWidth:.infinity,minHeight:44)
            .foregroundStyle(ink).background(fill,in:RoundedRectangle(cornerRadius:8))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).disabled((dj.blocked && !dj.manual) || (!live && !dj.ready))
        .accessibilityLabel(name).help(hint)
        .contextMenu {
            Button("Store "+clock(dj.deckTime(left))){dj.storeHot(t,i,dj.deckTime(left))}
            if saved != nil {Button("Clear cue"){dj.storeHot(t,i,nil)}}
        }
    }
    func level(_ left:Bool)->some View {
        let setting=left ? dj.leftDeck:dj.rightDeck
        return HStack(spacing:8) {
            Text("Level "+(left ? "A":"B")).font(.system(size:14,weight:.semibold))
            Slider(value:Binding(get:{setting.volume},set:{dj.adjust(left,DeckSetting(volume:$0,pitch:setting.pitch))}),in:0...1)
                .tint(left ? .lime:.ice).accessibilityLabel("Deck "+(left ? "A":"B")+" level")
        }.frame(maxWidth:.infinity).frame(height:36)
    }
}

struct StageNext:View {
    @ObservedObject var dj:Studio
    @FocusState private var searching:Bool
    var body:some View {
        VStack(alignment:.leading,spacing:8) {
            HStack(spacing:10) {
                Text(dj.current==nil ? "Start with":"What could come next").font(.system(size:18,weight:.bold)).fixedSize()
                Spacer(minLength:4)
                TextField("Search  /",text:$dj.stageSearch).textFieldStyle(.roundedBorder).font(.system(size:14)).frame(minWidth:90,maxWidth:170)
                    .focused($searching).onSubmit {dj.loadSelected();dj.stageSearch="";dj.jogResponder?.window?.makeFirstResponder(dj.jogResponder)}
                    .onChange(of:dj.searchRequest){_,_ in searching=true}
                    .onChange(of:dj.stageSearch){_,_ in dj.stageChoice=nil}
                if dj.current != nil {
                    Picker("Energy",selection:$dj.direction){
                        ForEach(Direction.allCases,id:\.self){d in Text(d.rawValue).tag(d)}
                    }.labelsHidden().pickerStyle(.segmented).fixedSize().onChange(of:dj.direction){_,_ in dj.rank(allowAuto:false)}
                }
            }.frame(height:32)
            ScrollViewReader {scroll in
                ScrollView {
                    // Two stacks, because one would keep the first list's rows for the second.
                    if dj.current==nil {
                        LazyVStack(spacing:6) {
                            ForEach(dj.stageStarters){t in
                                row(t,clock(t.duration),chosen:t.id==(dj.stageChoice ?? dj.stageStarters.first?.id),loaded:false,"Load on "+dj.liveName){dj.dropTrack(t.id,onA:dj.liveA)}
                            }
                        }
                    } else {
                        let list=dj.stageList,pick=dj.chosen?.id
                        LazyVStack(spacing:6) {
                            if list.isEmpty {Text(dj.stageSearch.isEmpty ? "No unplayed records left in this crate.":"No match for this search.").foregroundStyle(Color.dim).padding(12)}
                            ForEach(list){m in
                                row(m.track,m.explanation,chosen:m.id==pick,loaded:m.id==dj.next?.id,"Load on "+dj.idleName){dj.loadNext(m)}
                            }
                        }
                    }
                }.onChange(of:dj.stageChoice){_,id in if let id {scroll.scrollTo(id)}}
            }
        }
    }
    func row(_ t:Track,_ reason:String,chosen:Bool,loaded:Bool,_ label:String,_ load:@escaping ()->Void)->some View {
        HStack(spacing:12) {
            VStack(alignment:.leading,spacing:2) {
                Text("\(Text(t.title).fontWeight(.semibold))  \(Text(t.artist).foregroundStyle(Color.dim))").font(.system(size:16))
                Text(reason).font(.system(size:13)).foregroundStyle(Color.lime)
            }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
            .overlay(LibraryDrag(dj:dj,url:t.id,title:t.title))
            Text(t.key).font(.system(size:14)).foregroundStyle(Color.dim)
            Text(String(format:"%.1f",t.bpm)).font(.system(size:14)).monospacedDigit()
            if loaded {Text("On "+dj.idleName).font(.system(size:15,weight:.semibold)).foregroundStyle(dj.liveA ? Color.ice:.lime).frame(width:104)}
            else {Button(label,action:load).buttonStyle(StageButton(fill:.white.opacity(0.1),ink:.white)).disabled(dj.blocked).frame(width:104)}
        }.lineLimit(1).padding(.leading,14).padding(.trailing,8).frame(height:54)
        .background(loaded ? (dj.liveA ? Color.ice:.lime).opacity(0.13):Color.card,in:RoundedRectangle(cornerRadius:10))
        .overlay(RoundedRectangle(cornerRadius:10).stroke(chosen && !loaded ? Color.white.opacity(0.7):.clear,lineWidth:1.5))
    }
}
