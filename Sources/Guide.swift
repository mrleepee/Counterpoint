import SwiftUI

extension TransitionMode {
    var hint:String {
        switch self {
        case .auto:return "Select a style at the break. Weak grids use a short fade."
        case .blend:return "Use the same transition menu beside Rehearse and inside Edit mix."
        case .bridge:return "Choose parts for me chooses layers from the vocal and drum activity at your cues."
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
            step("1","Pick a pair","Load a track and click Find best to choose a partner and a transition. Already have both tracks? Click Suggest a mix. Both buttons schedule the result. Pause first to experiment.")
            step("P","Prepare and Perform","Prepare is for building mixes: two decks, one mix card and your tracks. Fine-tune on the card swaps the track list for the finer controls, with a sentence beside each one. Perform keeps the two waveforms, one status line, one main button and a short list of what could come next. Switch at any time with ⇧⌘P. Press ? in Perform for the keyboard shortcuts. ⌘Z undoes cue, pair and hot cue changes in both views.")
            step("⌘","The live deck is locked","In Perform, clicks on the playing record’s waveform and hot cues do nothing, so a slip can’t move it. In Prepare they jump there at once. Rehearse, Retry and Go to mix are held back in both while a record plays. Hold ⌘ for one action, or open the lock at the top of Perform. It locks again after the next handoff. Orange warnings appear when a record has a minute left and nothing is scheduled. Turn on Safety fade to mix into the other deck automatically.")
            step("⇄","Flip","After B takes over, choose Swap A and B from a deck’s ⋯ menu to move it to A while it keeps playing. The other track moves to B. Turn off Auto queue to retain the original pair.")
            step("↔","Jog","Click or drag a deck overview to browse. Shift-drag for precision. Arrows move a beat, Shift a bar, Option 10 ms. Click a detail wave to target the cue instead. Show stems in the waves, in Fine-tune, draws the separated parts.")
            step("2","Set your own points","Clear mix cues in the Pairs menu holds the mix. While paused, click each large wave in either order to set OUT and IN. While a record plays, a click on its wave jumps there instead. Drag across a wave to draw its window. Option-drag slides the music. Snap to a bar or beat, or use Free. Start again in Fine-tune restores the automatic points.")
            step("✦","Effects","The row of effect buttons chooses how the playing track leaves. Press one while paused in Prepare to hear it at once. While a track plays it waits for the mix, or press Mix now. Press it again to take it off. Spinback, Tape Stop, Stutter and Riser need stems on both tracks.")
            step("3","Set the length","Choose 2, 4, 6, 8 or 16 under Mix bars. Click each wave where the mix should begin. The selected bars extend to the right. Mix end in Fine-tune lets you click where the outgoing track goes silent (OFF) and the incoming one reaches full level (FULL).")
            step("S","Stem Inspector","Pause and choose Inspect stems from the ⋯ menu on a deck. Solo or mute parts, click to seek, drag to loop, then Play. Set OUT or IN uses the selection start. The loop stays in the inspector.")
            step("♫","Vocal breaks","More → Auto-separate loaded decks analyses locally. Pick a vocal break from the suggested points in the deck’s ⋯ menu. Mix start opens the fade there. Mix end lands there.")
            step("≈","No beat lock","Draw either window or choose Mix bars to replace the three-second fade. Both windows use the outgoing track’s estimated tempo. The beats may drift, so check with Rehearse.")
            step("4","Choose your fade","Use the style menu beside Mix bars. Compare styles in Fine-tune has the same choices. Clean meets at 71% on each deck. Classic 50/50 starts the new track at half level, meets at 50% each and, when synced, swaps the bass halfway.")
            step("5","Listen and save","Turn on Loop Rehearse in Fine-tune to loop. Stop, then nudge either wave by a bar, beat or 10 ms. Save pair stores it. To play it live, click Schedule if on hold, then Go to mix in Fine-tune and Play. Mix now overrides OUT. Retry restores the pair.")
            step("6","Hot cues and eject","A numbered pad stores a position. Right-click to replace or clear it. Pairs can clear all pads on the loaded decks. Pause a deck and choose Eject from its ⋯ menu to unload it.")
            Divider()
            Text("When you want more control").font(.headline)
            step("♪","Shape the sound","Separate both tracks, then Suggest a mix again. In Fine-tune, use the Voice, Loop and Hats switches over the incoming Drums and Bass. Breakdown FX lets you combine stutters, risers and other effects.")
            step("↔","Tempo and level","Key lock keeps pitch steady. Auto gain matches the level around the handoff. Return eases back to the new track’s original tempo after FULL. Keep sync holds the beat until you release it.")
            step("A","Manual mix","Start one deck, click Mix by hand in Fine-tune, start the other and slide the crossfader. Finish selects the nearer deck. Outside Manual mix, Play A or B switches directly. Leave Auto queue off to keep both records.")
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
