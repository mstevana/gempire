# Advanced Galactic Empire (Coktel Vision / Tomahawk, 1991): reverse-engineering notes

The program calls itself "Galactic Empire II". Credits: "(P) M.D.O. (p) Mathieu (C) C.V.S 1991". It was programmed by
Mathieu Marciacq, like GE, and built with **Borland C++ 1991**; GE used Turbo C++ 1990. EMPIRE.EXE and DEMO.EXE are
packed with **LZEXE 0.91** (`LZ91`); GE used 0.90. INTRO.EXE is not packed.

The original files are in `../original age/` and are untouched; everything here is derived from them. This folder
mirrors `../reveng ge/`: the GE tools are reused by path, and new tools are only added where AGE needs them. The
comparison with GE and the plan for a combined app are in
[docs/comparison_ge_age.md](docs/comparison_ge_age.md).

## Layout

| Path | What |
|---|---|
| `exe/` | `EMPIRE.EXE` / `DEMO.EXE`, unpacked with `../reveng ge/tools/unlzexe.exe` (LZ91 works), and `INTRO.EXE` copied as is; each has a `.bin` flat load image |
| `asm/` | `*.rd.asm` (recursive descent, `../reveng ge/tools/rd16.py`) and `*.asm` (linear, `disasm16.py`). Also: `strings_*_ds.txt` (data-segment strings, offsets relative to DS); `overlap_*.txt` (shared code per segment); `match_GE_to_AGE.tsv` (GE→AGE function matches) |
| `extracted/{EMPIRE,WORLD,DOCS,INTRO}/` | STK members, extracted with `../reveng ge/tools/stk.exe` (unchanged format, `_index.txt`); `extracted/models/DATA/` = the 201 models of `DATA.STL` |
| `assets/models/` | 156 OBJ models + `vga.mtl`, `_models.txt`, `_reuse.txt` (comparison with every GE model); `assets/models_sheet.png` |
| `assets/worlds/` | 17 `.3DW` decodes (JSON) + top-down maps |
| `assets/levels/` | `ALL.json`, `M<p>_<nn>.json` (all tables, triggers, disassembled scripts), `*_script.txt` |
| `assets/dialogue/` | `DIALOG{A..E}.json/.txt` |
| `assets/images/` | IMS/CMP/ANI/DEC renders (`INTRO`, `WORLD`, `DOCS`, `EMPIRE`, `sprites/`, `scenes/`, `fonts/`), `palettes.txt` |
| `assets/sounds/`, `assets/music/`, `assets/video/` | 17 WAVs; MIDI/WAV for the two songs; IMD frames, sheets and GIFs |
| `assets/text/{en,fr,it,es,de,all}/` | docs-computer texts, intro texts and level strings as UTF-8 |
| `tools/` | AGE-only tools (below) |
| `export/` | **staging export for the remake** (GE-compatible JSON + raw files + PNG/WAV), built by `tools/export_age.py`, checked by `tools/validate_export.py`; see [docs/export_formats.md](docs/export_formats.md) |
| `docs/` | format and rule documents (below) |

### Tools (new; run with the project's Python)

| Tool | Does |
|---|---|
| `funcmatch.py`, `shingles.py` | code comparison of two rd16 listings: function matching, and per-segment shared 10-instruction windows |
| `model3d_age.py`, `model_reuse.py` | AGE `.3D` (v5, VGA colours, gradient faces, sprite models) → OBJ; reuse table against GE |
| `world3dw_age.py` | AGE `.3DW` (v15) → JSON + map |
| `level_dat.py` | `M<p>_<nn>.DAT`, `ALL.DAT` and their language files → JSON + script listing (`--lang A..E`) |
| `dag.py` | `DIALOG<L>.DAG` → JSON/text |
| `ims2png.py`, `age2d.py` | IMS/CLT → PNG; CMP/RXY/ANI/DEC rendering of sprites, scenes and docs screens with the right palettes |
| `snd2wav.py`, `age_music.py`, `imd2png.py`, `text2utf8.py` | sounds (new volume/24-bit length header), MDY/TBR, IMD video, texts |
| `export_age.py` (+ `export_age_levels.py`, `export_age_media.py`, `export_age_previews.py`) | the full export into `export/`: models, sprite frames, palettes and day/night tables, worlds, levels, opcode table, travel graph, dialogue, 2D rooms, images, docs computer, sounds, music, video frames, texts, previews |
| `validate_export.py` | byte round trips (models, worlds, level DATs, ALL.DAT, string files) and parse/count checks; all pass |
| `install_age_data.py` | copies the export into `../remake/games/age/data/` (also `export_age.py install`) |

