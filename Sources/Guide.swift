import SwiftUI

extension TransitionMode {
    var hint:String {
        switch self {
        case .auto:return "Select a style at the break. Weak grids use a short fade."
        case .blend:return "Start clean. Edit mix offers more styles and longer overlaps."
        case .bridge:return "Auto stems chooses layers from the vocal and drum activity at your cues."
        case .dub:return "Repeat one beat of the outgoing vocal with the hats."
        case .pulse:return "Keep outgoing high percussion without singing."
        case .orbit:return "Let the outgoing vocal continue without looping."
        }
    }
}

struct QuickGuide:View {
    @Environment(\.dismiss) private var dismiss
    var body:some View {
        VStack(alignment:.leading,spacing:14){
            HStack {
                Image(systemName:"waveform").foregroundStyle(Color.lime)
                Text("Your first mix").font(.title.bold())
                Spacer()
                Button("Done"){dismiss()}.keyboardShortcut(.cancelAction)
            }
            step("1","Choose the records","Drop onto either deck. While playing, only the idle deck accepts a replacement. Both lock during a mix.")
            step("•","Read the music","Click a coloured section to seek on the live deck or set IN on the idle deck. Option-click for OUT. Pink shows voice, mint shows bass. The countdown follows phrases within sections. Smart OUT and Smart IN suggest cues without changing your pads.")
            step("2","Mark the handoff","Zoom the scrolling waveforms with − and +. Reset shows six bars each side. Click the small overview to seek on the active deck or set IN on the idle deck. Auto stems opens the layer switches. Keep the outgoing voice or hats and bring in drums or bass.")
            step("FX","Build a breakdown","Separate both tracks. Open Breakdown FX and combine effects. Length counts back from FULL in beats. Apply, Preview, then save the pair. Auto and Blend clear the rack.")
            step("3","Hear it first","Pause and open Edit mix. Drag the orange bands, choose a style and intensity, then compare clips. Apply keeps the last choice. Save in Pairs. Separate stems for Vocal Carry.")
            step("4","Play the set","Set bars lets you click OUT or IN and drag for 2, 4, 6 or 8 bars. Align phrases matches phrase starts. Scheduled plays the mix at OUT. Click it to hold. Mix now overrides OUT. The old deck waits for a manual return. Auto queue replaces it with another track instead.")
            step("5","Build a mashup","Pause, open Mashup and select two to five tracks. Build, audition the layers and export. First-time separation can take minutes.")
            Divider()
            Text("Transition methods").font(.headline)
            SwiftUI.Grid(alignment:.leading,horizontalSpacing:20,verticalSpacing:7){
                ForEach(TransitionMode.allCases,id:\.self){mode in
                    GridRow {
                        Text(mode.label).bold().foregroundStyle(Color.ice)
                        Text(mode.hint)
                    }
                }
            }
            Text("Export a transition or set as M4A (AAC or Apple Lossless) or WAV. Recordings need steady timing for bridges.").font(.caption).foregroundStyle(Color.dim)
        }.padding(20).frame(width:665).background(Color.stage).preferredColorScheme(.dark)
    }
    func step(_ n:String,_ title:String,_ body:String)->some View {
        HStack(alignment:.top,spacing:12) {
            Text(n).bold().frame(width:24,height:24).background(Color.lime,in:Circle()).foregroundStyle(Color.stage)
            VStack(alignment:.leading,spacing:3){
                Text(title).font(.headline)
                Text(body).foregroundStyle(.white.opacity(0.78)).fixedSize(horizontal:false,vertical:true)
            }
        }
    }
}
