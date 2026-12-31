# Counterpoint
## Technical description and product roadmap

**Version 0.27.0 · 31 December 2026 · Native macOS development build**

Counterpoint helps a DJ decide which record to play next, locate two musically useful moments and audition the transition before committing to it. Its main unit of work is a **directional pair**. A saved transition from one record to another contains creative choices that would make little sense in reverse. The application also supports independent two-deck mixing, offline set rendering and a separate two-to-five-track mashup workflow.

This document describes the implementation in the accompanying checkout. The final two sections describe proposed work. Timing examples refer to the specific local recordings used in development. Different edits, silence at the head, or different tempo grids change the numbers.

### Contents

1. A four-bar handoff with real recordings
2. Architecture, ownership and execution
3. Library and audio ingestion
4. Tempo, beat grids and musical time
5. Stem separation, storage and inspection
6. Arrangement and cue detection
7. Track recommendation and transition planning
8. Deck transport and rehearsal
9. Audio rendering, sync and gain
10. Transitions and effects
11. Export, sets and mashups
12. Persistence, privacy and deployment
13. Verification and limitations
14. Product roadmap
15. Ideas discussed and design decisions

## 1. A four-bar handoff with real recordings

The most useful regression fixture comes from a mix the DJ placed by hand. Marshall Jefferson's *Move Your Body* plays on A. FPI Project's *Risky* is loaded on B. Both are identified as E minor in the example. There are four separate time coordinates.

| Event | Recording | Source time | Meaning |
|---|---|---:|---|
| OUT | Move Your Body | 5:08.247 | Begin taking the outgoing record out of the mix |
| OFF | Move Your Body | 5:16.092 | Finish removing the outgoing record |
| IN | Risky | 0:43.977 | Begin reading the incoming record for the overlap |
| FULL | Risky | 0:51.929 | Reach the incoming vocal at full handoff |

At 122.36 BPM the outgoing record covers about 7.846 source seconds in four bars. At 120.73 BPM the incoming record covers about 7.952 source seconds. To cover both spans in the same time, B runs at 122.36 / 120.73, approximately 1.0135 times its original speed. With A at neutral tempo the two headers should read **122.36 BPM** during the synced overlap. A 51.929-second position on B is a source coordinate, even when it takes less than that amount of wall time to get there.

The analysis found a short vocal pickup on B at 0:41.989, a quieter passage from about 0:45.965 and a sustained vocal at 0:51.929. Starting B four bars before the sustained vocal gives the outgoing voice room. Starting B at the sustained vocal would produce an entirely different transition. This distinction motivated the separate start and end cue tools.

### Recreate and inspect the decision

1. Pause playback. Load the records in that order. Leave **Keep sync** off to test the return behaviour.
2. Open **Stems** on B. Select Vocals with S, open the second vocal break and listen. Drag across the start of the vocal to repeat it. Add Drums or Bass with another S to check whether the singer has rhythmic support.
3. Close the inspector. Choose **4 bars** and **Mix end**. Place B's FULL at the vocal break near 0:52. Place A's OFF near 5:16.092. Alternatively work in Mix start and place OUT and IN using the table. Use Free for unsnapped placement.
4. Rehearse Clean first to establish a reference. Repeat the rehearsal with the Stems transition. Compare the intelligibility of the outgoing words, the first incoming kick and whether B's first syllable is obscured.
5. Stop before making changes. Use 10 ms nudges for a double attack, beat nudges for a misplaced accent and bar nudges for a phrase error. Save the preferred pair. Schedule only when ready to perform it.

The cue at the beginning of a vocal section is useful in two different roles. Setting it as OUT starts a fade during a vocal break. Setting it as FULL lets the incoming vocal arrive after the fade. Choosing a break from the deck menu follows the cue tool. The Inspector's explicit Set OUT or Set IN always transfers a start.

## 2. Architecture, ownership and execution

The executable combines SwiftUI, AppKit, AVFoundation, Core Audio and a C++17 audio engine. A separate local Python process runs the neural separator. Apple Accelerate supports signal analysis. SQLite provides the optional Solco catalogue integration. A shell build invokes clang++ and swiftc directly.

| Area | Main source files | Responsibility |
|---|---|---|
| Application | Window.swift, Studio.swift, Design.swift | Window, commands, observable state, scheduling asynchronous work |
| Decks | Deck.swift, DeckControls.swift, DeckTransport.swift, Console.swift | Physical deck identity, transport, gain, pitch, manual desk and retry |
| Library | Crate.swift, Browser.swift, Collection.swift, Solco.swift | Import, metadata, filtering, local storage and scan lifecycle |
| Analysis | Track.swift, Decode.swift, Analysis.cpp, WaveDetail.cpp, Phrase.swift | PCM ownership, feature extraction, beat phase, waveform detail |
| Musical structure | Arrangement.swift, Plan.swift, Conductor.swift, Rank.swift | Phrase boundaries, section labels, candidate pairs and handoffs |
| Prepare and Perform | Prepare.swift, Perform.swift, Keys.swift, Undo.swift | The two views, keyboard control and undo |
| Cue editing | Anchors.swift, BarBrush.swift, BarSwitch.swift, CueWorkspace.swift, FineTune.swift | Pointer-to-time conversion, editing state, validation and lengths |
| Stem engine | StemScan.swift, StemCache.swift, Tools/voices.py | Local model launch, validation and mapped audio |
| Stem Inspector | StemInspector.swift, InspectorAudio.swift, Inspector.cpp | Multichannel audition, wave peaks, selection and cue transfer |
| Mix preparation | Prepared.swift, BridgePool.swift, BridgePlan.swift, Compose.cpp | Rendered transition, background alternatives, routing and effects |
| Real-time engine | Playback.swift, Bridge.h, Mixer.cpp, Elastic.hpp, ManualDesk.hpp | C interface, render clock, deck swap, gain and time processing |
| Monitoring | Headphones.swift, Monitor.cpp | Independent device selection, playback and position |
| Export | Export.swift, Bounce.swift, SetBuilder.swift, MixFormat.swift | Excerpts, multi-track sequencing and file encoding |
| Mashup | MashPlan.swift, MashAnalysis.swift, MashDSP.cpp, MashSong.swift | Role selection, loop extraction and arrangement |

### State and data flow

**Studio** is a main-actor observable object. It owns the crate, current track, next match, left/right settings, the chosen mode, cue edits, transport snapshots and preparation status. Changes to the current or next record rebuild the corresponding arrangement map. Physical A and B are stable screen locations. The live role can move between them.

**Audio** retains decoded buffers. **Prepared** retains the incoming audio, a native transition handle and metadata such as actual start, trim, effects and bridge report. **Playback** keeps the live Audio and queued Prepared alive while the C++ engine reads their sample addresses. A CPClip is a lightweight view over that memory. Copying it does not duplicate or own its samples. Freeing the owner before detaching its native view would create a dangling pointer.

**Bridge.h** is the interface contract between Swift and native code. CPClip describes a stereo source. CPState reports source times, transition progress, scheduled time, preview status and effective mix BPM. CPDesk records independent deck state. CPDrive holds return speed and trim. CPParts points at interleaved separated audio. A change to these layouts requires recompiling both sides.