These GE tools work on AGE files unchanged: `stk.exe`, `unlzexe.exe`, `rd16.py`, `disasm16.py`, `lift16.py`,
`cmp2png.py` (the decoder), `ani2png.py` (the parser), `let2png.py`, `music.py` (the parser), and `convert.exe`
for `.SND` only.

These do not: `monde_dat.py` and `pgm_disasm.py` (different level format), `world3dw.py` (v15 worlds),
`dialogue.py` (DAG), and `convert.exe` for models (it crashes on sprite models and uses EGA colours).

### Docs

- [format_level_dat.md](docs/format_level_dat.md): level files, ALL.DAT, the trigger table, the 75-opcode event
  VM, the level list and story order, and the save format.
- [format_3d.md](docs/format_3d.md): `.3D` v5 (gradient faces, LOD, sprite models), `.3DB`, `.3DW` v15, day/night
  palettes, the renderer and the scrolling collision grid.
- [format_2d_av.md](docs/format_2d_av.md): IMS/CLT and the 1→2 name swap, CMP/RXY/ANI/DEC, the font, SND,
  MDY/TBR, IMD video, the INTRO/DEMO flow, DOCS.STK.
- [gameplay_ge_age.md](docs/gameplay_ge_age.md): flow, stats, combat, AI, 2D scenes, selector/inventory, radar,
  docs computer, day/night, debug. Each subsystem is compared with GE.
- [dialogue_age.md](docs/dialogue_age.md): the DAG format and the monologue engine.
- [comparison_ge_age.md](docs/comparison_ge_age.md): **the GE ↔ AGE comparison and the combined-app plan**.
- [export_formats.md](docs/export_formats.md): the `export/` layout, schemas and differences from the GE exports;
  sprite bands; corrected day/night phases.
- [opcodes_age.md](docs/opcodes_age.md): all 75 VM opcodes and the 12 EXTERN subs (corrected), with handlers and status.
- [player_travel_story.md](docs/player_travel_story.md): the player's FORMEC (VEHIC01 model, eye height, speed,
  controls), the travel graph, the story order, win and death.

## Inventory of `original age/`

| File | Size | What |
|---|---|---|
| `GO.BAT` | 17 | runs `intro %1..%4` |
| `INTRO.EXE` | 141 998 | launcher + intro + copy protection. It does the jobs of GE's GO.EXE and PRESENT.EXE: hardware questions (`ALL.ASK`), language menu, Tomahawk logo video, title scenes, colour-grid check (`GRILLE4/6`, same scheme as GE), then the docs tour (`DOC`) or the game. A low-memory run is the "limited version" (`CUT`). It then runs EMPIRE or DEMO |
| `EMPIRE.EXE` | 117 462 | the game. **VGA 320×200×256 only.** There is one build, not GE's three video builds |
| `DEMO.EXE` | 121 723 | EMPIRE plus an input record/replay layer (96 % of its code is shared with EMPIRE). It replays `REC_00..04.REC` (REC_02 is not shipped and is skipped), then runs `INTRO AGAIN`: the attract loop |
| `ALL.ASK` | 2 804 | launcher questions (graphics, mouse, sound card: none / speaker / InterSound MDO / AdLib / Sound Blaster / Pro Audio) |
| `EMPIRE.STK` | 12 520 | cockpit images (`2OM`, `2OMPTEUR`, `2OMODO`, `2PLANET.CLT`), the `EMPIRE8.LET` font |
| `WORLD.STK` | 551 650 | all levels (`M<p>_<nn>.DAT/.3DW` + language files), `ALL*.DAT`, `OBJ.3DW`, `DATA.STL` (201 models), `.3DB` stand-ins, world sprite sheets (`1MOND*`, `1H*`/`1B*` `.CMP`), 2D room backdrops (`2S*_*.IMS`) with hotspots (`ZONE_*.RXY`) and animations (`BMP_*.ANI`), day/night palettes, 9 in-game sounds |
| `DOCS.STK` | 125 094 | the in-game documentation computer: suit, weapons, maps, system, HUD help; 5 languages (`.TX?`, `.MN?`) |
| `INTRO.STK` | 391 225 | intro screens, intro 3D models + `M0_00.3DW`, songs `EMPIRE2.MDY` and `AGE.MDY`, intro sounds, `GRILLE*`, `INTRO.ST?` |
| `DIALOGA..E.DAG` | ~11–12.5 K | NPC lines, one file per language (80 records) |
| `CLA/DIO/DISK/PUCE/TOM.IMD` | 165–556 K | Tomahawk logo video. This is a custom delta format, **not** the Gob/ScummVM IMD format |
| `SAVED.GAM` | 22 000 | the per-level cache save. The shipped file is a developer leftover (level 2/0) and is ignored |
| `REC_0x.REC` | | demo input recordings |

