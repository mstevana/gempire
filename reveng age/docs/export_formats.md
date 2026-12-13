# AGE export (`reveng age/export/`): layout, schemas and differences from the GE exports

The export is the staging data for AGE in the combined remake (step 3 of comparison_ge_age.md §5.7). It is built
from `extracted/`, `../original age/` and `exe/EMPIRE.bin`, which are only read. The export steps write nothing into
`remake/`; the separate step `python tools/install_age_data.py` (or `export_age.py install`) copies the export into
`remake/games/age/data/`, where the remake reads it (2026-10-03).

```
python tools/export_age.py            # all steps (about 40 s); or name steps: models sprites palettes worlds
                                      # levels dialogue rooms images docs sounds music video text previews
python tools/validate_export.py       # round trips + counts; exit code 1 on any failure
```

Tools:

| file | steps |
|---|---|
| `tools/export_age.py` | driver; models, sprites, palettes (day/night), worlds |
| `tools/export_age_levels.py` | levels + ALL.DAT, opcode table, travel graph, story variables, dialogue |
| `tools/export_age_media.py` | 2D rooms, images and font, docs computer, sounds, music, video, texts |
| `tools/export_age_previews.py` | contact sheets in `export/previews/` |
| `tools/validate_export.py` | validation |

They reuse the decoders already in `tools/` (`world3dw_age`, `level_dat`, `dag`, `ims2png`, `age2d`, `imd2png`,
`snd2wav`) and the GE tools by path (`cmp2png`, `ani2png`, `let2png`, `music`).

## Validation result (2026-10-03)

All checks pass:
- **Byte round trips from the exported JSON.** These rebuild the original file exactly:
  - 223 model files (159 polygon files, of which 3 are INTRO duplicates, so 156 unique; 64 sprite models)
  - 17 `.3DW`
  - 14 level DATs and ALL.DAT
  - 75 string files (14 levels + ALL, 5 languages each)
- **Parsed to the last byte:**
  - 17 SND, 35 IMS (LZSS ends exactly at the file end), 36 CMP, all CLT
  - every ANI/DEC, the 5 IMD
  - 5 × 80 DAG records, with every byte accounted for
  - 2 MDY (no leftover bytes, end marker present)
- **Counts:** 96 items, 75 opcodes (each one classified), every trigger offset is an instruction start.

## Folder layout and schemas

| path | content | GE counterpart | differences |
|---|---|---|---|
| `models/NAME.3D`, `NAME.3DB` | raw model files (220: 201 DATA.STL + VOLANT2 + 18 .3DB) and `_data_stl_order.txt` | `remake/data/models/*.3D` raw | version word 5; colour byte = VGA palette index or gradient ramp; groups' 4th word = distance cut-off; w6/w8 = LOD switch; **sprite models** (58 bytes, nVerts = −1). A GE-style loader must branch on `header[2] == -1` |
| `models/models.json` | every model decoded: `header`, `vertices` (Y-down), `faces` {n, idx, idx4, scratch, flag, colour, sidedness, gradient{ramp_base, mode}}, `groups` {first,last,ref_vertex,cutoff}, `lod`, `sprite`{slots[8]{dist,frame}, radius, draw_limit, w26, sheet} | none (GE parses the raw file) | new convenience file; re-encodes byte-exact |
| `sprites/sprites.json`, `sprites/<MODEL>/<slot>_f<frame>.png`, `sprites/sheets/*.png` | per sprite model: sheet, palette, the 8 distance slots with frame rect and PNG; base sheets 1MOND/1MOND1/1MOND2 and the 30 band sheets (1H*, 1B*, 1MOND2B/C) | none | new. See "Sprite bands" below |
| `palettes/palettes.json` | all 34 CLT (rgb8 + raw hex) | `remake/scripts/palette.gd` (EGA, fixed) | per-level VGA palettes |
| `palettes/daynight.json`, `daynight_planet<p>.png` | the clock, the night weight per clock value, the DAC formulas, the 0x70 ramp and the 0xE0..0xFF blend per planet and weight | none | new (see §Day/night) |
| `worlds/<NAME>.json` (17) | GE `world3dw.py` schema: `version, scripts[{id,bind,code[{op,name,a,b,c,d,pad}]}], header{view_range,w2A..w34,colour_38,colour_36,w3A,w3C}, models, objects[...], boxes, editor_path, zones, section7, polylines` | `data/worlds/MONDE<n>.json` | `version` 15; instructions have a `pad` byte; zones have `extra_word` (GE `extra_byte`); `polylines` are used (road outlines); **new** `segments`, `sequences`, `keyframes`, `trailing_bytes`, `player_start`, `palette`, `sprite_sheets`, `_sprite_models`, `objects[].item_model` (NULOS placeholders of global items), `_raw` (name slots, editor path, for the round trip). Behaviour op names follow the AGE table (0x0D hide_self, 0x0E show_self; the same as `remake/scripts/world/actor_system.gd` and, since 2026-10-03, `reveng ge/tools/world3dw.py`, which had the two names swapped) |
| `worlds/obj_catalogue.json` | OBJ.3DW: object id/index → model (item models) | none | new |
| `levels/<M?_??>.json` (14) | GE `MONDE<n><v>_entities.json` field names where shared: `triggers[{index,key,event,event_code,param,script_offset,param_meaning,key_meaning,script[]}]`, `script_bytes`, `script_code_hex`, `entities[]` (NPCs), `params`, `sounds`, `messages` | `data/worlds/MONDE<n><v>_entities.json` | `messages` is a dict **per language** {A,B,C,D,E} (GE: one list per file); triggers have `w2`/`w4` (reload/counter/filter); entities are the 38-byte AGE NPCs (`mode`/`attitude`, `held_item`, `names` per language); `creature_species` replaces the animal tables E/F/G; no damage matrix, no items, no detector table H; **new** `kind` (3d/2d), `view_height_2d`, `segment_repeaters`, `disassembly[]`, `extern_calls[]`, raw fields for the round trip |
| `levels/ALL.json` | global item table (96 × 22 bytes, named fields, `model` resolved through OBJ.3DW), id ranges (radar colours), global sounds, `messages` per language | GE `items` inside each MONDE entities file | items are global (home level/object + current level) |
| `levels/opcodes.json`, `docs/opcodes_age.md` | 75 opcodes: mnemonic, operands, handler, status, semantics, uses; EXTERN subs; events; action codes | GE `pgm_disasm.py` table | 75 vs 39 ops |
| `levels/<M?_??>_script.txt` | readable listing (English strings) | `MONDE*_script` listings | – |
| `levels/travel_graph.json/.dot`, `story_vars.json`, `say_refs.json` | every EXTERN 4/5 with the trigger path that reaches it and its IF guards; every global-variable write/test; every SAY | none | new |
| `dialogue/DIALOG{A..E}.json` | DAG records (speaker, display lines), with `referenced_by` from the real disassembly (level, pc, radius, trigger) | `data/dialogue/DLG<n><v>.json` | a different system: monologue lines queued by `SAY`, no moods or heads |
| `rooms/<level>.json`, `rooms/2S<p>_<nn>.png`, `rooms/sheets/`, `rooms/anim/` | 9 2D levels: backdrop + CLT, viewport (1S…RXY), hotspots (ZONE_…RXY; key −(1000+i); trigger indices), ANI layers (pieces per frame with absolute x/y; one strip PNG per layer) | none | new |
| `images/<ARCH>/*.png`, `images/images.json` | all 71 IMS/CMP sheets with their palette, RXY rects; all 40 RXY files | `data/images/` | – |
| `fonts/EMPIRE8.LET/.png/.json` | 6×8 font (raw + sheet) | `data/classic/EMPIREB.LET` | – |
| `docs_computer/pages_{A..E}.json`, `screens.json`, `anim/` | menus, sections (FORMEC, weapons, planets), dashboard help (with HELP.RXY rect index), DEC/ANI scenes | none | new |
| `sounds/NAME.wav` (9 in-game), `sounds/intro/*.wav` (8), `sounds.json` | 8-bit mono WAV, original rate | `data/sounds/NAME.wav` | header byte 0 = 0x88 (volume), 24-bit length |
| `music/EMPIRE2/AGE .wav/.mid/.MDY/.TBR`, `music.json` | OPL2 renders via GE `music.py` | `data/music/EMPIRE.wav` | intro only: there is no in-game music |
| `video/<NAME>/NNN.png`, `video.json` | all 770 IMD frames (DIO 80, DISK 80, CLA 270, PUCE 230, TOM 110) | none | new |
| `text/strings_<lang>.json`, `intro_menu.json`, `ALL.ASK(.txt)` | all level + global strings per language | `data/text/` | – |
| `previews/models_sheet.png`, `sprites_sheet.png`, `rooms_sheet.png`, `worlds/*_map.png` | quick looks | – | – |