**Concurrency.** Import, storage, deck loading, bridge preparation and separation run outside the main audio callback. UUIDs identify active requests. An obsolete preparation result is discarded when a new track or edit supersedes it. The bridge pool uses a separate generation and checks source identity. The UI samples transport state around 30 times per second. Audio progression comes from rendered samples, so slow view updates should not change the beat clock.

**Real-time boundary.** The master callback asks the native mixer for stereo floats. Its render function attempts a nonblocking lock and fills silence if the control path owns the lock. This avoids blocking the real-time thread but can produce an audible dropout under contention. Preparation, decoding and inference belong outside that critical section. The Inspector has its own player, lock and audio engine.

## 3. Library and audio ingestion

The crate stores file references. Importing a track leaves the source in place. The library expands individual files, folders and M3U/M3U8 playlists. Supported extensions include MP3, AAC, M4A, AIFF, WAV, FLAC and CAF. Actual readability depends on the container, codec and installed decoders. Protected streaming catalogue entries do not provide decoded local PCM.

AVAudioFile opens each recording and obtains its processing format. The current guards require at least ten seconds, at most 900 seconds, no more than 60 million frames and at most two channels. For example, at 96 kHz the frame cap is 625 seconds. A mono source supplies the same channel to left and right. The fallback decoder is invoked if the native read fails after the file has been opened. It cannot rescue every container-open failure.

The fallback searches the usual Homebrew FFmpeg paths, permits local file and pipe protocols, writes float PCM into a temporary file and bounds process time. The importer rejects nearly silent or invalid feature sets. Full decoding simplifies backwards scrubbing, random reads and offline analysis at the cost of resident memory. A five-minute stereo float recording at 48 kHz requires about 115 MB before waveform data and transition buffers.

### Solco integration

Solco.swift opens the local SQLite database at `~/Library/Application Support/com.getsolco.Solco/library.sqlite3` read-only. Track/file joins restrict results to present entries. Metadata includes title, artist, style, Camelot key, tempo regime, effective or detected BPM, energy, dance, vocals, loudness and drive. Where available, the app associates playlists and grid information with a file URL.

Solco provides useful context. Its track-wide vocal rating cannot identify a singer entering at a particular second. Counterpoint derives that information from time-indexed stem data. The local database schema is a compatibility dependency. If the schema changes, the application can report an unavailable catalogue while continuing to use its own imported files.

## 4. Tempo, beat grids and musical time

The analysis path creates an 18-value feature vector, a 720-value overview and a four-band stream at 40 samples per second. The first six values include BPM, anchor, confidence, RMS and spectral/energy features. Twelve pitch-class values support harmonic comparison and major/minor key estimation. An additional waveform representation for the decoded deck uses four values per bin at roughly 500 bins per second.

The native tempo estimator builds an onset signal at 200 Hz, removes a background level and compares the onset pattern with delayed copies. It searches roughly 75–170 BPM in 0.1 BPM steps, weighting the beat and multiples of two, four and eight. A prior favours tempos near 118 BPM. Refinement searches nearby rates and phase. A periodic onset pattern can still identify the wrong metrical level or place beat one on a different beat.

The local beat anchor and bar downbeat are separate estimates. Solco's first-bar position is used when available and its BPM agrees within 0.12 BPM. For a sufficiently confident local grid, early band activity can help refine the downbeat. The fallback uses the analysed cue.

| Quantity | Current calculation |
|---|---|
| Beat period | 60 / BPM |
| Four-beat bar period | 240 / BPM |
| Source time of bar index k | downbeat + k × bar period |
| Synced OUT | OFF − bars × A bar period |
| Synced IN | FULL − bars × B bar period |
| Manual timing duration | bars × A bar period, or a three-second default when no count is chosen |

The global model assumes four beats per bar. Dynamic recordings may drift even if the opening downbeat is accurate. The original 96 BPM waltz / 128 BPM house example has equal 1.875-second bars because the waltz has three beats. Counterpoint's present four-beat formula gives 2.5 seconds for the waltz. General metre-aware mixing remains a design objective.

### Sync eligibility

A normal Match initially requires both tracks to avoid a dynamic tempo flag, an absolute tempo change at or below 5%, confidence at least 0.36 and sufficient music on both sides. A usable blend plan must also be found. Explicit bridge composition has separate limits, including recordings over 56 seconds, confidence greater than 0.42, a stable tempo regime and at most 15% stretch. Eligibility does not guarantee a good-sounding splice.

When the grid is weak the interface still lets the user choose a bar count. Both windows then represent an equal duration measured from A. B is not forced into beat lock. In this mode a four-bar visual selection can span a different number of musical beats on B.

## 5. Stem separation, storage and inspection

### Local inference

Tools/run-voices.sh locates the installed StemDeck runtime using uv offline. The Python process runs in isolated mode. Tools/voices.py verifies the SHA-256 digest of the installed checkpoint before loading the local Demucs HTDemucs model. There is no model download fallback. The code uses PyTorch's Metal backend when it is available and the CPU otherwise. This is a local, pretrained separator. Ratings in the DJ interface do not retrain its neural weights.

The StemDeck copy of FFmpeg decodes a stereo stream at 44,100 Hz. The worker centres and scales the signal, processes 24-second output blocks with neighbouring context and uses split inference with an overlap of 0.15. It retains the output samples belonging to each block. Each model source is looked up by name. This avoids depending on a particular ordering of model outputs.

Metal inference can return wrong samples without raising an error while another process is using the graphics chip. In testing, two separations sharing the chip disagreed with the CPU by audible amounts, and one of three single-pass runs had wrong sections. `Separator` therefore runs each block until two passes agree within 0.0005 of the normalised output, for at most five passes. A block that never agrees, or any Metal runtime error, falls back to the CPU. A file lock lets only one separation run at a time.

**More → Go easy on the Mac while separating stems** is on unless `FullSpeedStems` is set in the app's preferences. Gentle uses two Torch threads and rests after each pass for as long as the pass took. Full speed uses four threads without rests. `COUNTERPOINT_STEM_PACE=full` selects it on the command line, and `COUNTERPOINT_STEM_DEVICE=cpu` forces the processor for comparisons.

The separator estimates six parts from a finished mix. It cannot recover original studio multitracks exactly. Shared reverb, doubled vocals, prominent synths and compression can leak between channels. A silent guitar channel can be correct for an electronic production. “Other” can contain pads, samples, strings, effects or instruments the other heads did not isolate.

### On-disk contract

The cache key is the SHA-256 digest of the original encoded file. The primary runtime cache is `~/Library/Caches/Counterpoint/Parts`. The app can also read precomputed data from its Analysis resources. Local cache entries take precedence. Re-encoding, changing tags or editing a source can change its digest even when much of the sound is unchanged.

| Suffix | Contents | Used by |
|---|---|---|
| .json | Four RMS samples per second per channel for vocals, drums and bass | Arrangement, vocal cues, handoff and routing decisions |
| .stems | Stereo drums, bass, vocals, six signed little-endian 16-bit integers per frame | Live bridge rendering, effects, mashups, Inspector |
| .music | Stereo piano, guitar, other in the same layout | Six-lane Inspector |

