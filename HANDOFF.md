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
- Sound aim: 1970s tropicalia via minimal techno and lo-fi. Cottage-y, not big. Overall the sounds have a natural, earthy, synthetic vibe: sines with small pitch drops, filtered noise, felt-like low-passes. New sounds should fit that (no buzzy squares or bright 808-style tones). Good sounds from the start, not endless tweaking. Liked firmwares: JIANT, Mutable Dreams, H1.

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
- S jogs by bar, stopped or playing (while playing the song jumps there at once: `eq_play_jump`). ① is BPM, ② the time signature, ③ the block's part, ④ the block (past the last: Add block).
- Holding OCT+ and turning ④ moves the selected block left or right. On the Song screen OCT+ acts when it's let go, and not at all if ④ moved a block while it was held.
- ③ continues past the parts:
  - "+" is New part.
  - "−" is Remove block.
  - Oct+ confirms; Oct− cancels.
- Edit on a block opens Change part; Oct+ on "+" opens Add block. Add block, Change part and New part pick with ④.
- New part offers Blank, 13 equatorial genre seeds, or Copy. Holding SCL on a seed loops a take of it; OCT+ keeps the take heard.
- Limits: 8 parts (A to H), 32 sequences a song (a new part takes 4, one per track; each extra sequence made on a track page takes 1), 16 sequences a track, 64 blocks. Blank sequences no part plays are freed by themselves (`eq_seq_gc`); S past a track's last sequence on the Part screen makes one new blank one and goes no further while it's blank (it used to make one per click and never free them, which ran the 32 out early). A part stays made when no block plays it; Delete part (hold REC on the Part screen) frees its letter and sequences. "+" and New part are always offered; when a limit is hit, choosing them names it (`eq_part_room`).
- Home toggles between Song and the Mixer.
- Holding REC on the Song screen or the Mixer asks what to clear: Delete song, Clear song (picked first), Clear performance FX. S or ④ picks, OCT+ does it, OCT− cancels. Delete song erases the slot in flash (`eq_erase_slot`) and opens a new song in it; Clear song empties every sequence and resets the track effects and envelopes but keeps blocks, parts, instruments, Mixer and tempo.
- Holding Home shows labels.

### Saving (core only; the flow will be revisited)
- 8 song slots. A SAVE tap saves the song into its slot ("Saved to slot n"). Holding SAVE (0.6 s) opens the Songs list: S picks a slot, OCT+ loads it (an empty slot: a new song in it), a SAVE tap saves into it, OCT− goes back. The song saved last loads at power-on.
- `eq_save.c`: 9 areas of 7 sectors (28 KB, the largest possible song) for 8 slots. A save writes into the area no slot holds and commits with its header last, so a power cut mid-save keeps the old copy. At power-on the newest valid copy of each slot wins.
- Saved: the song (`eqs`: name, time signature, blocks, parts, instruments, track effects, Mixer, mutes), the tempo, each track's envelope, the sequence headers, each sequence's steps up to its length, the performance FX recording. A song is named "Song n" after its slot when saved.
- Where: Felucca's user-sample slots (0xA0000..0xD7FFF, 8 areas) and its project slots (0x97000..0x9DFFF, the 9th). In the EQUATOR build the web editor's sample uploads are refused (`editor.c`) and Felucca project saves are refused (`storage.c` `st_save_to`), so nothing else writes there.
- Saving and loading stop playback. Erasing the 7 sectors silences the audio for about 0.3 s.
- Host checks: a save/load round trip restores everything exactly (FX recording included); 10 saves of one slot rotate through the areas; all 8 slots fill; a torn newest copy falls back to the older one; power-on loads the slot saved last.
- Format version `EQF_VER` 3 (12-byte steps in 32 sequences). Version 2 songs still load (`eqf_get_v2`): the first 32 sequences in use are kept, melodic steps keep note, level, roll, roll time and chord, drum hits keep level, roll and roll time at pitch 0. A part whose sequence didn't fit gets another of its track's, or a new empty one. Saving writes version 3. Songs older than version 2 read as empty slots.
- Not yet: renaming songs, an unsaved-changes warning before loading.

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
- Holding REC asks: Clear part (every track's steps in this part) or Delete part (out of every block, its sequences freed; the only part can't be deleted).
- Holding SEQ (0.6 s) opens "Copy or link" for the selected track's sequence. ④ picks what, OCT+ goes on, then ④ picks the part and OCT+ does it; OCT− steps back, then cancels.
  - **Copy to a part:** the other part gets its own copy. If the target part shares its sequence with another part, the copy goes into a new sequence so the other part keeps its own (`eq_copy_do`).
  - **Link to a part:** the other part plays this same sequence (`eq_link_do`: its `pseq` points at the same slot), so an edit in either part changes both. The sequence it played before is freed unless a third part plays it. Parts linked already aren't offered.
  - **Unlink** (offered while linked): this part gets its own copy; the others stay linked to each other.
  - Linked tracks show a chain icon after the instrument on the Part screen and after the title on the track pages. Clear sequence and Clear part on a linked sequence clear it in every part that plays it.
  - Memory: the 32 slots are fixed RAM (24 KB) either way, but a link takes no slot of its own, so it leaves more for new parts, and a save stores the one sequence once (smaller save).

