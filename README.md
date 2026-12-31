# Counterpoint 0.27.0 for Mac

Two scrolling decks, stem effects, automatic mashups and interactive phrase maps. Requires Apple Silicon and macOS 14 or later. The app is ad hoc signed for development and has no Apple notarisation.

[Technical description, verification and product roadmap](Docs/Counterpoint-Technical-Description.md)

## Prepare and Perform

Choose **Prepare** or **Perform** at the top of the window, or press **⇧⌘P**. Prepare is for building mixes and pairs. Perform keeps only what a live set needs, and switching never touches playback.

Prepare follows the order of the job. Load two decks, set the bars and the style on the mix card, press **Rehearse**, then **Save pair**. The rest is here. **Mix now** and the live deck lock are in Perform:

| Place | What it holds |
| --- | --- |
| **Suggest a mix**, on the mix card | Leaves A inside a break and lands B on its full beat, never with two vocals at once. Click it again to leave from a different break. If no clean place exists, a two-bar effect covers the change. Tracks without stems are separated first. |
| **Fine-tune → Mix points** | What a click on a wave sets, snapping, Line up phrases and Start again |
| **Fine-tune → Stems and effects** | Stems in the waves, Separate stems, the parts to keep and bring in, Breakdown FX and Compare styles |
| **Fine-tune → Tempo and level** | Volume, tempo, Keep sync, Key lock, Auto gain and the return to the original tempo |
| **Fine-tune → Practise** | Go to the mix, Loop Rehearse, Mix by hand, Retry, Auto queue and ratings |
| **⋯** on each deck | Suggested OUT and IN points, Inspect stems, Swap A and B and Eject |
| **More**, at the top right | Mashup, Separate stems, Export, Build a set, Show waves, library settings and the Quick guide |

In Perform:

- One line says what is happening, such as "Mixing in 12 bars" or, in orange, "Nothing scheduled, 1:40 left".
- One main button changes with it: **Play**, **Schedule**, **Mix now** and **Take over**. **Return** presses it. **Esc** cancels the schedule, or goes back to the old record during a mix.
- Both waveforms share one clock. When a mix is scheduled, the orange windows line up and reach the white line together.
- **Take over** hands a running mix to the crossfader with both records in time. **Finish** keeps the nearer deck.
- **What could come next** lists unplayed records in rank order. **Load** puts one on the free deck without scheduling it.

Press **?** in Perform for the keyboard shortcuts. **⌘Z** undoes changes to cues, pairs, hot cues and the loaded next record, in both views.

## Safe on stage

In **Prepare**, click anywhere on the playing deck to jump there: its overview, its section strip, its large waveform or a hot cue. A scheduled mix stays scheduled if you land before it starts, and goes on hold if you jump past it. To set the mix start on a playing deck, drag across its large waveform, or jump there and press **Set OUT here**.

In **Perform** the playing deck is locked, so those clicks do nothing. **Rehearse**, **Retry** and **Go to mix** are held back in both views while a deck plays. Hold **⌘** for one action, or open the lock at the top of Perform. It locks again at the next handoff. **Pause** and **Mix now** always work, and **Manual mix** ignores the lock.

An orange warning appears when a record has a minute left and nothing is scheduled. It turns solid at 30 seconds and offers **Mix now**. Turn on **Safety fade** to mix into the other deck just before the record ends. If that deck is empty, Counterpoint uses the best unplayed match. Safety fade is off until you choose it.

Choosing an energy direction reorders the list and leaves the cued record alone. If a drive is unplugged its tracks move to **Offline** with their cues, ratings and pairs, and return when it does. If the sound output changes, playback restarts on the new one.

## Effects

The row of effect buttons is always on screen, under the mix card in **Prepare** and under the waveforms in **Perform**. One press chooses how the playing track leaves the mix. Press the lit button again, or **No effect**, to take it off.

- **Echo Out**, **Wash**, **Sweep**, **Drop** and **Roll** work on any two tracks that share a steady beat.
- **Spinback**, **Tape Stop**, **Stutter** and **Riser** need stems on both tracks.

In Prepare, with playback paused, you hear the mix with that effect straight away, and you can keep pressing to compare. While a track plays, the effect waits for the mix. **Mix now** uses it from the next bar. A dimmed button tells you why when you press it. **Fine-tune → Stems and effects** still has lengths, intensity and stacked effects.

## Flip decks

