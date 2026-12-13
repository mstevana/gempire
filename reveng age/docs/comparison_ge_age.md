# Galactic Empire (GE, 1990) vs Advanced Galactic Empire (AGE, 1991): comparison and combined-app plan

Sources: the four AGE docs in this folder, `../asm/overlap_GE_in_AGE.txt` (shared 10-instruction code windows
per GE segment), `../asm/match_GE_to_AGE.tsv` (function matches), `../asm/strings_*_ds.txt`, and
`../../reveng ge/` plus `../../remake/README.md` for the GE side. Addresses: GE = `reveng ge/asm/EMPIRE.rd.asm`,
AGE = `reveng age/asm/EMPIRE.rd.asm`.

## 1. Headline

**AGE is the same engine family as GE, with mostly rewritten gameplay. It is not a data pack for GE's engine.**

**Same toolchain and authors.** One programmer, the same C library layer and the same 3D core. The compiler moved from
Turbo C++ 1990 to Borland C++ 1991.

**Code overlap.**
- 45 % of GE EMPIRE.EXE's instructions occur in AGE in identical 10-instruction windows, and 47 % of AGE's in GE.
- At the function level only 22 % of GE's instructions sit in matched functions (exact 96, fuzzy 152 of 665).
- The shared part is the runtime, the 3D maths, rotation, polygon fill, model/world loading, the timer, mouse,
  files and the event-VM core.
- The gameplay segments are rewritten:
  - animals: 11 % shared
  - save: 20 %
  - projectiles/AI: 23 %
  - dialogue: 32 %, generic code only

**Data formats are extended versions of GE's, never a clean break.**
- These are unchanged: STK/STL archives with LZSS, `.CMP` RLE, RXY, ANI/DEC, LET, MDY/TBR, and `.SND` (except one header byte).
- These are extended: `.3D` (v5), `.3DW` (v15), and the event VM (opcodes 0x02–0x26 kept, 0x27–0x4A new).
- These are replaced: the level DAT layout, dialogue, saves, images (IMS/CLT 256 colours) and video.

**Content is almost all new.**
- Models: 0 of 201 are byte-identical to GE. 20 have GE names with rebuilt geometry, and 64 are new sprite models.
- Sounds: none are identical. 4 are GE samples, re-quantised or re-sampled.
- Music: new.
- World: new planet, story, characters and levels (14 levels, of which 8 are 2D rooms).

**Gameplay is a different design on the same chassis.**
- There is no dialogue tree with moods and no talking heads. NPCs speak one-line "SAY" monologues.
- There is no damage matrix and no armour. A stasis screen splits shield and weapon power.
- There are no 3-part animals. Sprite creatures with a species table replace them.
- New: one item selector instead of hands, point-and-click 2D rooms, a day/night clock, a documentation computer,
  a missile-camera mode, global items/variables across levels, and VGA-only 256 colours.

## 2. Subsystem table

Legend: **S** = shared (same code or format), **C** = changed (same structure, different details), **N** = new or
replaced, **R** = removed.

