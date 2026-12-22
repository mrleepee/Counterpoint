import SwiftUI

struct MixerBar:View {
    @ObservedObject var dj:Studio
    @State private var routing=false
    var fader:Binding<Double> {
        Binding(get:{
            if dj.manual {return dj.crossfade}
            return dj.liveA ? dj.state.progress:1-dj.state.progress
        },set:{ value in
            dj.crossfade=value
            moveFader(value)
        })
    }
    var body:some View {
        HStack(spacing:13){
            Button {dj.flipDecks()} label:{Label("Flip",systemImage:"arrow.left.arrow.right")}
                .disabled(!dj.canFlip)
                .help("Swap A and B while keeping the same track playing. Available between mixes with both decks ready.")
            Button(dj.manual ? "Finish on "+(dj.finishLeft ? "A":"B"):"Manual mix"){dj.toggleManual()}
                .buttonStyle(Pill(fill:dj.manual ? .lime:.card,ink:dj.manual ? .stage:.white))
                .disabled(!dj.manual && (!dj.ready || dj.blocked))
                .help("Take control of both players and hold the schedule. Finish selects the nearer deck.")
            Text("A").foregroundStyle(Color.lime).bold()
            Slider(value:fader,in:0...1).tint(.lime).disabled(!dj.manual)
                .accessibilityLabel("Crossfader").help("Choose Manual mix, start both decks, then slide between A and B.")
            Text("B").foregroundStyle(Color.ice).bold()
            Toggle("Keep sync",isOn:Binding(get:{dj.lockedTempo},set:dj.setLock))
                .toggleStyle(.checkbox).tint(.lime).controlSize(.regular)
                .disabled(dj.previewing || dj.mixing || (!dj.synced && !dj.lockedTempo))
                .help("Lock both decks to the live tempo, including after FULL. Key lock preserves pitch. Keeps this pair instead of auto-queuing a third track.")
            AssistControls(dj:dj).fixedSize()
            Divider().frame(height:18)
            if let left=dj.auditionSide {
                Text((left ? "A  ":"B  ")+clock(dj.phonePosition)).foregroundStyle(.pink).monospacedDigit()
                Button(dj.manual ? "Seek deck":dj.anchoring ? (left==dj.liveA ? "Set OFF":"Set FULL"):left==dj.liveA ? "Set OUT":"Set IN"){dj.markCue()}
                    .disabled((!dj.ready && dj.draft==nil) || dj.previewing || dj.mixing)
                    .help("Stop cueing and apply the headphone position to this deck.")
            }
            Button {routing.toggle()} label:{Label("Outputs",systemImage:"headphones")}
                .popover(isPresented:$routing){OutputPanel(dj:dj)}
        }.padding(.horizontal,12).padding(.vertical,4).background(.black.opacity(0.35),in:RoundedRectangle(cornerRadius:9))
    }
}

struct OutputPanel:View {
    @ObservedObject var dj:Studio
    @State private var choices=[Speaker]()
    @State private var master=""
    func refresh(){
        master=Routes.name(dj.masterID)
        choices=Routes.outputs().filter{dj.canMonitor($0.id)}
        if !choices.contains(where:{$0.id==dj.cueDevice}) {dj.cueDevice=0}
    }
    var body:some View {
        VStack(alignment:.leading,spacing:14){
            HStack {
                Label("Master",systemImage:"speaker.wave.2.fill").font(.headline)
                Spacer()
                Button("Refresh",action:refresh)
            }
            Text(master).foregroundStyle(Color.lime)
            Text("Choose your speakers in macOS Sound. Connect headphones as a separate stereo output.").foregroundStyle(Color.dim)
            Picker("Headphones",selection:$dj.cueDevice){
                Text("Off").tag(UInt32(0))
                ForEach(choices){speaker in Text(speaker.name).tag(speaker.id)}
            }
            HStack {
                Text("Headphone level")
                Slider(value:$dj.headphoneLevel,in:0...1).tint(.pink)
                Text("\(Int(dj.headphoneLevel*100))%").monospacedDigit()
            }
            Text(choices.isEmpty ? "No separate stereo output detected. Connect one and refresh.":"Press Phones on A or B. Drag the overview to listen privately. Press Phones again to stop.")
                .fixedSize(horizontal:false,vertical:true)
        }.padding(18).frame(width:345).onAppear(perform:refresh)
    }
}