Click **⋯ → Swap A and B** once both decks are ready. If B has taken over, it keeps playing on A and the other record moves to B. Turn off **Auto queue** before the mix to keep the original two records. Flip is unavailable during rehearsal, a handoff or manual mixing. Use **Retry** to go back and practise a previous transition.

## Scrub first, then set the mix

Waves defaults to **Mix start** on launch and after **Find best** or **Suggest a mix**. Each click sets the beginning of the selected bars on that track, using Snap. On a playing deck a click jumps there instead, so drag to set the bars. The window extends right. Choose **Fine-tune → Mix points → Mix end** to place the end instead.

Click or drag a top waveform to browse. Shift-drag for one-tenth movement. The deck time and Waves centre follow the pointer. Browsing the live deck seeks it. Its mix stays scheduled unless you pass OUT. Browsing the waiting deck leaves the prepared entry alone. Direct Play uses the browsed time. **Go to mix** or **Rehearse** returns to the prepared points.

With a deck overview selected, use **← / →** for a beat, **Shift + arrows** for a bar or **Option + arrows** for 10 ms. Press **Return** in Mix start or Mix end to set that exact point. On a detail wave, click or drag to set a cue or window. The same arrows then nudge the cue. Click the top waveform again to browse. **Fine-tune → Stems and effects → Show stems in the waves** shows three or six cached parts. Use **⋯ → Inspect stems** on the deck to create missing parts.

## Stem Inspector

Pause and choose **Inspect stems** from the **⋯** menu on a deck. Existing three-part audio opens immediately. Choose **Add piano, guitar & other** for six lanes or **Separate six stems** for an unanalysed track. Allow about 64 MB/minute for the full cache. Listen through the Mac default output. Combine **S** solos, use **M** to mute, or reset the mix. Click a lane to seek, drag to loop and press **Play**. **Set OUT** or **Set IN** copies only the start to your mix. The inspector does not change the live stem routing or save the loop.

## Hear the vocal at the handoff

The deck BPMs show the mix clock during synced rehearsal and overlap. After FULL the incoming BPM follows tempo return. Hover for the original tempo. Manual timing leaves the decks independent.

Enable **More → Auto-separate loaded decks** to analyse missing stems locally after loading a pair. This is opt-in because it uses the local StemDeck model and around 32 MB per minute of audio. **No stems** means vocal activity is unknown. A vocal break needs a strong vocal over reduced bass. **⋯ → Suggested OUT points** and **Suggested IN points** list these without changing hot cues. Choose **Mix start** to begin the fade there or **Mix end** to land there. **Suggest a mix** only leaves inside a break and rejects any place where both tracks sing. If a mix set by hand has both singing, the mix card says so in orange.

## Fine-tune by ear

Turn on **Fine-tune → Practise → Loop Rehearse** to loop the approach (up to four seconds), transition and landing (up to six seconds). **Stop** returns to the original position, paused. Repeat stays selected for subsequent rehearsals in this session. It never loops live playback.

In **Mix start** or **Mix end**, choose **1 bar**, **1 beat** or **10 ms** on each wave. Stop rehearsal and use the arrows to shift that window earlier or later, independently of Snap. Listen again and **Save** the pair. Beat and bar nudges use that recording’s estimated tempo.

## Try a two-bar mix

1. Pause and load two records. For a suggestion, use **Suggest a mix**. **Find best** also chooses a new partner.
2. To place both points yourself, choose **Pairs → Clear mix cues**. Click each large waveform in either order. **OUT** is the first beat of the outgoing fade and **IN** is the first beat heard from the incoming record. Click an overview to reach a distant part of a track. Drag across either large wave to highlight the bars. Option-drag slides the music under the white line. Use **Snap → Free** for exact times or snap to the nearest phrase, bar or beat.
3. Under **Mix bars**, choose **2**. In **Mix start**, OUT and IN stay put. In **Mix end**, click where the old track falls silent (**OFF**) and the new track takes over (**FULL**). Changing length keeps those landings fixed where possible. If the track starts too late for that, the start points stay fixed and the ends move.
4. Choose **Classic 50/50** in the style menu on the mix card. It starts the incoming fader at half level after a 5 ms click guard, then holds it there until the midpoint. Both reach 50% halfway. The old fader ends at zero and the new one at 100%. These are fader levels before trim, EQ and limiting. **Clean** uses equal power and meets at about 71% each. Both swap the bass around halfway when synced.
5. **Rehearse** returns to your original position. **Save pair** updates this direction of the pair in **Pairs**. **Fine-tune → Start again** restores suggested points and length while keeping the style. Clear and Start again leave the transition on hold. To perform it, press **Schedule**, **Go to mix**, then **Play**. **Retry** restores the previous mix.