### Track pages
S cycles through: Instrument, Sequence, Chord (melodic tracks only), Feel, Rolls, Track FX 1, Track FX 2. The page's name is at the top right with the S badge; the track name stays top left (a long message there drops to the body font, and the count-in shows there in red). Entering a track (OCT+ from the Part screen) opens Instrument. On the track pages, ENV jumps to Instrument, SEQ to Sequence and FX to Track FX 1 (FX opens the performance FX from every other screen). Holding GLO and turning S switches track and keeps the page (Chord falls back to Sequence on a drum track); letting go of GLO after that doesn't open Felucca's menu.
Holding REC (0.6 s) on any track page asks: Clear sequence or Reset track. S or ④ picks, OCT+ does it, OCT− cancels (on the FX screen it asks to clear the performance FX recording). `eq_clear_open` and `eq_clear` in `eq_ui.c`.
- Clear sequence: this track's steps in this part, which clears its feel, chords and rolls too, and its swing back to 50%. Its length stays. A sequence used by more than one part clears in all of them, as it's the same sequence.
- Reset track: its sequences in every part, length 16 and 4/4, the instrument back to the track's default (track 1 Felt kit, 2 Mallet, 3 Organ, 4 Percussion) at variation 1, Track FX 1 and 2 back to new (Tremolo and Drive, both off; `eq_fx_default`), and the envelope back to the preset's. The Mixer stays.

The effects run in page order, each on what the pages before it made: instrument → Track FX 1 → Track FX 2, then the Mixer's compressor and EQ.
- **Instrument:** P instrument, A variation (only here and on the Part screen). P goes Felt kit, Percussion, Mallet, Organ, Pad, Voices: the melodic ones together, so moving between them never passes a drum kit.
  - Melodic ↔ drum converts the steps (`eq_set_inst`, `eq_to_drums`, `eq_to_melodic` in `eq_song.c`) and keeps the other kind's data, so going back restores it.
    - Since drum hits carry a pitch, the conversion no longer keeps the other kind's data: it's a one-way translation each time.
    - Melodic → drum: each note goes to a lane by pitch. The sequence's pitches, low to high, are spread over the lanes in `EQ_LANE_UP` order (kit: kick, snare, hat, open hat, cowbell, rim; percussion: log, conga lo, conga hi, wood block, guiro, shaker). Level, roll and roll time carry over, at pitch 0. Ties are dropped.
    - Drum → melodic: each step's lowest lane with a hit becomes a note: the lane's pitch (`EQ_LANE_PITCH`: C3, E3, G3, C4, E4, G4) plus the hit's pitch, kept within C1..C7. Level, roll and roll time carry over.
  - ① attack, ② decay, ③ release, ④ sustain.
