import SwiftUI
import UniformTypeIdentifiers

struct Deck:View {
    @ObservedObject var dj:Studio
    let sideA:Bool
    var a:Bool {sideA==dj.liveA}
    var locked:Bool {dj.blocked || (a && dj.playing)}
    @State private var targeted=false
    @State private var hover:Double?
    var track:Track? {a ? dj.current:dj.next?.track}
    var color:Color {sideA ? .lime:.ice}
    var pos:Double {
        dj.auditionSide==sideA ? dj.phonePosition:dj.deckTime(sideA)
    }
    var arrangement:Arrangement? {a ? dj.liveMap:dj.idleMap}
    var marker:Double? {dj.startCue(a)}
    var label:String {
        if dj.manual {return dj.running(sideA) ? "Playing":"Paused"}
        if !a && dj.desk.following != 0 {return "Linked"}
        if dj.previewing {return "Preview"}
        if a {return dj.working ? "Opening":dj.playing ? "Playing":"Loaded"}
        if dj.draft != nil {return "Set cues"}
        if !dj.ready {return "Preparing"}
        if dj.mixing && (dj.bridge==nil || pos>(marker ?? 0)) {return "In the mix"}
        return dj.held ? "On hold":"Up next"
    }
    var body:some View {
        VStack(alignment:.leading,spacing:6){
            HStack(spacing:9){
                Text(sideA ? "A":"B").font(.system(size:13,weight:.heavy)).frame(width:25,height:25).foregroundStyle(Color.stage).background(color,in:RoundedRectangle(cornerRadius:6))
                Text(track?.title ?? (a ? "Drop a track here":"Choose the next track")).font(.system(size:19,weight:.semibold))
                Spacer(minLength:4)
                if let t=track {
                    Text(String(format:"%.2f BPM",dj.displayedBPM(t,sideA))).font(.system(size:18,weight:.semibold,design:.rounded)).foregroundStyle(color)
                        .help(String(format:"Original %.2f BPM · displayed speed includes mix sync and tempo return",t.bpm))
                    Button {dj.stopCue();dj.inspecting=t} label:{Label("Stems",systemImage:"waveform")}
                        .controlSize(.small).disabled(dj.blocked || dj.playing)
                        .help("Pause to inspect, solo and loop individual stems")
                    Text(t.key).fontWeight(.bold)
                    EjectButton(dj:dj,left:sideA)
                }
            }
            HStack{
                Text(track?.artist ?? "Drag a recording from the library or Finder").foregroundStyle(Color.dim).truncationMode(.tail)
                Spacer()
                if let t=track,let map=arrangement,!map.sections.isEmpty {PhraseStatus(map:map,track:t,position:pos)}
                if track != nil {Text(label.uppercased()).font(.system(size:10,weight:.bold)).tracking(1.2).foregroundStyle(color)}
            }
            if let t=track {
                if let map=arrangement,!map.sections.isEmpty {
                    SectionStrip(map:map,track:t,position:pos,live:a){time,edit in
                        dj.browse(sideA,time)
                    }
                }
                waveform(t)
                footer(t)
                DeckControls(dj:dj,left:sideA)
                PadRow(dj:dj,track:t,isA:a,position:pos)
            } else {
                RoundedRectangle(cornerRadius:7).strokeBorder(color.opacity(0.35),style:StrokeStyle(lineWidth:1,dash:[5,4]))
                    .overlay(Text("Drop a track here").foregroundStyle(color)).frame(height:126)
            }
        }.lineLimit(1).padding(13).frame(maxWidth:.infinity,alignment:.leading)
        .background(Color.card,in:RoundedRectangle(cornerRadius:12))
        .background(DeckBounds(zones:dj.zones,isA:sideA))
        .overlay {
            if targeted || dj.targetDeck==sideA {
                RoundedRectangle(cornerRadius:12).fill(Color.stage.opacity(0.92)).overlay {
                    Text(locked ? "Deck locked":"Load on "+(sideA ? "A":"B")).font(.title2.bold()).foregroundStyle(locked ? Color.orange:color)
                }.overlay(RoundedRectangle(cornerRadius:12).stroke(color,lineWidth:2)).allowsHitTesting(false)
            }
        }
        .onDrop(of:[.fileURL],isTargeted:$targeted){providers in
            guard !locked else{return true}
            guard providers.count==1,let provider=providers.first else {return false}
            provider.loadDataRepresentation(forTypeIdentifier:UTType.fileURL.identifier){data,_ in
                DispatchQueue.main.async {
                    if let data,let url=URL(dataRepresentation:data,relativeTo:nil),url.isFileURL {
                        dj.dropTrack(url,onA:sideA)
                    } else {dj.issue="Drop a local audio file here."}
                }
            }
            return true
        }
    }
    func waveform(_ t:Track)->some View {
        GeometryReader{geo in
            let w=geo.size.width
            let x=min(w,max(0,w*pos/t.duration))
            ZStack(alignment:.leading){
                Color.black.opacity(0.35)
                Strip(track:t,start:0,span:t.duration,color:color).frame(height:40).offset(y:-5)
                Rectangle().fill(Color.black.opacity(0.63)).frame(width:x)
                if let map=arrangement {ActivityStrip(map:map,track:t).offset(y:24)}
                ForEach(arrangement?.sections ?? []){s in
                    Rectangle().fill(.black.opacity(0.48)).frame(width:1,height:46).offset(x:w*s.start/t.duration)
                }
                CueFlags(markers:dj.crate.pads?[t.id.path] ?? [:],duration:t.duration)
                Rectangle().fill(.black.opacity(0.9)).frame(width:6).offset(x:x-3)
                Rectangle().fill(.white).frame(width:2).offset(x:x-1)
                Image(systemName:"arrowtriangle.down.fill").foregroundStyle(.white).shadow(color:.black,radius:1).offset(x:x-6,y:-25)
                if dj.auditionSide==sideA {
                    Rectangle().fill(.pink).frame(width:3).offset(x:w*dj.phonePosition/t.duration-1)
                }
                if let hover {
                    Rectangle().fill(.white.opacity(0.55)).frame(width:1).offset(x:hover)
                    Text(preciseClock(hover/w*t.duration)).font(.caption.bold().monospacedDigit()).padding(4).background(.black,in:Capsule()).offset(x:min(max(hover-38,0),w-78))
                }
            }.clipped().contentShape(Rectangle())
            .onContinuousHover{phase in
                if case let .active(p)=phase {hover=p.x} else {hover=nil}
            }
            .overlay {
                WaveformInput(isA:a,scrub:{fraction,_ in
                    dj.browse(sideA,fraction*t.duration)
                }){fraction,_ in dj.browse(sideA,fraction*t.duration)}
            }
        }.frame(height:60)
        .overlay(RoundedRectangle(cornerRadius:4).stroke(dj.jogLeft==sideA && !dj.jogCue ? color:.clear,lineWidth:1))
        .help("Drag to scrub. Shift-drag for precision. Mix points are edited in Waves.")
    }
    func footer(_ t:Track)->some View {
        let time=dj.auditionSide==sideA ? dj.phonePosition:pos
        return HStack(spacing:7){
            Text(preciseClock(time)).font(.system(size:15,weight:.bold)).foregroundStyle(.white)
            Text("−"+clock(t.duration-time)).foregroundStyle(Color.dim)
            if dj.manual {Text(dj.lockedTempo ? "Bar sync":"Free tempo").foregroundStyle(Color.dim)}
            else if let map=arrangement {cueMenu(t,map)}
            Spacer(minLength:2)
            if dj.jogLeft==sideA && !dj.jogCue {
                Text("← → beat   ⇧ bar   ⌥ 10 ms").foregroundStyle(color)
            }
        }.font(.caption).monospacedDigit().frame(height:23)
    }
    func cueMenu(_ t:Track,_ map:Arrangement)->some View {
        Menu {
            if !map.vocalBreaks.isEmpty {
                SwiftUI.Section {
                    ForEach(map.vocalBreaks){s in
                        Button("Vocal break   "+clock(s.start)){
                            if dj.marking {dj.markWave(a,s.start,snap:false)}
                            else {dj.setPoint(a,time:s.start)}
                        }
                    }
                } header:{Text(dj.anchoring ? "End mix at vocal break":"Start mix at vocal break")}
                Divider()
            }
            ForEach(map.cues.filter{$0.label != "Vocal break"}){s in
                Button(s.label+"   "+clock(s.start)){
                    if dj.marking {dj.markWave(a,s.start,snap:false)} else {dj.setPoint(a,time:s.start)}
                }
            }
        } label:{Text(dj.anchoring ? (a ? "OFF cue":"FULL cue"):a ? "Smart OUT":"Smart IN")}
        .fixedSize().disabled(dj.blocked || !dj.canMark || (map.cues.isEmpty && map.vocalBreaks.isEmpty))
        .help("Set a suggested transition point. Saved pads stay untouched.")
    }
}
