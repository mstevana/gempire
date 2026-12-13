# AGE 2D graphics, fonts, sound, music, video, intro/launcher, docs and demo

Scope: Advanced Galactic Empire (AGE, 1991) compared with Galactic Empire (GE, 1990, see
`../../reveng ge/docs/format_2d.md` and `format_music.md`).

Addresses are `SSSS:OOOO` in the rd16 listings `asm/INTRO.rd.asm`, `asm/EMPIRE.rd.asm` and `asm/DEMO.rd.asm`
(DS: INTRO 1EE4, EMPIRE 3685, DEMO 3824). The graphics/sound library is the same in all three EXEs. Some
EMPIRE/DEMO routines lie in `db` areas of the rd16 listing; their addresses were found by byte pattern and
checked with capstone.

## Summary

| item | GE | AGE | status |
|---|---|---|---|
| full-screen images | `.CMP` 4-bit RLE, 16-colour palettes in the EXE | `.IMS` 8-bit LZSS + `.CLT` 768-byte palette (VGA); `.CMP` still used for 16-colour sheets | all decoded |
| sprite rects | `.RXY` | `.RXY`, same format | same |
| ANI / DEC | GE layout | identical layout, always 7 picture slots | GE `ani2png` parsers work unchanged |
| font | `EMPIRE8.LET` 6x6, `EMPIREB.LET` 8x8 | `EMPIRE8.LET` 6x8 (new glyphs), same format | `let2png.render` works |
| `.SND` | header byte 0 = 0 | byte 0 = 0x88 | same format; GE `convert.exe` works |
| music | `EMPIRE.MDY/TBR` in game | `EMPIRE2` and `AGE` MDY/TBR, **intro only** | GE `music.py` parses both exactly |
| video | none | `.IMD` (own pre-Gob delta format) | decoded |
| launcher | `GO.EXE` + `PRESENT.EXE` | `INTRO.EXE` (launcher + intro + copy protection) | traced |
| demo | none | `DEMO.EXE` = EMPIRE build that replays `REC_0n.REC` input streams | traced |

Tools written (in `reveng age/tools/`):

| tool | purpose |
|---|---|
| `ims2png.py` | IMS decoder and CLT loader |
| `age2d.py` | converts every IMS/CMP to PNG, cuts RXY sprites, renders DEC and ANI scenes, renders the font; imports the GE `cmp2png`, `ani2png` and `let2png` unchanged |
| `snd2wav.py` | SND to WAV |
| `age_music.py` | MDY/TBR to MIDI and OPL WAV through GE `music.py`, unchanged |
| `imd2png.py` | IMD to PNG, contact sheet and GIF |
| `text2utf8.py` | text dump |

Outputs (in `reveng age/assets/`):

| folder | contents |
|---|---|
| `images/<ARCH>/` | 71 full sheets |
| `images/sprites/<sheet>/` | sprites plus `_rects.txt` |
| `images/scenes/` | DEC composites, ANI layer strips, `_bg` |
| `images/fonts/` | font sheet |
| `images/palettes.txt` | the palette used for each image |
| `sounds/` | 17 WAVs |
| `music/` | MIDI, WAV and report |
| `video/` | first frame, sheet and GIF per IMD, plus a report |
| `text/{en,fr,it,es,de,all}/` | text dumps |

## Language letters

The INTRO language menu (05FF:2584) shows the five languages in a fixed order: [A] Francais, [B] Deutsch,
[C] English, [D] Italiano, [E] Español. The menu appears only if no `LG_xx` argument was given; the `LG_xx`
arguments are parsed at 0B5A:03D9. The pressed key gives an index `[0xE8F]` (0 = FR, 1 = DE, 2 = GB, 3 = SP,
4 = IT). The data-file letter is `"BEADC"[index]` (DS:0828, used at 05FF:29AA for `INTRO.ST%c`).

| letter | language |
|---|---|
| A | English |
| B | French |
| C | Italian |
| D | Spanish |
| E | German |

The DOCS texts confirm this. In GE, A/C/D were French and E was German. `ALL.ASK` uses the index
directly: `@G0`/`@M0`/`@S0`/`@P0` = French, 1 = German, 2 = English, 3 = Spanish, 4 = Italian.