Each three-part file uses 44,100 × 12 = 529,200 bytes per second. One minute needs 31.752 MB in decimal units. Both files together need 63.504 MB/minute. A five-minute song therefore needs about 318 MB for all six parts. A hundred five-minute songs would need roughly 31.8 GB. Allow more space during separation because the previous result, temporary files and decoded audio can coexist.

The ordinary pair scan stores the first three parts. The Inspector requests the additional three on demand. Upgrading an older cache reruns the model because the missing waveforms cannot be recovered from RMS measurements. The worker writes the core through a partial file and the additional parts to a distinct temporary path. Swift checks the profile arrays and duration before publishing the extra file. A pair of files is not a transactional database. The reader rejects an invalid core length and ignores an extra file whose byte count differs from the core.

### Inspector signal path

Pause the main transport and open **Stems** on either loaded deck. Existing audio is memory mapped. The Inspector shows three lanes until the additional file is available. If there is no core cache, choose **Separate six stems**. Closing the sheet stops its audition. A separation already started can finish in the background.

The native player uses one source-frame counter for all rows. It indexes the two stereo samples for each enabled source at that frame, ramps individual gains and sums left and right. The preview uses its own AVAudioSourceNode at 44.1 kHz on the default output. It does not use a separately selected headphone cue device. The Inspector runs at the recording's original tempo. It does not apply the mixer's key lock, timed effects or auto gain.

| Action | Result |
|---|---|
| S | Add or remove a solo. Several sources can be soloed together. |
| M | Exclude this source. A mute takes precedence over an active solo. |
| Reset mix | Clear all Inspector mute and solo choices. Other deck settings stay intact. |
| Position slider | Seek through the full file and clear the loop. |
| Full, ×4, ×16, ×64 | Change visible duration on every lane together. |
| Click a lane | Pause and position the Inspector playhead. |
| Drag on a lane | Select a common time range in either direction. Press Play to repeat it. |
| Vocal breaks | Jump to a detected section for evaluation. |
| Set OUT / IN | Copy the loop start, or the cursor if there is no loop, into the corresponding start cue. The normal mix-length and track-end checks still apply. |

For a solo mask S and mute mask M the active mask is `(S == 0 ? 63 : S) & ~M`. A three-part source only reads the first three bits. Each lane uses peak magnitudes from both channels at about 80 bins per second. The drawing applies a square-root display scale and combines bins within each pixel. This reveals quiet details. The vertical size is not a calibrated loudness reading.

Gain changes move by at most 0.005 per frame. A full solo transition therefore takes about 4.5 ms. The loop applies short edge ramps of about 5 ms, and the sum is clamped at ±0.98. This reduces switching clicks but may soften a kick exactly on the loop boundary. The audition mix is a diagnostic tool. The six summed estimates can differ from the original master.

Only the selected start time transfers to the main pair. Inspector solos, mutes and loop length are temporary. To hear an outgoing hook over the next record, use the main Stems or Hook transition after choosing the point. Arbitrary Inspector selections cannot yet serve as a live sample deck.

## 6. Arrangement and cue detection

The analyser separates three questions. Where does a bar begin? What is audible during that bar? Is the change useful for a transition? A good answer to one does not guarantee a good answer to the others.

### From measurements to sections

1. QuickMix builds a time-indexed window per complete four-beat bar. Where stems exist it averages the local drum, bass and vocal curves. The grid supplies the broadband level. Without stems the low-band and hit estimates stand in for bass and percussion, with no measured vocal activity.
2. Arrangement computes track-specific reference levels using the 80th percentile and minimum floors. The floors are 0.065 for bass, 0.045 for drums, 0.21 for voice and 0.01 for total energy. Normalised contributions are capped at 1.4 before averaging, reducing the influence of isolated peaks.
3. Boundary detection compares the two bars before and after each candidate. The contrast is absolute bass change plus 0.65 times drum change, 0.55 times vocal change and 0.5 times energy change. Squared contrast votes for a repeating phase over eight bars.
4. Strong local maxima, the repeating phase and a maximum gap between cuts determine the phrase map. The additional pickup rule can split two sung bars away from a quiet instrumental gap. Adjacent sections with the same classification merge on the overview. The detailed phrase boundaries remain available for snapping.
5. The section classifier checks for a low-bass vocal break, intro, outro, drop, build, break, vocal or groove. For instance, a vocal break requires normalised mean bass below 0.36 and voice above 0.32. A drop uses evidence of low preceding bass followed by stronger bass and drums. Labels depend on test order.
6. Without stem data, a default Groove result becomes **Unanalysed** and the deck indicates No stems. Other rhythm-derived labels can still appear. A blank pink strip on that deck means the vocal signal is unknown.

### A displayed section and an automatic cue have different thresholds

The deck offers vocal-break starts only if an actual stem profile is available, the section begins after the first bar, lasts at least 1.9 bars and passes a second check over the opening two bars. The raw mean vocal value must exceed the larger of 0.10 and 32% of the voice reference. Bass must be below 40% of its reference. This second check can reject a long section in which the singer enters late.

The menu also offers other useful points derived from the first section, drops, voice entries, builds and the outro. Some suggestions are deliberately deduplicated. **A suggested cue is a candidate.** The app never writes these suggestions into the eight personal hot pads automatically. The user can set a pad separately. A saved pair records the selected timing for a particular direction.

The activity curves have quarter-second resolution, and the musical section start is normally a bar boundary. A cue displayed to three decimal places reflects grid arithmetic. It does not imply millisecond-accurate recognition of a consonant. To catch a pickup, listen before the proposed start, choose Free or use the Inspector, and rehearse the adjusted result.

### What the detector can miss

An a cappella passage with a sustained low synth may fail the low-bass rule. A sparse piano can leak into the vocal stem. A spoken count-in may exceed the voice threshold. Quiet backing vocals can be musically important but measure below it. A track with little bass throughout can generate misleading relative changes. The model has no lyric transcript, singer identity, language or knowledge of verse meaning.

## 7. Track recommendation and transition planning

### First pass — rank the records

Rank.swift creates a Match for the outgoing track and each eligible candidate. The directional tempo difference is 100 × (A BPM / B BPM − 1). The six input values are tempo compatibility, a pitch-class similarity, target energy proximity, minimum pulse confidence, tone similarity and a bounded energy-change indicator. The last contributes to preference matching.

| Baseline component | Weight | Interpretation |
|---|---:|---|
| Tempo | 0.33 | Exponential decay with the absolute percentage difference |
| Harmonic similarity | 0.22 | Rescaled dot product of the twelve pitch features |
| Energy direction | 0.24 | Gaussian-like penalty around the requested change |
| Pulse confidence | 0.11 | Confidence of the weaker grid |
| Tone | 0.10 | Similarity of a spectral feature |

Stay close targets no energy change. Lift energy targets +0.13 and Ease down −0.13 on the internal energy scale. A plan-quality term, a sync adjustment and learned preference correction modify the weighted baseline. The result is clamped and rounded to a maximum of 99. A displayed score of 85 does not mean an 85% probability of success.

A thumbs-up or thumbs-down saves the directional track identities and feature vector. The latest vote replaces a previous vote for the same pair. At most 160 votes are retained. The exact pair gets weight 5. Other examples contribute exp(−7 × squared feature distance). A regularising weight of one reduces the influence of sparse feedback. This is local kernel regression. It generalises preferences across similar pairs without training the neural separator.

