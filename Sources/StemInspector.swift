import SwiftUI
import Combine

struct StemInspector:View {
    @ObservedObject var dj:Studio
    let track:Track
    let first:Bool
    @Environment(\.dismiss) private var dismiss
    @StateObject private var player=InspectorSession()
    private let names=["Drums","Bass","Vocals","Piano","Guitar","Other"]
    private let colors:[Color]=[.orange,.mint,.pink,.yellow,.ice,.purple]
    private let clockTick=Timer.publish(every:1/30.0,on:.main,in:.common).autoconnect()
    var marks:[Section] {(first ? dj.liveMap:dj.idleMap)?.vocalBreaks ?? []}
    var body:some View {
        VStack(alignment:.leading,spacing:14){
            HStack {
                VStack(alignment:.leading,spacing:4){
                    Text("STEM INSPECTOR   ·   DECK "+(first ? dj.liveName:dj.idleName))
                        .font(.caption.bold()).tracking(1).foregroundStyle(Color.lime)
                    Text(track.title).font(.title2.bold()).lineLimit(1)
                }
                Spacer()
                if player.audio?.music==nil && !player.loading {
                    Button(player.audio==nil ? "Separate six stems":"Add piano, guitar & other"){
                        player.load(track,at:player.position,dj:dj,expand:true)
                    }.disabled(!dj.scanning.isEmpty || !StemScan.enabled)
                }
                Button("Done"){dismiss()}.keyboardShortcut(.cancelAction)
            }
            if player.loading {
                ProgressView(dj.scanning.isEmpty ? "Reading stems…":"Separating locally · you can close this window")
                    .frame(maxWidth:.infinity,minHeight:260)
            }else if let audio=player.audio{
                controls(audio)
                Slider(value:Binding(get:{min(player.position,audio.duration)},set:{seek($0)}),in:0...audio.duration)
                    .tint(Color.ice).accessibilityLabel("Track position")
                VStack(spacing:4){
                    ForEach(audio.peaks.indices,id:\.self){i in row(i,audio)}
                }
                HStack{
                    Text("Click to seek   ·   Drag across any lane to loop   ·   S solo   M mute").foregroundStyle(Color.dim)
                    Spacer()
                    if let region=player.loop {
                        Text(String(format:"%.2f s",region.upperBound-region.lowerBound)).monospacedDigit()
                        Button("Clear loop"){player.loop=nil;player.update()}
                    }
                    if dj.canMark {
                        Button(first ? "Set OUT":"Set IN"){
                            let t=player.loop?.lowerBound ?? player.position
                            player.close();dj.waveTool = .start;dj.markWave(first,t,snap:false);dismiss()
                        }.help("Use the loop start or playhead as a mix cue. Keep the existing mix length.")
                    }
                }.font(.callout)
            }else{
                Text(StemScan.enabled ? "Separate this track to see and hear its six parts." : "The local StemDeck model and uv are required for separation.")
                    .frame(maxWidth:.infinity,minHeight:180)
            }
            if !StemScan.enabled && player.audio?.music==nil {Text("Six-part separation requires StemDeck and uv.").foregroundStyle(Color.orange)}
            if !player.error.isEmpty {Text(player.error).foregroundStyle(.orange)}
            Text(player.audio?.music==nil ? "Six stems use about 64 MB per minute. Separation runs locally.":"Preview only · original tempo · Mac sound output")
                .font(.caption).foregroundStyle(Color.dim)
        }.padding(22).frame(width:900,height:630).background(Color.stage).preferredColorScheme(.dark)
        .onAppear{player.load(track,at:dj.startCue(first) ?? dj.deckTime(first==dj.liveA),dj:dj)}
        .onReceive(clockTick){_ in player.tick()}
        .onDisappear{player.close()}
    }
    func seek(_ t:Double){
        player.loop=nil;player.update(position:t)
    }
    func controls(_ audio:InspectorAudio)->some View {
        HStack(spacing:12){
            Button(player.running ? "Pause":"Play"){player.toggle()}
                .buttonStyle(Pill(fill:.lime,ink:.stage)).keyboardShortcut(.space,modifiers:[])
            Text(clock(player.position)+" / "+clock(audio.duration)).monospacedDigit()
            Button("Reset mix"){player.mute=0;player.solo=0;player.update()}
            if !marks.isEmpty {
                Menu("Vocal breaks"){
                    ForEach(marks){s in Button(clock(s.start)){seek(s.start)}}
                }.frame(width:122)
            }
            Spacer()
            Picker("Zoom",selection:$player.zoom){
                ForEach([1,4,16,64],id:\.self){z in Text(z==1 ? "Full":"×"+String(z)).tag(z)}
            }.pickerStyle(.segmented).frame(width:230)
        }
    }
    func row(_ i:Int,_ audio:InspectorAudio)->some View {
        let bit=1<<i
        let color=colors[i]
        let span=audio.duration/Double(player.zoom)
        let from=player.frozenLeft ?? max(0,min(audio.duration-span,(player.loop?.lowerBound ?? player.position)-span*0.35))
        return HStack(spacing:8){
            Text(names[i]).bold().foregroundStyle(color).frame(width:60,alignment:.leading)
            Button("S"){player.solo ^= bit;player.mute &= ~bit;player.update()}
                .tint(player.solo & bit != 0 ? Color.lime:Color.gray).accessibilityLabel("Solo "+names[i])
            Button("M"){player.mute ^= bit;player.update()}
                .tint(player.mute & bit != 0 ? Color.red:Color.gray).accessibilityLabel("Mute "+names[i])
            StemLane(values:audio.peaks[i],color:color,from:from,span:span,duration:audio.duration,player:player)
                .opacity(player.mask & bit == 0 ? 0.35:1)
        }.buttonStyle(.borderedProminent).padding(.horizontal,9).frame(height:65)
            .background(Color.card,in:RoundedRectangle(cornerRadius:7))
    }
}