| Subsystem | GE | AGE | Verdict | Evidence |
|---|---|---|---|---|
| Toolchain / packing | Turbo C++ 1990, LZEXE 0.90, large model | Borland C++ 1991, LZEXE 0.91 | S (C runtime) | strings DS:0004; `0000` segment 75 % shared |
| Program split | GO.EXE launcher, PRESENT.EXE intro, EMPIRE/EMP2/EMP3 = VGA/EGA/CGA builds | INTRO.EXE (launcher + intro + protection), EMPIRE (VGA only), DEMO (replay) | C | INTRO 78 % shared with AGE EMPIRE (`asm/overlap_INTRO_in_GO.txt`: 37 % with GO); DEMO 96 % = EMPIRE |
| Archives | STK/STL, LZSS | identical format | S | `stk.exe` unchanged |
| Main loop / tick | 70 ms tick, adaptive view range (`1B7D:060C`) | same tick and view range (`14D0:0295`) | C | gameplay_ge_age §1.2 |
| 3D maths, rotation, projection | `2F39`, `2D0F`, `1B4D` | `3316`, `324A` | S | 97 % / 88 % shared windows |
| Model format `.3D` | v3, EGA colour 0–15, w6/w8 unused | v5 (loader accepts ≥3), VGA palette indices, gradient faces 0xD0–DF, per-group cut-off, w6/w8 = LOD switch, **sprite models** (nVerts −1, 8 distance frames from CMP sheets) | C + N | `31D2:0001`, `2B22:0AC5/0D97`, `350F:04DF`, `2B22:06E1` |
| Polygon fill | `2DAF` | `350F`, plus gradient fills | C | 71 % shared |
| Culling / painter sort | `2877`, view list 256, "Turbo Fog" | `2CAA`, list 64, rebuilt only when the camera moves; the far-object interlace ("Turbo Fog") kept with a fixed row parity and no options | C | 45 % shared |
| World `.3DW` | v10: object records 45/19/21/21 (+0x2D node), box list, scripts | v15: same object records, 16-byte script instructions (count), 20-byte zones, road polygons, 2D wall segments, sequences + 32-byte keyframes (camera/object paths, op 0x2B) | C + N | loader `2D24:00FF` (GE `2953:00F2`, 74 % shared) |
| Behaviour (actor) scripts | 35 ops (`2243`/`2A8E`) | 38 ops: 0x02 and box tests 0x20–0x23 gone, new ones (sequences) | C | `2A8E`→`2ED1` 80 % shared |
| Collision grid | fixed world grid, solid objects rasterised (`1F65`, `1B7D:12F2`) | 256×256-bit window of 8-unit cells that scrolls with the player (`0600:000F/1406`); starts solid, road polygons carve it; wall segments (`1DEE:1E43`) | C | `1F65`→`0600` 53 % shared |
| Day/night | none | 0..359 clock (≈8.6 min day), JOUR/NUIT palette blend of entries 224–255, sun/moon (`1DEE:0BDD/0EE5`) | N | |
| Images | CMP 16 colour + EGA palettes in exe, PERFD256 raw | CMP unchanged (world sprites, grids); **IMS** (LZSS 320×200×8) + **CLT** palettes; "1X…CMP" → "2X….IMS/.CLT" swap in VGA (`2840:0368`) | S + N | format_2d_av |
| Fonts | EMPIREB.LET, EMPIRE8.LET (6×6) | EMPIRE8.LET 6×8 (same format, new font, speaker glyphs) | C | |
| ANI/DEC | intro, decor | same format; used for docs screens and 2D-room animations | S | `ani2png` parses all |
| Video | none | IMD (custom delta, Tomahawk logo) | N | INTRO `0578:0006`, `0422:0002` |
| Sound effects | .SND, 21 samples, sound table per world | same format (byte 0 = volume, 24-bit length), 9 in-game samples, names at the end of the level DAT/ALL | C | snd2wav |
| Music | EMPIRE.MDY in game | EMPIRE2/AGE.MDY **intro only**; no MDY player in EMPIRE.EXE | C | format_2d_av "Music" |
| Sound devices | NOSOUND/SOUND/SCARD + PC speaker bank `.MUS` | + ADLIB, BLASTER, MEDIA | C | DS strings |
| Level data | `MONDE<n><v>.DAT`: matrix + tables + script + strings; the file image *is* the state | `M<p>_<nn>.DAT` (numbers) + `M..<L>.DAT` (strings) + global `ALL.DAT`/`ALL_<L>`; parsed into runtime tables | N (layout), C (concepts) | `1631:0000`, `116C:1201` |
| Event VM | 39 ops (`0E4F:050E`), 6-byte triggers, 7 events | 75 ops (`1631:0BBA`): 0x02–0x26 same numbering/operands; REDRAW gone; SPECIAL → EXTERN (12 subs); new 0x27–0x4A (palette, 2D overlays/hotspots, SAY queue, AFTER timers, globals, re-entry codes, confiscation, riding). 10-byte triggers (reload/counter), new EV/AT/ES/EP events | C + N | `0E4F`→`1631` 60 % shared |
| Key conventions | −n object index, −999 world, 12345 player, 88 any NPC, 999 any animal | same | S | format_level_dat §1 |
| Items | per-world 14-byte table + 60 spares; carry-over copies records | **global** 96 × 22-byte table (home/current level) | N | ALL.DAT |
| Hands / inventory | tool, weapon, armour hands; text list | one selector + two preselected slots; 20-slot grid of 3D views | C | `07B9:0096`, gameplay §7.2 |
| Stats | shield, temperature, oxygen, life, fatigue, charge; rest | heat 0..20, oxygen 0..39, survival 0..215, combat dose 0..79, screen 0..19; no fatigue or rest | C | `0A2D:0008` |
| Combat / damage | damage matrix 8×14 per world × amount; armour | `max(0, amount × (power − protection))` (`2011:105A`); stasis screen trades protection against weapon power (19 − screen) | N | gameplay §4 |
| Player fire | hit-scan (`102F:1220`) | hit-scan, same beam/grenade geometry (`1A7E:2305`) | S/C | |
| Projectiles | list of 20, NPC shots (`1585:113D`) | list of 10, thrown items only (`2011:0978`) | C | |
| Mines / bumps | `1585:249E` | same rules (`2011:1859`) | S | |
| Weapons | lasers, freeze, flame, gas, needle, grenade, missile, mine, stun, Traceur, Psycho | lasers A–E + flight laser, stun (9), gas (3), fusion (5), **spherogel** (1), grenade (7), mine (8); GE type numbers kept | C | DOCS ARME texts, gameplay §4.3 |
| NPC AI | patrol/take-over/aggression and fear, A/P moods, projectile shots (`1585:0042`), 46-byte records | Beings (models 31–60): heading-search chase; attitude 0 hostile / 1 friendly moving / 2 static; hit-scan after a 10-tick wind-up; 38-byte records (`2011:0000`) | N | |
| Animals | 3-part animals, races, zone spawns, eggs, steaks (`03A5`) | **removed**; creatures (models 2–30) with a 32-species table, chase + contact attack (`055F:0007`) | R + N | 11 % shared |
| Dialogue | DLG per planet: moods, tone codes, `*NN` commands, trades and threats, 3D talking heads (`17E4`) | **replaced**: `DIALOG<L>.DAG` (80 text records), F6 on a Being → A(being, 0x4D) → script `SAY id, radius` queue; lines in the HUD strip; no portraits, no moods | N | `0306`, `1631:23DC`, `0FA4:1021` |
| Radar / detectors | north-up 48×32 panel, model-edge shapes, detector table per world (`2243:02BF`) | heading-up dots, coloured by up to 15 model-id ranges from ALL.DAT; detector tables gone | C | `1DEE:0000` |
| Cockpit / HUD | EGA/VGA cockpit (PERFD), HLP tooltips, talking-head window | VGA cockpit `2OM.IMS`, odometer `2OMODO`, `2OMPTEUR`, HUD help in the docs computer (TABLEAU + HELP.RXY), screen buttons F7/F8, F2 missile camera, F3 outside view | N (art), C (role) | gameplay §7.3 |
| 2D rooms | none | backdrop `2S<p>_<nn>.IMS` + `ZONE_*.RXY` hotspots (event 1000+i) + `BMP_*.ANI`; the 3D world can draw over them (`0357`) | N | |
| Docs computer | none | DOCS.STK: suit modules, weapons, maps (planet/galaxy/system/city), HUD help (`0C52`) | N | |
| Level travel | teleport `SPECIAL 0` + badge; INTER briefings; 3 worlds 1→4→2→4 | EXTERN 4 (cache level, jump) / 5 (jump); per-level cache `SAVED.GAM`; re-entry codes (actions 89/88) | N | |
| Saves | `SAVE_%02d.INF` = MONDE image + state (`0C0D`) | fixed 22000-byte stream, version 9, 1234 markers, global items/vars, `EMPIRE_%d.SAV` → `EMPIRE.TRS` (`116C:2951/0991`) | N | 20 % shared |
| Story screens | PRESENT crawl, INTER%d briefings, FINAL over DIA2 | intro scenes in INTRO.EXE (3D ship over images), 2D-room arrival M3_00, ending room M2_01, death room M9_00 | N | |
| Languages | French + German playable (B/E) | 5 complete: A en, B fr, C it, D es, E de | C | "BEADC" |
| Copy protection | colour grid | same scheme and `GRILLE*` art | S | GRILLE RXY byte-identical |
| Debug | C+A+I; life / all objects / view collision / no collision / info | C+A+I; life / collision map / display vars / no collision / info; Alt shots, time change; `W<p><nn>` start switch | C | |

