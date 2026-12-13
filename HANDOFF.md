# FM-1 groovebox firmware: handoff notes

Custom GPL-3.0 groovebox firmware for the M-Vave FM-1, designed in Figma and refined in a web prototype first.

## Where things are
- **Web prototype:** `prototype/index.html`. It's a single file with Web Audio sound and a canvas drawn at the Figma coordinates ×3. It's also published as a claude.ai artifact: https://claude.ai/artifact/8vaX5ckwrhFmWPykp5zP9s
- **MIDI sync spec** (Claude doc): https://claude.ai/artifact/7kKCGrae9BH9wpnk9ygf2C
- **Figma file:** https://www.figma.com/design/CObF1PqgFlCXNLwTIvc8KK/Untitled
- **Firmware:** `Felucca/`, a submodule pointing at our fork, https://github.com/mrpaulkotz/Felucca. Work goes on its `equator` branch.
  - `origin` is the fork. `upstream` is https://github.com/hugelton/Felucca, which can fetch but not push.
  - To take a Felucca release: `git fetch upstream --tags`, then `git merge vX.Y.Z` on `equator`.
- **Build:** `./build-firmware.sh` at the top of the repo. See "Building" below.
- **Reference firmware:**
  - Sloop: `sloop-fm1/`, a submodule of https://github.com/isod89/sloop-fm1. It's a Felucca fork with the stable MIDI clock.
  - fm1_open: M-Vave's official kit, from open.m-vave.com/fm1-workbench. Not cloned.
- After a fresh clone, run `git submodule update --init --recursive`. Felucca has two submodules of its own: `firmware/engines` and `firmware/bsp`.

## Style of working
- Plain, direct language, without em dashes.
- Iterative: small changes, test, show, then ask.
- The user does all git commits.
- Sound aim: 1970s tropicalia via minimal techno and lo-fi. Cottage-y, not big. Good sounds from the start, not endless tweaking. Liked firmwares: JIANT, Mutable Dreams, H1.

## Hardware and controls
- **Screen:** 240×240, RGB565, drawn in 16-row bands.
- **Encoders:** 7 in total.
  - ①②③④ are the main controls.
  - P is presets/instrument.
  - A is algorithm/variation.
  - S is select/page.
- **Buttons:**
  - Oct+ goes into a level; Oct− goes out.
  - Home, Sel, Edit, FX, REC and Play.
- **Keyboard:** 27 keys. The 16 white keys are steps 1–16.
- **Audio:** 44.1 kHz, 128-sample blocks.

## Structure
- Song → blocks → parts (A–H) → up to 4 tracks → sequences.
- **Parts:**
  - A part is 1–16 bars in the song's time signature.
  - Every sequence restarts at the start of each block, loops, and is cut off at the block end.
  - The part page shows ×N, the number of times each sequence plays per block.
- **Sequences:** 1–64 steps, all shown on screen as 4 rows of 16. ④ picks the row the white keys play.
- **Default song:** one block of part A, empty 16-step sequences, 4/4, and reverb/delay mix at 0.
- **Play:** a single tap plays the song once; a double tap plays it on a loop, with a loop icon. On the sequence screen, Play loops the part only.

### Song screen
- S jogs by bar. ① is BPM, ② the time signature, ③ the block's part, ④ the block (past the last: Add block).
- ③ continues past the parts:
  - "+" is New part.
  - "−" is Remove block.
  - Oct+ confirms; Oct− cancels.
- Edit on a block opens Change part; Oct+ on "+" opens Add block.
- New part offers Blank, 13 equatorial genre seeds, or Copy. Holding Sel previews a seed.
- Home toggles between Song and the Mixer.
- Holding Home shows labels.