**Pairs → Clear mix cues** leaves the saved pair and numbered hot cues intact. Right-click a pad to clear only that one or use **Pairs → Clear all hot cues on loaded decks** and confirm. **Phones** is private listening. **⋯ → Eject** unloads that deck, leaving your library intact. Pause the deck and finish any active mix first.

### Draw both mix windows

In either cue mode, drag across the large waveform of the outgoing deck. Drag across the other waveform to choose the incoming section. Each drag sets that track’s start and the shared length. Draw the same width on both or click a bar button to resize. The orange edges show the selected audio. Use the small overview to reach another part of the track. **Pairs → Clear mix cues** lets you start from the current playhead with the mix on hold.

If a track has variable timing, a weak grid or too large a tempo difference, automatic sync stays off. Counterpoint initially suggests a three-second fade. Drawing or clicking **Mix bars** measures both windows from the outgoing track’s estimated BPM. The incoming track plays without beat matching and may drift. **Clean** and **Classic 50/50** remain available as fader-only transitions. Use **Rehearse** to check the result.

**What Find best listens for.** Among up to eight compatible unplayed candidates in the active crate it looks for places that keep the mixing rules: leave inside a break where the bass is out, never two vocals, start and finish on a phrase, one bassline, and an arrival with drums and bass playing. It then prefers drop for drop, the second half of the outgoing track, moving drums, eight bars, fitting keys and a singer who finishes. **Stay close** is an energy preference in the initial ranking. The handoff and FX decisions use explicit musical rules. Stem separation uses the local model. A clean place gets a clean fade with a bass swap. Only when there is none does an echo or spinback take the outgoing track out over two bars. Tracks with stems are considered first, because nobody can tell where a track sings without them.

**Playback assists.** Key lock preserves pitch during tempo changes. Auto gain measures six seconds before OUT and after FULL, skips quiet blocks and adjusts the new deck by up to 4 dB per transition, bounded to about 6 dB overall. The user faders stay independent. Return starts at the matched speed and eases back to native tempo over 2, 4, 6, 8 or 16 bars. Auto uses 2 bars up to 1%, 4 up to 3%, 8 up to 5%, otherwise 16. Off switches directly to the incoming deck setting. Keep sync postpones the return. Select **Return to original tempo now** to start it yourself.

**Exports.** Transition excerpts and 20-second exports use a separate copy of the playback engine with the selected deck levels, speed, sync and assists. Long overlaps get a centred extract. The editor’s level-matched style previews and the multi-track set builder still use their own reference levels and timing.

## Mix by hand

1. Set the Mac’s sound output to the built-in speakers or external speakers. In **Outputs**, select separate stereo headphones. Use **Refresh** after connecting a device. Counterpoint excludes the default and active master devices. A missing device or a detected route conflict stops the cue. Avoid aggregate or mirrored devices that share physical speakers.
2. Load two tracks. Start **Play A**, then press **Phones** on B. The pink playhead and the zoomed waveform follow your headphones. The cue has its own level, independent of deck volume and crossfader. Only one private player runs at a time.
3. Drag the overview to scan the track. Hold **Shift** before dragging for one-tenth speed. With Phones on, the headphones move independently. **Set FULL** or **Set OFF** in Mix end, or **Set IN** or **Set OUT** in Mix start, applies that position to the scheduled mix. Press **Phones** again to discard the audition. Without Phones, dragging seeks a playing deck and holds its schedule, or browses the waiting deck without editing its cues.
4. Turn on **Keep sync** for a compatible pair. Click **Manual mix**, start **Play B**, then slide the equal-power crossfader towards B. Both Play buttons now work independently. Click **Finish on B** at the B end to go back to scheduled controls. Finishing partway selects the nearer side. In Manual mix, **Seek deck** applies a private cue to that player immediately. Watch its fader first.
5. Keep sync holds the live BPM through a manual or scheduled handoff, even with Auto queue on. Reopen Manual mix to fade back while both tracks are running. The silent track follows until it ends, you replace it or you release sync. The beat lock uses the analysed grid, so drifting recordings may need adjustment. Release Keep sync to begin tempo return.

