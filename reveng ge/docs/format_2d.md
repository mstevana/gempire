# 2D graphics formats: .CMP, .RXY, palettes, .LET, .ANI and .DEC

The addresses below are `SSSS:OOOO` in `asm/GO.asm` (the intro/launcher, DS=1A16, file offset of DS = 0x1A160)
unless the text names another EXE. EMPIRE.EXE has DS=3D54 (file offset 0x3D540). The graphics library is shared
by all EXEs. It is the early Coktel "surface" library, a precursor of the Gob engine's.

Tools:
- `tools/cmp2png.py`: CMP to PNG, plus RXY sprite splitting
- `tools/let2png.py`: font sheets
- `tools/ani2png.py`: ANI/DEC parser, frame renderer and JSON dump

Outputs:
- `assets/images/*.png`
- `assets/images/sprites/<NAME>_NN.png` and `<NAME>_rects.txt`
- `assets/images/fonts/`
- `assets/images/intro/`: per-frame PNGs, `*_sheet.png`, `PRES3_decor.png` and `intro_anim.json`

## .CMP: RLE 4-bit full-screen image (certain)

Loader chain in GO.EXE:
- `10B4:08E0 loadCmp(name, surface)`
- `08BC:000D` reads the file from the STK archive.
- `10B4:0875` then `10B4:07EF drawCmp(data, 320, h, flag, x, y, surf)` dispatches on the video mode:
  - EGA 0x0D: `115F:0009`
  - VGA 0x13: `17AD:0806` (asm)
  - CGA/HGC: `1648:07A8`

The equivalent in EMPIRE.EXE is `363D:086D`.

The file has no header. It is one stream of runs that fills a 320-pixel-wide surface row by row, left to right
(the decoder is from `115F:0057`):

```
loop until the 320 x h area is full:
  b      = byte
  colour = b >> 4                    ; 4-bit palette index
  if (b & 8)  count = b & 7                          ; short run
  else        count = ((b & 7) << 8) | next_byte     ; long run, up to 2047
  write colour for (count + 1) pixels, wrapping to the next row at x+320
```

- Runs of colour 0 are skipped, not drawn. With `flag == 0` the destination rectangle is first cleared to 0 by
  `115F:01BF`, so colour 0 is the transparent/background colour.
- There is no end marker. The decoder stops at `h` rows, where `h` is the surface height (200 for screens).
- Every CMP in the game decodes to exactly 64000 pixels (320x200) and consumes the whole file.
- Sprite sheets are also 320x200. Their loader allocates the surface with height `maxBottom+1` from the RXY
  file (`190B:0366`/`0615`), which clips the image.
- Check: `PERFD16.CMP` matches `PERFD256.BIN` in composition (same layout; the 256-colour version adds shading) - the same
  picture.

## .RXY: sprite rectangle table (certain)

Loaders are `0EE7:000E` (name-only load of `X.RXY` and `X.CMP`) and `190B:0366`.

```
u16 count
count x { s16 left, s16 right, s16 top, s16 bottom }   ; inclusive coordinates in the 320-wide sheet
```

- The loader appends a `0xFFFE` terminator in memory.
- This is the same layout as Gob's "PieceDesc".
- Pieces are drawn with `10B4:032A blit(src, dst, left, top, right, bottom, x, y, transpMode)`. Mode 3 means
  colour 0 is transparent.

| RXY | used for |
|---|---|
| `HEAD.RXY` | 9 talking-head sprites on HEAD.CMP |
| `EMPFACC.RXY` | 36 HUD widgets/icons on EMPFACC.CMP |
| `GRILLE4/6.RXY` | copy-protection screen pieces |
| `PRES1AC.RXY` | intro scene 1 (lasers, explosions, walking figure) |
| `PRES3.RXY` | intro scene 3 (ship, laser shots) |

`HELP.RXY` (22 rects) has no CMP of its own. It holds the tooltip hotspots on the EMPFD HUD and pairs with the
`.HLP` labels (by reading of use; not traced in detail).

## Palettes (certain for addresses, per-image assignment traced)

A palette descriptor is `{far u8 vga[48] (6-bit RGB x16); far u16 masks[18]; far u16 egaMap[16]}` at offsets
+0, +4 and +8. It is applied by `1147:0147` in GO and `36C9:0144` in EMPIRE.
- `masks` are 16-bit dither patterns for CGA/Hercules.
- `egaMap` gives the EGA colour for each logical colour.
- `PERFD16.PAL` in the archive is the C-source text of the masks and egaMap for PERFD16. Its RGB values are in
  EMPIRE.EXE DS:0B90.

