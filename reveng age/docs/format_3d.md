# AGE 3D data and 3D engine, compared with GE

Advanced Galactic Empire (Coktel Vision 1991, "Galactic Empire II", Borland C++ 1991, VGA 320×200×256 only)
compared with Galactic Empire (1990). GE references: `reveng ge/README.md`, `reveng ge/docs/format_3dw.md`,
`game_rules.md`, `audit_world.md`. AGE addresses are in `reveng age/asm/EMPIRE.rd.asm` (DS = 3685). GE addresses
are in `reveng ge/asm/EMPIRE.rd.asm`. Some AGE code areas were not disassembled by rd16 and show up as `db` lines
(for example `2B22:0D4A..15EB`, the face loop). Those were disassembled with capstone from `exe/EMPIRE.bin` (segment base = seg×16).

Tools (new, in `reveng age/tools/`):

| tool | output |
|---|---|
| `model3d_age.py [pal.CLT]` | `assets/models/*.obj` + `vga.mtl` (VGA palette, default `JOUR_1.CLT`), `assets/models/_models.txt`, `assets/models_sheet.png` |
| `model_reuse.py` | `assets/models/_reuse.txt` (per-model comparison with every GE model) |
| `world3dw_age.py [x.3DW…]` | `assets/worlds/<NAME>.json` + `<NAME>_map.png` for all 17 worlds |

`DATA.STL` was extracted with `reveng ge/tools/stk.exe` into `extracted/models/DATA/` (201 models + `_index.txt`).

## 1. Models (.3D)

### What the GE tools do with the AGE models

* `stk.exe` reads `DATA.STL` without changes (same container).
* `convert.exe` (GE) **crashes** (`IndexOutOfRangeException` in `Model.Load`) on the 64 *sprite* models (nVerts = −1, see below).
  If those are left out, it converts all 156 polygon models (137 from STL, VOLANT2, 18 `.3DB`). The geometry is correct, but
  the colours are wrong: it uses `colour & 15` with the EGA palette. It also dies at the end on the missing `PERFD256.BIN`.
  So the AGE OBJs are produced by `model3d_age.py` instead.
* The parse is exact: for all 159 AGE polygon files (`.3D` and `.3DB`), 20 + 6·nV + 12·nF + **8·nG** = file size. This is
  also true for all 189 GE files. So the group record is fixed at 8 bytes in both games (see below).

### Header

Same 10 words as GE: `-1, version, nVerts, nFaces, nGroups, w5, w6, w7, w8, flags`. The differences:

* **version = 5** in every AGE file (GE: 3). The loader `31D2:0001` checks `word0 == -1`. For a polygon model it accepts
  `version ≥ 3` (`31D2:02C1..02E4`), so GE models would still load. Header → model copy is the same as in GE (`31D2:02F8..0387`:
  nV→+0, nF→+6, nG→+0xC, w5→+0x12, w6→+0x18, w7→+0x14, w8→+0x16, flags OR'd into instance+8).
* flags: 0x8040 (131 files), 0x8000 (18), 0x8041 (10).

### Faces (12 bytes, same layout as GE)

`u16 n; u8 idx[4]; u8 scratch[4]; u8 flag; u8 colour`

* **colour**: 0–15 (1 254 faces) or **0xD0–0xDF** (52 faces). GE uses EGA 0–15 only. In VGA mode the face loop
  (`2B22:1190..11A3`, `cmp [0x35DC],0x13`) passes `flag<<8 | colour` to the polygon routine. In EGA mode it passes `colour & 15`.
  Fill (`350F:07FB`, GE `2DAF:0333`; far objects use `350F:0CB4` = every other row, colour & 15 flat, see
  gameplay_ge_age.md §7.4 "Far objects interlaced"):
  * colour < 16: a flat fill with palette index = colour. Indices 0–15 come from the per-planet CLT, so they are not EGA colours.
    When `cs:[0x1555]` is set, `350F:069C` blends the polygon's edge pixels with the background pixel through a 16×16
    table (`cs:0x37C`). This is a form of edge anti-aliasing (guess on the purpose).
  * colour ≥ 16: a **vertical gradient** (`350F:04DF`). Ramp base = `colour & 0xF0`. The shade changes per SCREEN
    scanline, counted from the polygon's first drawn row (`[0x48A]`, after the clip to the view), and the high nibble of the
    face **flag** selects the mode (counter `[0x4D2]`, r = rows from the top):
    0x00 = min(r, 31) >> 1 (two rows a step, top bright → dark, then the last shade), 0xC0 = min(r, 63) >> 2,
    0x40 = (31 − min(r, 31)) >> 1 (reversed, then shade 0), any other nibble (0x10, 0x20 are used) = ping-pong
    0, 1 .. 15, 14 .. 1, 0 ... one row a step (period 30). Entry = base + shade. The data use 0x00 (flags 0..2) and
    ping-pong (16..19, 33), all with colours 0xD0..0xDF (base 0xD0). DOSBox 2026-10-04 (EGLISE's spire in the
    missile view): entries 0xD0, D1, D2, D3, D4 on five successive rows. The palettes hold 13 ramps of 16 entries,
    bright to black (16–223); JOUR_p's 0xD0 ramp is rotated (0xD0..0xDA red 142 → black, 0xDB..0xDF 215 → 158).
* **flag** (GE: 1, 2, 3; AGE: 0, 1, 2 and 16–19, 33). Sidedness, traced 2026-10-04 (AGE step 8): the face loop
  `2B22:0D4A..15E8` draws each group in two passes over its faces.
  * Pass 1 (`2B22:0E22..0EAE`) tests the **full byte**: 0 or 2 -> the facing test `3316:0598` (= GE `2F39:056F`, a
    triple product of the view-space vertices): negative -> drawn now, >= 0 -> marked for pass 2; 1 or 3 -> marked
    for pass 2; **any other byte** (the gradient flags 16..19, 33) -> drawn now without a test.
  * Pass 2 (`2B22:121A..12B8`) takes `flag & 3`: 1 or 2 and not drawn in pass 1 -> drawn when the test is >= 0;
    0 or 3 -> never.
  * So **0 = one side (test negative), 1 = the other side (test >= 0), 2 = both, 3 = never, 16..19 / 33 = both**.
    Faces with n <= 2 (lines, points) are drawn in both passes.
  * Both passes pass the same colour word `flag << 8 | colour` (`2B22:1197`, `15A2`): no half-bright back faces
    (GE's pass 1 adds 0x80 in VGA). Data: 747 faces flag 1, 271 flag 2, 182 flag 0, 32 gradient flags, no 3.
  * Remake: `Model3D.age_side_code`, the v5 mesh's COLOR.a, `age_palette_flat.gdshader` (flag 0 = Godot's front
    face with Model3D's winding, as GE's pass 1); DOSBox-checked (M1_00's Laser E, the FLYMEC at the M2_09 slide).

  High nibble = gradient mode (see above).
* Near-plane clipping at view z = 5 (`2B22:0EFE`, `0F67..101C`). Screen-rect clipping is in `34A6:0008`.

### Groups (8 bytes, painter's buckets): `u16 first, u16 last, u16 refVertex, s16 cutoff`

In GE the 4th word is always −1 (all 529 groups). AGE uses it as a **per-group distance cut-off**: the group is skipped when
`(viewZ(refVertex) >> 4) > cutoff` (`2B22:0D97..0DD8`). It is set in 9 models: BUNKER, MAGNET, MAIPAR, MINE, RADIO, ROBOT1/2,
SPHERO, TERMITE (values 10..1500). Small details disappear at distance.

### w6 / w8 are now used (unused in GE)

In the draw-model routine `2B22:0AC5..0AF0`, if `w6 ≠ 0`:

* when the object's view-space depth > w6, **only group w8** is drawn;
* otherwise group w8 is skipped (`2B22:0D5B..0D71`).

So w8 = the index of a low-detail group and w6 = its switch distance. Example: MAIPAR `w6 = 900, w8 = 5`. Consequence: in models
with `w6 = 100, w8 = −1` (BADGE, OXYGENE, ETOURDIS, MISSIL, TRACEUR, NULOS), nothing is drawn beyond depth 100 (read from the code; not checked in game).
w5 (radius) and w7 (draw limit with the detail toggle `[0xD21]`) keep their GE roles in culling (`2CAA:023B..024D`).

### Sprite models (new): nVerts = −1, 58 bytes

The loader `31D2:00B2..022B` handles these files:

```
s16 -1, s16 5, s16 -1          ; word2 = -1 marks a sprite
s16 dist[4]                    ; model +02..+08
s16 frame[4]                   ; model +0A..+10   (-1 = none)
s16 radius                     ; model +12 (same slot as w5: cull radius)
s16 lod                        ; model +14 (same slot as w7: draw limit, -1 = none)
s16 dist[4..7]                 ; model +16..+1C
s16 frame[4..7]                ; model +1E..+24
s16 w26                        ; model +26 (always 1; passed to the blitter)
char sheet[14]                 ; "1MOND", "1MOND1", "1MOND2" -> copied to DS:0x433E
```

At draw time (`2B22:06E1..080C`) the code takes the first slot i with `frame[i] ≥ 0 && dist[i] > viewZ`. It then blits that
frame of the world's sprite sheet with `1631:3D2D` → `2524:044D`. The frame rectangle is `RXY[frame]` (8 bytes per rect, world+0x5E / `[0x40E6]`).
The sprite is anchored bottom-centre and clipped to the 320×90 view. **No run-time scaling**: the 8 distance slots point
to pre-drawn smaller frames. `1631:3D2D` also swaps frames for animation on actors with ids 31..60 (via the 0x26-byte table `[0x34D8]`).

The sheet is loaded once per world: at the end of `2D24` (`2D24:1878..18A1` → `15F7:000B` loads `<sheet>.RXY`, and `116C:2362..`
loads the `.CMP`). Sheets: `WORLD/1MOND.CMP/.RXY`, `1MOND1.*`, `1MOND2.*`.

* 64 STL models are sprites: every creature and NPC (ALIEN, BONZE, CRABE, MARCHAND, ROBERT, YODA…) and the plants and rocks
  (CACTUS, CHARDON, POIREAU, ROCHE, QUARTZ, CRISTAU, GROPOT*, POTO*, BALISE, COMREB, DCA1, NBC*).
  GE drew NPCs as polygon bodies plus the FIGUR heads. AGE has no FIGUR libraries and no polygon creatures.

### NBC / NBC2 / NBC3: the grenade-blast sprite (invisible) [C+D, 2026-10-04]

* **Where:** one instance in each world that has the explosion kit, parked next to it off the play area: NBC2 id 611
  (M1_00 obj 157, M1_01 obj 37; sheet 1MOND1), NBC id 610 (M2_00 obj 52, M2_09 obj 2; 1MOND), NBC3 id 610 (M4_00
  obj 21, M4_01 obj 42; 1MOND2). The kit = EXPLOS01 id 603 (the blast, morphs to EXPLOS01 915 → EXPLOS02 916) + NBC.
* **3DW script:** `label 1; hide_self; stop_self` (waits), then `show_self`, six or seven op **0x2B** steps with
  `wait 1`, `goto 1` (hide and stop again): a one-shot. Op 0x2B on a sprite writes the model's slot-0 frame
  (`2ED1:19B1..19C7`: model +0x0A = a), so the steps are **sheet frames** (not keyframe sequences: M1_01/M4_00/M4_01
  have no sequence table). Frames: NBC 5,6,7,8,10,9 (8×12, 1MOND rows 56..67 x 0..47); NBC2 0..6 (4×4..8×8, 1MOND1);
  NBC3 33..38 (4×4, 1MOND2 x 248..255). DCA1 (flak, M2_00 id 620) uses the same 1MOND frames 5..10.
* **All these frames are colour 0 (transparent)** in the sheets: every CMP stream decodes to exactly 64000 px, there
  is no VGA `2MOND*.IMS` replacement, and only PICTURE (bands at y 68/69, 134/135, whole sheets at y 0) writes the
  sheet surface. So NBC (and DCA1's burst) **draw nothing** in the original; the empty 8×12 grid looks like art that
  was cut or never drawn. Renders: `remake/art/screenshots/age_nbc_frames_*.png`, `age_nbc_sheet.png`.
* **Trigger:** level label **16** (M1_00 T229, M2_00 T158, M4_00 T76, M4_01 T14; M1_01 and M2_09 have none):
  `MOVE_TO_OBJ` of the 603 blast and of NBC to the triggering object, `VIEW_MODE 2`, `ACTOR_GOTO id603 1` (603's
  script does `start_actors 610/611`, morphs, hides), `0EXPLO.SND`, an orange palette flash, `AFTER2 10 → label 17`
  (palette and view restored). Label 16 is called by the grenade/mine hits: damage kind 7 (grenade) on creatures,
  kill events of kind 0x60 (grenade/mine) / 0x62, the player hit with kind 0x60, item 800..809 hits, plus scripted blasts
  (M1_00 Gremlin kill, M2_00 MAGNET and MUTANTE). No damage, stat, oxygen or anti-gas effect is attached to NBC.
* **Name:** never shown in the game texts. Probably French *nucléaire, biologique, chimique* (the blast cloud). The
  game's real gas hazard is separate: CUBE id 614 (bump: "toxic gas" message, oxygen (stat 2 `[0x208]`) −1 unless gvar11 = the
  anti-gas screen item 30 is switched on).

### .3DB = polygon stand-ins for sprite scenery

The 18 `.3DB` files are **ordinary polygon models** (version 5, flags 0x8040, w6 = 0, w7 = −1) with the names of sprite
models (BALISE, CACTUS, CHARDON, COMREB, CRISTAU, GROPOT41/4C/4D/4E/4F, GROPOTO/2/4, POIREAU, POTO2/3, QUARTZ, ROCHE).
When a sprite model is loaded and `[0x1396]` is set, `31D2:0122..018F` builds `<name>.3DB`. If that file exists (`10C3:0A38`),
the code loads it recursively instead of the sprite. `[0x1396] = 1` is set by a command-line switch beginning with **`CUT`**
(`10C3:02E4..0314`, character compare `C`,`U`,`T`). So "CUT" is a reduced mode in which scenery sprites become small polygons
(COMREB.3DB is an empty NULOS-like model). With `CUT`, `1631:4148` also shifts sprite rects by 0x44 (part of the sheet is not loaded, guess).
Creatures have no `.3DB`, so they stay sprites.

### INTRO models

`INTRO/NULOS.3D`, `VAISSEAU.3D` and `VEHIC01.3D` are byte-identical to the STL copies. `VOLANT2.3D` exists only in the intro.
VEHIC01 is the **model of the player's own FORMEC** (user-confirmed 2026-10-03 that the player is in a FORMEC, as in GE): it is the id-1 "Moi" object of every level, hidden in first person and shown only in the F3 outside view (player_travel_story.md §1).
VAISSEAU (spaceship) appears in M2_01 and in the intro.

### Reuse vs GE (`assets/models/_reuse.txt`)

All GE models were compared by name and by content hash (version word ignored). Result for the 201 STL models:

| category | count |
|---|---|
| byte-identical | **0** |
| header-only change | 1 (NULOS: w5/w7/w8) |
| NULOS clones under new names | 2 (FOND01, MERDOS); plus COMREB.3DB |
| same name, rebuilt geometry | 20 (BADGE, BALANCE, BORNE, DECO, DECOBASE, ETOURDIS, FUSION, GRENADE, LAZFIX, LAZLEGER, LOSANGE, MINE, MISSIL, OXYGENE, PIGEON, PISTOFRO, PONT00, PONT01, TRACEUR, VOLANT) |
| new | 114 |
| sprite models | 64 |

Other files: INTRO adds VOLANT2 (new), and the 18 .3DB are all new. **No GE model was reused unchanged.** The model set
was redone (fewer polygons, VGA colours).

## 2. Day/night palettes (JOUR_n / NUIT_n .CLT)

`JOUR_n.CLT` and `NUIT_n.CLT` (n = 1–4) are 768-byte 6-bit VGA palettes.

| indices | content |
|---|---|
| 0–15 | per-planet flat colours |
| 16–223 | 13 ramps of 16 entries, bright → black (used by gradient faces) |
| 224–255 | sky/ground gradient |

JOUR and NUIT **differ only in 224–255**.

* `116C:18E9..198B` (only when `[0x25D8]` is set) copies the last 0x60 bytes of each file: NUIT → `DS:0x32FE`, JOUR → `DS:0x2AF2`.
* `1DEE:0BDD` runs when the clock `[0x96F]` changes. The clock is 0..359 per day. The routine computes a **night**
  weight w 0..32 (corrected 2026-10-03; it was called a day weight with dawn and dusk swapped): day 17..163 (w 0),
  **dusk** 164..196 (w 0→32), night 197..343 (w 32), **dawn** 344..16 (w 32→0). A new game starts at 90, in full day.
* It then writes the DAC directly:
  * 0xE0–0xFF = (NUIT·w >> 5) + (JOUR·(32−w) >> 5) per component (NUIT buffer `0x32FE`, JOUR `0x2AF2`);
  * 0x04–0x0E = the saved colours `[0x24BA]` × (64−w) >> 6 per 6-bit channel (half at night). `[0x24BA]` = the
    first 16 colours of the palette `[0xA9D]` that `116C:0003` points at EMPIRE.EXE's built-in table of the
    level's planet (code / 100: 1 -> DS:05A4, 2 -> DS:0574, 4 -> DS:05D4, else DS:0544; 48 bytes each), copied at
    3D level load (`116C:0091`) and by PALETTE 20 (`1631:1F1D`); PALETTE i < 16 writes the DAC at once and
    the saved colour, dimmed at the next clock step. So a 3D level's colours 0..15 are not its CLT's (DOSBox
    2026-10-04: M1_00 road colour 10 = (27, 15, 29), JOUR_1.CLT has (24, 13, 26));
  * the routine does nothing in the day (17..163) unless forced (`[0x97B]` = -1 after a load / PALETTE 20),
    and nothing at all while a PALETTE 21 / 22 flash is set;
  * 0x70–0x7F = a computed warm ramp;
  * `[0x85A]`/`[0x85B]` ≠ 0xFF override 0xE0 / 0xF0 with a flat colour (a flash effect).

GE only faded two EGA indices (world +0x36/+0x38). No distance fog was found in either game: GE's "Turbo Fog"
options are the far-object interlace (gameplay_ge_age.md §7.4), which AGE keeps with a fixed row parity and no options.

## 3. Worlds (.3DW, version 15)

Loader `2D24:00FF LoadWorld(name, extraSlots)`, called from `116C:14BB` (name `M%1d_%02d.3DW`) and again for `OBJ.3DW`
(the object catalogue; strings "Object %d inconnu dans OBJ.3DW", "OBJ.3DW pas à jour"). Read cursor `DS:[0x432C]`. The
world pointer is `[0x2452]`. The GE layout is kept, with these changes:

| section | GE v10 | AGE v14/15 (`2D24`) |
|---|---|---|
| version | 10 | 14 or 15 accepted (`:0160`); all files are 15 |
| scripts | `s16 id; u16 nbytes; nbytes/15 × 15-byte instr` | `s16 id; u16 count; count × 16 bytes {u8 op; u8 pad; i32 a,b,c; s16 d}` (`:01B9`, `:027D..0352`) |
| header 10×s16, nObj, w3C | same | same. After loading, `2C81:0247(w3C, -5, w3A)` is called (new) |
| model names, objects | 13-byte names; 43/19/21/21-byte objects | **unchanged** (`:058A`, `:060C`) |
| node sizes (`DS:0x138C`) | 0x2D/0x13/0x15/0x0A | **0x2E/0x14/0x16/0x0A** (1 extra byte after the type; xyz now at node+8/+C/+10) |
| boxes (+0x08) | n, pad[n], 34 B | same (always 0) |
| editor path | 64 B | 64 B (e.g. `D:\AGE\1MOND.LBM`) |
| zones (+0x0C) | n, pad[n], 19 B | n, pad[n], **20 B** `{i32 x1,z1,x2,z2; s16 id; u16 skipped}` |
| sec7 (+0x10) | 27 B | **28 B** (always 0) |
| polygons (+0x3E) | n, {u8 cnt, u8 tag}×n, points (unused) | same layout, **now used**: the loader builds bboxes (+0x48/+0x4C/+0x50, `:1208..14E3`) |
| **segments** (+0x54/+0x56/+0x5A) | – | `u16 n; u8 tag[n]; n × {i32 x1,z1,x2,z2}` (`:14F9..163C`) |
| **sequences** (+0x62/+0x66) | – | `u16 n; n × {s16 id, s16 firstKey, s16 count}` (`:1648..1713`) |
| **keyframes** (+0x6A) | – | `u16 n; n × {i32 x,y,z; s16 m[3][3]; s16 w}` = 32 B (`:1716..1853`) |
| trailer | – | 4 bytes (`01 01 00 01` and variants), **not read** by 2D24 (editor flags?) |

`world3dw_age.py` reads all 17 files to the byte (plus the 4 trailing bytes). Counts per world:

| world | objects | scripts | zones | polygons | segments | sequences / keys |
|---|---|---|---|---|---|---|
| M1_00 | 257 | 28 | 52 | 115 | 98 | 9 / 48 |
| M2_00 | 214 | 46 | 31 | 89 | 84 | 8 / 42 |
| M4_00 | 377 | 13 | 14 | 29 | – | – |
| M3_00 | 18 | – | – | 23 | – | 8 / 52 |
| M0_00 (intro) | 12 | 10 | – | – | – | 6 / 24 |
| M2_09 | 13 | – | – | – | – | 5 / 27 |

The M6_* files are tiny rooms holding NULOS and VEHIC01.

### Meaning of the new and changed sections

* **Ground polygons**: tag 10 = road/corridor outlines in M1_00/M2_00 (tag 3 also occurs). They drive the collision grid; see §4.
  The tag is the polygon's fill colour index in the original look (planet base colours 0..15). Meaning from the
  scripts' zones lying on them (2026-10-05, `tools/zone_audit.py`): **3 = acid** channels and pools (every "CAREFUL
  ACID!" contact zone: M1_00 103 / 108 / 110 / 113, M2_00 121 / 124, M4_00 109..112; blue in F2), **6 = quicksand**
  (M2_00 zone 118 "CAREFUL! QUICKSANDS!", -1 survival a tick), 10 = roads, 11 / 12 = floors / slabs (M1_01, M2_00:
  the bunker's zone 117 lies on a tag-12 slab), 9 = the robot complex's floor (M4_01), 7 / 4 = squares in M1_00 /
  M3_00 and one M2_00 area (no zone, meaning unknown). All of them clear the collision grid alike (walkable).
  **[U] DOSBox 2026-10-04: they are also drawn**, flat on the ground under the models and over the ground ramp:
  Shade's roads in the arrival M3_00 are polygons in palette index 10 exactly (= their tag), and M1_00's are the
  same index after the level's PALETTE colours. Inferred from that: every polygon is filled with its tag as the
  colour index (the drawing routine itself is not traced). Remake: `AgeGroundPolys` (classic look).
* **View pitch (+0x3A) [U]:** the projection centre row is `h/2 + (pitch * h/2 >> 7)`, as GE's: M1_00 (pitch -32)
  puts the horizon on view row 33 of 89 (screen row 64) standing still; M3_00's 150-row band centres on row 56 (its
  first keyframe, tilted up 15 degrees, shows the horizon on band row 109, as computed). The sky ramp counts two
  rows per entry from the view's TOP (screen rows 31..62 in a 3D level), the ground ramp two rows per entry from
  the horizon, then entry 0xFF.
* **Segments** (corrected 2026-10-03: not walls; `1DEE:1E43..2090` places the level's segment-repeater objects,
  plants and posts, along them every `spacing` units near the player, format_level_dat.md §4.3; the grid's road
  carving is the polygons' bounding boxes, `0600:1423..1798`): axis-aligned and diagonal 2D lines along the roads. After loading, `116C:14CA..168C` converts them to an
  s16 form with length (`21A9:1EF3`). `1DEE:1E43`, called from the main loop `14D0:0699` when n > 0 and throttled to every
  10 ticks, tests the object `[0x2446]` against the lines within a range. When it moves the object, it calls `2CAA:03FA`
  (the "object moved" update, GE `2877:0977`). Most likely wall collision for the vehicle (purpose not fully traced). The tag byte is always 1.
* **Sequences/keyframes**: camera/object flight paths. A sequence is a run of keyframes (position + orientation matrix + w,
  probably duration). Script op **0x2B** starts one (`2ED1:19B1`: actor+0x58 = a, +0x60 = d, +0x5A/+0x5C = b, velocity cleared).
  The error string "Bad Seq" goes with op 0x28, and there is "Trop de séquences". They are used heavily by the intro M0_00.
* **Script opcodes** (`2ED1:0DD5`, table `cs:2090`, 38 entries; GE 35):
  * removed: 0x02 (acceleration) and the box tests 0x20–0x23;
  * kept: 01, 03–07, 09–1F, FF;
  * added: 0x08/0x12 (no-op), 0x24 (block, sets actor+0x56 = −2), 0x25/0x26 (set/clear actor+0x5E), 0x28 (fatal "Bad Seq"),
    0x2B (play sequence), 0x2C (set field +0x64 on every actor of an object id), 0x2D (calls `2ED1:000B`).
  * The actor record is 0x66 bytes (GE 0x6E).

  Script binding by id / −index is the same as GE (`2ED1:2128` ≈ GE `2A8E:132C`, 95 %).
* Header words: view range (+0x28) is now 400..20000 (GE 190..300). w2A..w34 are 20000,10,7,3,14,29 in most files;
  focal +0x3C = 200 or 250.

## 4. Engine: shared vs changed

| part | GE | AGE | evidence |
|---|---|---|---|
| model loader | `2CB1` | `31D2`: + sprite branch, + `.3DB` fallback, + NUL* node-only models (`31D2:000F`) | §1 |
| math / sin-cos / projection | `2F39` | `3316`, 97 % identical | match table |
| rotation | `2D0F` | `324A`, 88 % | match table |
| morph | `2EF9:0204` | `3664:0006`, 99 % | match table |
| view culling | `2877`, square-distance test with radius + range and LOD w7, visible list ≤ 256, alternative path when `[0x128A]` | `2CAA:003E`: same test, **visible list ≤ 64** (`2CAA:036A`), and the list is **cached**: rebuilt only when the camera moved or every `[0xD35]` frames (`2CAA:007D..00E3`) | |
| scene draw / painter | `2701:00D5` + face code `2701:0979` | `2B22:0091` (88 % of the object part). The face loop `2B22:0D4A..15EB` is **new**: group cut-offs, w6/w8 LOD, VGA flag/colour word, near clip z = 5. Sprites are drawn here (`2B22:06A3..080C`) | §1 |
| polygon fill | `2DAF` EGA planar | `350F` (GE `2DAF:0333` 95 %) + VGA gradient fills `04DF..069B` + edge blending `069C`. `0AD9:0008` adds per-polygon effects driven by `[0x25FA]` bits (jitter/shrink/colour swap; screen effects, not decoded) | |
| collision grid | 512×512 bits, 4-unit cells, fixed centre (`1F65:000C`, `[0x3212]`); ids 100..799 rasterised at load | **256×256 bits, 8-unit cells, scrolling**: cell index + origin `[0x1A0]/[0x1A2]` (`0600:000F`), grid `[0x18EE]`, 0x2000 bytes. The origin is re-centred on the player and the grid rebuilt when it strays > 0x40 cells (`0600:134D..13F5`). Rebuild: if the world has ground polygons (`[0x28DA]+0x2C`), memset 0xFF (all solid) and clear the bounding box of every polygon with ≥ 3 points, grown by the signed margin level params +0x2E (÷ 8; checked 2026-10-03: a rectangle per polygon, not a scan conversion; the condition is level params +0x2C ≠ 0); else clear to 0. Then every object flagged in `[0x18F2 + i]` is rasterised with `0600:0283` (= GE `1F65:067C`, 94 %) | `0600:1406..17F4` |
| player movement / collision | `1F65:0B0A` (zones 1/2/100+/300+, creature box 35) | not matched (rewritten); plus segment test `1DEE:1E43` | match table |
| doors / events | `2243` | `1DEE` (only `2243:0ED7` matched, 98 %); not analysed further | |
| actors / scripts | `2A8E` | `2ED1`; interpreter changed as above, binding 95 % same | §3 |
| palette | 2-colour EGA fade | VGA day/night blend of 224–255 plus ramp 0x70 (`1DEE:0BDD`) | §2 |

The debug menu (hold the cheat keys, "Programming: MARCIACQ Mathieu. Menu Unlocked!") has "Collision Map" and "No Collision",
like GE's "View Collision".

## 5. Open points

* The edge-blend switch `cs:[0x1555]`. (Face flags 0..3: traced, §1.)
* What the scrolling-grid origin divides (player position ÷ 0x100 ÷ 8: the position may be stored ×256).
* The segment test target `[0x2446]`; the polygon tags 3/10; keyframe word +0x1E (duration?).
* The 4 trailing bytes of every .3DW; the `[0x25D8]` condition for day/night.
* The new script opcodes 0x24/0x25/0x2C/0x2D in detail.
* Sprite frame images: done (`export/sprites/`). The creature/NPC frames are in two 66-row bands of the sheet
  that the level scripts fill with `1H*`/`1B*` sheets through op PICTURE (export_formats.md "Sprite bands").
  Several RXY files hold more rects than their count word, and sprites use the extra ones.

### Sub-levels: flat sky and ground [C, DOSBox 2026-10-04]

`116C:1794..18E6` (the level loader with level number != 0: M1_01, M2_01, M2_09, M4_01) does not load JOUR_p /
NUIT_p; it fills both buffers' sky part (0x2AF2 / 0x32FE, entries 0xE0..0xEF) with base colour `[0x24BA]`[world
+0x36] and the ground part (0x2B22 / 0x332E, 0xF0..0xFF) with `[0x24BA]`[world +0x38]: a flat sky and ground that
the day / night blend leaves alone. M1_01 / M4_01 / M2_01: 0 / 0 (black, as DOSBox shows M4_01); M2_09: 8 / 5. In
outdoor levels (sub 0) the same two header words are the missile camera's flat colours (327B:0000). This is the
reader of `colour_36` / `colour_38` (the export's "reader not traced").