A transition export renders the scheduled mix. It does not record crossfader movements or the headphone output. The in-app **Quick guide** also covers this workflow.

## Practise without losing your mix

- **Rehearse** pauses playback and plays up to four seconds before OUT, the entire transition and up to six seconds after FULL. It leaves the original position, direction and cues in place. Change a bar and press Rehearse again.
- **Schedule → Go to mix → Play** performs the handoff. **Mix now** overrides OUT. After a handoff, **Retry A → B** (or **Retry B → A**) pauses and restores the last pair four seconds before its actual exit, including the method, stems and breakdown settings. Retry keeps one mix in memory. Use **Pairs** for longer-term storage.
- **Play A / Play B** takes the idle deck directly at IN and parks the previous record on hold. The live deck’s button pauses or resumes it. Both deck assignments lock during the overlap. Leave Auto queue off to keep the same records.
- **Auto Sync** displays the direction and target BPM during a planned overlap. It stretches the incoming recording to the outgoing beat grid. **Free Fade** means the grid or tempo does not support a locked mix. With Keep sync off, Return determines how fast the new track reaches its own tempo.
- **VOL** and **TEMPO** apply to each physical deck. Click a percentage to reset. Disable Key lock for **PITCH**, which changes speed and key together (±8%). Saving a pair includes the deck settings and playback assists.

## Stack breakdown effects

Search by folder name in **Solco** to include newly catalogued recordings even before their playlist updates. **Import visible** reuses the existing crate group when the folder maps to a single group. Counterpoint never changes the Solco database.

Use two steady records with compatible tempos and **Separate stems**. Open **Breakdown FX** in **Fine-tune** or inside **Edit mix**. Each preset replaces the selection. Add or remove individual effects with the checkboxes, then choose duration in beats, intensity and routing. Each effect can appear once. Press **Apply FX** before the mix starts. Applying from Auto or Blend switches to Stems. Returning to Auto or Blend clears the rack.

| Preset | Stack |
| --- | --- |
| Vocal rush | Stutter over 16 beats, Riser over the final 8 and a half-beat Fake Drop |
| Spin out | Snare Build over 8 beats, then Spinback over the last 3 |
| Big room | Echo Freeze, Reverb Bloom and Riser over the last 8 beats |
| Power down | Tape Stop over the final 2 beats and a half-beat Fake Drop |

All layers end at FULL. Long effects are limited to the available overlap. Vocal uses a beat close to OUT or within the preceding two bars. Drums and Record sample the outgoing deck. Riser, Snare Build and Fake Drop let you select which audio to duck. Fake Drop on Mix at 100% cuts both decks and all effect tails. The final 10 ms ease back to the incoming recording. A missing vocal skips the affected vocal lanes.

Use **Rehearse**, then **Pairs → Save current pair** to recall the settings. **More → Export 20 s comparison** includes the stack. For a regression test with the House Party recordings and prepared stems, run `./build.sh breakdown build "At Night" "Big Fun" 4 verify`. Replace `verify` with `0,1,2,3` to print four comparisons for the presets in the table.

## Set up a live transition

1. Click **Scheduled ✓** to hold the incoming deck while you edit. Choose the length and click **Choose parts for me** after separating both tracks.
2. In Mix start, **Line up phrases** moves both cues to compatible phrase starts near your selection. Listen for a bass break on the outgoing track and a strong rhythm on the incoming one.
3. For manual adjustments, use **Mix start** on the large waveforms. Click a point on either waveform to place OUT or IN using the selected snap. Drag in either direction to draw a span. It rounds to the nearest 2, 4, 6, 8 or 16 bars. Use **Playhead** to move playback.
4. Keep **Voice** for natural singing, **Loop** for a repeated fragment and **Hats** for high percussion. Choose incoming **Drums**, **Bass** or both. The full incoming track returns by FULL. Change the settings before the overlap begins.
5. Press **Rehearse**, then arm with **Schedule**. **Scheduled ✓** means playback will trigger the transition at OUT. Click it again to cancel. If OUT has passed, choose a later bar.

With the original House Party crate and prepared stems, run `bash Tests/walkthrough.sh` after building to exercise scheduling and capture the walkthrough and FX panel offscreen. Run `swift Tools/GuidePDF.swift --practice` for the illustrated 0.12 rehearsal guide under build.

## Read the arrangement

