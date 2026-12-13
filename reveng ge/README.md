# Galactic Empire (Coktel Vision, 1990) — reverse-engineering notes

Credits (from GO.EXE): concept François Nédélec & Frédéric Chauvelot; programming Mathieu Marciacq / M.D.O.;
Yannick Chosse & Coktel Vision. Built with Turbo C / Turbo C++ 1990, EXEs packed with LZEXE 0.90.
The original game files are in `../original ge/` (moved there 2026-10-03; this folder was `re/` until 2026-10-03) and are untouched; everything here is derived.

## Layout

| Path | What |
|---|---|
| `tools/stk.cs` | STK/STL archive extractor + Coktel LZSS decompressor |
| `tools/unlzexe.cs` | LZEXE 0.90/0.91 unpacker → plain MZ + flat `.bin` load image |
| `tools/convert.cs` | `.3D`→OBJ/MTL + preview sheet, `.SND`→WAV, raw VGA→PNG, text→UTF-8 |
| `extracted/<ARCHIVE>/` | raw archive members; `extracted/models/<LIB>/` = STL model libraries |
| `exe/` | unpacked executables (`*.EXE` runnable MZ, `*.bin` flat images for disassembly) |
| `assets/models/` | 188 OBJ models (`ega.mtl`), `_models.txt` stats; `assets/models_sheet.png` preview |
| `assets/sounds/` | 21 WAVs |
| `assets/text/` | all game text, dialogue dumped with offsets, tone code and face-anim string |

Build tools with the in-box compiler (no SDK needed):
`C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe -O -r:System.Drawing.dll -out:tools\x.exe tools\x.cs`

## Program structure

| EXE | Role |
|---|---|
| `RUNME.BAT` → `GO.EXE` | launcher: language (Français/Deutsch), video (VGA256/EGA16/CGA4/Hercules), sound, credits |
| `PRESENT.EXE` | intro (`PRESENT?.PGM` text crawl, `PRES*.ANI/.DEC` animations, `SEQ1-4.SND`) |
| `EMPIRE.EXE` / `EMP2.EXE` / `EMP3.EXE` | **video builds** of the same full game: GO.EXE runs EMPIRE for VGA, EMP2 for EGA, EMP3 for CGA/Hercules (`0622:003E`). Worlds switch inside one run (`1E5D:018D`); the planet number selects `MONDE%d`, `DLG%d`, `INTER%d`. Debug menu: hold **C + A + I** |

Running EMPIRE.EXE in DOSBox without GO.EXE (the copy protection is four interrupt-vector bytes GO writes and
EMPIRE checks), the launch quirks and the 2026-10-04 DOSBox check: [game_rules.md §12](docs/game_rules.md).

