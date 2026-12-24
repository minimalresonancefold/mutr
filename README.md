# MUTR 2.4.2

A rhythmic organism for monome norns: the drum variant of MUTA 12.7.7.
You write a groove, it mutates around it, and HOME brings it back.

## Install

1. Copy this folder to `dust/code/MUTR` (or in Maiden: `;install <this repository URL>`).
2. Copy each folder from `strains/` to `dust/audio/MUTR/<strain>/` (SEED needs no files).
3. Restart the norns once (SYSTEM > RESTART): the SuperCollider engine `lib/Engine_Mutr.sc` is compiled at boot.

PLAITS needs the mi-UGens extension; without it, PLAITS tracks play in FM.
Make sure only one copy of `Engine_Mutr.sc` exists under `dust`, otherwise the norns reports DUPLICATE ENGINES.

## Documentation

Illustrated user guide (A4 PDF, 29 pages):

- English: [`docs/MUTR_User_Guide_EN.pdf`](docs/MUTR_User_Guide_EN.pdf)
- Français: [`docs/MUTR_Notice_FR.pdf`](docs/MUTR_Notice_FR.pdf)

All supplied samples are original syntheses.

## Random (GEN page)

K3 on "RANDOM" writes a new pattern. K3 on "UNDO" goes back one level (press again to bring the random back).

- style: PULSE (four on the floor), SWARM (driving), FISSION (broken), TORPOR (slow, swung), GALVANIC (electro), DORMANT (sparse), NERVE (machine clicks), CHIMERA (uneven loop lengths), FRAGMENT (scattered bursts)
- density: how many hits are added on top of the core hits
- complexity: conditional ghosts, ratchets, probabilities, shorter tracks
- target: the whole kit or the selected track

The random follows a few rules: core hits belong to the style, no CHH and OHH on the same step, weak ghosts on kick and snare, bass notes within the scale.
It replaces the written pattern and its P-locks. On the whole kit it also sets the swing.

## Strains (sound kits)

STRAIN page (or the "strain" parameter, or the "strain" line of GEN). A strain loads all 6 tracks.

| strain | character |
| --- | --- |
| SEED | FM synthesis |
| CELL | round, clean (formerly KIT A) |
| RUST | dirty, short (formerly KIT B) |
| CHITIN | dry, woody |
| SPORE | minimal, airy |
| SYNAPSE | pulses, clicks, solid sub |
| PRION | bent metal, inharmonic FM |
| PLASMID | glitch, grains |
| HUMUS | deep, warm |

Samples live in `dust/audio/MUTR/<strain>/`. The `kit_a` and `kit_b` folders stay for already-saved PSETs. The bass follows notes, even in sample mode.

## Conditions, rotation, swing (STEP page)

- condition: A:B (cycle A of B), fill, !fill, prev, !prev
- track rotation: shifts the track without touching the written steps
- track swing: the track's own swing ("global" = the one on the CLOCK page)

## Tracks

KICK, SNARE, CHH, OHH, PERC, BASS. Each track has its engine (FM, PLAITS or SAMPLE), its settings (tune, decay, snap, color, fold), its mix (level, pan, delay, reverb, duck) and its EQ. Each track is monophonic. CHH chokes OHH. The kick can duck the other tracks (the "duck" setting, active on the bass by default).

## Screens

Top bar: track (and step), page, mutation (MUT n, FRZ, LOCK), playback, tempo.

- SEQ: the 6 tracks. Block height follows velocity; dithered = hit born from mutation; sliced = ratchet; two dots above = condition; small low mark = hit removed by mutation
- SOUND: a silhouette of the sound (drawn from the settings, not the signal) and 4 knobs
- EQ: curve and 4 knobs. MIX: 6 channel strips. MUTATE: the organism. GEN: style and preview
- PERF: FILL, HOME, FREEZE, KEEP, MUTATE, scenes 1 to 4, AMOUNT

The square on the right (SOUND, EQ) or the bar on the left (lists) shows the 4 values held by the arc.

## norns only

- K2: play / stop
- K3: depends on the page (step on/off, random, undo, mutation, sample, PERF tile)
- E1 page, E2 line, E3 value. SEQ page: E2 step, E3 track
- K1+E1 track, K1+E2 step
- K1+E3: mute (right) / unmute (left) the selected track, on every page
- K1+K3: P-LOCK mode. K1+K2: clears the step's locks
- SEQ: long K3 copies, then pastes
- PERF: E2 picks the tile, K3 triggers it. FILL while K3 is held. Scene: short K3 recalls, long K3 stores. E3 sets AMOUNT

## arc

The 4 rings set the 4 values of the displayed page.

- SEQ: track, step, amount, swing
- PERF: amount, swing, density, complexity
- other pages: the group of 4 lines containing the selected line (E2). **Arc button**: next group (4 by 4, wraps to the start after the last)

## grid

Rows 1 to 6: the tracks.

- tap: step on/off
- hold then tap elsewhere: copy
- hold and turn an encoder (SOUND, MIX, EQ, BASS pages): P-lock

### Row 7: the control strip

**Hold row-8 key 15 (mute), on any page**: keys 1 to 6 of row 7 mute the 6 tracks. A muted track blinks. On release, the row resumes its function.

The strip follows the page. On SEQ and PERF it is the LIVE strip. Elsewhere, **holding key 16** shows the LIVE strip for as long as it is held.

LIVE:

| key | function |
| --- | --- |
| 1-4 | scenes (tap: recall, hold: store) |
| 5 | HOME: back to the written pattern |
| 6 | FREEZE: stops the mutation |
| 7 | KEEP: adopts the variation |
| 8 | FILL (held) |
| 9 | RANDOM (tap: all; hold + row: that track) |
| 10 | UNDO of the random |
| 11-16 | mutation AMOUNT (11 = zero) |