Hover over the coloured strip to read section times. Click a section to browse to its start. The **⋯** menu on each deck offers suggested landmarks separately from saved hot cues. The orange marks show the resulting transition, limited by available audio.

The pink line shows vocal activity and the mint line shows bass. Without stems, only a low-frequency estimate is shown. Counts are bars left in the current phrase. An arrow appears when the next phrase changes section. The ≈ symbol flags less reliable beat grids. Labels are estimates based on changes in bass, drums, energy and voice, with an eight-bar timing prior.

## Keep both decks loaded

A stays on the left and B on the right. The top scrolling waveform belongs to A and the bottom one to B. Drop a title or Finder file onto either deck when stopped, or onto the idle deck while playing. Both decks lock during the transition. The coloured deck badge and Playing indicator tell you which is live.

**Mix bars** changes the overlap for both synced and manually timed mixes. Choose 2, 4, 6, 8 or 16. The magnifiers only change how much audio you see.

**Mix now** starts a handoff during playback. The outgoing deck stays loaded and waits for a manual return. Its new IN cue is near the point it left when there is room, otherwise Counterpoint finds a usable entry. Click its waveform or a hot cue to choose another entry. Drop a new record there to replace it. Enable **Auto queue** to let Counterpoint choose another record after a handoff.

## Hear a two-record transition

1. Load A and cue B. Choose **Auto** for an automatic suggestion or **Clean** to start with a clean bass exchange. Use **Pairs → Use two-bar mix** if a saved pair has a longer overlap. Choose **Go to mix** to move close to the break.
2. The two small waveforms are full-track overviews. Only the larger Waves view displays the mix windows. In Seek, the white centre lines mark the playhead and the next cue. In Mix end they mark OFF and FULL. At 12 bars, each side spans six bars at that record’s tempo. Use the magnifiers or bar menu for 1, 2, 4, 8, 12, 16, 24 or 32 bars. Counterpoint remembers the zoom. Use **Playhead** to move playback or **Mix start** to place OUT and IN. Orange shading marks the handoff. Turn off **More → Show waves** to expand the library.
3. Pause and choose **Edit mix**. Use the same style menu as the main window. Adjust intensity for effects. The local planner uses activity around the selected cues. It estimates the end of a phrase from energy. It cannot identify lyrics. For synced fades of up to eight bars, **Compare** ranks Clean, Classic 50/50 and one of Vocal Carry, Sweep or Echo Out by level continuity, excess bass and peaks. It gives a small preference to styles repeatedly applied in similar situations. It leaves the current selection untouched until you choose. **Compare** plays level-matched excerpts, usually 20 seconds centred on the transition. Click a different button to hear the same window and select that style. A short source can limit the available time. For overlaps longer than 20 seconds use **Preview** to hear the entire mix.
4. Stop the preview and click **Apply** to keep your choice or **Cancel** to revert. **Pairs → Save current pair** remembers the style, target, intensity and cues. **More → Export 20 s comparison** creates an AAC M4A. The longer transition and set exports are still available.

| Style | Action |
| --- | --- |
| Clean | Equal-power fade with a bass exchange. |
| Classic 50/50 | Half-level incoming fader through the first half, bass exchange, then full level by the end. |
| Echo Out | Catch an active fragment and repeat at half-beat intervals. |
| Wash | Send a filtered signal to a stereo reverb while reducing the dry level. |
| Sweep | High-pass A and gradually open a low-pass filter on B. |
| Vocal Carry | Put B’s rhythm under A’s separated vocal. Requires vocal audio at OUT. |
| Drop | Create a gap and switch to B on the last bar of the overlap. |
| Roll | Repeat a drum fragment at half- and quarter-beat intervals. |

For **Echo Out** and **Wash**, click the stem name to choose Auto, Vocal, Drums or Music. Music is the remainder after subtracting drums, bass and singing. Choose a part that is audible at OUT. Without separated audio, those effects and Roll use a filtered version of A and Vocal Carry is unavailable. Use **Separate stems** to prepare audio. The live handoff uses the same prepared mix as the editor. If a seek skips the prepared exit, the mixer can fall back to a clean blend. Unsteady grids use a short clean fade.

Auto can favour a style chosen explicitly at least three times in the last five manual choices for a similar passage, provided it was also the last choice. Busy incoming vocals and uncertain timing keep a clean fallback. **More → Reset learned preferences** clears this local history and the track ratings.