| name in cmp2png | exe : DS offset | used for (set at) |
|---|---|---|
| empire_p1 | EMPIRE DS:045E | planet 1 HUD etc. (12CE:2784, arg other than 2 or 4) |
| empire_p2 | EMPIRE DS:042E | planet 2 (arg 2) |
| empire_p4 | EMPIRE DS:05BA | planet 4 / Tiph-Ether (arg 4) |
| j16 | EMPIRE DS:0B1C | J16.CMP (1E5D:0BBE) |
| perfd16 | EMPIRE DS:0B90 | PERFD16.CMP (1E5D:0B83) |
| dia2 | EMPIRE DS:09B8 = GO DS:00C0 | DIA2.CMP (1B7D:2654, GO 03F1:1BAF) |
| go_pres1 | GO DS:0090 | PRES1/PRES1AC/PRES2 (03F1:1504) |
| go_pres3 | GO DS:0254 | PRES3 (03F1:16C6) |
| go_grille | GO DS:08EE | GRILLE6 and GRILLE4 copy-protection screen (0F69:01BF) |
| ega | GO DS:08A0 / PRESENT DS:0600 | standard EGA; PRESENT.EXE demo files |
| dialogue | EMPIRE DS:08A8 (masks DS:0864, egaMap DS:0888) | conversation screen on every planet: EMPSPK, HEAD and the FIGUR heads (17E4:292B..2951) |

- EMPFD, SAVE and EMPFACC use the current planet palette, so they are exported three times
  (no suffix = planet 1, then `_p2` and `_p4`).
- EMPSPK and HEAD use the conversation palette: the talk start (17E4:2917) points the descriptor `[0x3E54]` at
  DS:08A8 / 0864 / 0888 and applies it (36C9:0144) before EMPSPK.CMP is drawn. 0..6 olive ramp, 7 white, 8 black,
  9 purple, 10 cyan, 11..15 skin ramp. (Earlier exports showed them in the planet palettes; that was wrong.)
- In the planet palettes, colours 5, 6 and 7 (green, red, blue), 8 (black) and 15 (white) are the same in all
  three and serve as UI colours. Colours 0-4, 9-11 and 12-14 are 3 ramps that change per planet.

## .LET: bitmap font (certain)

Format: `u8 w, u8 h, u8 first, u8 last`, then `(last-first+1) * h` bytes. There is one byte per glyph row and
the most significant bit is the leftmost pixel.

| font | size | characters |
|---|---|---|
| `EMPIRE8.LET` | 6x6 | 0x20-0xE1 |
| `EMPIREB.LET` | 8x8 | 0x20-0xE1 |

- Codes above 0x7F are CP437-like accented letters, arrows and a UI block.
- The copies in FIXE.STK differ slightly from the EMPIRE.STK and MORE.STK copies. Both variants are rendered.
- `FONTS.CMP` (PRESENT.STK) is a large bitmap font used by the PRESENT.EXE scroller; it is exported only as an
  image.

## .ANI: sprite animation layers (certain, from loader and drawer)

GO.EXE routines:
- load: `1876:068D`
- draw frame: `1876:0000`
- bounding box of a frame: `1876:0377`
- free: `1876:08B9`

There is no opcode stream. The file is pure data (layers of frames), and the timing and ordering are hard-coded
in GO.EXE. For example, `03F1:042C playPres1Layer(layer)` (other drawAnimFrame callers: 03F1:09C5, 03F1:0C33) steps the frames of one layer, restores the previous
bounding box from the background copy, and plays laser sounds on hard-coded (layer, frame) pairs.

```
u16 0; u16 layerCount; u16 pictCount
pictCount x char[13]         name "X.LBM" -> X.CMP + X.RXY via 190B:074A; slot 0 = background (not loaded
                             for ANI); empty = first byte 0; the rest of each slot is editor garbage
layerCount x {
  +00 char name[13]; +0D char name2[13]
  +1A s16 unk (always 10: speed/delay?)
  +1C s16 posX; +1E s16 posY
  +20 s16 deltaX; +22 s16 deltaY          ; not read by the drawer
  +24 u8  transparent                     ; 1 -> blit mode 3 (colour 0 transparent), 0 -> opaque
  +25 s16 frameCount
  +27 pieces[]: { u8 pict; u8 rectIdx; s8 dx; s8 dy; u8 flag }
        pict bits 0-3 = picture number (1-based, 1 = name slot 1)
        bits 6-7 = X high part, bits 4-5 = Y high part: add or subtract 128*hi depending on the sign of dx/dy
        flag 1 = another piece follows in the same frame; 0 = end of frame; 0xFF = end of layer
}
screen position of a piece = (posX + dx', posY + dy'); every frame is drawn absolutely, not cumulatively
```

- `PRES1.ANI`: pictures PRES1.LBM (background) and PRES1AC. Layers LAS1-LAS5 (laser shots) and FORMEC
  (26-frame walking figure).
