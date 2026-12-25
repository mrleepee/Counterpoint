import SwiftUI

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