For the comparison test run `./build.sh review /path/to/output "/path/to/Shakedown - At Night.m4a" "/path/to/Inner City - Big Fun (Full Intention remix).m4a"` with the original House Party tracks, prepared stems and an existing empty destination. It tests the specific vocal break, distinct styles, stem routing, preview and live handoff. The source archive includes no recordings or stem audio.

## Build a mashup

Pause the decks and choose **More → Build a mashup**. Select two to five local recordings, including tracks in a Solco playlist. A small current crate starts selected. Use **Clear**, **Use decks**, or choose a source and click **Select all** to replace the selection. The two decks and their cue positions remain in place.

Click **Build mashup**. The first run separates any missing stems with the local StemDeck installation. Allow several minutes per recording. Cancel stops preparation. Subsequent builds reuse completed separation files. A read-only Solco selection does not have to be added to the crate first.

Counterpoint scans for eight-bar phrases, comparing stem energy, rhythmic consistency, phrase boundaries, vocal activity and pitch profiles. It tries assignments across the selected recordings and uses at least one layer from each. The source separator supplies drums, bass and vocals. Hi-hats are the high frequencies from drums, music is the remaining accompaniment and an instrumental selection can use midrange percussion in place of singing. These labels describe estimates. Bleed or a poor beat grid can affect the result.

The arranger uses a common tempo near the median, preserves pitch for tonal parts and builds six eight-bar sections. It expects steady 4/4, at least eight bars of usable material per track and no more than 15% stretch. It reports when a combination lacks suitable phrases.

* Click **All in** to jump to the full stack. Click **Play** to listen. The playhead slider seeks anywhere.
* **M** mutes a layer and **S** isolates one. **All layers** clears both. The labels show each main source cue. Some sections use a second phrase from the same source.
* **New take** tries other assignments and an alternate arrangement. **Change tracks** returns to the selection.
* **Export mashup** prints the audible layers, including any solo or mute choices, in AAC, Apple Lossless or WAV. Export before closing the sheet. The mix is held in memory.