SOUND, MIX, EQ, STEP, BASS, FX, MASTER, OUT, CLOCK:

| key | function |
| --- | --- |
| 1-6 | choose the track without touching steps |
| 7 / 8 | previous / next line |
| 9 | next group of 4 lines (the arc's group) |
| 10-13 | `--` `-` `+` `++` (hold to repeat) |
| 14 | next sample (sample line), step on/off (STEP, BASS) |

On the sample line: `-` `+` browse the folder, `--` `++` change folder inside `audio/MUTR`.
Holding a step (rows 1-6) and tapping `+` or `-` sets a P-lock.

GEN: 1-9 style, 10/11 density, 12/13 complexity, 14 RANDOM (hold + row: that track), 15 UNDO.

STRAIN: 1-9 strain.

MUTATE: 1-9 gestures on/off (ghost, drift, ratchet, thin, swap, timbre, cond, rotate, swing), 10 anchor (tap: selected track; hold + row: that track), 11 next setting (amount, propagation, spread, decay, chance), 12/13 `-` `+`, 14 mutate now.

EUCLID (as in MUTA): 1-6 track, 7/8 pulses, 9/10 rotation, 11/12 steps, 13 on/off (hold: mode), 14/15 fill add `-` `+` (hold: morph, drift).

Row 8:

| key | function |
| --- | --- |
| 1-8 | SEQ (press again: GEN then PERF), SOUND (again: STRAIN), MIX, EQ, STEP, BASS, MUTATE, EUCLID |
| 9 | FX / MASTER |
| 10 | OUT / CLOCK |
| 11 | hold + step: accent (normal, strong, ghost) |
| 12 | hold + step: ratchet 1 to 4 |
| 13 | hold + step: track length |
| 14 | tap: P-LOCK; hold + step: clears its locks |
| 14 + 15 | together: preset browser (see below) |
| 15 | hold: mute strip; hold + track: mute |
| 15 + 16 | together: arm / stop recording the master to a WAV file |
| 16 | play / stop |

### Preset browser (row-8 keys 14 + 15 together)

Rows 1 to 7 become the list of saved presets: 112 slots, numbered left to right and top to bottom. A lit slot holds a preset, the loaded one blinks slowly.

- short press on a lit slot: loads the preset. While playing, it is queued (the slot blinks fast) and loaded at the start of the next bar (16 steps), on the clock. When stopped, it loads at once.
- long press (1.5 s) on any slot: saves the current state there (an occupied slot is overwritten).
- 14 + 15 again, or a page key (1-10): closes the browser.

These are the same PSET files as in PARAMETERS > PSET (`dust/data/mutr/mutr-NN.pset`).

## What to do where

| action | norns only | grid / arc |
| --- | --- | --- |
| steps, accent, ratchet, length | SEQ, STEP | rows 1-6, row 8 |
| HOME, FREEZE, KEEP, FILL, scenes | PERF | row 7 |
| random, undo | GEN | row 7 (9, 10) |
| mute | K1+E3, or MIX "mute" line | key 15 held + row 7 |
| AMOUNT | PERF (E3), MUTATE | row 7 (11-16), arc |
| sound, mix, EQ | E2 / E3 | row 7 or arc |
| strain | STRAIN | row 7 |

With the grid, everything can be set without touching the norns. Only the full file browser (for a sample stored outside `audio/MUTR`) needs K3 and the encoders.

## Mutation

AMOUNT at 0: nothing moves. Higher, on every track cycle: GHOST, DRIFT, RATCHET, THIN, SWAP (off by default), TIMBRE, CONDITIONS, ROTATION and SWING, with MUTA's propagation (LINEAR, ORGANIC, FUNGAL, VIRAL). The number of modified steps is capped by AMOUNT.
The anchor protects the beats (steps 1, 5, 9, 13) of kick and snare.
Rotation does not touch anchored tracks (kick and snare by default).
Mutation never rewrites your pattern, except with KEEP.

## Saving

PARAMETERS > PSET. The pattern and scenes go to `data/MUTR/v2/`.
Without a saved PSET, the pattern is lost on exit.

## Differences from MUTA

- No ARP: ratchets instead.
- No live recording and no waveform editor.
- Clock, Link, MIDI clock and crow clock go through PARAMETERS > CLOCK.
- MUTA sessions and old MUTR versions cannot be reloaded.

## Going back to the old FM MUTR 1.0.1

It lives in `data/MUTR/backup_fm_1.0.1/`. Its engine is renamed there to `Engine_MutrFM.sc.bak`: norns compiles every `.sc` under `dust`, including in `data`, and two copies cause DUPLICATE ENGINES.
To restore it, copy the folder to `code/` and remove `.bak`.

### Audio recording

Records the final master (after the limiter) as a 24-bit stereo WAV: `OUT` page > `record audio`, the same param in PARAMETERS, or grid keys 15 + 16. Files go to `dust/audio/mutr/mutr-YYYYMMDD-HHMMSS.wav` (reachable over SMB or maiden). A blinking `REC m:ss` shows at the top of the screen. Switched on while stopped, it arms the recorder (`REC ARM` blinks) and the take starts when you press play, not before; switched on while playing, it starts at once. Stopping playback does not end the take. After stopping, wait about 2 s before starting a new take.

### Ableton Link

Set the clock source to `link` (CLOCK page). The norns only passes Live's Play / Stop to MUTR when `link start/stop` (CLOCK page, norns system setting) is `enabled`, and "Start Stop Sync" is ticked in Live (Preferences > Link, Tempo & MIDI). K2 and the grid PLAY key go through the Link session when it is enabled, and simply start playback locally when it is not (a warning is shown).