StyleMemory separately records effect preferences for particular contexts. In the comparison path, a preferred style receives a small penalty reduction. An energy vote and an effect choice therefore affect different decisions.

### Second pass — choose where to mix

QuickMix searches for a useful two-bar exit using bass withdrawal, an audible singer, previous bass strength, phrase alignment and time within the recording. It looks for a drum-and-bass entrance with a low competing voice. Where the source lacks a suitable grid the basic plan can fall back to a short fade.

**Find best** searches compatible, unplayed candidates in the current scope. **Suggest a mix** works on the two records already loaded. **Line up phrases** adjusts placement around the selected windows. A live-set suggestion needs additional lead time. A point behind the playhead cannot safely be scheduled.

Handoff scores candidate windows ending on or near phrase boundaries. It estimates preceding bass, overlap bass and drums, post-window bass and kick, vocal occupancy and landing energy. An outgoing vocal break receives an additional 1.8 points when it starts at a qualifying cue. A long wait and leading silence reduce the score. The incoming side rewards strong rhythm and a drop, penalising an empty runway and a singing overlap.

The planner keeps up to ten leading exits and ten entrances per candidate, then evaluates their combinations. It subtracts 1.6 times the lesser vocal activity and 0.45 times the lesser bass activity. It rewards space for an outgoing vocal over incoming drums. This explains why two individually attractive vocal sections can still be a poor pair. A silent or percussive lead-in on B often works better than two simultaneous hooks.

If suitable stem data exists, the handoff can select layers and an FX combination. With an outgoing voice and a strong incoming bass lift it can choose stutter, riser and a half-beat gap. Another branch chooses echo, bloom and riser. Without viable stem composition, a roll or echo can provide a lower-cost transition. An activity profile alone does not guarantee that the mapped audio still exists. The native renderer checks that separately.

### Background preparation

The optional five-bridge pool takes up to five eligible ranked candidates, checks the identity of the outgoing Audio object and reuses matching prepared entries. It renders one candidate at a time on a utility queue. Changing the live record invalidates old results. Custom marks can require a new render. Five prepared bridges are alternatives for one current deck, not a five-record set or five concurrent players.

The separate Auto-separate loaded decks preference starts local analysis for missing profiles after a short settling interval. It is opt-in. The loaded pair and five candidate bridges have different resource budgets. Automatic analysis does not separate an entire library or generate all six channels for every candidate.

## 8. Deck transport and rehearsal

### State transitions

| State | What is committed | Useful next action |
|---|---|---|
| Empty / one deck | No complete handoff | Drop a record on an empty deck |
| Preparing | Decode or native render outstanding | Wait for ready state or change the candidate |
| Draft | The current queued handoff is removed, decoded B retained | Place OUT and IN in either order |
| On hold | Pair is available without automatic execution | Rehearse, edit or schedule |
| Armed | OUT is scheduled on the master timeline | Play through OUT or request Mix now |
| Overlap | Engine consumes both records | Allow completion or pause and unwind |
| After FULL | Incoming track owns the live role | Continue, return tempo, retry or choose another partner |
| Manual | Independent deck controls and crossfader | Mix directly, then leave manual mode |

**Flip** exchanges the left and right deck assignments between transitions. Under the transport lock, flipDeckSides swaps the faders and time-stretch histories and changes the live side. The playback clock, prepared transition, schedule and directional cues stay with their recordings. The UI moves deck settings, headphone selection, jog focus and retry orientation, then saves the live side. Disable Auto queue before the transition to keep the departing track available.

The physical deck and its role are deliberately separate. When A hands off to B, B becomes live. The previous recording may remain available on A. Automatic queueing can choose another record. A one-entry LastPass retains the previous pair for Retry, including the original audio, prepared item, direction and cue settings. It is not a permanent undo history.

### Overview navigation and detail editing (0.19)

The upper waveform is a transport surface. Mouse-down immediately maps horizontal position to source seconds. Subsequent drag movement uses full scale or one-tenth scale with Shift. The clock reads minutes, seconds and milliseconds. This is a coordinate display, not a guarantee of millisecond audio-device latency. The coloured section strip jumps to the beginning of the selected section. Mix shading and endpoint lines appear in Waves only.

For the live deck the command seeks the native cursor and keeps an armed transition if OUT is still ahead. For the queued deck a separate browse position drives the visible clock, detail centre and direct Play command. It does not rebuild Prepared. Go to mix and Rehearse clear browse positions. Direct Play can take the queued deck from the browsed time, whereas an automatic transition still uses the prepared IN. Phones moves the separate monitor and manual mode works on independent deck positions.

An AppKit responder takes focus after interaction with an overview or detail lane. Left and right move one beat. Shift moves one bar and Option moves 10 ms. A coloured outline indicates the target. In a cue tool, Return on a browsed overview transfers the current source coordinate without snapping. Clicking the centre in Waves uses the selected snap setting. After placing a point, arrows nudge that point and preserve overlap length. Text entry and other windows retain their own key handling.

The Waves Stems toggle reads the cached three or six channel peak arrays on a utility task. It draws all lanes using the same source-time interval and the same grid, orange boundaries and pointer geometry as the summed waveform. Missing cache data falls back to the full mix. Open the deck Inspector to separate, solo and audition. The detail lanes do not change audio routing. The three-channel and six-channel layouts use the same order as the Inspector.

### Prepare view (0.23)

Prepare shows the decks, one mix card and the track list. Every other control is in `FineTune`, which replaces the track list so that opening it never moves the decks or waveforms. Both views use the same Studio state and no control was removed. Messages are drawn over the bottom of the window by `Notices`, outside the layout, because inserting them resized the waveforms.

### Suggestions by the rule book (0.27)

`Reading` measures one record in bars and beats: bass, drums and level relative to its own busy parts, and whether each beat is sung. `Rest` finds stretches without bass after the bassline has played. `Handoff.plans` offers only places that keep every must rule:

- The outgoing window lies wholly inside a rest, with mean bass below 0.36 of the record's reference. A rest with no bass after it counts as an ending and ranks lower.
- No beat of the outgoing window is sung within a beat of singing in the incoming one. A beat is sung when the vocal curve passes max(0.05, 0.22 × voice scale).
- The incoming record is complete on the first beat of a phrase, with drums and bass over the next four bars. Phrases are eight bars. Four are allowed where the record itself changes.
- `Match.sync` keeps the tempo change within five percent.

Scores only order the places that pass. Lengths of eight and sixteen bars come first, four or two only where a break has no room for more, unless the DJ picked a length. Each further idea leaves from another break while there is one. These use a clean `.blend`.

If nothing passes, `cuts` leaves over the last two bars of a phrase. The stem mix drops the outgoing bass and voice, and an echo or spinback covers the join. The vocal rule still applies. If that fails too, nothing is suggested. When stems are missing, `awaitStems` separates first and `suggestAfterStems` finishes the request. Without a separation tool the plan comes from the beat grid and says that vocals were not checked. `vocalsClash` marks a mix set by hand where both records sing.

`bash Tests/rules.sh` checks every steady pair in the local library. With a folder it also renders short clips to `build/`.

### Suggestions and Fine-tune (0.24)

Each click on Suggest a mix moves to the next idea. The scoring of 0.24 was replaced in 0.27.