- **Sequence:**
  - ① time signature, ② length, ③ lane (drums), ④ row.
  - OCT+ goes down from the row into its steps (note edit), onto the row's first note (drums: its first hit on the lane). ④ moves between steps, ③ sets the pitch: melodic notes C1..C7; a drum or percussion hit −24..+24 semitones from its own sound. On drums ② changes lane. A white key there toggles the step and moves to it. OCT− goes back up to the row; OCT− again leaves to the Part screen. EDIT does nothing on track pages now.
  - A drum hit's pitch moves its oscillators and their own filters (`eqe_pitch`, `V->dp` in `eq_eng.c`); the kit's shared bus filter stays put. On the grid, a pitched hit has a small dark bar at its top (up) or bottom (down).
  - Steps are 12 bytes: 6 lanes of 16 bits for drums (bits 0–1 level, 2–5 roll, 6–8 roll time, 9–14 pitch), or note, level, roll, roll time, chord and 4 custom chord intervals for melodic tracks. 32 sequences of 64 steps (24 KB in `.pool`, as before).
  - Double-tapping a white key makes a tie.
  - **Realtime recording:** on the Sequence page, a REC tap arms it (pale dot; red while recording). Leaving the page or the screen disarms it. Everywhere else REC still arms the performance FX recording.
    - While armed, the keys play the track instead of toggling steps: melodic tracks at the keys' own pitch (F3–G5, black keys too), drums on white keys 1–6 (the lanes). Stopped, they just play.
    - PLAY gives a bar's count-in ("Count-in n" top right, no playhead), then loops the part and records. Arming while it plays records at once.
    - Hits snap to the nearest step. One past a step's middle goes on the next step, which then doesn't play it a second time. Overdub: drum hits are added (an existing hit keeps its feel); a melodic note replaces the step's note, and holding it writes ties. Neutral level (the keys have no velocity).
    - The click: 1.5 kHz on the bar, 1 kHz on the song's beats, added after the master effects and the meters, while recording and during the count-in.
    - GLO + S changes track and keeps recording, on the new track.
    - In `eq_play.c` (`eqr`: a 16-event key queue from the UI, played and recorded in the audio interrupt; `eqk`: the click, rendered in `eq_master_fx`).
- **Chord:** ① key and ② note shown only, ③ the chord, ④ the step. Single, Auto (key detection), the prototype's 22, then 5, min add 9, 9sus4, 7b9, 7#9, maj7#11, min 6/9, maj 13, Quartal and Custom. New chords go before Custom so saved songs keep theirs.
  - **Custom chord:** OCT+ on a note turns its chord into Custom, starting from the chord it had (Auto resolved). ①–④ set the four notes above the root, each Off or −12..+24 semitones from it; the corners show the interval and note name, the middle the chord's notes. OCT− leaves; a white key picking another step leaves too. Turning ③ onto Custom keeps the step's custom notes, or starts from the previous chord if it never had any. Stored per step (`m.civ`).
- **Feel:** ① swing per sequence, ② lane, ③ Accent/Neutral/Ghost, ④ step. Velocities 30 / 78 / 127 (`EQ_VEL`): measured on the host, Ghost is about 14 dB under Neutral and Accent about 5–6 dB over it. A very loud kick's Accent is held back by the master limiter.
- **Rolls:** ① roll time, ② lane, ③ roll, ④ step. Ratchet, Bubble, Flam, Drag, Buzz, Bounce, Swell and Strum. Time runs from ½ step to 4 steps, and a long roll plays over the following steps.
- **Track FX 1 and 2:** P picks the effect for the slot (Tremolo, Drive, Phaser, Chorus); new tracks have Tremolo in 1 and Drive in 2, both off. Each slot keeps settings for all four effects (`eqs.tfx`, `eqs.tfp[track][slot][effect][4]`), so flipping P and back loses nothing. A slot runs only when on and its amount is above 0.
  - **Tremolo:** ① shape, ② time, ③ amount (50% by default), ④ on/off.
  - **Drive:** ③ amount, ④ on/off. EQUATOR's own (not in the prototype): tanh(k·x), k = 1 + 9 × amount, scaled so a voice at a quarter of full scale keeps its level. Quieter sounds come up (+7 dB at 100), loud ones round off.
  - **Phaser:** ① feedback (90 = 0.7), ② rate (0.1–5 Hz), ③ amount (100 = half dry, half swept: the deepest notches), ④ on/off. Four all-passes swept 200 Hz–2 kHz.
  - **Chorus:** ① depth, ② rate (0.1–5 Hz), ③ amount (100 = half each), ④ on/off. A line read 2–10 ms back, swung by a sine. One chorus line per track (`eq_chl`, 1 KB each), so if both slots are Chorus only the first runs.
  - The track Compressor and EQ pages are gone: the Mixer's compressor does the same job, and the EQ moved to the Mixer.

### Instruments (P), with 4 variations each (A)
- Felt kit: Kick, Snare, Rim, Hat, Open hat, Cowbell
- Mallet
- Organ
- Percussion: Conga hi, Conga lo, Guiro, Shaker, Wood block, Log
- Pad: Tanpura, Shruti, Ney, Bowed. Held while the note sounds; a pad note sounds two steps at least, as in the prototype.
- Voices: Cricket, Whistle, Cicada, Coqui. Short calls that end on their own.

