import SwiftUI

extension TransitionMode {
    var hint:String {
        switch self {
        case .auto:return "Select a style at the break. Weak grids use a short fade."
        case .blend:return "Use the same transition menu beside Rehearse and inside Edit mix."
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
            step("1","Pick a pair","Load a track and click Find best to choose a partner and a transition. Already have both tracks? Use End cues and click Suggest mix. Both buttons schedule the result. Pause first to experiment.")
            step("P","Prepare and Perform","Prepare has every tool. Perform keeps the two waveforms, one status line, one main button and a short list of what could come next. Switch at any time with ⇧⌘P. Press ? in Perform for the keyboard shortcuts. ⌘Z undoes cue, pair and hot cue changes in both views.")
            step("⌘","The live deck is locked","While a record plays, clicks on its waveform and hot cues, Rehearse, Retry and Go to mix do nothing. Hold ⌘ for one action, or open the lock beside Pause. It locks again after the next handoff. Orange warnings appear when a record has a minute left and nothing is scheduled. Turn on Safety fade to mix into the other deck automatically.")
            step("⇄","Flip","After B takes over, click Flip to move it to A while it keeps playing. The other track moves to B. Turn off Auto queue to retain the original pair.")
            step("↔","Jog","Click or drag a deck overview to browse. Shift-drag for precision. Arrows move a beat, Shift a bar, Option 10 ms. Click a detail wave to target the cue instead. The waveform button shows cached stems.")
            step("2","Set your own points","Clear cues holds the mix. Click each large wave in either order to set OUT and IN. Drag across a wave to draw its window. Option-drag slides the music. Snap to a bar or beat, or use Free. Reset restores suggestions.")
            step("3","Set the length","Choose 2, 4, 6, 8 or 16 under Mix bars. Waves starts in Start cues. Click each wave where the mix should begin. The selected bars extend to the right. End cues lets you click where the outgoing track goes silent (OFF) and the incoming one reaches full level (FULL).")
            step("S","Stem Inspector","Pause and open Stems beside a deck’s key. Solo or mute parts, click to seek, drag to loop, then Play. Set OUT or IN uses the selection start. The loop stays in the inspector.")
            step("♫","Vocal breaks","Library → Auto-separate loaded decks analyses locally. Pick a vocal break in the deck cue menu. Start cues opens the fade there. End cues lands there.")
            step("≈","No beat lock","Draw either window or choose Mix bars to replace the three-second fade. Both windows use the outgoing track’s estimated tempo. The beats may drift, so check with Rehearse.")
            step("4","Choose your fade","The menu beside Edit mix also appears inside it. Clean meets at 71% on each deck. Classic 50/50 starts the new track at half level, meets at 50% each and, when synced, swaps the bass halfway.")
            step("5","Listen and save","Enable ↻ beside Rehearse to repeat. Stop, then nudge either wave by a bar, beat or 10 ms. Save stores the pair. To play it live, click Schedule if on hold, then Go to mix and Play. Mix now overrides OUT. Retry restores the pair.")
            step("6","Hot cues and eject","A numbered pad stores a position. Right-click to replace or clear it. Pairs can clear all pads on the loaded decks. Pause a deck and click ⏏ beside its key to unload it.")
            Divider()
            Text("When you want more control").font(.headline)
            step("♪","Shape the sound","Separate both tracks, then Suggest mix again. Use the Voice, Loop and Hats switches over the incoming Drums and Bass. Breakdown FX lets you combine stutters, risers and other effects.")
            step("↔","Tempo and level","Key lock keeps pitch steady. Auto gain matches the level around the handoff. Return eases back to the new track’s original tempo after FULL. Keep sync holds the beat until you release it.")
            step("A","Manual mix","Start one deck, click Manual mix, start the other and slide the crossfader. Finish selects the nearer deck. Outside Manual mix, Play A or B switches directly. Leave Auto queue off to keep both records.")
            step("B","Find a cue","Drag the overview to scrub. Shift slows it down. For private listening, set the Mac to speakers, choose separate headphones in Outputs and press Phones. Set OFF or Set FULL applies the pink playhead.")
            Divider()
            Text("Transition methods").font(.headline)
            SwiftUI.Grid(alignment:.leading,horizontalSpacing:20,verticalSpacing:7){
                ForEach(MixStyle.allCases,id:\.self){style in
                    GridRow {Text(style.rawValue).bold().foregroundStyle(Color.ice);Text(style.hint)}
                }
                ForEach([TransitionMode.bridge,.dub,.pulse,.orbit],id:\.self){mode in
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