Solco playlist membership and compatible grid anchors are queried read-only. Unknown grid versions fall back to local timing. To test a prepared local selection, run \`./build.sh mashup /path/to/output /path/to/tracks/*.m4a\` with two to five tracks whose separation files are already cached. The output folder must exist.

## Quick start

Open **Help → Counterpoint Quick Guide** or choose **More → Quick guide**.

1. Drag one library title or a local audio file to **A**, then a different one to **B**. **Cue** on a row works too. Drop a folder or playlist on the library area to import it. The Solco view is read-only.
2. Select **Bridge** for an automatic stem selection. Choose **Hook**, **Hats** or **Phrase** to control what remains of the outgoing record. Use **Separate stems** if the app reports a filtered fade.
3. Inside **Edit mix**, **Preview** plays exactly the selected number of bars for a bridge. Clean and Auto retain the longer preview for context. **Go to mix** moves the transport to a four-second lead-in.
4. The white line marks your position. The dark section has passed. Use **Playhead** to move playback. In **Mix start**, click A to set **OUT** and click B to set **IN**. The orange spans run to **OFF** when A fades out and **FULL** when B takes over. The two spans now run together. The arrows nudge by a bar, or a second for a free fade.
5. Choose **Pairs → Save current pair** to keep the tracks, cue times and method. Recall them while paused. Saving again updates that ordered pair. The app reconstructs the audio using the local recordings. **Reset cue points** restores automatic timing. **More → Export transition excerpt** writes a bridge or blend with up to 32 seconds before and 46 seconds after.
6. Press **Play** to follow the plan. During playback right-click a candidate and choose **Bridge to this track** to prepare a transition on an upcoming bar at least five seconds ahead. **Mix now** overrides the planned OUT. Weak grids and very short tracks can use a short fade instead.
7. **More** hides the scrolling waveforms and contains history, preference and crate controls. **More → Build a set** uses the selected pair to begin a playlist and chooses its timing from the requested bar count. Edits stay with the starting pair if the tracks remain adjacent in that order with the same method.

## Five prepared bridges

Counterpoint builds a two-bar stem mix for up to five eligible unplayed tracks in the background, in rank order. It starts as soon as A loads, including when paused. The track list marks these **Stem mix · ready**. Cueing one loads it without a wait. Press Rehearse to hear it. Mix now recomposes at an upcoming bar if you want to leave early.

Changing A invalidates previous results. Adjusting the active crate or energy direction refreshes the shortlist. There can be fewer than five matches when tracks are short, already played or have inconsistent timing. The cache uses RAM, especially for 96 kHz recordings. Turn **More → Pre-build mixes for the top five** off to release the unselected tracks.

## Hot cues and visual editing

Each recording has eight pads. An empty pad on A remembers the current playhead. On B it remembers the entry cue. Press a coloured pad to jump on A or set B’s entry. Right-click a pad to replace or clear it. Cue flags appear on the waveforms and the positions persist with the local library.

Pause and open **Edit mix**. Drag on either waveform or use the arrows. The orange areas show the overlap with each source and the shared timeline shows the handoff. For a bridge, choose 2, 4, 6, 8 or 16 bars total. A conventional synced blend offers 2, 4, 6, 8 and 16 bars if both tracks have room. Weak grids use a three-second fade. Press **Preview** to check the result, then **Apply** or **Cancel**. Use **Pairs → Save current pair** to recall the edit in another session.

## M4A and recording formats

Add local AAC or Apple Lossless M4A recordings directly from Finder. The input tests cover 48 kHz AAC and MP3, 96 kHz 24-bit ALAC and 96 kHz float WAV. The mixer and all exports run at 48 kHz. A 96 kHz recording is resampled for the mix. Your originals remain untouched.

Transition and set exports offer M4A AAC targeting 256 kbps, M4A Apple Lossless at 24-bit, and 16-bit WAV. AAC bitrate varies with the signal. M4A encoding streams floating-point stereo samples directly to the installed FFmpeg executable. Both the Homebrew and existing StemDeck locations are supported. WAV export works independently of FFmpeg.

## Finding the next recording

Choose a crate, choose the energy direction and press **Find best**. Ranking uses tempo, confidence, spectral content, harmony and relative energy. Thumb ratings train a small local kernel regression on the last 160 ratings. Text search and sorting only affect the display. **Auto queue** is off by default. Turning it on prepares an unplayed track after each handoff. The app remembers the last prepared pair and method. Reopening starts paused at the beginning.

**Auto** and **Clean** prefer a two-bar handoff. With stem analysis, the planner looks for singing over a bass withdrawal and starts the next record on a drum-led phrase with little vocal overlap. Otherwise it uses the low-band and onset estimates. Older saved pairs keep their edits. Choose **Pairs → Use two-bar mix** to try current timing without overwriting a saved pair. It time-stretches the incoming intro and swaps bass across an equal-power crossfade. The fallback for a weak grid, highly variable tempo or large stretch is a short fade. **Bridge** requests a stem transition whenever both grids are suitable. The analysis assumes 4/4. Free-tempo recordings, downbeats and section labels need checking by ear.

## Inside the bridge

The outgoing track sets the beat duration. The incoming recording and its drums and bass share one pitch-preserving time stretch. The outgoing bass drops at the start. High frequencies from the separated drums approximate hats. Hook repeats a beat of singing from the exit or the preceding two bars with progressively shorter replies. Hats skips the vocal. Phrase plays it through naturally. The full incoming record opens up before the end. No synthesised instruments, retuning or inserted middle section are used.

Hook falls back to Hats if no clear vocal is detected. With either stem file missing the app uses a filtered fade. The old Dub, Pulse and Orbit identifiers load as Hook, Hats and Phrase. Legacy three-bar settings use two bars. The Night Dive excerpt below documents a historical render.

## Night Dive

The separate MP3 has embedded chapters. This is a curated order with three composed bridges and two conventional blends. Track marks indicate the start of solo playback after each transition.

```text
00:00.00  Deecross — Rock It (Extended Mix)
02:40.00  Pulse bridge · 120.0 → 125.0 BPM
03:11.36  Dj Nejtrino, Anza — Das Boot (Radio Edit)
05:13.76  8 bars · Midnight Sky (Extended Mix)
05:29.12  Genry M — Midnight Sky (Extended Mix)
07:31.03  Orbit bridge · 126.0 → 124.0 BPM
08:01.75  Steve Levi — Game Over (Extended Mix)
10:13.36  Dub bridge · 124.0 → 124.0 BPM
10:44.33  Alessa Khin — Dori Me (Radio Edit)
12:17.23  8 bars · Better Off Alone (Radio Edit)
12:32.72  Airsand, TuraniQa — Better Off Alone (Radio Edit)
14:36.59  End
```

## Local files and optional separation

The library and ratings live at `~/Library/Application Support/Counterpoint/Crate-v2.json`. Counterpoint reads older v1 data on first use. It copies the crate to `Backups` beside it before the first change each day and keeps 14 copies. A crate that cannot be opened is set aside, never replaced. It holds decoded decks in RAM. Supported inputs include MP3, WAV, AIFF, FLAC and unprotected M4A with one or two channels, 10 seconds to 15 minutes, at most 60 million frames per channel. A Homebrew FFmpeg installation handles certain native read failures including these house MP3s. Temporary PCM is discarded after decoding.

**Separate stems** uses the existing local StemDeck runtime, FFmpeg, verified six-source Demucs checkpoint and Homebrew uv in offline mode. It runs on the graphics chip and separates every section twice, because that chip can return wrong audio while other work shares it. A section whose passes do not agree is separated on the processor. **More → Go easy on the Mac while separating stems** is on by default. It rests between passes so the Mac stays usable. Turn it off to finish sooner. A change applies from the next track. The app stores the drum, bass and vocal audio plus activity profiles in `~/Library/Caches/Counterpoint/Parts` by SHA-256. Allow about 32 MB per minute of music. Re-cue if the analysis finished during playback. With no stems the composer uses full-track fades and its own instruments.

The local development build includes prepared audio for the House Party recordings. The distribution ZIP includes only compact activity profiles. It omits recordings, separated audio, the model and runtime. On another Mac, use the same source files and run separation to reproduce the detailed stem edits.

## Build and test

Use a Swift 6.2 Xcode toolchain. Run from the source directory. The bridge test exercises the mixer entirely in memory, including pause, resume and the exact handoff. Providing more than two recordings also creates set.wav next to the excerpt. Choose a dedicated output folder.

```bash
./build.sh
DISTRIBUTION=1 ./build.sh
./build.sh check /path/to/a.mp3 /path/to/b.mp3
./build.sh test /path/to/a.mp3 /path/to/b.mp3
./build.sh transport /path/to/a.mp3 /path/to/b.mp3
./build.sh formats build
Tests/session06.sh /path/to/120bpm.mp3 /path/to/compatible-tracks/*.mp3
./build.sh bridges build/pair.wav /path/to/a.mp3 /path/to/b.mp3
```

To prepare a track in the development build, use the following commands. Tools/requirements.txt records the existing Python dependencies. The worker does not install packages or download weights.

```bash
track="/path/to/track.mp3"
mkdir -p build/Analysis
digest=$(shasum -a 256 "$track" | cut -c1-64)
Tools/run-voices.sh "$track" "build/Analysis/$digest.stems" > "build/Analysis/$digest.json"
./build.sh
```

Tools/house.sh builds the earlier test pair from local samples. Tools/crossover.sh is the separate three-source experiment.

## Prepared playlists in 0.6.1

Choose **Add music** and open one extended M3U8 file. Counterpoint recognises an optional single-line `#COUNTERPOINT:1:` comment followed by JSON. Ordinary M3U players can ignore it. The object contains `pads`, an array of arrays holding up to eight timestamps in seconds per track, and `pairs`, a list of objects with zero-based track indexes `a` and `b`, a `method` such as Blend or Pulse, and a `points` object with `out`, `entry` and optional `blendBars` or `bridgeBars`. Use the same order as the unique supported local files. Import skips cue metadata on a failed recording or mismatched count, preserves occupied pads and keeps previously saved pairs. Choose a transition in **Pairs** while paused.

Quiet recordings with a Solco integrated loudness below −25 LUFS can receive up to 7× gain to reach the mixer's existing RMS target. The output limiter still applies. Source files are unchanged.

To open a comparison from the command line, quit any running copy and use `open build/Counterpoint.app --args --compare "$a" "$b"` with two absolute paths already in the crate. Playback stays paused four seconds before the planned mix.

## Local updates

From the project root, run `./release.sh` to build and deploy to `~/Applications/Counterpoint.app`. A blocked install leaves the signed build in `build/` and returns an error. After a signed build, double-click `install.command` in the project to install and verify it. Close Counterpoint before installing. The installer verifies the signature, stages the bundle in `~/Applications`, and launches it in the background. It leaves a running session alone. Use `./install.sh --check` to verify the installed version against the local build without changing anything. Run `./build.sh structure` with a populated local crate to check phrase and cue analysis.