## Images

### 1/2 name prefix: VGA name substitution (certain)

The game always asks for the 16-colour name, `X…….CMP` (plus `.RXY`). In VGA mode, a hook replaces the
**first character** of the name with `'2'` and the extension with `.IMS`. If that file exists in the open
STK it is loaded instead; otherwise the original name is restored.

Hook routines:

| routine | INTRO | EMPIRE | DEMO | installed by |
|---|---|---|---|---|
| name hook | 1049:036A | 2840:0368 | 29DE:0368 | INTRO 1049:0418 into `[0x2202]`, which also sets `[0xE42]=1` (VGA 256) |
| image-data hook | 1049:00EF | 2840:00ED | 29DE:00ED | INTRO 1049:0418 into `[0x2144]` |

So `1DEMO.CMP` becomes `2DEMO.IMS`. The first character is a placeholder, not a fixed `1`:
- `FORMEC.CMP` becomes `2ORMEC.IMS`
- `ECRANDOC.CMP` becomes `2CRANDOC.IMS`
- `COMPTEUR` (HUD) becomes `2OMPTEUR`
- `LOGTOM` (Tomahawk logo) becomes `2OGTOM`

The palette loader `1049:000E` (EMPIRE 2840:000C) does the same with `X.CLT` → `2.CLT`. It returns NULL
when not in VGA mode. Its caller copies 0x300 bytes into the DAC buffer DS:2690 (INTRO).

### .IMS: 256-colour LZSS image (certain)

Decoder: INTRO 1049:00EF (EMPIRE 2840:00ED). It is reached through the image hook from `loadCmp`
0C2B:0970 / `drawCmp`.

```
u8 1, u8 2                 magic (anything else -> not handled, falls back to the CMP decoder)
u8 type                    1 = LZSS (all files), 2 = raw pixels from +3 (blitted with 0C2B:044E)
u32 unpackedSize           always 64000 (320x200)
LZSS stream                identical to the STK archive LZSS: 4 KB ring pre-filled with 0x20, write index 0xFEE,
                           flag byte LSB first, 1 = literal; 0 = u16: offset = lo | (hi & 0xF0) << 4, len = (hi & 0x0F) + 3
```

- Output goes row by row into a 320-wide surface.
- With the `opaque` argument at 0 (`[bp+0x12]`), colour 0 is not written, so colour 0 is transparent, as in CMP.
- All 35 IMS files decode to exactly 64000 pixels and consume every byte.
- Sprite sheets are full 320x200 sheets cut with an RXY, the same as GE.

### .CLT: VGA palette (certain)

768 bytes: 256 x RGB, 6-bit. The five video palettes (CLA/DIO/DISK/PUCE/TOM.CLT) have bits 6-7 set on about
100-140 entries. The IMD player masks them with `& 0x3F` (0578:00AC), so they are probably flags left by the
painting tool. `2S3_00.CLT` is byte-identical to `JOUR_1.CLT` and has no IMS (a leftover).

### .CMP: unchanged GE 4-bit RLE (certain)

All 36 AGE CMPs are the GE format: each one decodes to 64000 pixels and consumes the whole file with GE's
`decode_cmp`. They are drawn into the 256-colour screen with indices 0-15 of the current CLT.

| files | content |
|---|---|
| `GRILLE4/6.CMP` | copy-protection screen; palette at INTRO DS:00C2 (16 colours) |
| `1MOND*.CMP` | world sprite sheets |
| `1H*.CMP`, `1B*.CMP` | 28 creature/NPC sheets |
| `1SAVING.CMP` | save screen |

`1H*`/`1B*` are **not talking heads**. Each one holds one figure in a row of 6-7 decreasing sizes: billboard
sprites for the 3D world. They have no RXY; the rects presumably come from level data (not traced). The
meaning of H/B is unknown. GE's 3D talking heads (`FIGUR*.STL`) are absent. AGE NPCs that talk are animated
in the 2D rooms instead (`PRETREPARLE`, `BONZEPARLE`, …).