## 3. How much of the remake engine can be shared

Measured on `remake/scripts` (≈38.5 k lines of GDScript, about half of it art builders). The estimate is by role,
not line by line.

| Remake part (GE) | Lines (approx.) | For AGE | Notes |
|---|---|---|---|
| Archive / data loading pattern, user paths, display, controls, menus, options, i18n, message log, music autoload, screenshot, speaker FX, shader warm-up | ~3 000 | **as-is** | menus need per-game entries only |
| `model_3d.gd`, `world_loader.gd`, `world_object.gd`, `rooms.gd` | ~900 | **switch** | add v5 gradient faces, VGA palettes with day/night, sprite models (billboards), road polygons and wall segments, v15 sections; drop rooms (lists A/B unused in AGE) |
| `actor_system.gd` (3DW behaviour VM) | ~440 | **switch** | 35 → 38 ops; add sequences/keyframes (op 0x2B) |
| `event_vm.gd` (DAT VM) | ~590 | **switch + extension** | ops 0x02–0x26 shared; add 0x27–0x4A, 10-byte triggers, EV/AT/ES/EP events, globals, EXTERN 4/5 |
| `player.gd`, `view_range.gd`, player shot geometry | ~500 | **mostly as-is** | same units/tick/reach model; check AGE constants |
| `survival_stats.gd`, `hud.gd`, `radar.gd`, `inventory_panel.gd`, `game_state.gd` (hands, carry-over) | ~1 600 | **per-game implementations behind a shared interface** | different stats, selector instead of hands, heading-up radar, global items |
| `ai/combat.gd`, `ai/npc_ai.gd`, `ai/player_shot.gd` | ~1 200 | **per-game** (mines and hit-scan helpers shared) | new damage formula, new Being AI |
| `ai/animals.gd`, animal art, eggs, steaks | ~2 500 | **GE only** | AGE creatures need a new, simpler module |
| `dialogue/*` (moods, heads, classic dialogue) | ~2 500 | **GE only** | AGE needs a small SAY-queue module (~200 lines) |
| `save_game.gd` | ~400 | **shared framework, per-game payload** | JSON slots, autosave, versioning are generic |
| Cockpits (classic/remade), intro_anim, arrival_fx, journal | ~2 800 | **per-game** | the cockpit framework (hotspots, pointer mode) can be shared |
| Art (`scripts/art/*`, `art/*.tscn`) | ~19 000 | **kits shared, models per game** | mesh/arch/prop/material kits, ground detail and FX are reusable; no GE model is reused unchanged in AGE, so per-model art is new |

