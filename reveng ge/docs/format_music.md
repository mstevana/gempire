# Music and speaker-sound formats

Decoder/renderer: `tools/music.py` (outputs in `<project>/music/`, see `music/README.md`).
Addresses below are `EMPIRE.EXE` (`asm/EMPIRE.rd.asm`); EMP2/EMP3 contain the same code at other
segments (`EMP2 1D3C:04BF`, `EMP3 1C5A:04C9` load TBR/MDY).

Three files, three things:

| file | what | player |
|---|---|---|
| `MORE/EMPIRE.TBR` (591 B) | AdLib timbre bank, 9 instruments | driver seg `24C8`, loader `25AF:0098` |
| `MORE/EMPIRE.MDY` (17880 B) | AdLib song, MIDI-like, OPL rhythm mode | sequencer `25AF:02D2`, timer ISR `2615:00B8` |
| `EMPIRE/EMPIRE.MUS` (6482 B) | **PC-speaker sound effects**, not music | `395C:004D` + ISR `395C:00C6` |

## TBR / MDY = Coktel AdLib format (ScummVM gob `MUSPlayer`)

Identical to what ScummVM's gob engine plays (`engines/gob/sound/musplayer.cpp` = sequencer,
`adlib.cpp` = OPL driver; ScummVM calls the bank "SND" and the song "MUS"/MDY). The EXE code matches
ScummVM function by function:

| ScummVM | EMPIRE.EXE |
|---|---|
| `loadSND` (whole file into memory) | `1E5D:0533` -> `25AF:0098` (`359B:000F` file load) |
| `loadMUS` (0x46-byte header + `data_size` bytes) | `1E5D:0545` -> `25AF:00B8` (reads 0x46, then `[hdr+0x2A]` bytes) |
| `startPlay`/`rewind` | `25AF:0205(mdy, tbr, loop=1, 0x59)` called from `1E5D:0567` |
| `pollMusic` | `25AF:02D2` (command dispatch table at `25AF:0650`) |
| `setPercussionMode` / `setPitchRange` | `24C8:0B08` / `24C8:0BA9` |
| `setVoiceTimbre` / `setVoiceVolume` / `bendVoicePitch` | `24C8:0BF1` / `24C8:0CAD` / `24C8:0D05` |
| `noteOn` / `noteOff` | `24C8:0D49` (note-12, tom sets snare = tom+7) / `24C8:0DC0` |
| `setInstrument` (copy 56 bytes of timbre *i*) | `25AF:01B7` |

The music is only started if `[0xE4A]` (AdLib detected/selected, set by `24C8:0885`) is non-zero.

### TBR (timbre bank)

```
00 u8  version major (1)      01 u8 version minor (0)
02 u16 timbre count (9)       04 u16 offset of parameter block (0x57 = 6 + 9*9, no gap)
06 count * char[9]  names, NUL padded: frhorn1 strnlong piano1 trumpet1 bdrum1 rksnare1 tom1 cymbal1 hihat1
.. count * 28 x u16 parameters (56 bytes per timbre)
```
Per timbre: 13 params of operator 0 (modulator), 13 params of operator 1 (carrier), then wave-select of
op0 and op1. Param order (AdLib Visual Composer .INS/.BNK order): KSL, MULTI, FEEDBACK, ATTACK,
SUSTAIN-LEVEL, SUSTAINING(EG type), DECAY, RELEASE, TOTAL-LEVEL, AM, VIB, KSR, FM (1 = FM connection,
0 = additive). The carrier's FEEDBACK/FM words are unused and contain garbage (e.g. 85, 0xFFF6);
for the rhythm timbres used on a single-operator drum (rksnare1, hihat1) operator 1 is garbage as well.
File consumed exactly (591 = 87 + 9*56).

### MDY (song)

Header, 70 bytes (field names from ScummVM `readMUSHeader`):
```
00 u8,u8  version 1.0            02 u32 song id (0)       06 char[30] name (empty)
24 u8  ticks per beat (240)      25 u8 beats per measure (4)
26 u32 length in ticks (87360)   2A u32 song data size (17810)   2E u32 number of commands (4575)
32 8 bytes unused (0)
3A u8  sound mode (1 = OPL percussion/rhythm mode)   3B u8 pitch-bend range in half tones (1)
3C u16 base tempo (90)           3E 8 bytes unused (0)
46 song data
```
Song data: first byte = initial delay in ticks (0 is treated as 1, `25AF:02B9`), then repeated
`command [data] delay`. A delay byte of `F8` means 240 ticks, plus the following byte unless that is
`F8` again. Running status applies (a byte < 0x80 reuses the previous command).