### Saving (core only; the flow will be revisited)
- 8 song slots. A SAVE tap saves the song into its slot ("Saved to slot n"). Holding SAVE (0.6 s) opens the Songs list: S picks a slot, OCT+ loads it (an empty slot: a new song in it), a SAVE tap saves into it, OCT− goes back. The song saved last loads at power-on.
- `eq_save.c`: 9 areas of 7 sectors (28 KB, the largest possible song) for 8 slots. A save writes into the area no slot holds and commits with its header last, so a power cut mid-save keeps the old copy. At power-on the newest valid copy of each slot wins.
- Saved: the song (`eqs`: name, time signature, blocks, parts, instruments, track effects, Mixer, mutes), the tempo, each track's envelope, the sequence headers, each sequence's steps up to its length, the performance FX recording. A song is named "Song n" after its slot when saved.
- Where: Felucca's user-sample slots (0xA0000..0xD7FFF, 8 areas) and its project slots (0x97000..0x9DFFF, the 9th). In the EQUATOR build the web editor's sample uploads are refused (`editor.c`) and Felucca project saves are refused (`storage.c` `st_save_to`), so nothing else writes there.
- Saving and loading stop playback. Erasing the 7 sectors silences the audio for about 0.3 s.
- Host checks: a save/load round trip restores everything exactly (FX recording included); 10 saves of one slot rotate through the areas; all 8 slots fill; a torn newest copy falls back to the older one; power-on loads the slot saved last.
- Format version `EQF_VER` 2 (the Track FX and Mixer EQ changed `eqs`). Songs saved by an earlier build read as empty slots.
- Not yet: renaming songs, deleting a slot, an unsaved-changes warning before loading.