Planets (from each world's startup script): **1** = arrival compound on Ether, **2** = the city of **Tiph-Ether**,
**4** = the open surface of Ether (Malkout territory). Teleport scripts run the order **1 → 4 → 2 → 4**; on the second
visit to planet 4 the way to the Malkout opens, and using the Psycho on the Malkout ends the game.

Detailed format docs: [format_3dw.md](docs/format_3dw.md) (worlds + behaviour scripts),
[format_monde_dat.md](docs/format_monde_dat.md) (NPCs, items, animals, triggers, event VM),
[dialogue_system.md](docs/dialogue_system.md), [format_2d.md](docs/format_2d.md) (CMP/RXY/LET/ANI/DEC),
[game_rules.md](docs/game_rules.md) (runtime rules).

Language/version suffix on data files: `A`,`C`,`D` = French (identical), `B` = French (different level data),
`E` = German. Saves: `SAVE_%02d.INF`.

## File formats (decoded)

**STK / STL archive** — `u16 count; count × {char name[13]; u32 size; u32 offset; u8 packed}`; data follows.
`packed=1`: `u32 outSize` + LZSS (4096 ring pre-filled with 0x20, write index 4078, flag byte LSB-first,
1 = literal, 0 = `u16` → offset = `lo | (hi&0xF0)<<4`, length = `(hi&0x0F)+3`). `.STL` = same container of `.3D` models.

**.3D model** — little-endian int16.
```
hdr[10]: -1, 3, nVerts, nFaces, nGroups, w5, w6, w7, w8, flags(0x8000|0x40…)
nVerts × {x,y,z}           (Y points down)
nFaces × 12 bytes: u16 n (2 = line, 3-4 = polygon); u8 idx[4]; u8 scratch[4]; u8 flag(1); u8 color (EGA 0-15)
nGroups × {u16 firstFace, u16 lastFace, u16 refVertex…, -1}   depth-sort buckets (painter's algorithm)
```
The loader (`2CB1:0103..01AD`) copies the header into the model: nVerts → `+0x00`, nFaces → `+0x06`, nGroups → `+0x0C`,
**w5 → `+0x12`**, w6 → `+0x18`, **w7 → `+0x14`**, w8 → `+0x16`, flags OR'd into the instance flags.
* **w5 = the model "radius"**, a per-model value set by the designer (not the computed geometric size; PLATER,
  PLATEF and OBELISQU have 1, HOME2 has 20). It is used by view culling (`2877:02DB`, added to the view range),
  the proximity action 97 (|dx| and |dz| < w5 + 50, `1B7D:1DB4..1E04`), the tool/touch reach
  (|d| − w5/2 < 75 per axis, strict, `07A4:1EFC..2053`) and the door crush test (|dx| − 20 < w5/2 and the same on z, `2243:1D43..1D85`).
* **w7 = per-model draw-distance limit (LOD)**: with "Less View" (the HUD detail toggle `[0x127D]` = 0) a model is
  drawn only when it is closer than w7 (`2877:02CD..02D4`, `031D`); with "More View" the limit is ignored.
* **w6 (`+0x18`) and w8 (`+0x16`) are loaded but never read** by EMPIRE.EXE. A scan of every `es:[bx/si/di + 0x16]`
  and `+ 0x18` access finds only other structures (the MONDE params block, actor records in `2A8E`, the world
  record in `2953`, the savegame code in `0C0D`, dialogue `17E4`); the only model access is a write: the
  composite animal model built at run time gets w6 = 30 (with w5 = 30, w7 = 300; `03A5:3E80..3EAF`). The
  values look like leftovers of the authoring tool: w6 is 100 in 171 of the 188 models (else 500, 999, …),
  and w8, when w7 is a distance, is larger than w7 in 134 of 136 models (150/200, 400/800, …), so it was
  probably a second, farther LOD distance that this engine version does not use (guess). w8 is −1 when w7 is
  −1 (37 models) and 12345 in 15 models. The remake can ignore both.

**.SND** — `u16 0; u16be length; u16be sampleRate (3500-5500 Hz)`; signed 8-bit mono PCM.

**.MDY + .TBR** — Coktel AdLib music (TBR = named OPL instruments: frhorn1, strnlong, piano1, trumpet1, bdrum1…).
Same format as ScummVM's gob engine plays. The game has one song (EMPIRE.MDY, 218.6 s, loops). `.MUS` is not music: it is a bank of 9 PC-speaker sound effects (stand-ins for the samples when there is no sound card). Details: [format_music.md](docs/format_music.md). Converted files are in `music/` at the project root.

**.LET** — bitmap font: `u8 w, u8 h, u8 first, u8 last`, then 1 byte per row per glyph.

**.PGM** — CP437 text screens (intro, teleport transitions, ending). **.HLP** — HUD tooltip labels (`NN:label`).

**.DAT dialogue (DLG*)** — binary mood/response tables followed by records
`':' toneCode text('\' = newline, '%s' = player alias) '&' faceAnim` where faceAnim is pairs like `C1c2A4` driving the
talking-head (`FIGUR*.STL` 3D heads, `BOUCHE.3D` mouth, `OEI.3D` eye).

**.RXY / PERFD16.PAL** — literally fragments of the original C source (`={0,0,MASK_0,…};`): sprite rects, masks, palettes.

**PERFD256.BIN/.PAL** — raw 320×200 8-bit screen + 768-byte 6-bit VGA palette (cockpit/briefing image).

## Still to decode (needs disassembly of `exe/*.bin`)

- `.CMP` 2D images (HUD, portraits, intro frames, fonts) — custom RLE, referenced as `.LBM` by `.ANI/.DEC`
- `.3DW` world files — object instances: `u16 modelId, u16 ?, …, 3×3 int16 matrix (0x4000 = 1.0)`, 45-byte records
- `MONDE*.DAT` — per-planet NPC / item / trigger tables (numeric)
- first part of `DLG*.DAT` — mood transition tables → how NPC attitude changes
- game rules: combat, armour/oxygen/heat/energy meters, trading, AI states (Paral/Imob/Coll/Attak/View/Turn), animal parts ("Steak")

## Storyline (summary)

Year 11590. **Ether**, a small mining world on the edge of the Galactic Empire, has been in civil war for three
years. The adventurer **Voltar** seized power with his faction, the **Scarlets** (Écarlates, "red soldiers"),
declared secession, closed the planet (embargo) and hunts Imperial loyalists, blaming the war on "foreigners".
The **Greens** (Verts) wanted to stay in the Empire and are allied with the non-humans; the **Teknos**, the
**Merchants** and the **Extraterrestrials** remain loyal and will help you if you make yourself known.

The imperial agency **SERSEC** sends you undercover as an interplanetary journalist for the *Cosmopolis*,
alias **Marcel Fastoche**, to find the cause of the war and of the madness gripping the population.

1. **Planet 1: arrival compound.** You teleport in for "security reasons" and must find the **badge**
   to reach Tiph-Ether. Foreign journalists must report to customs in the **North building**, where weapons are
   confiscated (the customs officer's search hands you a Badge). A merchant to the north-west has the exit badge;
   a **map card** is in the blue building; the officer gives a **laser-link card** to activate and touch to a
   **generator**. Stay out of the animal enclosure to the south. Houses allow bartering.
2. **Planet 4 (first visit): the surface of Ether.** Open alien landscape; the Malkout area stays closed.
3. **Planet 2: Tiph-Ether city.** Green vs Scarlet territory, green lasers trigger traps, gas-trapped houses,
   turrets, red plates; NPCs ask whose side you're on. A merchant reveals the Malkouts have been behaving
   strangely and gives you the **Psycho** device, which calms anyone it's used on.
4. **Planet 4 (second visit).** After two teleports the way to the Malkout opens.
5. **Ending**: using the Psycho on the **Malkout** makes contact: a single hive-mind spread across countless bodies of
   every form of life on the planet. Colonists had been butchering its "animals" (its own bodies) and shipping
   them off-world frozen. The Malkout has been playing on human fear and loneliness to turn the factions
   against each other: it provoked the war. You argue for ending the war and for humans and Malkouts
   living together under Imperial law. The Malkout doesn't quite believe you, but agrees: go home and send one
   of your leaders, and it will end the war.

Gameplay (from HUD labels and strings): first-person 3D exploration with a talking-head communication
window, radar (zoom/modes), compass, armour inventory/activation/level, weapon and object inventories
(store/eject), rest, dialogue, and survival meters for **heat**, **oxygen** and **energy**. Weapons/items in
`MORE.STK` and `DATA.STL`: laser pistols, freeze gun (`PISTOFRO`/`FROID`), flamethrower, gas and needle
launchers, grenades, missiles, mines, stun (`ETOURDIS`), medi-kits, oxygen, ammo, keys, badge, map card.
Hunting animals yields "steak" (meat item).