struct StemLane:View {
    let values:[Float]
    let color:Color
    let from,span,duration:Double
    @ObservedObject var player:InspectorSession
    @State private var anchor:Double?
    var body:some View {
        GeometryReader {geo in
            let width=max(1,geo.size.width)
            let left=anchor ?? from
            ZStack(alignment:.leading){
                Canvas {ctx,size in
                    var line=Path()
                    let count=Double(values.count)/duration
                    for i in 0..<Int(width) {
                        let j=min(values.count-1,Int((left+span*Double(i)/width)*count))
                        let k=min(values.count,max(j+1,Int((left+span*Double(i+1)/width)*count)))
                        let h=max(0.5,sqrt(Double(values[j..<k].max() ?? 0))*size.height*0.48)
                        line.move(to:CGPoint(x:Double(i),y:size.height/2-h))
                        line.addLine(to:CGPoint(x:Double(i),y:size.height/2+h))
                    }
                    ctx.stroke(line,with:.color(color),lineWidth:1)
                }
                if let r=player.loop {
                    Rectangle().fill(.orange.opacity(0.20)).overlay(Rectangle().stroke(.orange))
                        .frame(width:(r.upperBound-r.lowerBound)/span*width).offset(x:(r.lowerBound-left)/span*width)
                }
                Rectangle().fill(.white).frame(width:2).offset(x:(player.position-left)/span*width)
            }.clipped().contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).onChanged{v in
                if anchor==nil {anchor=from;player.frozenLeft=from;player.update(play:0)}
                let x=left+min(width,max(0,v.startLocation.x))*span/width
                let y=left+min(width,max(0,v.location.x))*span/width
                player.loop=abs(v.translation.width)>3 && abs(x-y)>0.05 ? min(x,y)...max(x,y):nil
                player.update(position:player.loop?.lowerBound ?? y)
            }.onEnded{_ in anchor=nil;player.frozenLeft=nil})
        }.padding(.vertical,4)
    }
}