Fine-tune shows one of four tabs, with a sentence beside each control. A lane without stem audio says so and offers to separate the track.

### Perform view (0.22)

Perform reads the same Studio state through `StageMoment`, which reduces it to one of nine moments and gives each a headline, a main action and a way back. Loading a record from Perform always holds it, so only the main button commits to a mix. If OUT has passed, Schedule keeps IN and moves OUT to the next phrase boundary with room for the whole overlap, or the next bar if there is none.

The two waveforms use 24 bars of their own track across the same width. The incoming lane is placed at IN minus the wait, measured in bars, so equal distances mean equal bars and both windows reach the playhead together.

`leaveMix` abandons a running overlap over a quarter of a second and leaves the incoming deck loaded on hold. `takeOverMix` moves a running overlap to the manual desk at the same crossfader position, locks both decks to the live tempo and aligns their bars. Rendered stem and effect layers stop at that point, because the crossfader works on the original recordings. After Finish the shared tempo returns according to the Return setting.

A local key monitor handles single-key shortcuts in Perform. It ignores open sheets and text fields. Undo keeps up to 60 snapshots of the queued record, its cues and method, the pads and the saved pairs. Automatic refreshes are not recorded. If the live record has changed since, undo restores pads and pairs and leaves the queued mix alone.

### Effect pad (0.25)

`EffectPad` puts ten choices on one row in both views. Five map to a `MixStyle` through `chooseStyle`. Four map to a single `BreakSlot` through `applyBreakdown`, which switches to a stem mix and so needs separated audio for both tracks. `padEffect` lights the button for what was really prepared, including a choice made by Auto. `padProblem` holds the reasons a pad cannot work, and a press shows it. When Prepare is paused, `hearing` records the request token so that only that preparation starts a rehearsal. The pad does not process the live output: an effect is rendered into the prepared mix.

### Live deck lock (0.21)

Rehearse, Retry and Go to mix check `allowLive` before they touch a playing deck. Seeks, scrubs and hot cues check `allowSeek`, which applies the same lock in Perform and allows them in Prepare (0.24.2). `clickWave` sends a click on the playing deck's large waveform to `browse` and any other click to `markWave`. A seek disarms the queued mix. `browse` arms it again in place when OUT is still more than 0.75 seconds ahead. It refuses unless Command is held or the DJ has opened the lock. Every handoff closes it. Pause, Mix now, a direct take and Manual mix are deliberate live controls and do not check it. Editing the queued deck is unaffected.

When the live deck is playing with nothing scheduled, the interface counts the real time left at the current speed and warns at 60 and 30 seconds. Safety fade is optional. It starts the held mix while its length plus about two bars remain. With an empty deck it prepares a two-bar blend with the highest-ranked unplayed record at 45 seconds. With cues only half set it falls back to a two-bar blend at 20 seconds.

### Editing invariants

- Waves opens in Mix start and returns there after a suggested handoff. Clicks place the snapped start of each window and the selected bars extend forward. Mix start hold OUT and IN when the bar count changes. Mix end try to hold OFF and FULL. If there is insufficient earlier material, the app may keep the starts and explain the shift.
- A drag spans boundaries. Dragging from the first line to the fifth selects four bars. Dragging backwards uses the earlier edge. The app chooses the nearest supported length among 2, 4, 6, 8 and 16. The length is shared, but the two starting points are independent.
- Phrase, Bar, Beat and Free determine click placement. Option-drag slides the music under the line. The per-lane controls bypass snap for one-bar, one-beat or 10 ms changes.
- Clear cues removes the active scheduled pair and begins a draft. Reset returns to suggestions. Neither clears saved pairs or numbered hot pads. Save persists the current direction, deck settings, assist options, effects and marks.
- An end close to the recording boundary may be rejected. Ordinary B preparation reserves additional source material for stretching. During live editing an unheld outgoing point must remain safely ahead of playback.
- A live deck is protected against replacement. A draft can be edited without reloading the library track. Hot pads use the track path as their persistent identity. On the live deck a filled pad seeks. On the incoming deck it can set the entry. Manual or headphone use changes the target transport.

### Preview paths

Rehearse pauses main playback, reads up to four source seconds before OUT, runs the actual handoff and follows B for up to six seconds. It keeps a separate preview cursor. Stop restores the main paused position. Repeat resets its preview state, including elastic readers and filter history, after each pass. This is distinct from repeating a selected stem phrase in the Inspector.

The transition editor can prepare comparison renders for synchronised effects of up to eight bars. TakeScore measures actual stereo preview power, excessive bass relative to neighbouring music and the fraction of samples near the limiter. Lower penalties favour consistent levels. It cannot recognise an awkward lyric, an emotionally premature drop or a musically satisfying pause. The comparison is an aid to listening.

## 9. Audio rendering, sync and gain

### The master path

Playback.swift attaches a two-channel 48 kHz AVAudioSourceNode to AVAudioEngine. The native mixer fills left and right buffers on demand. Source playback addresses recordings in source seconds and converts to sample positions at the original rate. The render path selects live, manual or preview playback. Gain and pitch targets have per-frame smoothing to reduce abrupt discontinuities.

The device callback also eases discontinuities. When a pause, seek, scrub, preview or load moves the source, it measures the step between the last sample sent and the first new one, then removes that offset over 288 frames (6 ms). New audio keeps its attack. A callback that cannot take the transport lock eases to silence in the same way. Exports read the transport directly and are unchanged.

AVAudioEngine stops when its device or format changes. Playback observes that notification, reconnects its mixer to the current default output and restarts. The transport position does not move while no device is asking for audio. If no output is available the app says so and tries again each second.

For a standard synced blend, prepareIntro constructs the incoming PCM at the outgoing tempo in advance. The nominal ratio is A BPM / B BPM. Its duration is determined by the outgoing bars. A live rate adjustment then acts on the common overlap clock. Applying the full ratio to an already prepared buffer again would double the tempo correction.

At FULL the incoming deck advances to the source point consumed during preparation. The engine can keep a shared tempo, honour deck settings or recover towards native tempo using a timed return. With Key lock enabled the Elastic reader uses a stereo waveform-similarity overlap-add technique. It reads short grains at unity speed, searches for compatible splice points around the intended grid and blends adjacent material. The transport clock remains authoritative. Sustained pads and sharp transients present different artefact risks.

| Return setting | Behaviour |
|---|---|
| Keep sync | Retain a common BPM across the handoff while the lock is active |
| Fixed return | Choose 2, 4, 6, 8 or 16 bars |
| Auto | Choose 2 bars up to 1% deviation, 4 up to 3%, 8 up to 5%, otherwise 16 |
| Immediate restore | Request a return through the tempo controls when allowed by transport state |

The 0.17 display change reads the native mix clock. During a synced rehearsal or overlap the incoming header reflects the common BPM. During the preview tail it follows B's actual rate. Stop restores the ordinary deck display. Hovering the header shows the source BPM. In manual timing the display does not fabricate a lock.

### Gain staging

The decoded clip has a base gain derived from RMS with an upper bound. An additional comparison uses six seconds before OUT and six after FULL. The local trim is the square root of the measured power ratio, clamped to 0.631–1.585, approximately ±4 dB. If a valid measurement is missing it returns unity. The running trim also has a wider cumulative bound. User volume remains a separate multiplier.