`GRILLE6/4` show the same artwork as GE, re-encoded. GE's GRILLE6 uses colour 10 where AGE has colour 0. The
`GRILLE*.RXY` files are byte-identical to GE's, and the GRILLE palette is identical to GE GO DS:08EE.

Palettes used for the PNGs (`images/palettes.txt`):
- An IMS uses the CLT of the same name.
- DOCS sheets use `2OMPTEUR.CLT`: EMPIRE loads it at 0C52:3118 just before it opens `DOCS.STK`.
- `2BAR*`, `2USINE*`, `2PALAISB`, `2ELPRISO` and `2EGLISEB` use their room's `2S6_nn.CLT`.
- World CMPs use `JOUR_<planet>.CLT`, the planet being taken from the archive grouping. The `NUIT_n` night
  variants also exist.
- `1SAVING` with 2OMPTEUR is a guess.

### RXY, ANI, DEC (certain: parsed exactly)

- The RXY format is the same as GE's. Several RXY files have trailing bytes after `count*8+2`, as in GE.
  `1S<p>_<nn>.RXY` holds one rect, the 2D-room viewport (320x141/142; the HUD is below).
  `ZONE_6nn.RXY` holds the clickable hotspots of a 2D room.
- **The GE `ani2png.parse_ani`/`parse_dec` parse every AGE ANI/DEC unchanged and consume every byte.**
  - The only visible difference is `pictCount`, which is always 7.
  - Picture names keep the `.LBM` placeholder, for example `1CARTES.LBM` → `1CARTES.RXY` + `2CARTES.IMS`.
  - Slot 0 is the background. `JPLANET.LBM` resolves to `2PLANET.IMS`; `FONDOC.LBM` has no file.
  - ANI loader: INTRO 11AF:0667 (".ANI" at 11AF:0698). Layer draw: 11AF:0007(layer, frame, …).
    Free: 11AF:0888. EMPIRE loads `.ANI`/`.DEC` at 04B4:0332 / 0510:0031.

| file | where | layers |
|---|---|---|
| `2TITRE.ANI` | INTRO | the letters A, G, E and the dots of the title over 2PLANET |
| `JSCROLL.ANI` | INTRO | parallax planes PLAN1-4 and the ship over 2FOND2 |
| `JVAISSO.ANI` | INTRO | ship arrival, meteors and NAVET1-5 craft over 2FOND1 |
| `BMP_600.ANI` | 2D room 2S6_00 (bar) | 17 ambient/NPC loops |
| `BMP_601.ANI` | 2D room 2S6_01 (factory) | workers, slaves, talking robot, … |
| `BMP_602.ANI` | 2D room 2S6_02 (palace) | guard shots, speech |
| `BMP_603.ANI` | 2D room 2S6_03 (prison) | female and guard talk loops, hallucination |
| `BMP_604.ANI` | 2D room 2S6_04 (church) | priest/bonze arrive/leave/talk, ceremony |
| `FORMEC.ANI/DEC` | DOCS | Formec suit: antigrav, protection, life support, motor block, failure anim |
| `ARMES.ANI/DEC` | DOCS | weapons and their firing anims |
| `2SYSTEME.ANI/DEC` | DOCS | star system: sun, 6 planets, nebula, spiral, galaxy |
| `2CARTES.ANI/DEC` | DOCS | planet map: 4 continents, volcano, cities, birds, axes |

**2D rooms**:
- EMPIRE 0357:0963..0D03 builds the names `1S%d_%02d` (picture and RXY), `ZONE_%1d%02d.RXY`,
  `BMP_%1d%02d.ANI` and `2S%d_%02d` (CLT).
- Rooms exist for M2_01, M5_00, M6_00..04 and M9_00. Only the M6 rooms have ZONE and BMP files.
- `2BIT01` (with `M2_09.3DW`) is a separate special screen (0357:009F).

