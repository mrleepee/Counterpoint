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
            step("1","Pick the live deck","Load both decks. Play A or Play B switches directly to that deck at IN. Use Rehearse to test a mix, or Retry to return after a real handoff. Leave Auto queue off to keep both records.")
            step("•","Volume and pitch","VOL sets the deck level. PITCH changes tempo and key together. Click a value to reset. Auto Sync matches the incoming deck during the overlap. Keep sync holds the live BPM after FULL and keeps the previous deck running silently. Free Fade has no beat lock.")
            step("A","Manual mix","Start the live deck, click Manual mix, then start the other deck. Slide from A to B or back. Finish on A or B selects the nearer deck and leaves the schedule on hold.")
            step("♪","Listen privately","Set speakers as the Mac output. Open Outputs and choose separate headphones. Cue starts a private player before the faders. The pink line shows your position. Press Cue again to stop.")
            step("↔","Find the break","Drag a track overview. Hold Shift for finer moves. Cue on moves only the headphones. Apply with Set IN, Set OUT or Seek deck. Cue off scrubs playback or sets the waiting IN on release. Scrubbing the live deck holds the schedule.")
            step("2","Mark the handoff","Zoom the scrolling waveforms with − and +. Reset shows six bars each side. Click the small overview to seek on the active deck or set IN on the idle deck. Auto stems opens the layer switches. Keep the outgoing voice or hats and bring in drums or bass.")
            step("FX","Build a breakdown","Separate both tracks. Open Breakdown FX and combine effects. Length counts back from FULL in beats. Apply, Preview, then save the pair. Auto and Blend clear the rack.")
            step("3","Rehearse","Rehearse pauses playback, plays the approach, transition and landing, then returns to your position. Adjust OUT or IN and repeat. Edit mix offers a closer view. Save the settings under Pairs.")
            step("4","Play the mix","Use Set bars to place OUT and IN. Choose 2, 4, 6 or 8 bars. Align phrases suggests cues. Choose Schedule, Go to mix and Play for a real handoff. Mix now overrides OUT.")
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