### Performance FX
- Press FX, then hold white keys 1–12; several at once. ④ sets the last one pressed. FX or Oct− goes back.
- Drop has four kinds (Kick only, Perc only, Melodic only, No kick or bass) and moves one kind per click of ④. Recordings made with the old 0–100 setting still play.
- **Wash's level:** while Wash is in, the output is held to the dry mix's level as it was before Wash (`eqw` in `eq_pfx.c`: both followed over ~0.75 s, the gain steps down 6 dB in ~0.2 s when over, to -12 dB at most, and back up when under or let go). Added after the device test found Wash noticeably louder. The host's Cumbia doesn't reproduce that (its Wash is 1 to 3 dB under the dry mix on every reverb), so the leveller is checked with a synthetic case (`EQ_WASH=1`: a return 5 dB too loud comes out 0.4 dB under the dry). To try: Wash on the songs where it jumped.
- The 12: Tape stop, Beat repeat, Echo throw, Wash, Wobble, Radio, Drop, DJ filter, Tremolo, Half time, Freeze, Transpose. Then **Life** on key 13 (below) and **Fill 1, 2, 3** on keys 14, 15, 16.
- **Fill 1, 2, 3** (keys 14, 15, 16, held, as Beat repeat; each has its own kind on ④, at first Snare, Congas and Rolls; two held: the last pressed plays; the FX list has 8 rows for them): the kit and the Percussion play a generated fill in place of their steps (`eq_fill_step` in `eq_play.c`); the melodic tracks go on. It builds to the next bar line: the bar's quarters go Ghost, Neutral, Neutral, Accent and get denser, and the last step lands on an accent (the kick and open hat on the kit, the high conga and log on the Percussion). Pressed on beat 3 it's a half-bar fill; held past the bar line it starts again. The kinds: **Snare** (8ths, then 16ths; kick on 1 and 3; shaker keeps time), **Congas** (high, high, low, low, flams on the beats; kick under it), **Rolls** (never softer than Neutral: Ratchets on the 8ths, then Swells into each 8th, then a Buzz on every 16th to the line; rim accents; guiro swells, then high-conga ratchets. made stronger after the first listen, then brought down to the others' level), **Break** (near silence: kick on 1, rim and wood-block calls). Its small variations come from the step it began at, so a recorded fill replays the same. Levels: each kind has a gain (`EQ_FILL_G`: Snare 100, Congas 64, Rolls 58, Break 100 %) so Snare, Congas and Rolls land within about 1 dB of each other, 2 to 3 dB over the groove (measured as LUFS on the Cumbia render); Break is quieter by design. Host: the "fill" lines print each kind's bar; `build/eq_sounds/fill_*.wav` is a bar of Cumbia, the fill from beat 3, a bar.
- A REC tap arms recording (a dot top right: pale when stopped, red while recording). While the song plays (not a part on its own), presses, lets-go and ④ turns are stored at song steps and played back later. Holding REC asks to clear them (Oct+ clears, Oct− cancels).

## Reverb hiss (merged, host-checked, not yet on the device)
- Felucca's reverbs keep their echoes in 16-bit lines, and in our mix they held about 1/200 of the range (rms 148 of 32767 at sends 40): the rounding was heard as hiss. In `fx.c` (`#ifdef EQUATOR`, `REV_HEAD_*`) the send now goes in hotter and the output comes out as much lower: 4x (12 dB) for Hall/Plate (Felucca's HALL) and Room, 8x (18 dB) for Spring. Same level, that much less noise.
- Host (`EQ_REV=1` eq_render): the lines now peak at 8499 (Hall), 6579 (Room), 9265 (Spring) of 32767 at sends 100 in a full mix, so there's room left. The noise the change removed measured 47 dB (Hall), 57 dB (Room) and 38 dB (Spring) under the mix.
- To try: the hiss by ear, and loud sends on a loud song (no crackle in the tail).