Copyright: the export contains game text and art (as GE's `remake/data/` does). It is personal-use staging data.

## Sprite bands (new finding)

- The world sprite sheet (`1MOND`, `1MOND1` or `1MOND2`, 320×200, CMP) holds the scenery frames and small distant
  figures. The near frames of creatures and NPCs are **not** in it.
- Op `PICTURE` (0x3B, `1631:275E`) loads a picture named by a level string. It copies the picture's rows
  0..h−1 into rows y..y+h−1 of the sheet surface `world+0x5E` (`2524:088F`).
- The scripts use it with the 66-row `1H*`/`1B*` sheets at y = 69/135 (1MOND, 1MOND1) or 68/134 (1MOND2). So H and B
  name the upper and lower creature band, not "head" or "body". Whole sheets are also loaded (`1MOND1` at y 0 h 200
  in M1_01; `1MOND2B/C` at y 0 h 67 in M4_00).
- Each band is reloaded when the player changes district (re-entry codes 100..110 in M1_00 and M2_00).
- A sprite model's band frames show whatever sheet was loaded last. `sprites.json` composes each model with the
  sheet named like it (`band_sheet`).
- The earlier docs read PICTURE as "HUD side panels"; that is corrected here.
- RXY count field: `1MOND.RXY` says 54 rects but holds 69, and `1MOND1.RXY` says 60 but holds 86. Sprite models
  use frames beyond the count (CACTUS 81, POTO3 85), so the rects are read by file size.

## Day/night (corrected)

`1DEE:0BDD` computes a weight w from the clock t = `[0x96F]`:
- w = 0 for 17..163 (day)
- w rises 0→32 over 164..196 (dusk)
- w = 32 for 197..343 (night)
- w falls 32→0 over 344..16 (dawn)

The DAC is then written as follows:
- **0xE0..0xFF:** `(NUIT·w >> 5) + (JOUR·(32−w) >> 5)`. NUIT is the buffer at `0x32FE` and JOUR the one at
  `0x2AF2`. format_3d.md had dawn and dusk swapped.
- **0x70..0x7F:** a ramp that goes from warm to violet.
- **Entries 4..14:** the saved colours × (64−w)/64; the saved colours of a 3D level are EMPIRE.EXE's
  per-planet table (format_3d.md, 2026-10-04), not the CLT's first 16 entries (`palettes.json` has the CLT's).
- **Flash overrides:** PALETTE 21/22 override 0xE0..0xEF and 0xF0..0xFF.

A new game starts at t = 90, in full daylight. One step of the clock is about 1.44 s, so a day lasts about
8.6 minutes.
