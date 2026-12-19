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
            ScrollView { VStack(alignment:.leading,spacing:14) {
            step("1","Pick a pair","Load a track and click Find best to choose a partner and a transition. Already have both tracks? Click Suggest mix in Anchors. Both buttons schedule the result. Pause first to experiment.")
            step("2","Choose the handoff","Click the OFF waveform where the old track should end. Click FULL where the new track should take over. Or drag the music under the white line. Use Snap or the ±1 beat buttons for precision.")
            step("3","Choose the length","Start with two bars. Four starts the mix two bars earlier, with the same landing. Grey lengths need more music before the anchors. Set bars edits the beginnings instead.")
            step("4","Listen and play","Rehearse plays through the handoff and returns. When happy, make sure Scheduled ✓ is showing, then Go to mix and Play. Retry restores the pair. Save favourites under Pairs. Mix now overrides the exit.")
            Divider()
            Text("When you want more control").font(.headline)
            step("♪","Shape the sound","Separate both tracks, then Suggest mix again. Use the Voice, Loop and Hats switches over the incoming Drums and Bass. Breakdown FX lets you combine stutters, risers and other effects.")
            step("↔","Tempo and level","Key lock keeps pitch steady. Auto gain matches the level around the handoff. Return eases back to the new track’s original tempo after FULL. Keep sync holds the beat until you release it.")
            step("A","Manual mix","Start one deck, click Manual mix, start the other and slide the crossfader. Finish selects the nearer deck. Outside Manual mix, Play A or B switches directly. Leave Auto queue off to keep both records.")
            step("B","Find a cue","Drag the overview to scrub. Shift slows it down. For private listening, set the Mac to speakers, choose separate headphones in Outputs and press Cue. Set OFF or Set FULL applies the pink playhead.")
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
            }}.frame(height:510)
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