**Rough result:**
- About 25–30 % of the non-art code can be shared as-is: framework, UI, input, settings, i18n, audio.
- About 25 % works for both games with a per-game switch or extension: model/world loading, both VMs, player,
  saves.
- About 45 % is game-specific: GE's dialogue and animals; for AGE, new combat/AI/stats/HUD, 2D rooms, the docs
  computer, day/night and sprites.

The art kits are reusable; almost all per-model art for AGE is new work. That is **211 3D assets** to cover:
- 114 new polygon models
- 20 rebuilt models with GE names
- 64 sprite sets
- 13 `.3DB` stand-ins (18 files, but 5 are geometry-identical duplicates, so there are 13 distinct; the 2 NULOS clones are placeholders and need no art)

The 2D rooms also need backdrops.

## 4. What needs a per-game switch, and what is entirely new

**Per-game switch (shared code, parameters or extra branches):**
- `.3D` version (3 vs 5): colour mode (EGA index vs VGA palette + gradient ramps), use of w6/w8 and group cut-off.
- `.3DW` version (10 vs 15): script instruction size, zone and section-7 sizes, extra sections.
- Event VM: the opcode table (GE 39, AGE 75), the trigger record size, event set, SPECIAL vs EXTERN, the IF_VAR
  meaning (positive operand = global var in AGE).