**Languages:** A = English, B = French, C = Italian, D = Spanish, E = German (table "BEADC" indexed by
`LG_GB/FR/DE/IT/SP`). All five ship complete. GE's letters meant something else: A/C/D French, B French with
different level data, E German.

## Program structure

| EXE | Role |
|---|---|
| `GO.BAT` → `INTRO.EXE` | setup, language, intro, protection, then `EMPIRE.EXE [DOC|CUT|…]` or `DEMO.EXE` |
| `EMPIRE.EXE` | the game. Start level M3_00 (arrival); levels switch inside one run via script `EXTERN 4/5`; death goes to M9_00 |

**The player is in a FORMEC, as in GE** (user-confirmed, 2026-10-03). Its world model is **VEHIC01.3D**: the id-1
"Moi" object of every level, hidden in first person and shown in the F3 outside view. The camera sits at its
origin, 15 units above the ground (fixed hover height). The maximum speed is 12 units per 70 ms tick; mouse X steers
and mouse Y is the throttle; keypad +/− go full speed; arrows turn and pitch; Ctrl+arrows strafe. Details:
[docs/player_travel_story.md](docs/player_travel_story.md).

**Win:** in M2_00, enter zone 117, switch the Gravitik bomb on and put it down; this leads to M2_01 (the ending).
**Death:** survival 0 leads to M9_00.
| `DEMO.EXE` | replays recorded input, then returns to INTRO |

The debug menu is unlocked with **C + A + I**, as in GE. It offers: Illimited life / Collision Map / Display Vars /
No Collision / Info Mode. There are new command-line switches, `W<p><nn>` (start level), `DOC`, `CUT`, `DB`, `RAM`
and others; see gameplay_ge_age.md §9.

## Levels (14, `M<area>_<nn>`; 6 in 3D, 8 in 2D)

The "planet" digit is an area number. 3D levels:
- M1_00: capital city
- M1_01: prison block
- M4_00: desert/island
- M4_01: robot complex
- M2_00: the general's fortress area

2D rooms (a backdrop with hotspots and animations):
- M3_00: arrival / game start
- M6_00: bar
- M6_01: Tekno district
- M6_02: governor's palace
- M6_03: interrogation
- M6_04: church
- M5_00: transport ship / route choice
- M2_01: ending
- M9_00: death screen

Other files:
- `M0_00.3DW`: the intro scene.
- `M2_09.3DW`: a stand-alone transition scene.

Inferred order: arrival → city (bar, palace, Tekno district, church; prison and interrogation in some branches)
→ ship → desert hermit → robot complex (the anti-robot device) → back to the city for the bomb → ship →
fortress → ending. Full table: format_level_dat.md §7. The travel graph built from every EXTERN 4/5 (with
trigger paths and guards) and the story variables: docs/player_travel_story.md, `export/levels/travel_graph.json`.

## Storyline (paraphrased, from level strings)

The agent arrives at the capital of a planet ruled by a governor and finds that a friend and contact has
vanished. The factions each want something:
- Bar patrons and the Teknos: the Teknos will trade a bomb for an anti-robot disruptor (DARC).
- The Rachnou priests: they ask the agent to free an imprisoned priest and to find a hermit in the desert.

The route goes through the desert and a robot complex to obtain the device, then back for the bomb, and finally to a
general's fortress for the ending. The sequel uses GE's universe (the Teknos, the Galactic Empire, the FORMEC suit).
The setting, the characters and every level are new.