This is local level matching. A sparse breakdown and a dense chorus can have very different perceptual levels even when their measured energy is close. Peak limiting uses a soft nonlinear region above approximately 0.83 in the master path. The Inspector has its own output guard. Neither should be treated as a calibrated broadcast loudness meter.

### Independent headphone cueing

The intended physical setup is Mac or external speakers for master, with a different Core Audio device for cue. The monitor has a separate source position, volume and speed. Device selection and route checks prevent cueing to an unsuitable master route. Devices can run at different sample rates. The cue transport can be used to find an entry while the master continues. The Inspector currently requires a paused main transport and uses the Mac default output. Test the routing with the actual audio devices before a live set.

## 10. Transitions and effects

### Fader and EQ transitions

For normalised overlap progress u from 0 to 1, Clean uses outgoing gain cos(πu/2) and incoming gain sin(πu/2). At halfway each gain is about 0.707. Classic 50/50 uses outgoing gain 1 − u and incoming gain max(0.5, u), with a short incoming click guard. The two faders meet at 0.5. These percentages describe gain coefficients before EQ, trim and limiting. They are not a measure of perceived loudness.

When synchronised, the crossover also exchanges bass around the midpoint. The filter reduces competing low-frequency content. This differs from completely removing an isolated bass stem. Other selectable blend styles include Echo Out, Wash, Sweep, Vocal Carry, Drop and Roll. A selected effect may target the record, vocal, drums or derived music depending on availability.

### Stem composition

A prepared bridge contains the rendered stereo transition and an incoming contribution used for independent gain control. Source A can contribute a continuing singer, a repeated fragment and high percussion. The hats path high-pass filters A's separated drum channel. It cannot isolate an actual hi-hat microphone. The B foundation is formed from its selected drums and bass, time-aligned to the same stretch as the complete B recording. As the handoff approaches FULL the complete B signal is restored.

| User choice | Intended arrangement |
|---|---|
| Stems | Resolve the useful outgoing parts automatically, or honour manual layer choices |
| Hook | Search around OUT for an energetic one-beat vocal, repeat and shorten replies |
| Hats | Keep upper percussion while revealing more of B early |
| Phrase | Continue A's voice in time, then release it before the end |
| Filtered fade | Fallback when either required separated recording is absent |

The automatic resolver compares A's voice near OUT with the preceding bar and checks B's vocal level near the landing. For example, a voice above 0.085 with incoming activity below 0.14 can be sustained. An earlier voice above 0.11 with a quiet incoming end can support repetition. The hook search considers OUT and up to eight earlier beats. It rejects very quiet residue and discounts older candidates. If a loop has no usable hook it can fall back to hats.

The arrangement intentionally reduces A's vocal before the full reveal of B. This is a fixed musical strategy. It can remove a final word or release a phrase too soon. The proposed editable release handles in the roadmap address this exact limitation.

### Breakdown rack

| Effect | Musical use | Main risk |
|---|---|---|
| Spinback | Emphasise an abrupt exit | Masks the incoming downbeat |
| Riser | Build anticipation into FULL | Overwhelms a quiet vocal |
| Echo | Extend a short phrase | Repeats an unwanted syllable |
| Tape | Simulate a slowing source | Strong pitch motion sounds accidental |
| Stutter | Create rhythmic vocal replies | Poor source choice turns into chatter |
| Bloom | Enlarge a tail with reverb | Smears the next kick |
| Snare | Accelerate tension | Competes with existing percussion |
| Gap | Create a short false drop | Can sound like a playback fault |

BreakSlot carries a kind, duration in beats, amount and target. The rack can combine effects. The two preferred listening examples were vocal stutter plus riser plus a half-beat gap, and echo freeze plus reverb bloom plus riser. Placement is an independent variable. Comparing effect chains at different cue points confounds processing quality with phrase selection.

## 11. Export, sets and mashups

The short review export requests up to 20 seconds of stereo audio. It takes the prepared item and current mix settings into the native excerpt renderer. A long transition can occupy more than this review window. Use a longer excerpt or the set export when judging the whole handoff. File rendering and playback have different stopping conditions.

| Format | Path |
|---|---|
| WAV | 48 kHz, stereo, 16-bit PCM writer |
| M4A AAC | 48 kHz stereo float input streamed to FFmpeg, 256 kbps target |
| M4A Apple Lossless | FFmpeg ALAC path, 24-bit target using a 32-bit sample container |

The exporter searches Homebrew FFmpeg paths and the StemDeck copy. It pipes the floating-point mix to the encoder without a 16-bit intermediate. M4A is a container supporting more than one codec. MP3 import is supported. The separate recording utility discussed during development has its own MP3 output and 96 kHz capture options. Those options are outside Counterpoint's current export menu.

SetBuilder starts from the loaded pair and can extend a draft to six slots. It filters repeated base titles, ranks eligible records and picks a next step greedily. A pinned pair carries specific transition decisions. The writer streams through the sequence and records time marks. Greedy choice can make a good first handoff and leave an awkward final pair. Global planning across a set remains an opportunity.

Mashup accepts two to five distinct recordings. It checks for a stable grid, confidence of at least 0.42, BPM within 65–190, sufficient bars and a median tempo reachable within 15% for every recording. Candidate loops are eight bars at a common target tempo. It scores roles including drums, bass, hi-hats, music, voice and percussion. These six roles are musical functions. They do not correspond one-to-one with the six Demucs outputs. In particular, adding six-channel inspection does not automatically change mashup source selection.

The five-track experiment demonstrated that selecting one useful part from each record can sustain a groove. It also exposed low-mid accumulation and separation residue. Suggested listening tests include kick/bass ownership, lead-vocal intelligibility, mono compatibility and the effect of removing each extra layer. A simpler two-track result remains the baseline.

## 12. Persistence, privacy and deployment

| Data | Location or owner | Lifetime |
|---|---|---|
| Audio masters | Original user file URLs | External, referenced in place |
| Crate | ~/Library/Application Support/Counterpoint/Crate-v2.json | Atomic local saves, with v1 read fallback |
| Crate backups | ~/Library/Application Support/Counterpoint/Backups | One copy a day before the first change, 14 kept |
| Stem files | ~/Library/Caches/Counterpoint/Parts | Reusable and potentially purgeable by the OS |
| Developer analyses | build/Analysis and local app resources | Included according to build mode |
| Preferences | UserDefaults | Per-user switches, view settings and learned choices |
| LastPass and bridge options | In-memory session | Lost at termination or replacement |
| Export | Destination selected by the user | Independent audio file |

The crate can contain absolute file locations, imported analysis, Solco metadata, current and queued identities, directional saved pairs, per-track pads, settings and feedback. Tracks whose files are missing move to an offline list with their analysis, and their pads and pairs stay in the crate. They return when the drive is mounted. Records with invalid analysis are dropped. A crate that cannot be decoded is copied aside before the newest readable backup is used. If it cannot be copied, saving is disabled for that session. Renaming a file can break path-based identity even when a digest would still locate its cached audio. Back up the crate before testing migrations. Preserving the Git repository alone does not preserve the library.

### Build and release procedure