- Level identity: `MONDE<n><v>` (3 worlds, French/German data versions) vs `M<p>_<nn>` + language files (14 levels).
- Language letters: GE B/E vs AGE A–E (A = English in AGE). GE has no English data, so the remake translates.
- Palette handling: GE fixed EGA/VGA palettes vs AGE per-level CLT plus the day/night blend.
- Collision: GE's fixed grid and rooms vs AGE's scrolling road-carved grid plus wall segments.
- Items: per-world table with carry-over copy vs global item table.
- Stats, HUD and radar implementations (an interface with two implementations).
- Travel: teleport + briefing vs EXTERN jump with per-level cache and re-entry codes.

**Entirely new for AGE:**
- Sprite models (billboards with distance frames), or their 3D remodels.
- 2D point-and-click rooms (backdrop, hotspots, ANI overlays, 3D overlay).
- SAY monologue queue (DAG).
- Day/night clock and sky (sun/moon).
- Docs computer.
- Stasis-screen combat and the new damage formula.
- Being AI and creature AI.
- Selector inventory.
- Missile-camera mode (F2).
- Keyframe sequences (camera/object paths).
- IMD logo video, if kept.
- Death room and epitaphs.
- Global variables.
- Per-level state cache.

## 5. Recommended plan for the combined app

**One Godot project with a game-agnostic core and two game definitions.** First move the GE-specific code out of the
core without changing GE's behaviour, then add AGE step by step, with the 2D rooms early (8 of the 14 levels).

### 5.1 Folder / data layout
```
remake/                      (renamed later to e.g. app/, if wanted)
  core/                      shared: loaders (.3D v3/v5, .3DW v10/v15), world_object, actor VM base,
                             event VM base, player, view range, save framework, UI/menus/i18n/settings/input, audio
  games/ge/                  game.tres (definition), scripts/ (dialogue, animals, combat, npc_ai, stats, hud, radar,
                             cockpits, intro, story), data/ (current data/*), art/
  games/age/                 game.tres, scripts/ (say queue, beings, creatures, stasis combat, selector, rooms2d,
                             docs computer, day/night, missile cam), data/ (levels/, worlds/, models/, images/, sounds/,
                             dialogue/, text/{en,fr,de,it,es}), art/
  shared_art/                kits (mesh, arch, prop, materials, ground detail, FX, shaders)
  tests/core/, tests/ge/, tests/age/
```
Data export stays in the reveng folders: `reveng ge/tools/*` → `games/ge/data`, `reveng age/tools/*` →
`games/age/data`. Both exporters emit the **same JSON schema** wherever the concept is shared (objects, triggers,
scripts with opcode names, items, NPCs), with a `format` / `game` field.

### 5.2 "Game definition" structure (`games/<id>/game.tres`, a `GameDefinition` Resource)
- Identity: `id` ("ge" / "age"), title, year, menu art, music list.
- `levels`: id → {world json, logic json, strings per language, kind 3d/2d, palette day/night, start position}.
  Also the start level and the death/ending levels.
- `formats`: model version, world version, VM opcode table resource, trigger size, event list.
- `systems`: scene/script paths for `Stats`, `Hud`, `Radar`, `Inventory`, `Combat`, `NpcAI`, `Creatures`, `Dialogue`
  (GE talk, AGE say-queue), `Travel` (GE teleport+briefing, AGE extern+cache), `Cockpits`, `Intro`, `StoryScreens`.
- `languages`: available data languages and the UI translation set.
- `art`: model name → art scene map, plus the sprite policy (billboard vs remodel).
- `rules`: constants (tick, reach, stat ranges, stun times from params), debug-menu entries, cheats.