| cmd | data | meaning |
|---|---|---|
| `8v` | note, vel | note off voice v |
| `9v` | note, vol | note on (vol 0 = off). Volume is set first, but only if it differs from the previous note-on volume of that voice (`25AF:04D4`, cache `[0x371E+v]`); `Av` does not update that cache, so an `Av` can persist into later notes (ScummVM always resends; makes no difference for EMPIRE.MDY) |
| `Av` | vol | set voice volume (0..127, scales the carrier total level) |
| `Bv` | 2 bytes | ignored |
| `Cv` | i | set timbre i of the TBR |
| `Dv` | 1 byte | ignored |
| `Ev` | lo7, hi7 | pitch bend, 14 bit, 0x2000 = centre, range = header 3B |
| `F0 7F 00 num den F7` | | tempo = base*num + base*den/128 |
| `F0 ... F7` | | other sysex, skipped |
| `F8` | | delay overflow (see above) |
| `FC` | | end of song -> loop from the start (`[0x372A]`=1 passed by the game) |

Voices: 0-5 melodic, and in rhythm mode 6 = bass drum, 7 = snare, 8 = tom, 9 = cymbal, 10 = hi-hat.
Note n is played as OPL note n-12 (MIDI 60 -> block 4, F-num 343 = 260 Hz, i.e. MIDI pitch convention).
Snare/cymbal/hi-hat notes do not change pitch; only tom (sets ch8 and ch7 = tom+7) and bass drum do.

Timing (`25AF:000F`): PIT channel 0 divisor = `0x1234DC / max(19, ticksPerBeat*tempo/60)`, one sequencer
poll per timer interrupt (`2615:00B8`), the returned delay is counted down exactly (ScummVM waits one
extra tick per event, the EXE does not). Only the low byte of the tempo is passed. For EMPIRE.MDY:
240*90/60 = 360 -> divisor 3314 -> 360.04 ticks/s (90.01 BPM); after `F0 7F 00 01 40` at tick 61441,
tempo 135 -> 540.15 ticks/s (135 BPM).

EMPIRE.MDY content: all 17810 data bytes consumed, `FC` is the last byte, no warnings. 2269 notes,
3 sections of 32/32/27 bars: voices 0-2 chords (frhorn1, strnlong from tick 30721, frhorn1 again from
61441), voice 3 bass line (piano1, MIDI 24-39), voice 4 trumpet1 (two held notes in section A, an
ostinato in section C), voice 5 and the tom unused; bass drum, snare, cymbal, hi-hat. Duration of one
pass 218.64 s; the game loops it.

The extra argument `0x59` of `25AF:0205` is stored in `[0x105D]` and only clamps a per-voice activity
meter at `[0x1047+2v]` (+0x32 per note-on, -0x10 per note-off); it does not affect the sound.

## EMPIRE.MUS = PC-speaker effect bank

Loaded by `2FCC:0008` (from `07A4:0C07` and `1B7D:199E`) only when `[0x1958] == 0` (no sound card);
played by `2FCC:007B(id)` which walks the bank and calls `395C:004D`.

```
repeat {
  u8 id; u8 ?; u8 ?; u8 ?          ; id 0xFF = end of bank (file ends FF FF)
  repeat { u16 freq_hz; u16 ticks; s16 slope } until u16 0xFFFF
}
```
The three header bytes after the id are not used by the player (values 00 01 03 ... 00 04 05).
Player: `395C:004D` reprograms PIT channel 0 to divisor 0x4A9 (1000.15 Hz) and hooks INT 8
(`395C:00C6`, chaining to the BIOS every 55 ticks). Per tick: if freq = 0 the speaker is switched off;
otherwise speaker divisor = 0x1234DD / freq (skipped when freq <= 18 Hz, the old tone keeps sounding)
and freq += slope as 8.8 fixed point (the fraction is kept in `cs:[0x1CE]`); a record lasts `ticks+1`
interrupts, then the next one is loaded; 0xFFFF restores the timer.

Effect id NN is the speaker replacement of the sample `"*NN<name>.SND"` in the MONDE sound table:
`20C2:0083..00C4` takes the two digits of the name when the sample is not loaded and calls `2FCC:007B`.
Object sound bytes >= 0x80 play effect `0x100 - v` directly (`20C2:0019`).

| id | sample | records | duration | freq range |
|---|---|---|---|---|
| 0 | ETOU | 2 | 0.144 s | 22-883 Hz |
| 1 | SIFFLE2 | 60 | 0.607 s | 30-929 Hz |
| 2 | MORTH | 97 | 1.158 s | 39-801 Hz |
| 3 | ATAK3 | 87 | 0.644 s | 117-1105 Hz |
| 4 | ATAK1 | 143 | 0.675 s | 111-3541 Hz |
| 5 | BEBE | 96 | 0.642 s | 20-4017 Hz |
| 6 | EXPLO | 376 | 2.544 s | 19-786 Hz |
| 7 | CHOC1 | 180 | 0.477 s | 19-620 Hz |
| 8 | DRING | 30 | 0.315 s | 20-1417 Hz |

All 6482 bytes consumed.