## Life (merged, host-checked, not yet on the device)
The tracks as a small ecosystem: they move each other. The idea comes from JIANT FM's LIFE (another FM-1 firmware built on Felucca), made our own and earthy, as a performance effect so it can change over a song and be recorded.
- **Control:** FX screen, white key 13. Latched, not held: a tap on, a tap off, and it stays on on every screen (the FX list shows it in teal, with ④ its amount). ④ is the amount, 0 to 100, named Stirring, Alive, Wild, Feral (default 40). The taps and ④ record like the other effects. Off (or 0), everything plays and sounds exactly as before.
- **Sound** (`eql_track` in `eq_pfx.c`, called at the end of each track's chain in `eq_fx.c`, before Felucca's level, pan and sends; `eql_block` once a block from the master):
  - Each track's level is followed (fast up, 150 ms down); the others react a block late, weighted by instrument (`EQL_W`, source kind on target kind): the kit presses the Pad hardest, then the Voices and Organ, the Mallet less; the Percussion lifts the Mallet; the Pad lifts the rest a little; melodic tracks press each other lightly.
  - Pressure (eased in over 10 ms): the level down to −6 dB and a one-pole low-pass closing from 16 kHz to 450 Hz. A lift: up to +2.5 dB.
  - Stereo: busy neighbours push a track off its Mixer pan (even tracks one way, odd the other; up to 40 of 64, a step a block); the sides swap every 4 bars. The pans go back when Life comes to rest.
  - Breath: each track's level drifts ±1 dB, a new target every 0.4 s.
  - Past 60 the depth grows faster (×1.6 at 100), and a leader is added per track that changes every 4 bars (who moves whom changes).
  - The depth glides 0.3 s to the amount. CPU: four peak followers, a gain ramp and a one-pole filter per track while on; nothing at rest.
- **Steps** (`eq_play.c`, `eq_life_*`; chances grow with the amount, rolled each time):
  - A melodic note on the kick is pushed late, 8 to 38 ms (70% at 100).
  - The Pad drops its chord's top note when the Organ plays on the same step (60%).
  - A silent melodic track sometimes answers a note another just played 1 or 2 steps back, as a ghost, its pitch moved near its own (25%).
  - The Percussion's accent gives way (a level down) when another track accents the same step (60%).
  - The kit and the Percussion answer each other's accent with a ghost on the next empty step (the hat, the shaker; 35%).
- Host checks (`./build-firmware.sh screens`, the "life" lines; `build/eq_sounds/life_*_cumbia.wav`, a Cumbia take at 0, 40 and 100 with the Mallet, then the Percussion): at 100 the Pad's gain moves 41% to 101%, track 2's pan swings to −63, every kind of collision happens, no new clicks (the sharpest sample jumps are no larger than with Life off); Life off puts every pan back; a take records on, ④ and off at their steps and replays them.
- At 100 the mix is about 3 dB quieter (the Pad pressed most of the time). The weights, depths and chances are guesses to set by ear on the device.
- **CPU (after the first device test: glitches with Life on):** no divides left in its audio path (the FM-1's core divides slowly, and a 64-bit divide is a library call: `eql_fall`, the gain ramp, the follower's scale were all divides); the kit and Percussion are moved only in the stereo field, so their tracks skip the work. Host: Life's share of the audio from about 6% to 4% (`EQ_TIME=1` eq_render prints it); the saving on the device should be larger. To try: whether the glitches are gone; if not, the collisions' extra notes (answers, ghosts) are the next thing to cap.