The core asks the definition for systems instead of hard-coding them. `main.gd` (1 715 lines) is split: the host
part goes to the core, and GE flow (teleport, ending, death orbit) goes to `games/ge`.

### 5.3 Game selection
- On launch: a title screen with the two games (or `--game=ge|age` on the command line; tests set it explicitly).
- The last choice is remembered in settings.
- The Esc menu offers "Switch game", which returns to the selector.
- Per-game settings: only gameplay ones (e.g. HUD type). Display, controls and audio stay global.

### 5.4 Per-game saves
- `user://<game>/save_NN.json` and `user://<game>/autosave_*.json`, through `UserPaths.file(name, game)`.
- Every save carries `game` and `version`. Loading checks both.
- GE keeps `SaveGame.VERSION` 2.
- AGE's payload mirrors the original stream: level, globals, the global item table, per-level caches (the remake
  can keep a cache per visited level instead of the single `SAVED.GAM` slot; that is a decision).
- Existing GE saves (`user://save_NN.json`) are migrated once into `user://ge/`.

### 5.5 Art reuse
- Reuse the kits, not the models. No GE model is byte-identical in AGE.
- The 20 same-name models (BADGE, BALANCE, BORNE, DECO, GRENADE, MINE, MISSIL, OXYGENE, TRACEUR, VOLANT,
  PISTOFRO…) can start from the GE art and be re-fitted to the new geometry (check origin and scale per model).
- FORMEC pod art, weapon FX (`shot_fx`, explosions), danger cordons and ground detail can be carried over with
  AGE colours.
- Sprites: the classic look draws the original CMP frames as billboards. The remake look needs 3D creatures/NPCs
  (new rigs) or high-resolution billboards; that is a decision.
- `art_coverage` / test per game: every AGE model either has art or is declared.

### 5.6 Test strategy
- **Core tests** run for both games: loaders on every file (both model versions, both world versions; all 17 AGE
  worlds, all 159 AGE polygon model files), VM opcode coverage, save round trip, menus, i18n.
- **Golden data tests:** the reveng exporters' outputs (JSON) are checked into `games/*/data`. The tests assert
  counts and checksums (e.g. AGE: 14 levels, 75 opcodes, every trigger offset valid, 96 items).
- **GE regression:** the existing ten suites must stay green after every refactor step (`run_tests.sh`). Run them
  before and after moving each file.
- **AGE suites**, added as features land: `test_age_logic` (VM ops, triggers, EXTERN travel, cache/re-entry 89/88),
  `test_age_rooms` (hotspots → events 1000+i), `test_age_combat` (screen/power formula), `test_age_save`,
  `test_age_walkthrough` (the inferred route, which also confirms the inferred story order).
- **Screenshot tools** (`*_shot`) parameterised by `--game`.

### 5.7 Order of work
1. Refactor GE into core + `games/ge`, with no behaviour change. All GE suites must pass.
2. Add `GameDefinition` and game selection, and move saves into a per-game folder.
3. Add AGE loaders (v5/v15, palettes, sprites as billboards) and a free-walk viewer of the 6 3D levels.
4. Add the AGE event VM extension and EXTERN travel.
5. Add the 2D rooms (M3_00 start → city).
6. Add stats, selector, combat, Beings/creatures, SAY queue and HUD.
7. Add the docs computer, day/night and missile camera.
8. Add the AGE remake art.

## 6. Risks

- **Refactor risk to the finished GE remake.** `main.gd` and `game_state.gd` hold a lot of GE flow. Mitigation: refactor
  in small steps with the full GE suite run each time, and keep GE's behaviour frozen.
- **AGE knowledge gaps:** several NPC, species and item fields, ALL.DAT subtypes (lasers vs survival doses), new
  behaviour ops, the face flags, the radar drain, 2D animation timing, and the 4 trailing world bytes.
  - The player's body is **settled** (user-confirmed 2026-10-03): the player is in a FORMEC, as in GE. VEHIC01.3D
    is that FORMEC's model (the id-1 object, hidden in first person, shown in the F3 outside view). Eye height 15
    units, speed 12 units per tick, mouse throttle and steering: player_travel_story.md §1.
  - The story order and the ending are inferred from the scripts, not played.
  - Mitigation: play the original in DOSBox with the debug menu, and build `test_age_walkthrough` early.