Rendering by `age2d.py`: DEC = background plus planes in draw order 0..9; ANI = one strip per layer (all
frames, cropped to the layer's bounding box over the background). Frame timing is in the EXE code, as in GE,
and was not traced per layer.

### Font

`EMPIRE8.LET` (in EMPIRE.STK and INTRO.STK, identical copies) is 6x8, characters 0x20-0xE1, 1556 bytes. It is
the GE format but a different font from GE's 6x6 EMPIRE8. The docs texts use `#` and the font draws it as a
degree sign.

## Sound (.SND)

The loader is INTRO 0D51:04A7 (the same code exists in EMPIRE/DEMO):

```
u8  flags     & 0x7F -> per-sample volume/shift parameter at sample+0x0E (0 -> 8); AGE files: 0x88
u24 length    big-endian (GE docs read bytes 0-1 as u16 0 because GE flags are 0)
u16 rate      big-endian Hz; timer divisor 0x1234DC / rate
s8  pcm[length]
```

- GE `convert.exe` ignores bytes 0-3, so it converts AGE SNDs correctly. `snd2wav.py` is the reference.
- A sample is loaded only if a digital device is set (`[0xE66] & 0x1F`).

Reuse against GE (after resampling to a common rate and correlating):

| AGE file | relation to GE |
|---|---|
| WORLD `LASER5` | GE `LASER5`/`ETOU` (identical in GE), quantised to multiples of 16 (r = 0.99) |
| WORLD `EXPLO`, `CHOC1`, `REAC2` | GE `EXPLO`, `CHOC1`, `REAC2`, down-sampled to half rate (r about 0.95); EXPLO and REAC2 also 4-bit quantised |
| WORLD `ETOU`, `LERT` | new; also quantised |
| WORLD `CHOC`, `CHOCMOU`, `CLIK1` | new |
| INTRO `AGE1-3` (5.4 s each, 6500 Hz) | new; the title jingle when no AdLib is selected |
| INTRO `DEBUT`, `EXPLO`, `COME`, `FUSEE`, `CLIK` | new (INTRO EXPLO is not GE's) |

None of the SND files is byte-identical to a GE file. The in-game sample set shrank from GE's 21 to 9 files.
EMPIRE.STK has no SND and no `.MUS` speaker bank.

### Sound devices

Arguments are parsed at INTRO 0B5A:010B..01CB; the same code exists in EMPIRE. Bits of `[0xE66]`:

| keyword | bit | ALL.ASK menu line |
|---|---|---|
| NOSOUND | clears all | no sound |
| SOUND | 1 | PC speaker |
| SCARD | 2 | InterSound MDO card |
| BLASTER | 4 | Sound Blaster |
| ADLIB | 8 | AdLib |
| MEDIA | 0x10 | Media Vision Pro Audio |

- GE only had NOSOUND/SOUND/SCARD. ADLIB/BLASTER/MEDIA are new.
- In INTRO, Blaster or ProAudio also set the AdLib bit (05FF:2807), and the PC speaker alone means silence
  (05FF:2815).
- AdLib on its own (`e66 == 8`) skips the AGE1-3 samples.
- `DEBUT.SND` plays only with the SCARD bit (0578:067C, 01DC).

## Music (.MDY/.TBR)

They are the same Coktel AdLib formats as GE, and GE `music.py` parses both songs exactly: no leftover bytes,
`FC` end marker, no warnings.

| song | bank | mode | tempo | length | voices |
|---|---|---|---|---|---|
| `EMPIRE2.MDY` (1896 B) | `EMPIRE2.TBR`: 5 timbres (brass1, strnlong, frhorn1, moogsynt, piano1) | melodic (sound_mode 0) | 170, then 58 at tick 1 | 71.9 s | 0-5 |
| `AGE.MDY` (5237 B) | `AGE.TBR`: 9 timbres (frhorn1, piano4, tromb2, trumpet4, bdrum1, snare1, tom1, cymbal1, hihat1) | rhythm (sound_mode 1) | 120, then 90 | 80.7 s | melodic 0-4 and 4 drums |

- `EMPIRE2` plays during the Tomahawk logo video (0578:0731). `AGE` plays during the title (05FF:21AB).
  Both play only when `[0xE66] == 8` after the adjustments above.
- The player in INTRO matches GE EMPIRE byte for byte:
  - loadMUS 1313:00AA
  - loadSND 1313:008A
  - start 1313:0200(mdy, tbr, loop=1, 0x59)
  - poll 1313:02E3
  - stop 1313:017A
  - free 1313:0156
  - OPL driver segment 125E (noteOn about 125E:0A22)
- **AGE EMPIRE.EXE and DEMO.EXE contain no MDY player** (no "Bad MIDI status" string, no pattern match), so
  the game has no in-game music.
- The GE game song is not reused. The `frhorn1`, `strnlong` and `piano1` timbres also occur in GE's bank.

Output: `assets/music/{EMPIRE2,AGE}.mid`, `*_adlib.wav` (OPL2 emulation), `music_report.txt`.

## Video (.IMD)

This is **not** the Gob/ScummVM Coktel IMD: there is no handle/version header and no coordinates. It is a
simpler older format. Player: INTRO 0578:0006(name), which opens `name.CLT` from INTRO.STK and `name.IMD`
from disk. Frame decoder: 0422:0002, an asm routine that writes directly to A000:0000.

```
u16 count                         = number of frame records + 1
u16 size0; frame0[size0]          frame0: u8 ?, u8 palette[768] (ignored; garbage in TOM), then picture
                                  data -> the decoder is called on frame0+0x301 (0578:01A0)
repeat { u16 prevSize; u16 size; frame[size] }   prevSize = back link to the previous record
u16 lastSize                      trailing back link
picture: u8 type
  2: raw 64000 bytes (rep movsw 0x7D00)
  else (1): until 64000 pixels: b = byte; b & 0x80 -> copy (b & 0x7F) + 1 literal pixels,
            else skip b + 1 pixels (left unchanged)  -- a pure delta, no colour runs
```

- Timing: 108C:0003(30) gives a 1000/30 = 33 ms minimum frame period (at most 30 fps); disk speed limits the
  real rate.
- The player loops `count-1` times after frame 0. The last iteration reads past the end, so the final frame
  is shown twice.
- ESC (0x11B) aborts.
- Frame 0 is always raw (`size0` = 64770 = 0x301 + 1 + 64000); every later frame is a delta.

| file | frame records | content |
|---|---|---|
| DIO | 80 | a diode flying through the frame |
| DISK | 80 | a floppy disk |
| CLA | 270 | a keyboard (clavier) |
| PUCE | 230 | a chip |
| TOM | 110 | the tomahawk axe |

All five share the same background and fly an object into the camera. They form the Tomahawk publisher logo
sequence: Tomahawk was Coktel's label. All frames decode cleanly (`assets/video/*.gif`, `*_sheet.png`).

## INTRO.EXE: launcher, intro and copy protection

`GO.BAT` contains only `intro %1 %2 %3 %4`, where the arguments are hardware keywords. INTRO.EXE is a plain
Borland C++ 1991 EXE that combines GE's `GO.EXE` and `PRESENT.EXE`.

The C `main` is `05FF:24E1`, called from the library's argument parser 0B5A:0009:

1. **Arguments.** `AGAIN` sets `[0x835]`, meaning "run DEMO again"; `RAM` sets `[0x836]` and prints the free
   memory. The shared parser 0B5A:0009 also reads the env vars `_DEBUG_` and `_BREAK_` and these keywords:
   - sound: NOSOUND, SOUND, ADLIB, BLASTER, MEDIA, SCARD
   - input: MOUSE, KEY
   - video: VGA, EGA, CGA, HGC
   - language: LG_GB, LG_FR, LG_DE, LG_IT, LG_SP
   - other: BPLT, SLOWCD, BREAK, EXTERN, COM1/2, VIDEO, DEBUG, RECORD, CHK_MEM

   When the hardware is not given, the library asks the `ALL.ASK` questions: graphics card, mouse, sound card
   from a list of 6, then a confirmation (0F1E:093B from 08E8:1A5E).
2. **Language menu** if no `LG_xx` was given (see the language section). Then a warning not to write-protect
   the disks.
3. **Forced VGA.** `[0x2206] = 0x13` (05FF:2738); the EGA/CGA/HGC paths exist in the library but are not
   used. Without a Microsoft mouse the program prints a "mouse required" message and exits (05FF:27A2).
   There are memory and FILES=16 checks. If memory is short, `[0x211A]` is set ("not enough RAM, limited
   version") and `CUT` is later passed to EMPIRE.
4. **Loading** (05FF:2859): it installs the VGA IMS hooks (1049:0418), opens INTRO.STK and loads the
   EMPIRE8 font, AGE1-3 (unless AdLib only), CLIK and FUSEE.
5. **Intro**, `05FF:0719`:
   1. It loads the 3D world `M0_00.3DW` (models NULOS, VEHIC01, VAISSEAU, VOLANT2 in INTRO.STK; the ship is
      rendered by the 3D engine) and `JVAISSO.ANI`.
   2. **2DEMO screen** (choose demo or game): F1 sets `[0x835]` (demo), F2 continues, ESC quits to DOS.
   3. **Tomahawk logo** `0578:066D`. EMPIRE2 music on AdLib. The IMDs play in the order DIO, DISK, CLA, PUCE,
      TOM (DEBUT.SND with SCARD). Then a fade to white with EXPLO.SND (0578:0303), then the `2OGTOM` logo
      with COME.SND and a wait of about 5 s. In the German version (index 1) the logo bitmap is cleared and
      the wait is skipped (0578:06F2, 0633). ESC skips the rest of the intro.
   4. **Scenes:**
      - `2FOND1` + `1SCROLL` + `JSCROLL` parallax, with FUSEE.SND looped and the 3D ship
        (15D5:000D renders M0_00)
      - `2FOND2`
      - `JVAISSO` (ship arrival, meteors, NAVET craft)
      - `2PLANET` + `2TITRE.ANI` (the A-G-E letters) at a 1000/14 ms frame period, with AGE.MDY on AdLib or
        the AGE1→AGE2→AGE3 sample chain (0D51:06A0, table DS:083A) otherwise
6. **Copy protection** `0576:000E` → `0427:005A`. GRILLE6 + GRILLE4 make up the "PROTECT TEST" machine;
   the 16-colour palette is at DS:00C2. A pseudo-random cell is chosen from the code table at DS:05F0 (10
   strings, the scrambled bytes at DS:0633..0758). The player types the colour of that cell (1-8) from the
   colour chart that came with the box. The prompt exists in 5 languages (DS:01C4..05BA). The scheme is the
   same as GE.
7. **Cockpit menu** (05FF:2A61). The `2OMODO` cockpit picture fades in; the HUD strips `1OMPTEUR` and `2OM`
   slide in. `INTRO.ST<L>` holds three lines ending with `@`. The highlighted line follows the pointer
   position `[0x2CDA]`, probably the mouse X:
   - below 120: line 1, guided tour
   - above 200: line 2, start of game
   - in between: line 3, "your turn" (not clickable)

   A click on 1 or 2 ends the menu.
8. **Exec** (05FF:2DE4, via 0EE2:0002, which appends `.EXE` and the hardware keywords):
   - the command tail is `"DOC "` when the guided tour was chosen, and `"CUT"` is appended for the limited
     version
   - the program is `EMPIRE`, or `DEMO` when `[0x835]` is set (F1 on the 2DEMO screen, or the `AGAIN`
     argument)

`DEMO.EXE` itself runs `INTRO AGAIN` when it ends (121A:0A58), so the attract mode loops
INTRO → DEMO → INTRO AGAIN → …

| GE | AGE |
|---|---|
| GO.EXE (language FR/DE, video choice, sound, credits) → PRESENT.EXE intro → EMPIRE/EMP2/EMP3 per video card | one INTRO.EXE, VGA only; one EMPIRE.EXE |
| no IMD, no MDY in the intro | IMD video and MDY music in the intro |

## DEMO.EXE and the REC files

DEMO.EXE is the EMPIRE.EXE game code with an input record/replay layer added (segment 22BE). EMPIRE.EXE
parses the `RECORD` keyword but has no REC code. DEMO sets `[0xEC0]=1` on `RECORD` (25C4:03AB).

At start (22BE:19A9):
- `srand` is seeded from a checksum of 5000 bytes at F000:0000 and B800:0000.
- With `RECORD`, the program creates `REC_00..04.REC`; otherwise it opens them read-only. A missing file
  gives handle -1 and that stream is ignored, which is why REC_02 can be missing.

The five files are **five input streams of one recorded session**, not five demos:

| file | content | code |
|---|---|---|
| REC_00 | header u32 (a random-seed value, 22BE:1D03), then mouse state RLE: `{u8 buttons, u16 y, u16 x, u16 repeat}` (INT 33h fn 3 shifted by `[0xC38]/[0xC3A]`) | 22BE:108F |
| REC_01 | `bioskey(1)` (key waiting) results, RLE `{u16 repeat, u16 value}` (50 bytes) | 22BE:0F8C |
| REC_02 | `bioskey(0)` key codes, u16 each; not shipped | 22BE:0F44 |
| REC_03 | per-tick keyboard event list `{u16 n, n x u16 (lo = state 0xFF down / else up, hi = scancode)}` into the key-state table DS:38BA | 22BE:0E3A |
| REC_04 | timer/clock reads, RLE `{u32 value, u16 repeat}` | 22BE:2493 |

When recording ends, `0xFFFE` terminators are written (22BE:1447..156D). `SAVED.GAM` (22000 bytes) is the
game state the demo starts from (`SAVED.GAM` strings in EMPIRE and DEMO).

## DOCS.STK: the documentation computer

EMPIRE opens `DOCS.STK` at 0C52:316E after loading the `2OMPTEUR.CLT` palette. The screen is `ECRANDOC.CMP`,
which becomes `2CRANDOC.IMS`: a console frame with buttons. `.MNU`/`.TXT` name building is at
0C52:0020/062D.

| file (L = language letter) | content |
|---|---|
| `MENU.MN<L>` | main menu: Formec, Weapons, Maps, Systems, Initiation, ended by `@` |
| `MENU.TX<L>` | welcome lines ("you are connected to the documentation service, click the menu") |
| `FORMEC.MN<L>` / `FORMEC.TX<L>` | menu and `[ANTIGRAV] [PROTECT] [MAINTIEN] [MOTEUR]` sections describing the Formec suit modules; pictures from FORMEC.DEC/ANI on 2ORMEC.IMS (0C52:0DF7..1244) |
| `ARME.MN<L>` / `ARME.TX<L>` | weapon list and `[LASER] [ETOUR] [GAZ] [FUSION] [SPHEROGEL] [GRENADE] [MINE]` sections (name, energy cost, …); ARMES.DEC/ANI on 2ORMEC2.IMS |
| `PLANET.MN<L>` / `GALAXY.TX<L>` | the 7 bodies of the star system (Dari, Kharma, Kaiser, Stix, Sabra, Falien, RAA IV) with `[PLANET%d]` sections; 2SYSTEME.DEC/ANI (0C52:1CD7, 2447) |
| `CITY.MN<L>` | 4 cities of the planet map; 2CARTES.DEC/ANI (0C52:2C3E) |
| `TABLEAU.TX<L>` | help for the HUD dashboard: records `index / TITLE / lines / .`, where index = rect in `HELP.RXY` (34 hotspots on the 2OMPTEUR HUD; 0C52:15CD) |
| `ANTIGRAV.TX<L>` | short antigrav note |
| `ECRAN`, `MAINTIEN`, `MOTEUR`, `REPAR` `.TXB` | French only: longer descriptions and a "defective part" message; probably leftovers or French-only screens |

`Initiation` and the INTRO "guided tour" option (`DOC` argument) start this documentation mode. The help text
is the in-game equivalent of GE's `.HLP` tooltip labels, much expanded. All texts are dumped to
`assets/text/<lang>/` (CP437 to UTF-8).

## Open points

- Frame timing per ANI layer in the 2D rooms and the docs (in the EMPIRE code), and the room script logic
  (ZONE clicks).
- The meaning of the `1H`/`1B` prefix of the billboard sheets, and where their rects come from.
- The purpose of the bits 6-7 flags in the video CLTs, and of the frame0 byte 0 of an IMD.
- The palette used for `1SAVING.CMP`; the night palettes `NUIT_n` were not rendered.
- `10A1:03D1`, which gates the 2DEMO F1/F2 screen, was not traced.