- `PRES3.ANI`: layers LASER, TIR1, TIR2 and TIR3, drawn over the PRES3.DEC decor.

## .DEC: static decor (certain)

GO.EXE routines:
- load: `19C2:000C`
- draw: `19C2:0374`
- free: `19C2:02C1`

```
u16 0; u16 layerCount; u16 pictCount; pictCount x char[13]
   slot 0 = full-screen background CMP (drawn first by 10B4:0875 if present); slots 1.. = sprite sheets
layerCount x { char name[26]; s16 planeCount;
   planeCount x { u8 pict(1-based); u8 rectIdx; u8 drawOrder(0..9); s16 x; s16 y; u8 transparent } }
```

`drawDecor` blits all planes with `drawOrder==0`, then those with 1, and so on up to 9. PRES3.DEC has an empty
background slot, 19 planes and one sheet (PRES3). Its output is `intro/PRES3_decor.png`, the ship.

## `_PRES1.ANI`, `_PRES3.ANI`, `_PRES3.DEC`: 68000 (Amiga/ST) originals (certain)

These are the same data in big-endian form with word-aligned structs:
- names are 14 bytes
- an ANI layer header is 42 bytes and each piece is 6 bytes
- a DEC layer header is 30 bytes
- a DEC plane is `{s16 x, s16 y, u8 pict, u8 rect, u8 order, u8 transp}`

`_PRES3.ANI` names `SCREEN00.LBM` as its background. `ani2png.py` parses these into `intro_anim.json` but does
not render them.

## Intro flow (GO.EXE segment 03F1, VGA path)

Traced for the remake's `games/ge/scripts/story/intro_anim.gd`. No music plays during the intro.

1. **Setup** (03F1:118C..): the ship palette at DS:0254 is brightened by 5/4 (03F1:11B1), so the plain `PRES3_*`
   PNGs are darker than the original shows. Sounds BOUM1, LASER5, LASER3, BRASIER, REAC1, REAC2 and SEQ1-4 are
   loaded. The logo is cut from PRES2.CMP (224x96, 03F1:13EE..145F).
2. **Burning city** (03F1:1494..1666): PRES1.CMP fades in with palette DS:0090 (0D11:03C7), 2 s wait. The five laser
   layers LAS1-5 (03F1:042C) play twice at 10 frames/s (0F5A:000F(10)), each followed by a random 200-999 ms pause
   (03F1:08D5, 120 ms steps). Each frame plays BOUM1 on fixed layer/frame pairs, else LASER5 or LASER3 at random.
   Colours 1-2 flicker, colours 3-5 brighten and cycle (03F1:031B, the glow on the dead soldier), the fire colours
   10-13 cycle all the time (03F1:000B); BRASIER plays whenever nothing else does. After 2.2 s the FORMEC walk
   (03F1:0B01) plays at 16 frames/s with REAC1 looping: 44 frames, the figure shifted by the layer's deltaX (-52)
   after the layer's 26 frames; it stays on screen.
3. **The ship** (03F1:1675..1966): PRES3 with its palette, REAC2 looping. After 1 s, twice: TIR1, 1.5 s, TIR2,
   LASER, 2 s, TIR3, 0.5 s (03F1:0920); each shot frame plays BOUM1 or LASER3. The engine lights (colours 11-14)
   chase throughout (03F1:01A3). Then the sound stops and the lights fade to black (03F1:17FE).
4. **Logo and credits:** the SEQ jingle starts (0B6E:046E, table DS:0228, about 60 s). The logo is drawn at (45,58)
   with colour 0 transparent and cross-fades in over 64 steps (0F01:015E). Five credit pairs from DS:01C0 are drawn in
   the EMPIREB font into a 320x20 strip at y=160, each text row in its own colour (16-23), fading in bottom row first
   and out the same way, about 4.9 s per pair, looping until a key (03F1:1A0D, 0DC9).
5. **Any key** (every key check jumps to 03F1:1ABB): the sound stops, then DIA2.CMP (palette DS:00C0) is shown with the
   PRESENT?.PGM story text.

A hidden-keys variant (red credits and a second credit set) exists; not traced further. EGA/CGA paths not traced.
Fades are done by `0D11:03C7`/`000D` and `0F01:0007`, which step each VGA DAC register one unit at a time.

## Open questions
- The ANI layer word `+1A` (10) is unused by the drawer. deltaX/deltaY are read by the FORMEC walk code (03F1:0B01).
- The fade speed argument (5) of 0D11:03C7 was not traced.
- The VGA-mode draw path (`17AD:0806`) was not traced line by line. It is assumed to decode the same stream,
  which the decoded images support.
- The palette used by each PRESENT.EXE demo effect was not traced; standard EGA is assumed.
- The exact use of `HELP.RXY` is inferred, not traced.