- **The two games disagree on core rules** (damage, stats, items, travel). Putting these behind one interface can
  leak GE assumptions into AGE. Keep them as separate per-game systems rather than a parameterised shared one.
- **Art volume.** All 211 AGE 3D assets need new art, plus the sprite policy and 2D room backdrops, and the
  "remodelled realistic" direction for 2D rooms is unexplored.
- **The scrolling collision grid and roads** are a different movement model (likely vehicle-like). The
  GE capsule and trimesh approach may need a road/wall-segment layer.
- **Languages:** AGE has five data languages, GE effectively two plus the remake's English. The i18n layer must
  allow per-game language lists.
- **Copyright.** The same personal-use stance as GE: the data is read at run time from the user's own files.

## 7. GE remake decisions that need a fresh decision for AGE

These are from `remake/README.md` "Remake choices", grouped:

1. **Fixed buttons instead of the single active hand.** AGE has one selector plus two preselected slots, not three
   hands, so the GE mapping (left click fires, etc.) needs a new layout.
2. **No sprint / one speed, and sliding along walls instead of bouncing.** AGE movement (antigrav/engine
   modules, roads, wall segments) may differ.
3. **Outside view (B) showing the player's pod.** AGE has its own F3 outside view and an F2 missile camera, and
   the player's model may be a vehicle.
4. **Radar.** GE's start zoom 48, V cycling detectors and north-up do not apply: AGE's radar is heading-up and has
   no detector table.
5. **Classic / modern / remade cockpit.** The AGE cockpit is different art (`2OM`, `2OMPTEUR`, `2OMODO`, HUD
   help). Decide which of the three HUD types to build for AGE.
6. **Talking heads, the dialogue backdrop and `*10` fixes.** AGE has no dialogue screen, so the presentation of the
   SAY lines needs deciding: HUD strip as the original, or subtitles with speaker names, plus a transcript.
7. **Animal-related choices** (zig-zag scale, no animal appears in sight, steak naming, eggs). None apply. Decide how
   AGE creatures spawn and whether they may pop in sight.
8. **Dispensers deliver again, danger cordons and hazard looks.** Re-check against AGE's hazards (quicksand, acid,
   mines) and distributors.
9. **"Everything is drawn"** (GE draws only the player's room). AGE has no rooms but has a visible-list cap of 64,
   LOD switches and sprite distance frames. Decide the draw policy and the sprite policy (billboard vs 3D remodel).
10. **Detail always at maximum, and dropping the low-detail init `A(-999,98)`.** AGE also has 99/98 plus the new
    re-entry codes 89/88.
11. **Death.** GE has no respawn and shows an orbit, then a menu. AGE has a death room with epitaphs (M9_00).
12. **Autosave / "Load last autosave" and quick slot.** These must interact with AGE's per-level cache and re-entry
    codes.
13. **Intro handling.** GE left out PRESENT.EXE and replaced DIA2 with a story crawl. For AGE: the Tomahawk IMD logo,
    the title scenes (3D ship), the copy-protection grid (presumably dropped, as for GE), the docs "guided tour" and the
    DEMO attract loop.
14. **Music.** GE loops EMPIRE.MDY in game. AGE's game has **no in-game music**: keep silence, or reuse the intro songs.
15. **Sky / horizon pass, shadows and ground detail.** AGE has its own day/night palettes, sun and moon, so the sky
    must follow the 0..359 clock.
16. **Starting directly on a level (`--world=`).** AGE has its own `W<p><nn>` switch. Decide the CLI and the inventory
    for direct starts, given the global item table.
17. **Languages.** AGE has English data, so the remake's own English translation is not needed for AGE game text;
    decide whether to use the original translations as-is.
18. **Weapon shot looks and explosions.** These carry over; map AGE's spherogel, fusion and laser A–E to looks.
19. **Debug "all objects".** AGE's debug list differs (collision map, display vars). Decide the debug menu per game.