Use Apple Silicon macOS 14 or later with the Swift and C++ toolchains. The standard build compiles native units, imports Bridge.h into Swift, links Accelerate, assembles the application bundle and applies an ad hoc development signature. This is a local development release without Apple notarisation.

From the project directory, run the following commands as appropriate.

```bash
./build.sh
bash Tests/console.sh
bash Tests/installer.sh
./release.sh
```

The release script builds and tries to stage the signed application in ~/Applications. The installer checks the bundle ID and signature, verifies the staged copy, checks for a running Counterpoint process and retains a previous copy during replacement. It refuses to interrupt a running session or proceed when process status is unknown. A launch failure can leave a retained previous copy in the staging directory for recovery.

If staging is blocked by a restricted development session, first quit Counterpoint. From a normal Terminal in the checkout, run `./install.command`. It installs the existing build, launches in the background and checks the installed bundle. The installation target is the user's Applications folder. The project location and installed app location are independent.

After testing, verify the signed build, update this document and commit the release on main. Run `./publish.sh` to push main and its annotated version tag in one atomic operation. The script checks the clean branch, signature and version metadata, then verifies both remote commit IDs. It does not publish an application bundle. Local installation can be completed independently.

**Distribution warning.** The local developer build can include private split recordings in its application resources. The current distribution branch skips copying raw stem files into a separate distribution target but still copies analysis JSON. Use a clean build directory and audit all resources before any external distribution. Do not commit the crate, generated analyses, private screenshots, source recordings, .stems, .music or app bundles. The local model and external runtime also need a separate distribution and licensing review.

## 13. Verification and limitations

### Reproducible checks

| Test | What it establishes | Dependency |
|---|---|---|
| Tests/console.sh | Cue isolation, crossfade, deck swap, key lock, recovery, Classic levels, repeat, tempo reporting and click-free transport moves | Native objects from a current build |
| Tests/walkthrough.sh Stage | Perform view states, keyboard, undo and redo, leaving a mix, taking over and offscreen layouts | None. It generates its own recordings |
| Tests/walkthrough.sh Safety | Offline tracks, backups, a damaged crate, live lock, stable cues, end warnings and safety fade | None. It generates its own recordings |
| Tests/walkthrough.sh Separation | Separation at both speeds, the gentle setting and Stop | StemDeck. It generates its own recording |
| Tests/voices.sh | The double pass, disagreement, chip failure and pacing. With a recording, compares the graphics chip with the processor | StemDeck |
| Tests/walkthrough.sh JogTests | Browsing, key focus, independent cues, direct Play and offscreen Waves | Local Move Your Body and Risky fixtures |
| Tests/walkthrough.sh HouseSync | The two deck readouts agree during the real four-bar rehearsal and restore after Stop | Local crate, named recordings and cached profiles |
| Tests/vocalmap.sh | Expected vocal cues and no fictitious vocals without stems | Same two recordings and profiles |
| Tests/walkthrough.sh ManualWindows | Weak-grid lengths, drag direction, independent nudges, saved points and end guards | Local library fixture |
| Tests/inspector.sh | Individual stereo sample routing, repeat, mute, three-part fallback and end stop | A local stereo test recording and StemDeck for a fresh fixture |
| Tests/walkthrough.sh InspectorView | Offscreen layout capture of the Inspector | Locally cached Risky audio and macOS window server |
| Tests/installer.sh | Fresh install, upgrade, guarded replacement and rollback in an isolated test directory | Local build tools and simulated launcher |

To construct a fresh Inspector fixture, pass the path to a local recording as the first argument to `bash Tests/inspector.sh`. The harness reuses its build/inspect17 fixture when present. Its name is historical. Keep test media in the ignored build directory. The offline render tests use real samples or deterministic signals. Passing them does not establish that physical speakers, a Bluetooth device or a USB interface will behave identically.

For 0.18 development, the three core channels regenerated for *Risky* matched the earlier core file byte for byte. The six solo paths were compared with the underlying left and right samples, and the repeated region was checked for matching audio away from the boundary ramps. This verifies channel addressing. It does not grade the musical quality of the separator.

### Known engineering risks

- A fixed tempo grid cannot track expressive waltzes, live drummers or tempo changes through an entire record. A consistent-looking waveform can still drift.
- Full decoding and five precomputed alternatives can consume considerable memory. Mapped stems reduce copying but can cause page faults. The Inspector recomputes waveform peaks on opening.
- Activity thresholds are empirical. The current test pair is a useful regression case and too small to establish detection precision across the House Party library.
- The six-channel cache lacks a model-version manifest and a user-facing eviction manager. A future model or layout change needs explicit cache invalidation.
- The audio engines are separate. The Inspector has no private monitor routing, live cross-deck audition, permanent sample export or per-part level controls.
- Local framework versions, an external Python runtime, FFmpeg and Solco's private schema are operational dependencies. The release script verifies the local bundle but cannot certify those dependencies on a second Mac.
- The ranking model can learn broad preferences but receives limited evidence about why a DJ rejected a particular take. A disliked placement can unfairly count against a good track pairing.

## 14. Product roadmap

The following sequence is proposed for discussion. Version numbers identify potential milestones. Only features described in the preceding implementation sections should be assumed available now.

| Proposed milestone | Product outcome | Engineering work | Acceptance test |
|---|---|---|---|
| Next — Cue confidence | Trust the section map and fix it quickly | Named suggested markers separate from personal pads, confidence and reason, correction storage, per-track rescan | Review all available House Party tracks, measure missed breaks and false positives, preserve every existing pad |
| 0.20 — Phrase audition | Hear one selected phrase against another record | Store sample-accurate loop ranges, map to shared beat clock, pre-roll and elastic playback, headphone destination | Loop A's singer over B's drums for eight bars, stop and return to the exact original pair |
| 0.21 — Editable stem transitions | Control when individual parts enter and leave | Per-layer gain envelopes, bass ownership, optional vocal extension, audition snapshots | Keep the old hook two bars longer without extending the bass overlap or truncating the new lyric |
| 0.22 — Compare takes | Make better decisions with fewer controls | Generate three level-matched alternatives at identical anchors, explain differences and remember feedback by reason | Blind comparison of Clean, a stem blend and a breakdown in about a minute |
| 0.23 — Library preparation | Make larger libraries practical | Model-versioned caches, queue, pause, cancellation, disk estimates, partial scans and eviction | Interrupt analysis and resume safely without replacing working profiles or exceeding a configured budget |
| 0.24 — Performance | Protect the live set | Callback timing metrics, bounded memory and recovery after sleep. Output reconnection arrived in 0.21 | Run a multi-hour set at several device rates with no unexpected master routing or audible interruption |
| 0.25 — Assisted arrangement | Let the DJ state musical intent | Translate constrained natural language to validated layer choices, anchors and FX envelopes | Present an editable plan, rehearse it and require an explicit live action before performing |
| Later — Metre and set planning | Work across genres and longer sets | Piecewise beat maps, metre annotations, local warp markers and whole-set optimisation | Demonstrate a 3/4 to 4/4 bar-aligned transition on real recordings and compare drift across multiple phrases |

### Proposed default cues and saved feedback

Give each recording **one IN and one OUT**. IN is the first source sample used when the record arrives. OUT begins its departure. FULL and OFF follow from the overlap length and the respective beat grids. Keep section annotations available for exploration without promoting every plausible section to a cue. A pair-specific saved mix takes precedence over track defaults.

