# FM-1 groovebox firmware: handoff notes

Custom GPL-3.0 groovebox firmware for the M-Vave FM-1, designed in Figma and refined in a web prototype first.

## Where things are
- **Web prototype:** `prototype/index.html`. It is a single file with Web Audio sound and a canvas drawn at the Figma coordinates ×3. It's also published as a claude.ai artifact: https://claude.ai/artifact/8vaX5ckwrhFmWPykp5zP9s
- **MIDI sync spec** (Claude doc): https://claude.ai/artifact/7kKCGrae9BH9wpnk9ygf2C
- **Figma file:** https://www.figma.com/design/CObF1PqgFlCXNLwTIvc8KK/Untitled
- **Reference firmware:** clone it next to the prototype.
  - Felucca: https://github.com/hugelton/Felucca. This is the planned base.
  - Sloop: https://github.com/isod89/sloop-fm1. It's a Felucca fork with the stable MIDI clock.
  - fm1_open: M-Vave's official kit, from open.m-vave.com/fm1-workbench.

## Style of working
- Plain, direct language, without em dashes.
- Iterative: small changes, test, show, then ask.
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
- S jogs by bar. ① is BPM, ② the time signature, ③ the block, ④ the part.
- ④ continues past the parts:
  - "+" is New part.
  - "−" is Remove block.
  - Oct+ confirms; Oct− cancels.
- Edit on a block opens Change part; Oct+ on "+" opens Add block.
- New part offers Blank, 13 equatorial genre seeds, or Copy. Holding Sel previews a seed.
- Home toggles between Song and the Mixer (Levels & Pan, Filter, Compressor/Limiter).
- Holding Home shows labels.

### Track pages
S cycles through: Sequence, Chord (melodic tracks only), Feel, Rolls, Env, Compressor, Reverb, Tremolo, Delay, EQ.
- **Sequence:**
  - ① lane, ② time signature, ③ length, ④ row.
  - Edit enters note edit mode: ③ moves between steps, ④ sets pitch ±3 octaves.
  - Double-tapping a white key makes a tie.
- **Chord:** 24 chords, plus Auto, which uses key detection.
- **Feel:** ② swing per sequence; ④ Accent/Neutral/Ghost.
- **Rolls:** Ratchet, Bubble, Flam, Drag, Buzz, Bounce, Swell and Strum. Time runs from ½ step to 4 steps, and a long roll plays over the following steps.
- **Compressor:** one knob.

### Instruments (P), with 4 variations each (A)
- Felt kit
- Mallet
- Organ
- Percussion
- Pad (Tanpura, Shruti, Ney, Bowed)
- Voices (Cricket, Whistle, Cicada, Coqui)

### Performance FX
- Press FX, then hold white keys. Up to 11 effects can be held at once.
- REC records the moves; holding REC clears them.

## Firmware plan
- **Base:** Felucca. It's fully open C, with its own sequencer and DSP, Linux/WSL builds and host tests.
- **Why not fm1_open:** its sequencer and engine are a closed library.
- **Build:** needs the JieLi Linux toolchain (`tools/get_toolchain.sh`) plus three files from the AC79 SDK. See Felucca's BUILDING.md.
- **First step, hello world:**
  1. Change the `"FELUCCA "` string in `firmware/src/editor.c`.
  2. Run `./build.sh`.
  3. Install with the browser installer.
  4. Roll back with M-Vave's M-UPGRADE.
- **Port order:**
  1. Screens and controls.
  2. The sequencer.
  3. MIDI clock, per the spec. It follows the clock pulse by pulse, with no drift.
  4. Our instruments as our own DSP.
- **Not done in the prototype:**
  - save/load
  - tremolo locked to the beat
  - flam/drag grace notes before the beat
  - updating the Figma frames to match the prototype
