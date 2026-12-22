import SwiftUI
import UniformTypeIdentifiers

struct Deck:View {
    @ObservedObject var dj:Studio
    let sideA:Bool
    var a:Bool {sideA==dj.liveA}
    var locked:Bool {dj.blocked || (a && dj.playing)}
    let bars:Int
    @State private var targeted=false
    @State private var hover:Double?
    var track:Track? {a ? dj.current:dj.next?.track}
    var color:Color {sideA ? .lime:.ice}
    var pos:Double {
        dj.deckTime(sideA)
    }
    var arrangement:Arrangement? {a ? dj.liveMap:dj.idleMap}
    var marker:Double? {dj.startCue(a)}
    var finish:Double? {
        guard let p=dj.plan else{return nil}
        if let d=dj.draft {return marker.map{$0+dj.windowDuration(a,d.bars)}}
        if a {return (marker ?? p.out)+(p.clear-p.out)}
        return dj.output.waiting.map{cueEnd($0.ptr)} ?? p.full
    }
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
                        if dj.manual || dj.auditionSide==sideA {dj.scrub(sideA,time,true);return}
                        guard !dj.blocked else{return}
                        if dj.marking {dj.markWave(a,time)} else if a && !edit {seekTo(time);dj.tick()} else {dj.setPoint(a,time:time)}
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
                if bars>0 {
                    let span=Double(bars)*t.bar*w/t.duration
                    let center=dj.auditionSide==sideA ? w*dj.phonePosition/t.duration:
                        dj.marking ? w*dj.waveCenter(a,bars)/t.duration:x
                    Rectangle().fill(color.opacity(0.11))
                        .overlay(Rectangle().stroke(color.opacity(0.8),lineWidth:1))
                        .frame(width:span,height:58).offset(x:center-span/2)
                }
                if let map=arrangement {ActivityStrip(map:map,track:t).offset(y:24)}
                ForEach(arrangement?.sections ?? []){s in
                    Rectangle().fill(.black.opacity(0.48)).frame(width:1,height:46).offset(x:w*s.start/t.duration)
                }
                if !dj.manual,let marker,let finish {
                    let from=w*marker/t.duration
                    let to=min(w,w*finish/t.duration)
                    Rectangle().fill(.orange.opacity(0.35)).frame(width:max(1,to-from),height:50).offset(x:from)
                    Rectangle().fill(.orange).frame(width:2,height:55).offset(x:from)
                    Rectangle().fill(.orange).frame(width:2,height:55).offset(x:to-1)
                    Rectangle().fill(.orange).frame(width:max(2,to-from),height:4).offset(x:from,y:26)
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
                    Text(clock(hover/w*t.duration)).font(.caption.bold().monospacedDigit()).padding(4).background(.black,in:Capsule()).offset(x:min(max(hover-22,0),w-46))
                }
            }.clipped().contentShape(Rectangle())
            .onContinuousHover{phase in
                if case let .active(p)=phase {hover=p.x} else {hover=nil}
            }
            .overlay {
                WaveformInput(isA:a,scrub:{fraction,done in
                    dj.scrub(sideA,fraction*t.duration,done)
                }){fraction,edit in
                    if dj.manual || dj.auditionSide==sideA {dj.scrub(sideA,fraction*t.duration,true);return}
                    guard !dj.blocked || dj.pausedMix else{return}
                    if dj.marking {dj.markWave(a,fraction*t.duration);return}
                    if a && !edit {seekTo(fraction*t.duration);dj.tick()}
                    else {dj.setPoint(a,time:fraction*t.duration)}
                }
            }
        }.frame(height:60)
        .help(dj.marking ? "Click to place the selected cue. Drag to scrub.":a ? "Click to seek. Option-click to set the exit cue.":"Click to set where this track enters.")
    }
    func footer(_ t:Track)->some View {
        HStack(spacing:7){
            Text(clock(pos)).font(.system(size:15,weight:.bold)).foregroundStyle(.white)
            Text("−"+clock(t.duration-pos)).foregroundStyle(Color.dim)
            if dj.manual {
                Text(dj.lockedTempo ? "Bar sync":"Free tempo").foregroundStyle(Color.dim)
            } else if let map=arrangement {cueMenu(t,map)}
            Spacer(minLength:2)
            if dj.anchoring,let finish {
                Text((a ? "OFF ":"FULL ")+clock(finish)).foregroundStyle(.orange).fontWeight(.semibold)
                if a || dj.pausedMix || dj.desk.following != 0 {
                    Button(a ? "Set OFF here":"Set FULL here"){dj.anchor(a,pos)}
                        .disabled((dj.blocked && !dj.pausedMix) || (a && dj.playing && !dj.held))
                        .help("Pause and place the handoff at the playhead using the selected snap setting.")
                }
            } else if !dj.manual,dj.draft==nil,let marker,let finish {
                nudge(-1,t,marker)
                Text((a ? "OUT ":"IN ")+clock(marker)+" → "+(a ? "OFF ":"FULL ")+clock(finish)).foregroundStyle(.orange).fontWeight(.semibold)
                nudge(1,t,marker)
            }
        }.font(.caption).monospacedDigit().frame(height:23)
    }
    func nudge(_ sign:Double,_ t:Track,_ value:Double)->some View {
        let bar=dj.plan?.composed==true || dj.next?.sync==true
        return Button{dj.setPoint(a,time:value+sign*(bar ? t.bar:1))}label:{
            Image(systemName:sign<0 ? "chevron.left":"chevron.right").frame(width:18,height:20).background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:4))
        }.buttonStyle(.plain).disabled(dj.blocked || !dj.ready)
        .help("Move the cue by one "+(bar ? "bar":"second"))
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