For *Risky* at 120.73 BPM, the IN follows listening feedback and the OUT remains a suggestion. These two separate two-bar transitions leave about 2 minutes 17 seconds between IN and OUT. The OUT can be moved later to play more of the track.

| Marker | Grid | Evidence and action |
|---|---|---|
| IN 0:41.989 | Bar 22 | DJ correction after listening. Enter as bass falls away and the short vocal remains. The previous 0:47.953 suggestion missed this change by three bars. A two-bar blend reaches FULL at 0:45.965. |
| OUT 2:59.155 | Bar 91 | Bass and drums fall together. The vocal remains audible and other sounds continue. Let the next record supply the beat immediately. Fade or isolate the departing vocal and release by OFF 3:03.130. |

The drum gap is strongest in the first bar. Some drums return during the second. A stem transition should suppress the returning outgoing drums if the incoming kick is already established. The four-bar example in section 1 targets a different landing. At this corrected IN, five bars would reach the sustained voice at 0:51.929. Five is outside the current preset lengths. A saved IN should stay fixed in Mix start. Mix end deliberately recalculates IN to preserve FULL.

**Candidate detection.** Compare per-stem energy before and after each downbeat using levels relative to that stem's own strong passages. Require a minimum absolute activity floor so quiet separation residue does not win. Check persistence at beat resolution, then evaluate the whole overlap. Reward the disappearance of competing parts and the survival of a useful musical element. Penalise a second lead voice, simultaneous bass lines, silence, brief fills masquerading as structural changes and unstable timing. Rank sections together with the neighbouring record when available. Choose the top viable time per role, leave insufficiently supported choices unconfirmed and explain the main reason in the UI.

| Pattern | Possible DJ response |
|---|---|
| Vocal and piano end, percussion continues | Introduce the next hook over the old rhythm. |
| Bass leaves, hats and kick persist | Swap bass lines before changing drums. |
| Lead vocal ends, bass and kick remain | Bring in an a cappella or spoken phrase. |
| Drums stop, piano or strings sustain | Introduce a clean beat and protect the harmonic tail. |
| Several layers stop together | Use a deliberate short gap and land on the next downbeat. |
| A full groove returns after a build | Treat the drop as FULL and work backwards by the requested number of bars. |

**Save cues** should commit the current track's approved IN and OUT together. **Save pair** should retain the two-record arrangement. Neither should overwrite the other silently. Keep the existing eight hot pads independent. The Inspector and waveform edits should remain drafts until explicitly approved. Session restoration may preserve an experiment without treating it as a vote.

Proposed local feedback record, using camelCase field names:

- Record a unique eventId, savedAt, trackId, optional partnerId, cueRole, scope and analysisVersion. Use a content identifier in place of a personal file path.
- Store suggestedSeconds, previousSavedSeconds, savedSeconds, deltaBeats, barCount, sourceBpm, gridConfidence, stem changes around the point and the reason for the suggestion. Compute deltaBeats as (savedSeconds − suggestedSeconds) × sourceBpm / 60. Leave it empty if there was no suggestion.
- Keep the original suggestion frozen throughout the edit. Emit an event only after the save succeeds. An explicit first acceptance is useful even with zero displacement. An identical repeat save is a no-op. Log only changed roles on subsequent saves. Do not count drags, auditions, cancellations, auto-restoration or engine-driven anchor shifts as independent preferences.
- Keep a revision history for diagnosis, but use the latest approved version per track, role and context for learning. Keep general track choices separate from pair-specific exceptions. Support inspecting and clearing feedback. Avoid exporting the history by default.
- Begin with reporting acceptance rate, median signed and absolute timing corrections, and the breakdown types the DJ consistently prefers. Compare predictions on held-out tracks before enabling personalisation. Repeated edits to one song must not dominate the learner.

In 0.19 the existing Save action replaces the saved directional pair. The crate can also restore edited marks. Neither operation currently records suggestion-versus-final training examples. The track defaults and feedback log above remain proposed. Version 0.19 prioritised browsing and precision editing.

### Recommended next experiment

Prioritise the first two milestones before adding another effect. Annotate a small reference set with the DJ's preferred OUT, OFF, IN and FULL positions, acceptable alternatives, vocal start, bass withdrawal and first clean kick. Include examples with no usable vocal break so the system can learn to abstain.

For each track, report the proportion of suggested starts within one beat and one bar of the annotations, the number of unhelpful suggestions and missed breaks. For each pair, record whether the first proposed two-bar handoff was kept, nudged, replaced or abandoned. Keep an untouched group of tracks for evaluation. Document ambiguity when more than one entrance is musically defensible.

Render three 20-second excerpts at matched loudness with the same handoff. Start with a simple fader reference. Compare the selected stem strategy and a more adventurous effect treatment. Ask separately about timing, vocal collision, bass continuity, artefacts and musical preference. This makes feedback actionable even when the DJ likes the effect and dislikes its placement.

## 15. Ideas discussed and design decisions

| Original idea | Current coverage | Further direction |
|---|---|---|
| “What's the perfect next record?” | Track ranking, direction, Find best and learned votes | Explain trade-offs and plan several steps ahead |
| Obvious break, two bars and in | QuickMix, two-bar windows and bass withdrawal scoring | Prefer a simple exit when the evidence for a complex transition is weak |
| Keep A's voice and hats, bring B's bass and kick | Voice, hats, loop, drums and bass routing | Drag independent entry and release points for each part |
| Extend a vocal by two bars | Short hook and continuing-phrase modes | Select an arbitrary sung phrase and give it an independent duration |
| Create a breakdown at the handoff | Eight effects and combinations | Triggerable performance pads, reusable effect chains and placement suggestions |
| Hear what the model separated | Six-lane Inspector with solo, mute, zoom, audition and cue transfer | Side-by-side A/B inspector with source/master comparison and private preview |
| Named automatic hot cues | Suggested vocal breaks and structural points available from menus | Separate V1, VB1, D1, VB2, D2 and OUT markers with manual correction and undo |
| See the mix directly in the main window | Drawn A/B windows, start/end tools, zoom, nudge and rehearsal | A single shared timeline with linked landing handles and optional simplified controls |
| Use two decks like turntables | Persistent decks, safe loading, eject, manual fader, tempo, volume and phones | MIDI mapping, tactile control, independent cue mix and tested hardware profiles |
| Prepare bridges for the five best choices | Background bridge pool | Cache multiple approaches per pair and give the DJ a fast preview queue |
| Five on the Floor | Two-to-five-record role-based mashup | Reduce muddiness through dynamic bass ownership and spectral masking checks |
| Strauss with synthpop and French house | Concept and timing relationship established | Variable-tempo waltz alignment and three independently scheduled decks |
| Ask the app in ordinary language | Existing controls can express part of the desired result | A local intent parser, editable plan and explicit preview before performance |
| Install each build with minimal interruption | Project-local signed build and guarded installer | Reliable local release workflow, dependency checks and signed distribution without private audio |

The product test is whether a DJ can choose a record, hear why it belongs next, change the decisive moment and play a convincing transition without losing the current deck. A good default should make the obvious two-bar handoff easy. The more elaborate tools should remain available for the occasions when a longer, layered mix earns its place.