### MIDI clock
- MENU (GLO tap) > MIDI > CLOCK: INT, USB or TRS. It's a device setting in EQUATOR (bits 1–2 of `ui_idle`, favorites.factory[15][10]; Felucca keeps it per project, but EQUATOR saves no Felucca projects). `eq_clock_ui` copies it into `song.g[G_CLOCK]` each frame. SCREEN WAKE is hidden to make room (the tab holds 8 rows).
- Felucca's follower does the work (`midi_clock.c`): the tempo from every 6 pulses, the position between pulses interpolated but never past the next one, Start / Continue / Stop, and a stop after 0.5 s without pulses ("No clock (USB)"). `events_block` passes our player both the block's samples and the clock's units (`eq_play_block(n, units, ext)`).
- `eq_play.c`: synced, the clock's units are the truth (a 1/16 = a quarter of `MIDI_CLOCK_GRID`, times Half time) and the in-step sample position follows them, so nothing drifts. The first pulse after Start or Continue is the downbeat; the step moves on the next.
- External Start plays from the top: the part on a loop on the Sequence page (or the FX screen opened from it), else the song on a loop. Continue goes on from where the last Stop left it. Stop keeps the place, as a PLAY tap does. PLAY on the device also starts, then waits for pulses (0.5 s, then "No clock").
- While synced the Song screen shows the source after the tempo ("119 USB") and ① doesn't change the tempo.
- Not yet: Song Position Pointer (a DAW's Continue from another place starts from ours), sending clock out, a count-in when recording to an external Start.
- Host checks: 96 pulses at 21 ms give 15 steps (95 intervals) and 119 BPM; Stop keeps step 15; Continue + 24 pulses reaches 18; no pulses for 0.8 s stops it with "No clock (USB)".

### Mixer
- S cycles through: Levels & Pan, Reverb, Delay, Compressor/Limiter, EQ. (No Filter page: the DJ filter performance effect does that.)
- White keys 1–5 select channels: 1–4 are the tracks, 5 is Master. A tap selects that channel alone; a double tap (within 320 ms) adds it to the ones selected before. Turning an encoder changes all the selected channels.
- The selected channels show at the top right.
- **Levels & Pan:** ③ pan, ④ level. ① and ② do nothing.
- **Compressor/Limiter:** ④ amount. The Master's compressor comes after the reverb and delay returns and the performance FX (`eq_master_fx`: the wet is summed in `eq_pfx_master` first), so it compresses them too. A track's compressor comes before its sends: the reverb and delay are shared, so they can't sit after one track's compressor.
- **EQ:** ① low gain, ② mid gain, ③ mid freq (200 Hz–5 kHz), ④ high gain, ±12 dB. On every channel, Master included (`eqs.eq[5][4]`; tracks in `eq_track_fx` after the compressor, Master in `eq_master_fx` after its compressor). With several channels selected, a turn starts from the leftmost one's value and sets them all to it. The strips show low/mid/high as bars around a zero line.
- **Reverb and Delay:** there's one reverb and one delay for the song. Each track sends to them after its fader, and they return before the performance FX. Master has no send, so key 5 is off on these pages.
  - Reverb: ① Type (Hall, Room, Plate, Spring), ② Size, ③ HF damp, ④ Mix. HF damp is a low-pass inside the reverb's feedback loop in all of Felucca's models (Room: the comb filters' damping; Spring: 9 kHz down to 1.3 kHz; Hall: `HL_KD`), so higher values make the highs die away faster.
  - Delay: ① Type (Tape, Digital, Ping), ② Time, ③ Feedback, ④ Mix.
  - Mix is per track, and the faders show it. The other settings are shared by all tracks.
  - Why shared: Felucca has one reverb, one delay and one chorus for all tracks, because the delay buffer alone takes 128 KB of the ~360 KB pool. Four of each wouldn't fit.

### Part screen
- ① and ② do nothing. ③ the part's length in bars, ④ the track. P and A change the selected track's instrument.

### Track pages
S cycles through: Instrument, Sequence, Chord (melodic tracks only), Feel, Rolls, Track FX 1, Track FX 2. Entering a track (OCT+ from the Part screen) opens Instrument. On the track pages, ENV jumps to Instrument, SEQ to Sequence and FX to Track FX 1 (FX opens the performance FX from every other screen). Holding GLO and turning S switches track and keeps the page (Chord falls back to Sequence on a drum track); letting go of GLO after that doesn't open Felucca's menu.
Holding REC (0.6 s) on any track page asks "Clear what?": S picks, OCT+ clears, OCT− cancels (everywhere else, holding REC still asks to clear the performance FX recording). `eq_clear` in `eq_ui.c`.
- Sequence: this track's steps in this part (its length stays). A sequence used by more than one part clears in all of them, as it's the same sequence.
- Track: its sequences in every part, its Track FX 1 and 2 back to new (Tremolo and Drive, both off; `eq_fx_default`), and its envelope back to the preset's. Instrument and Mixer stay.
- Part: every track's sequence in this part.
- Song: every sequence, and every track's effects and envelope. Blocks, parts, instruments, the Mixer and the tempo stay.

The effects run in page order, each on what the pages before it made: instrument → Track FX 1 → Track FX 2, then the Mixer's compressor and EQ.
- **Instrument:** P instrument, A variation (only here and on the Part screen). P goes Felt kit, Percussion, Mallet, Organ, Pad, Voices: the melodic ones together, so moving between them never passes a drum kit.
  - Melodic ↔ drum converts the steps (`eq_set_inst`, `eq_to_drums`, `eq_to_melodic` in `eq_song.c`) and keeps the other kind's data, so going back restores it.
    - Melodic → drum: each note goes to a lane by pitch. The sequence's pitches, low to high, are spread over the lanes in `EQ_LANE_UP` order (kick, snare, rim, hat; conga lo, conga hi, guiro, shaker). The whole melodic step (note, level, roll, roll time, chord: 21 bits) is kept in bits 9–15 of the four lanes. Every lane write keeps those bits (`EQ_KEEP`).
    - Drum → melodic: a hit with a kept note gets it back, at the hit's level. A new hit gets its lane's note (C3, G3, C4, G4 by `EQ_LANE_PITCH`). Kept ties come back. Each lane's level and roll are kept in the step's three spare bytes (`m.rsv`). Roll time doesn't fit, so it comes back as 1 step.
    - Edits made in between win: a hit removed loses its note, a note removed loses its hits.
    - Host checks: Organ → Felt kit (one hit removed, one added) → Organ restores everything else exactly; repeated round trips are byte-identical. ① attack, ② decay, ③ release, ④ sustain.
- **Sequence:**
  - ① time signature, ② lane, ③ length, ④ row.
  - OCT+ goes down from the row into its steps (note edit, melodic tracks): ④ moves between steps, ③ sets pitch ±3 octaves. OCT− goes back up to the row; OCT− again leaves to the Part screen. EDIT does nothing on track pages now.
  - Double-tapping a white key makes a tie.
  - **Realtime recording:** on the Sequence page, a REC tap arms it (pale dot; red while recording). Leaving the page or the screen disarms it. Everywhere else REC still arms the performance FX recording.
    - While armed, the keys play the track instead of toggling steps: melodic tracks at the keys' own pitch (F3–G5, black keys too), drums on white keys 1–4 (the lanes). Stopped, they just play.
    - PLAY gives a bar's count-in ("Count-in n" top right, no playhead), then loops the part and records. Arming while it plays records at once.
    - Hits snap to the nearest step. One past a step's middle goes on the next step, which then doesn't play it a second time. Overdub: drum hits are added (an existing hit keeps its feel); a melodic note replaces the step's note, and holding it writes ties. Neutral level (the keys have no velocity).
    - The click: 1.5 kHz on the bar, 1 kHz on the song's beats, added after the master effects and the meters, while recording and during the count-in.
    - GLO + S changes track and keeps recording, on the new track.
    - In `eq_play.c` (`eqr`: a 16-event key queue from the UI, played and recorded in the audio interrupt; `eqk`: the click, rendered in `eq_master_fx`).
- **Chord:** ① key and ② note shown only, ③ the chord, ④ the step. 24 chords, plus Auto, which uses key detection.
- **Feel:** ① swing per sequence, ② lane, ③ Accent/Neutral/Ghost, ④ step.
- **Rolls:** ① lane, ② roll time, ③ roll, ④ step. Ratchet, Bubble, Flam, Drag, Buzz, Bounce, Swell and Strum. Time runs from ½ step to 4 steps, and a long roll plays over the following steps.
- **Track FX 1 and 2:** P picks the effect for the slot (Tremolo, Drive, Phaser, Chorus); new tracks have Tremolo in 1 and Drive in 2, both off. Each slot keeps settings for all four effects (`eqs.tfx`, `eqs.tfp[track][slot][effect][4]`), so flipping P and back loses nothing. A slot runs only when on and its amount is above 0.
  - **Tremolo:** ① shape, ② time, ③ amount (50% by default), ④ on/off.
  - **Drive:** ③ amount, ④ on/off. EQUATOR's own (not in the prototype): tanh(k·x), k = 1 + 9 × amount, scaled so a voice at a quarter of full scale keeps its level. Quieter sounds come up (+7 dB at 100), loud ones round off.
  - **Phaser:** ① feedback (90 = 0.7), ② rate (0.1–5 Hz), ③ amount (100 = half dry, half swept: the deepest notches), ④ on/off. Four all-passes swept 200 Hz–2 kHz.
  - **Chorus:** ① depth, ② rate (0.1–5 Hz), ③ amount (100 = half each), ④ on/off. A line read 2–10 ms back, swung by a sine. One chorus line per track (`eq_chl`, 1 KB each), so if both slots are Chorus only the first runs.
  - The track Compressor and EQ pages are gone: the Mixer's compressor does the same job, and the EQ moved to the Mixer.

### Instruments (P), with 4 variations each (A)
- Felt kit
- Mallet
- Organ
- Percussion
- Pad (Tanpura, Shruti, Ney, Bowed)
- Voices (Cricket, Whistle, Cicada, Coqui)

### Performance FX
- Press FX, then hold white keys 1–12; several at once. ① sets the last one pressed. FX or Oct− goes back.
- The 12: Tape stop, Beat repeat, Echo throw, Wash, Wobble, Radio, Drop, DJ filter, Tremolo, Half time, Freeze, Transpose.
- A REC tap arms recording (a dot top right: pale when stopped, red while recording). While the song plays (not a part on its own), presses, lets-go and ① turns are stored at song steps and played back later. Holding REC asks to clear them (Oct+ clears, Oct− cancels).

## Firmware plan
- **Base:** a fork of Felucca. It's fully open C, with its own sequencer and DSP, Linux/WSL builds and host tests.
- **Why not fm1_open:** its sequencer and engine are a closed library.
- **How to stay mergeable with Felucca:**
  - Felucca builds as one translation unit: `firmware/src/felucca.c` `#include`s every other file.
  - Put our code in new files (for example `eq_seq.c`, `eq_ui.c`) and swap them in on that include list. Leave Felucca's own files untouched where possible.
  - Then upstream merges should conflict mostly in `felucca.c` and `core.h`.
  - Leave `firmware/engines` and `firmware/bsp` untouched. They're separate repos, so hardware fixes (for example new flash chips) come in without merging.
  - Felucca moves fast: 101 commits and about 9 releases in 8 weeks. Merge release tags about monthly, not every commit.
  - What we'd replace (the UI, `seq.c`, `project.c`, `song_chain.c`) is where Felucca changes most. Its fixes there won't apply to us.
  - Felucca's README says third-party forks aren't supported, so expect no help from upstream.
- **Hello world: done.** The About page title (`firmware/src/ui_menu.c`, `menu_document`) says EQUATOR. It's installed and checked on the device.
  - To get there: hold Home, turn A to the SYSTEM tab, turn P to ABOUT, press Oct+.
  - Don't change the `"FELUCCA "` string in `editor.c`. Felucca's web tools check that the device name starts with it (`web/index_pkg.html`).
- **Porting the prototype (in progress):**
  - Our code: `firmware/src/eq_ui.c`. `felucca.c` includes it just before `main.c`, and points the main loop's `ui_input` / `ui_leds` / `ui_draw` at ours. They hand over to Felucca's while its menu is open.
  - Fonts: `tools/build.py` makes `eq_fonts.h`: Inter Tight at the prototype's sizes (20 titles, 16 body, 13 labels, 11 badges, 20 bold part letters). About 60 KB, so reuse these sizes.
  - Renders: `./build-firmware.sh screens` builds, then draws our screens on the host (`tests/eq_render.c`, on Felucca's UI test stubs) to `Felucca/build/eq_screens/*.png`.
  - Our colours are fixed: while we draw, Felucca's palette is set aside (its GREY palette would grey everything).
  - Buttons: Sel is **SCL**. A **GLO** tap opens Felucca's settings menu (not after GLO + S); HOME closes it.
  - Settings, EQUATOR build only: DISPLAY hides STYLE, LARGE and ANIM (`MI_HIDDEN` in `menu_items.c`; `mtab_row` / `mtab_pos` step over them). LEDS gains TEXT LO and TEXT HI: the 14 buttons glow, the keys don't. They are stored as DIM LO / DIM HI with `ui_leds_inv` 3 / 4 (Felucca reads that byte only in INV, so no new settings byte). `eq_leds` now follows LEDS: DIM LO/HI glow buttons and keys, TEXT LO/HI buttons only, OFF and the INV modes nothing.
  - SCOPE (OUT/MIX: whether Felucca's oscilloscope shows the signal after or before its MASTER) and HOME (SCOPE/TRACKS/LEVELS: what Felucca's HOME screen shows) do nothing in EQUATOR, which draws its own screens. Candidates to hide next.
  - Step 1 done and checked on the device: the Song screen, Add block / Change part / New part (Blank, Copy), labels while Home is held, Felucca's menu on GLO.
  - Step 2 done: the Part screen and the Sequence page (`eq_song.c` holds the song and the sequences).
    - Oct+ goes Song → Part → Sequence, and Oct− goes back.
    - The white keys enter steps. On a melodic track a double tap makes a tie. EDIT gives note edit: ③ moves the step, ④ changes the pitch.
    - SCL held + keys 1–4 mutes tracks.
    - Memory: 48 sequence slots of 64 steps × 8 B (24 KB, in Felucca's `.pool`).
  - Step 3 (playback) is built and rendered, but not yet checked on the device. It's in `eq_play.c`.
    - Felucca's own sequencer is switched off by one hook in `seq.c` (`events_block`, `#ifdef EQUATOR`; `felucca.c` defines it). Ours runs there, in the audio interrupt, once per 32-sample block.
    - Felucca's four tracks play our four. Its engines and presets stand in for our instruments (the `EQ_SND` table): a variation (A) picks the preset.
    - PLAY plays the song once from where S put it. A double tap plays it on a loop. On the Sequence page, PLAY loops that part from its start.
    - Swing is per sequence: it delays the odd steps. Entering a step while stopped plays it.
    - Not yet: the LEDs following the playhead.
  - Step 4 (track pages) is built and rendered, but not yet checked on the device. S on the Sequence page goes through Sequence, Feel, Rolls and Env.
    - Feel: ① lane, ② swing, ③ step, ④ Ghost/Neutral/Accent. Rolls: ① lane, ② roll time, ③ step, ④ roll. On both, a white key picks the step.
    - Rolls play from a small per-track queue in `eq_play.c`, so a long roll carries on over the next steps.
    - Env sets Felucca's own ADSR on the track (`P_ATK`, `P_DEC`, `P_REL`, `P_SUS`). A preset change resets it. Felucca's DRUM engine shapes its own hits, so Env may do little on the kits.
  - Step 5 (Chord page) is built and rendered, but not yet checked on the device. It sits between Sequence and Feel, on melodic tracks only.
    - ① shows the key (grey badge: not changed here), ② the step's note, ③ moves the step, ④ picks the chord: Single, Auto, then the prototype's 22.
    - Auto fits the key the part's other tracks are in. That's the prototype's key detection (Krumhansl-Kessler) in integer maths, in `eq_song.c`. It agrees with the prototype's floating-point version on 19,993 of 20,000 random note sets; the rest are near-ties.
    - The UI works the keys out again after every input (`eq_keys`). The player only looks them up, so the audio interrupt stays cheap.
    - Rolls play every note of a chord. Strum spreads the notes 30 ms apart, scaled by the roll time. A chord is quieter by its size (n^-1/3), as in the prototype.
    - `m7♭5` is spelled `m7b5`: the font has no ♭.
  - Step 6 (Comp, Tremolo and EQ pages) is built and checked on the host, but not yet on the device. It's in `eq_fx.c`.
    - One more hook, in Felucca's `fx.c` (`mix_part`, `#ifdef EQUATOR`): after its DIST, INSERT and SLICER, before its level, pan and sends.
    - The chain was the prototype's (compressor → EQ → tremolo). Since the rework it follows the page order: tremolo → drive → compressor (with its saturation and make-up) → low shelf 200 Hz → mid peak (Q 1, 8 frequencies) → high shelf 5 kHz. Each stage costs nothing while it's at rest.
    - The settings are per track, in `eqs.fx` (`eq_song.c`).
    - There's no maths library in the firmware, and no 64-bit divide (`__udivdi3`). So `tools/gen_eq_tables.py` (run by `build.py`) makes the EQ biquads (Q28, Web Audio's formulas, one per gain step), plus sine, tanh, log2 and exp2 tables.
    - Measured on the host (`./build-firmware.sh screens` prints these): the EQ is within 0.2 dB of its design, tremolo 100% square gives −3 dB, and compressor 100 brings an 18 dB spread down to about 2 dB.
    - The compressor works out its gain once per 32-sample block and ramps it across the block. Its make-up gain targets about +4 dB × Amount at typical levels; tune this by ear.
    - The tremolo is locked to the song position while playing (the prototype's wasn't).
    - Felucca's SPREAD is turned off on our tracks (`eq_sound`), because our effects work on the mono sum.
    - CPU: the biquads use 64-bit multiplies per sample. If all four tracks with every effect on crackle, that's the place to look.
  - Step 7 (the Mixer) is built and rendered, but not yet checked on the device. A HOME tap opens it from the Song screen; from any other screen, a HOME tap goes back to Song. Holding HOME still shows the labels.
    - White keys 1–5 select channels (5 is Master); the encoders change all the selected ones. Pages (S): Levels & Pan, Compressor/Limiter, Reverb, Delay (Filter was removed in step 8).
    - Level, pan and the two sends write Felucca's own track `P_LEVEL` (dB = (v − 112) / 2), `P_PAN`, `P_REV`, `P_DLY` (`eq_mix_apply`, again after every sound change).
    - The Reverb and Delay settings write Felucca's globals: `G_RTYPE`, `G_RSIZE`, `G_RDAMP`, `G_DTIME`, `G_DFDBK`, `G_DCOLOR`.
    - Stand-ins: Plate uses Felucca's Hall. Felucca's delay is mono, so Tape, Digital and Ping are only its tone colour (dark, bright, between). Felucca has no 1/4T or 1/2T delay time, so those two are left out of our list.
    - The Filter page (one knob, low-pass ↔ high-pass, Q 0.9) and the Compressor/Limiter (the prototype's one knob, up to 20:1) are ours, in `eq_fx.c`, on each track after its page effects. The Master channel's level, pan, filter and compressor are in `eq_master_fx`: a third hook, in `fx.c mix_block`, before Felucca's MASTER and limiter.
    - Meters: the tracks' come from Felucca's `t->peak` (read and cleared each drawing), the Master's from ours. The screen redraws 20 times a second while playing.
  - Step 8 (performance FX) is built and rendered, but not yet checked on the device. `eq_pfx.c`; the Mixer's Filter page is gone (the DJ filter replaces it).
    - Ours, on the master (`eq_pfx_master`, called from `eq_master_fx`, before the Master's pan, level and compressor): Wobble, Radio, DJ filter (Q 2.5, `EQ_BQ_DJ`), Tremolo, Freeze, Tape stop. In the sequencer (`eq_play.c`): Beat repeat, Drop, Half time, Transpose.
    - Felucca stand-ins: Echo throw is Felucca's ECHO THROW (all delay sends full, feedback at least 0.7, higher with the setting); Wash is its REV THROW (all reverb sends full, size at least the setting) with the dry sound ducked as in the prototype. Our `fx.c` master hook now runs before Felucca's FX-layer path so this works.
    - Freeze and Tape stop share Felucca's slicer buffer (`sl_buf`, 32 KB, borrowed for good: 8192 stereo frames at 22.05 kHz). The last one pressed plays. Freeze's slice is capped at about 250 ms (the prototype allows 500). Tape stop keeps the full 0.2–2 s.
    - The recording: up to 256 events (2 KB, `.pool`). Settings and the recording aren't saved yet.
    - RAM: the pool has 9.4 KB spare; the build requires 8 KB. Little room left for buffers.
  - Step 9 (our instruments, part 1) is built and rendered on the host, not yet heard on the device. Felt kit, Mallet, Organ and Percussion are now the prototype's sounds; Pad and Voices are still Felucca stand-ins.
    - `eq_eng.c` is a new Felucca engine (ENGI_EQ, last in `engines.c` ENGINES, `#ifdef EQUATOR`; `core.h` NENGINES +1, and an entry each in `midi_control.c` MIDI_CC_ENG and `fx.c` ENG_VCOST). Felucca still does voices, the Env page ADSR, level, pan and sends.
    - The sounds are data: `tools/gen_eq_patches.py` transcribes the prototype's `voice()` (oscillators, noise, glides, the prototype's G and EN envelopes, Web Audio filters) into `build/gen/eq_patches.h`. Edit sounds there, in the prototype's units.
    - Presets: one per instrument and variation (P_E0 instrument, P_E1 variation), with the prototype's Env defaults. Drum and percussion lanes are notes 36–39.
    - Velocity follows the prototype's curve, (v/100)^1.5 × 1.25.
    - The prototype's final 8.5 kHz low-pass is now on our master (`eq_master_fx`, after the compressor).
    - `./build-firmware.sh screens` also writes every sound to `Felucca/build/eq_sounds/*.wav` (A4 for melodic ones).
    - Still to do: Pad (Tanpura, Shruti, Ney, Bowed) and Voices (Cricket, Whistle, Cicada, Coqui). They need AM and vibrato LFOs, filter sweeps, a wave-shaper and pitch curves.
    - CPU per voice is unmeasured on the device; the cost table entry is a guess.
  - Usability rework (from using the device) is built and rendered on the host, not yet checked on the device. The controls are as described under Song screen, Part screen, Mixer and Track pages above.
    - The Env page became Instrument, the first track page. P and A work only there and on the Part screen, so the other pages lose the P/A row and the step grid moved up.
    - Tremolo has an on/off switch now (`FX_TON`) and starts at 50%. Drive is new (`FX_DRV`, `eq_drive` in `eq_fx.c`).
    - Host checks: tremolo switched off is 0 dB; Drive 100 lifts a quiet sine by 7.3 dB and keeps a quarter-scale one within 1.7 dB; the Mixer's tap / double tap gives tracks 1, 2 and M.
- **RAM after MIDI clock sync:** .data+.bss 68,908 B of 73,728 (4,820 spare; the build requires 4,096). The pool is 359,260 of 368,640. Image 536,756 B.
- **Flash budget:** the app slot is 581,564 B. The build hides Felucca's CC0 samples (126 KB; its SAMPLE and SLICE engines then play a sine). After the track page rework the image is 528,600 B, so about 52 KB is free.
- **Port order:**
  1. Screens and controls.
  2. The sequencer.
  3. MIDI clock, per the spec. It follows the clock pulse by pulse, with no drift.
  4. Our instruments as our own DSP. Felucca's engine interface (`firmware/engines/src/felucca_engine.h`) is a clean place to add them. Some could start from its DRUM, PHYS (modal) and FM6 engines.
- **Limits to plan for:**
  - RAM: Felucca's build already uses 62 KB of the 72 KB. Our sequences live in the `.pool` region instead (350 KB of 368 KB used after step 2).
  - Freeze, Beat repeat and Tape stop need audio buffers. They'll probably have to share the delay's.
- **Not done in the prototype:**
  - save/load
  - tremolo locked to the beat
  - flam/drag grace notes before the beat
  - updating the Figma frames to match the prototype
  - the claude.ai artifact still shows the version before the mixer changes
- **Deferred:** rework the reverb and delay types and the instruments after studying Felucca's engines and `fx.c`. Ping isn't a real ping-pong yet: the three delay types only differ in tone. Felucca's reverb has Room, Spring and Hall models.

## Building
- `./build-firmware.sh` builds `Felucca/build/felucca.fwsc`. Arguments go to Felucca's `build.sh`, for example `--release 1.0`.
- `./build-firmware.sh serve` builds, then serves the installer at http://localhost:8000/webapp/installer/ (Chrome or Edge). It installs our build, not Felucca's release.
- The build runs in a Debian container (image `equator-fm-build`, made on the first run), because the font step needs libraqm. Homebrew can't install it here: the Command Line Tools are too old for macOS 14.
- Needs:
  - Docker Desktop running.
  - The JieLi toolchain in `~/.jieli/toolchain` (`Felucca/tools/get_toolchain.sh`).
  - The AC79 SDK in `~/fw-AC79_AIoT_SDK` (the clone command is in `Felucca/BUILDING.md`).
- Roll back with M-Vave's M-UPGRADE, or the installer's return to the official V15/V16. If the FM-1 won't start at all, recovery needs FM-1-transporter.