## The 16-change batch (merged, host-checked, not yet on the device)
Merged into Felucca's `equator` (26a625c) and this repo's `main`, one Felucca commit per item (14 and 15 together, 7 and 8 together). Not built for the device yet (the toolchain can't be fetched in the cloud session), so the first thing is a build. The heads before the batch: `equator` 216b786, `main` b83a3cf.

1. S jogs the playhead while playing too.
2. Add block / Change part / New part pick with ④.
3. REC held: Song and Mixer: Delete song, Clear song, Clear performance FX. Part: Clear part, Delete part. Track pages: Clear sequence, Reset track.
4. Song screen: OCT+ held + ④ moves the block.
5. Performance FX: ④ sets the effect (was ①).
6. Drop moves one kind per click.
7. 9 more chords, and 8. Custom chord (OCT+ on the Chord page).
9. Track pages: the page name top right, the content moved up.
10. Drum and percussion hits have a pitch (note edit as on melodic tracks).
11. Part screen: SEQ held copies the track's sequence to another part.
12. Rolls: ② lane. 13. Feel: bigger level steps. 14 and 15. Open hat, Cowbell, Wood block, Log. 16. Sequence encoders: ① sig, ② length, ③ lane, ④ row.

What to try on the device:
- The build fits (RAM and flash: the step change keeps the sequence memory at 24 KB; the four new sounds add patch data and code).
- A song saved by the previous build loads (version 2 migration) and plays as before.
- The four new sounds and drum pitch by ear, and the Feel levels on a loud kit.
- Delete song really erases the slot (power off and on: it stays gone).
- CPU with drum pitch on several busy tracks (a pitched hit costs nothing extra; it only offsets the pitch).

## Pad and Voices (merged, host-checked, not yet on the device)
Felucca commits on top of the merged batch: the two instruments, and a fix to our biquads.
- **Pad and Voices are ours now** (`pad()` and `voices()` in `tools/gen_eq_patches.py`), transcribed from the prototype's `voice()`. Felucca's stand-ins are gone from `EQ_SND`.
  - Tanpura: two saws 4 cents apart through a tanh waveshaper, a resonant peak (+14 dB, Q 9) that a 0.72 Hz saw LFO sweeps over the overtones while the level dips with it (the re-pluck), then a −18 dB dip at 950 Hz and two low-passes.
  - Shruti: square plus saw (5 cents apart), a slow 0.22 Hz bellows swell, low-pass 1.6 kHz.
  - Ney: a sine that scoops up into pitch over 0.25 s, a soft triangle an octave up, breath noise, vibrato fading in from 0.4 s to 1.1 s.
  - Bowed: vibraphone partials 1, 4 and 10, each a pair 0.25 Hz apart (the beat is exact at the Pad's A3 and scales with pitch), a slow swell that settles, a 4.6 Hz tremolo.
  - Cricket: four gated pulses with the pitch stepping down, high-passed. Whistle: a rise and fall with a 31 Hz trill and a breath. Cicada: a saw chopped at 115 Hz through a band-pass that sweeps up and back. Coqui: a short "ko", then a rising "kee".
- **The engine gained** (`eq_eng.c`, all per patch): a modulation LFO (sine, saw, square) that moves the level (of every op, or of the bus after its filters) and the bus filters' pitch; a pitch curve for the bus filters; a waveshaper on the bus (Web Audio's WaveShaper: input clipped to ±1, then the curve) with a gain after it; peaking filters with Web Audio's width (damping 1 / (A·Q), so a boost narrows); four bus filters; vibrato that fades in after a delay; and multi-step level and pitch curves (`SEG`, `pseg`). Memory: 6,080 B of the 12,888 an engine may use.
- **Checked against the prototype itself**, rendered offline in Chromium (`tools/render-prototype.js` in this repo; `./build-firmware.sh screens` prints the firmware's side as "held Pad" and "sound" lines). Levels are within about 2 dB once our 3 dB lower overall level is allowed for (the Organ and kick measure the same). Held notes move the same way: Tanpura's plucks at 0.7 s and 2.1 s, Shruti's and Bowed's beating (Bowed nulls at 2 s in both). The Voices have the same lengths (Cricket 101 ms against 104, Coqui 156 against 165, Cicada 316 against 331) and Cicada's band sweeps the same way.
- **Fix: our biquads now keep their rounding remainder** (`eq_bq`, `eqx_bq1`: error feedback, as Felucca's `dc_block`). They truncated each output, and a low shelf's poles near DC could then hold an offset of about a thousand that changed whenever the sound did. That gave small thumps and slow tails out of Felucca's DC blocker, and swamped quiet sounds. Silence is exactly 0 again, and the EQ checks read closer to their design (low +12 at 5 kHz now 0.00 dB, was +0.20).
- To try on the device: the eight sounds by ear (they are the prototype's, so judge them against it); CPU with a few Pad notes held (Tanpura runs two saws, the shaper and four filters per voice, one recomputed every block); whether the thumps or tails after sounds are gone.

## New part from a genre (merged, host-checked, not yet on the device)
- **Seeds are for inspiration, not accurate genres.** They kickstart a vibe; no take should be the genre done right, and no two takes are the same. Keep it that way when changing them.
- **New part lists "Seed: <genre>"** after Blank part: the prototype's 13 (Calypso, Cumbia, Samba, Baiao, Highlife, Afrobeat, Soukous, Maqsum, Benga, Khaleeji, Bhangra, Carnatic, Gamelan) in `EQ_SEEDS` (`eq_song.c`). Each has the prototype's time signature, length, swing, root, scale, drum and percussion templates, mallet template, organ style and chord progression. Baiao is written without its accent (our fonts have no ã).
- **A seed makes a part with one new sequence per track**, by the track's instrument kind (`eq_seed_seq`), starting from the prototype's generator:
  - Kit and Percussion: each lane from its template (X accent, x normal, g ghost, ? a hit half the time, o a ghost 35% of the time). Open hat, Cowbell, Wood block and Log aren't in the templates; each gets a sparse part 40% of the time (a hit every 3, 4, 6 or 8 steps, some skipped).
  - Mallet and Voices: a walk through the scale on the mallet rhythm (Voices start two degrees higher).
  - Organ: stabs on the rhythm from the progression, or held chords per segment, as the genre says.
  - Pad: a held chord per segment with a tie to its end; seven-note scales get diatonic sevenths (maj 7, 7, min 7, m7b5), others sus2.
  - **Loosened on every take** (`eq_loose`, `eq_take`), beyond the prototype: a hit is dropped 12% of the time (never step 1's) or moved a level up or down 20%; a rest plays 7% of the time (mostly ghosts); this applies to the mallet and organ rhythms too. The progression is rotated 40% of the time and each chord wanders to another degree 25%, shared by Organ and Pad. Swing moves up to 4 either way; the mallet walk starts up to 2 degrees off.
  - The part is 4 bars. It needs a free part letter, 4 free sequence slots and room on every track, or it says "No room for a part".
- **Preview:** holding SCL on a seed makes a fresh take and loops it solo at the song's tempo (a bar shows the loop's progress; the hint reads "Hold SCL", then "Playing"). Letting go stops it but keeps the take. Turning ④ to another seed while held makes a take of that one. OCT+ on the seed you heard keeps exactly that take; OCT+ on a seed not heard makes a new one. OCT−, or leaving the page, drops the take and frees its slots.
- Checked on the host (`./build-firmware.sh screens`, "seed" lines and shots 58 to 60): the preview plays solo and uses 4 slots, OCT+ keeps the heard part, three takes of Calypso differ (16 to 21 kit steps) but keep its feel, a 6/8 seed (Highlife) gets 12-step sequences, OCT− frees the slots.
- To try on the device: the preview by ear on a few genres, and that SCL's other uses (mutes on the Part screen) are unaffected.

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
    - Memory: 32 sequence slots of 64 steps × 12 B (24 KB, in Felucca's `.pool`; it was 48 × 8 B).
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
  - Step 9 (our instruments, part 1) is built and rendered on the host, not yet heard on the device. Felt kit, Mallet, Organ and Percussion are now the prototype's sounds; Pad and Voices followed later (see "Pad and Voices" above).
    - `eq_eng.c` is a new Felucca engine (ENGI_EQ, last in `engines.c` ENGINES, `#ifdef EQUATOR`; `core.h` NENGINES +1, and an entry each in `midi_control.c` MIDI_CC_ENG and `fx.c` ENG_VCOST). Felucca still does voices, the Env page ADSR, level, pan and sends.
    - The sounds are data: `tools/gen_eq_patches.py` transcribes the prototype's `voice()` (oscillators, noise, glides, the prototype's G and EN envelopes, Web Audio filters) into `build/gen/eq_patches.h`. Edit sounds there, in the prototype's units.
    - Presets: one per instrument and variation (P_E0 instrument, P_E1 variation), with the prototype's Env defaults. Drum and percussion lanes are notes 36–41.
    - Open hat, Cowbell, Wood block and Log are EQUATOR's own (not in the prototype), in `gen_eq_patches.py`: Open hat is the hat's noise, lower and darker, with a longer decay and a click; Cowbell a soft, agogo-like bell: two sines settling into 562 and 845 Hz, a faint triangle partial and a wooden tick, through the kit's felt low-pass; Wood block a 1.2 kHz sine with a 2.62× partial and a noise tick; Log a 196 Hz sine with octave and 3.9× partials. Tune them by ear.
    - Velocity follows the prototype's curve, (v/100)^1.5 × 1.25.
    - The prototype's final 8.5 kHz low-pass is now on our master (`eq_master_fx`, after the compressor).
    - `./build-firmware.sh screens` also writes every sound to `Felucca/build/eq_sounds/*.wav` (A4 for melodic ones).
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
