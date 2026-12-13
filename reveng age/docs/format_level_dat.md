# AGE level logic: `M<p>_<nn>.DAT`, `ALL.DAT`, event-script VM and save format

Advanced Galactic Empire (Coktel Vision 1991), compared with Galactic Empire (GE, 1990,
`reveng ge/docs/format_monde_dat.md`, `game_rules.md`).

* Files: `extracted/WORLD/` (from `WORLD.STK`).
* Parser: `tools/level_dat.py`. It writes `assets/levels/ALL.json`, `M<p>_<nn>.json` (every table, named
  fields, triggers, disassembly) and `M<p>_<nn>_script.txt` (a readable trigger and script listing). The
  string language is selectable with `--lang A..E`; the default is A (English).
* The parser consumes all 14 numeric files and ALL.DAT to the last byte.
* Every script disassembles linearly to its last byte, and every trigger offset lands on an instruction start.
* The staging export (`tools/export_age_levels.py` → `export/levels/`, [export_formats.md](export_formats.md))
  re-encodes every level DAT, ALL.DAT and all 75 string files byte-exact from its JSON. The full opcode table is in
  [opcodes_age.md](opcodes_age.md); the travel graph, story and win/death conditions are in
  [player_travel_story.md](player_travel_story.md).
* Addresses refer to `asm/EMPIRE.rd.asm` (DS = 0x3685). Confidence: **[C]** read from code, **[L]** likely,
  **[G]** guess.

## 1. Summary of the differences from GE

| topic | GE (MONDE<n><v>.DAT) | AGE |
|---|---|---|
| file split | 1 file per world and language: tables, script and strings together | numeric `M<p>_<nn>.DAT` (all languages) + string file `M<p>_<nn><L>.DAT` + global `ALL.DAT` / `ALL_<L>.DAT` |
| levels | 3 planets (MONDE1/2/4) | 14 levels: 6 in 3D and 8 in 2D, `p*100+nn` level code (section 7) |
| in-memory use | the file image *is* the game state; saves dump it | the file is parsed once (loader `1631:0000`); selected runtime state is saved separately (section 8) |
| damage matrix (0x70 bytes at offset 0) | yes | **gone** from the level file; no 8×14 table found |
| params block (50 × s16) | yes | yes, same size. Offsets 0x0A, 0x1A and 0x20..0x2A keep the GE meaning (section 4.5) |
| lists A/B (rooms, backdrop) | yes | two lists still present, always empty, **never read** (`[0x281A]`, `[0x2824]`) |
| GE horizon word (525) | read by the renderer | word still present (1525 in every file), **never read** (`[0x27D0]`) |
| NPC record | 46 bytes: humans and robots with dialogue moods (A/P) | 38 bytes: flying or turret "NPCs" with a new AI (`2011:0000`); dialogue moved to `DIALOG<L>.DAG` |
| items | per-world table: n + 60 spare slots × 14 bytes | **global** table in ALL.DAT (96 × 22 bytes). Items carry their home level and object |
| animals | 3-part animals: tables E/F/G, zone weights | species table indexed by object id 2..30 (32 × 14 bytes). Instances are the 3DW objects with those ids. No part assembly, no zone weights |
| detector modes (table H) | per world | gone. ALL.DAT has 16 id ranges instead (section 3) |
| trigger record | 6 bytes `{key, event, param, off}` | 10 bytes `{key, w2, w4, event, param, off}`; w2/w4 are reload value and counter or filter |
| events | 7 events | the same 7 plus EV/AT (proximity timers), ES/EP (sequence events), and a 2D hotspot key range |
| VM | 39 opcodes (`0E4F:050E`) | 75-entry table (`1631:0BBA`); opcodes 0x00..0x26 are kept almost unchanged, 0x27..0x4A are new |
| strings | messages + sound names inside the DAT | per-level strings in `M..<L>.DAT`; sound names at the end of `M...DAT`; global strings and sounds in ALL |
| languages shipped | B (fr) and E (de) only | all five: A en, B fr, C it, D es, E de |

## 2. Loading [C]

`116C:1201(planet, sub, mode)` is the level loader. `mode` is −2 for a new game, −1 for normal travel and
a slot number when a save is loaded.

* It sets the level code `[0x25DE] = planet*100 + sub` (`116C:13CB`).
* It formats `"M%1d_%02d%c.DAT"` (DS:075A) with the language letter `[[0xAA9]+0xC4]`, then
  `"M%1d_%02d.DAT"` (DS:076A) and `"M%1d_%02d.3DW"` (DS:0778) at `116C:1456..148B`.
* It loads the 3DW with room for `[0x2AAE] + 30` extra objects (the global item models, `116C:14AF`).
* `1631:082D(langfile, datfile)` reads both files whole (`23B2:0232`). The strings go to `[0x281E]` and
  the numeric file to `[0x2884]`. `1631:0000` then walks the file (section 4). `1631:08CC` frees everything.
* `ALL.DAT` and `ALL_%c.DAT` (DS:06D1 / DS:06C6) are loaded once at start-up by `1631:085E` → `1631:071B`
  (`116C:053B`).

**Language letter.** The string files are unambiguous:

| letter | language | evidence |
|---|---|---|
| A | English | `ALL_A`, `M1_00A` |
| B | French | `ALL_B` |
| C | Italian | `ALL_C` |
| D | Spanish | `ALL_D` |
| E | German | `ALL_E` |

The exe options `LG_GB/FR/DE/IT/SP` (DS:0CA8..0CC0) select one of them. The letter is read from a
config record (`[0xAA9]+0xC4`), and the code that writes it was not found, so the option → letter mapping
(GB→A, FR→B, IT→C, SP→D, DE→E) is **[L]**. All five string sets have the same count and order per file, so
the logic is language-independent.

**String file `M<p>_<nn><L>.DAT` and `ALL_<L>.DAT`:** `u16 n` + n ASCIIZ strings, code page 850. Index 0
is always a dummy "Text Error". Control bytes 0xCB/0xCC/0xCD/0xCE/0xC8/0xC3 frame the text-line styles, and
`\` is a line break. Picture names (e.g. `1BMEDUSE.CMP`) are also stored as level strings (op `PICTURE`).

## 3. ALL.DAT (global, `1631:071B`) [C layout]

| off | size | global | content |
|---|---|---|---|
| 0 | u16 | `[0x280A]` | number of global sound names (6) |
| 2 | u16 | `[0x2AAE]` | number of global items (96) |
| 4 | 96 × 22 | `[0x28EE]` | **item table** |
| … | 16 × 4 | `[0x28E8]` | **id-range table** `{s16 lo, s16 hi}` |
| … | 6 × ASCIIZ | `[0x2816]` | global sounds `"<prio digit><NAME>.SND"`: CLIK1, EXPLO, CHOC1, CHOCMOU, CHOC, LERT |

**Item record (22 bytes).** Compared with GE's 14-byte item:

| off | type | name | evidence / meaning |
|---|---|---|---|
| 00 | s16 | rt_obj | *runtime*: 3DW object index in the current level (−1 in the file) [C] |
| 02 | u8 | name_str | ALL string index (e.g. 25 Grenade, 24 Radar, 55 Boundary pass) [C by data] |
| 03 | u8 | class | 0 object, 1 weapon, 4 detector; **+10 = held by an NPC**. ITEM_PUT subtracts 10 when it takes the item from an NPC (`1631:111B`). Same convention as GE `class` [C] |
| 04 | u8 | sound | sound number: 100 = CLIK1, 101 = EXPLO (≥ 100 = ALL.DAT list), 1/2 = level list (gun/laser) [L, by the SOUND numbering] |
| 05 | u8 | kind | use code / weapon type, passed as the `action` param when the item is used on an object (e.g. pass kinds 19/20/22, laser 12) [L] |
| 06 | u8 | f06 | always 0xFF |
| 07 | u8 | charge | 80 oxygen / combat dose, 200 survival dose, 1..3 weapons [L] |
| 08 | u8 | in_inventory | ITEM_PUT sets 1, ITEM_TAKE clears it (`1631:114D`, `122A`) [C] |
| 09 | u8 | f09 | 0/1/3/7/19 [?] |
| 0A | s16 | f0A | 0 [?] |
| 0C | s16 | f0C | 500 grenade, 1000 mine, 1..10 guns: damage or blast? [G] |
| 0E | s16 | home_level | level code where the item starts (100, 101, 200, 201, 400, 600..602) [L] |
| 10 | s16 | home_obj | object index of its model in that level [L] |
| 12 | s16 | model | **OBJ.3DW object index** (0..126): the item's model. The level object `home_obj` is a NULOS placeholder with the same id (ids match for all 96 items) [D] |
| 14 | s16 | level | level code where the item currently is. The object is hidden or shown only if this equals `[0x25DE]` (`1631:1183`, `1260`) [C] |

Because items are global, the inventory survives level changes without GE's "40 carried-over spare slots".
Slot saves store the whole table (section 8).

**Id-range table.**
* Entry 0 = (0, 1110). Its `+2` is the period, in ticks, of the automatic decrement of stat 3 `[0x20A]`
  (`1DEE:0092..00AA`) [C]. Its `+0` is passed to a palette routine [?].
* Entries 1..15 (used: (37,37), (2,30), (31,60)): in 3D levels every object whose id falls in a range gets
  instance flag 0x4000 (`116C:24D4..2548`) [C]. Its reader is the radar `1DEE:0000` (flags & 0xC000 == 0xC000:
  drawn and marked; dot colour = the range k) [C, gameplay_ge_age.md §7.5]. The unused entries (0, 0) also mark id 0.
  This replaces GE's per-world detector table H.

## 4. M<p>_<nn>.DAT (numeric level file, walker `1631:0000`) [C layout]

No padding. Little-endian unless noted.

| # | size | global | content | GE equivalent |
|---|---|---|---|---|
| 1 | u16 | `[0x25D8]`, `[0x28CC]` | **mode word**: low byte 0 = 3D level (`[0x25D8]` = 1). Otherwise the level is a **2D view** and the byte is the height in pixels of the centred picture window (`[0x28CC]`, `0357:0D40..0D8E`) | – |
| 2 | 32 × 14 | `[0x28D2]` | **creature species**, indexed by 3DW object id (section 4.2) | tables E/F/G |
| 3 | 16 × 8 | `[0x28CE]` | **segment repeaters** (section 4.3) | – |
| 4 | u16 n + n×2 | `[0x281A]` | list, always empty, never read | list A (rooms) |
| 5 | u16 n + n×2 | `[0x2824]` | list, always empty, never read | list B (backdrop) |
| 6 | u16 | `[0x27D0]` | always 1525, never read | horizon 525 |
| 7 | 0x64 | `[0x28DA]` | **params**, 50 × s16 (section 4.5) | params |
| 8 | u16 n + n×38 | `[0x34D8]` | **NPC table** (section 4.1) | NPC 46 bytes |
| 9 | u16 | `[0x18DA]` | number of level sound names (strings at the end) | nSnd |
| 10 | u16 n + n×10 | `[0x282E]` | **trigger table** (section 5) | 6-byte triggers |
| 11 | u16 len + bytes | `[0x28E0]` | **bytecode** (section 6) | same |
| 12 | n × ASCIIZ | `[0x2812]` | level sounds `"<prio digit><NAME>.SND"`; `""` = none (index 0) | sound table |

The 2D-view levels (M2_01, M3_00, M5_00, M6_xx, M9_00) still carry the species table, NPC count 0 and a
template params block. Those are editor left-overs.

Derived at load time:
* Every 3DW object with id 2..30 gets a 26-byte creature record (`[0x282A]`, `1631:0232..04AB`). It stores the
  hp from species `+4` and `+3` → `+0x16`, a random 20..99 → `+2`, and the position.
* NPC `+0x24` is set to 1 (dormant, `1631:05C5`). An NPC with `+0x1F` ≠ 0 gets `+0x19` = 0.
* The indices of `action` triggers with param 97 go to `[0x280E]` (the "near" list, as in GE). The
  indices of EV/AT triggers (0x28/0x29) go to `[0x28D6]`.
* Params `+0x2A` is added to stat 5 `[0x20E]`, clamped to 79 (`116C:19D6`). GE did the same with clamp 63.
* Repeater entries with obj ≠ −1 are listed in `[0x255C]`.

### 4.1 NPC record (38 bytes)

The AI is `2011:0000`, called from the main loop `14D0:0109`. It moves NPCs in 3D (bobbing `+2`, swaying
`+8`, fixed-point XZ drift `+0x0C/+0x10`), turns them toward a target heading, and fires periodically.

| off | type | name | evidence |
|---|---|---|---|
| 00 | s16 | hp | 0 = dead, skipped (`2011:00BC`) [C]. Hover "Life:%s (%03d/%03d)" |
| 02 | s16 | rt_bob | vertical oscillation counter, re-randomised ±20 (`2011:04D9..0533`) [C] |
| 04..07 | | rt | cleared at load |
| 08 | s16 | rt_sway | lateral counter, reset to −2×`+0x16` (`2011:053F..0599`) [C] |
| 0A | s16 | obj_index | 3DW object of the body [C] |
| 0C | s32 | rt_dx | XZ drift accumulators, also written by the wake-up code (`2011:02B2..02DB`) [C] |
| 10 | s32 | rt_dz | |
| 14 | s16 | rt_heading | best heading toward the player, recomputed every 500 ms (`2011:0304..044B`) [C] |
| 16 | u8 | sway_period | EXTERN 2 sets it [C] |
| 17 | u8 | rt_freeze | ticks to stay frozen; decremented first (`2011:013C`) [C] |
| 18 | u8 | rt_fire_count | `++`; fires when it reaches `+0x1B` [C] |
| 19 | u8 | rt_fire_delay | countdown, then `2011:1074(shot table [0x34DE + 2*+0x1D], +0x1D, +0x1C)` [C] |
| 1A | u8 | speed | sway step `+0x1A << 6` [C] |
| 1B | u8 | fire_period | EXTERN 1 sets it [C] |
| 1C | u8 | shot_param | [L] |
| 1D | u8 | shot_type | index into the projectile table `[0x34DE]` [C] |
| 1E..21 | u8 | ? | `+0x1F` ≠ 0 clears `+0x19` at load |
| 22 | u8 | mode | 0 = hostile: moves, fires, and talking gives "communication refused" (ALL string 2, `07B9:022E`). 2 = peaceful / talkable: no movement (`2011:04CF`), no firing (`2011:0882`). Set by EXTERN 7, or by EXTERN 8 deferred until the current dialogue queue empties (`0FA4:11D3`) [C] |
| 23 | u8 | held_item | ALL item index, 99 = none. ITEM_PUT clears it (`1631:1109`), NPC_GIVE sets it [C] |
| 24 | u8 | rt_dormant | 1 at load; wakes when the player comes within params `+0x18` (`2011:020D..02F3`) [C] |
| 25 | u8 | name_str | level string of the NPC's name (`07B9:0243`) [C] |

* NPC 3DW ids are 31..60. The hover code treats ids ≤ 60 as NPCs (`0FA4:0D76`), and trigger matching folds
  ids 31..99 into class 88 (section 5).
* GE's aggression/fear moods, armour class, weapon damage and regeneration are gone from the record.
  Dialogue is driven by `SAY` (op 0x3F) and `DIALOG<L>.DAG`.

### 4.2 Creature species (32 × 14 bytes, indexed by object id)

| off | type | meaning |
|---|---|---|
| 00 | u16 | name (level string), shown by the hover text (`0FA4:0E36`) [C] |
| 02 | u8 | ? |
| 03 | u8 | → creature `+0x16` [C] |
| 04 | u16 | hp max → creature `+0`; hover "Life %d/%d" [C] |
| 06..0D | u8 | behaviour parameters. `+0x0A` ≠ 0 is tested at `1631:3EFD` [?] |

* Only ids 2..30 are used: these are the object ids that trigger matching folds into class 999 "any creature",
  the GE animal id.
* M1_00 names: Jellyfish, Octopus, Krab, Shark-Lion. M4_00 adds Snail, Kräpô, Cockroach, Turtle, Bouyonkub
  and others.
* GE built animals from three part objects (tables E/F/G, `03A5`). AGE has one 3DW object per creature and
  one species record per id.

### 4.3 Segment repeaters (16 × 8 bytes) [L]

* Record: `{s16 obj (−1 = unused); s16 spacing_lowdetail; s16 f4; s16 spacing}`. When the detail flag
  `[0x277E]` is 0, `spacing` is overwritten with `spacing_lowdetail` at load (`1631:00D0..0105`).
* The 3DW world has a list of 16-byte line segments (`world+0x56`) and a per-segment repeater index
  (`world+0x5A`). Near the player, `1DEE:1E43` places up to 20 copies of `obj` along each segment, every
  `spacing` units (`1DEE:1FA3..2078`). These are fences, posts or trees along roads.
* Details [C + DOSBox 2026-10-04]: the 20 copies are a pool shared by all segments (filled in segment order, the
  rest hidden, `1DEE:21D5..2228`); a segment gets copies only within a box of half-size view range x params word
  0x32 >> 4 around the camera object (M1_00: 900 x 8 >> 4 = 450), clipped to it, at (lo / spacing, truncated)
  x spacing + spacing, then every spacing while below hi; only segments with x1 == x2 get copies (the other
  branch, `1DEE:2096`, tests x1 > px + R and x2 < px - R, which leaves an empty range: no copies on horizontal
  or diagonal segments; DOSBox: the M1_00 plaza's z = 2900 edge has no tree). The trees seen in DOSBox from the
  start at headings 180 and 126 are exactly this model's copies (remake `AgeMain.update_repeater_pool`).
* M1_00 uses objects 63 and 162 (spacing 100, 250 in low detail). M2_00 uses three.

### 4.4 Lists 4/5 and word 6

They are present in every file (always 0, 0, 1525) and are only stored by the walker. Nothing reads
`[0x281A]`, `[0x2824]` or `[0x27D0]`. They are relics of GE's room, backdrop and horizon fields.

### 4.5 Params block (50 × s16)

Values are for M1_00. "reader" lists the code that reads each word.

| off | M1_00 | reader | AGE meaning | same offset in GE |
|---|---|---|---|---|
| 0A | 100 | `0357:05B6`, `07B9:1E3C` | reach range (2D hotspot / object use) [L] | reach_range 75 [same] |
| 0C | 12 | `2011:0663`, `0600:088B` | NPC stop distance from the player [L] | npc_sight_range |
| 0E | 100 | `2011:0890` | NPC firing range [C] | npc_fire_cooldown |
| 14 | 15 | `14D0:08AB` | ? | proximity margin |
| 16 | 80 | `14D0:0226` | ? | damage_base |
| 18 | 1850 | `2011:021B` | NPC wake-up range [C] | animal_react_range |
| 1A | 15 | `1A7E:3011` | inventory capacity [L] | max_objects_carried 10 [same] |
| 20..28 | 120/60/45/90/48 | `2011:1162..11A2` (projectile hit) | stun times per weapon kind, **same values and offsets as GE** [L] | stun times |
| 2A | 224 | `116C:19DA` | energy bonus at level load, stat 5 clamped to 79 [C] | energy_bonus [same] |
| 2C/2E | 1 / −5 | `0600:13FC`, `154B` | new [?] | 0 in GE |
| 32 | 8 | `1DEE:1E8A` | repeater cadence [?] | – |
| 34/36 | 105/30 | `07B9:0552..05C4` | player movement? [?] | – |

## 5. Trigger table (10-byte records) [C]

`{ s16 key; s16 w2; s16 w4; u8 event; u8 param; u16 script_offset }`. The interpreter is called as
`1631:0BBA(offset, key, arg)`. Debug traces (`[0x974]`) print the strings at DS:08DD..0922.

| event | trace | dispatcher | key | param / w2 / w4 | raised by | GE |
|---|---|---|---|---|---|---|
| 0x01 zone_contact | `Z%d %d` | `1631:30AB` | zone id | **w4 = object filter** (−1 = player body; 0 = any; matched with `2D57`). Param unused | `0600:0C33/10C5`, ZONE_FIRE | same, filter new |
| 0x0D label | `AF %d`/`AF2 %d` when timed | `1631:2CFC` (first match) | label | – | CALL, CALL_VAR, AFTER (`32B2`), AFTER2 (`31DD`), ANIM flags 8 (`0357:0867`) | same; timers new |
| 0x0F hit | `D%d %d` | `1631:3702` | object | damage kind (0 = any) | projectile code in `2011` | same |
| 0x10 action | `A%d %d` | `1631:2DFF` | object / −999 / hotspot | action code (0 = any) | use, item-on-object, world events | same |
| 0x15 item | `O%d %d` | `1631:3678` | **ALL** item index | 1 picked up, 2 dropped, … (must equal; no wildcard) | `07B9`, `1A7E` | same, now global items |
| 0x1A zone_enter | `ZI%d` | `1631:2BDA` | zone id | – | `14D0` | same |
| 0x1B zone_leave | `ZO%d` | `1631:2C6B` | zone id | – | | same |
| 0x28 near_once | `EV %d` | `1631:32B2` (per frame) | **object index (positive)**, 0 = global | w2 = frames to count. w4 counts up while the object is visible and within `[0xD26]` of the player (key 0: unconditionally). When w4 = w2 the script runs once and the event byte becomes **0x2A** (spent) | per frame | new |
| 0x29 near_repeat | `AT %d` | `1631:32B2` | object index, 0 = global | w4 counts down; at 0 the script runs and w4 is reloaded from w2. Key 0 runs only if `[0x280C]` ≠ 0 (op 0x45) | per frame | new |
| 0x2F seq_event ES | `ES %d` | `1631:389C` | code raised by the actor sequencer (`1DEE:1A21` command 7) | – | 3DW behaviour scripts | new |
| 0x49 seq_event EP | `EP %d` | `1631:390C` | code ≥ 100 from `1DEE:1A21` command 0 | – | 3DW behaviour scripts | new |

When an object is shown with FX bit 0, `1631:313F` resets its EV counters to 0 and its AT counters to w2.

**Key matching `1631:2D57(trigger_key, key)`.**
* 0 matches anything.
* Same sign: compared directly.
* Mixed sign: the negative one (an object index) is converted to its object id first.
* Ids are then folded:
  * ids **31..99 → 88** (any NPC; GE's id 88);
  * **800..809 → 800**;
  * **2..30 → 999** (any creature; GE's animal id).
* Keys ≤ −1000 never convert: they are **2D hotspots** (`−(1000+i)`, rectangle `i` of `ZONE_%1d%02d.RXY`;
  click → `0357:06C8`).

**World (−999) action codes.**
* **99 / 98**: fresh entry to a level, high / low detail (`[0x277E]` from the config, `10C3:049E`). The
  level-state cache returned −2, so no saved state exists (`116C:2583..2597`; 2D levels `0357:0DA5`).
* **[0x25DA]**, then **89 / 88**: entry with a restored state. This is a level cached in SAVED.GAM or a
  loaded slot. `[0x25DA]` is the "re-entry code" the script stored with `SET_ENTRY` (op 0x3E). M1_00 uses
  codes 100..110 to redraw the HUD side pictures of the district the player was in (`116C:2557..2575`).
  The cache restores the player's position (header, `116C:0B69`) and the camera object's transform, so a
  restored level puts the player back where they left it (2026-10-13). M1_00's 99 code has no END and falls
  through into the 89 code, so labels 40 / 41 (MOVE obj#1) run on fresh entries too.
* **1 / 2**: fired by the player code (`07B9:046E`, `14D0:0625`). In M1_00 they are the missile launch
  and its end [L].
* **70**: fired in 2D views (`0357:11DC`).

GE had only 99/98, and its 98 was low detail, not a restore. AGE keeps that pair for fresh entries and adds
89/88 for restored entries.

## 6. Bytecode VM (`1631:0BBA`) [C unless noted]

* Fetch `op = code[pc++]`, `op ≤ 0x4A`, jump table `cs:2B44`. Op 0 ends the script.
* Unused slots jump to `2A8B` "Fichier PGM error. %d".
* `IF_VAR` / `IF_YESNO` / `SKIP` skip instructions using the operand-length table `cs:2AAE`. Its entries
  are exact for every implemented opcode, so GE's off-by-one entries for 0x11/0x12 are fixed. Error slots
  have length "X" ("GOTO non codé %d", `2A65`), except 0x13, 0x32 and 0x3D, which have lengths 0/2/1.
* Operand formats: `b` u8, `c` s8, `w` s16 LE, `L` s32 **big-endian** (MOVE coordinates, as in GE).
* Object operands follow GE: <0 = −index, >0 = every object with that id, 0 = self (the trigger key).
  The FX player alias is 12345.
* Usage counts are over all 14 files. "GE" compares with `0E4F:050E`.

| op | mnemonic | operands | handler | effect | GE | uses |
|---|---|---|---|---|---|---|
| 00 | END | – | 2A9F | stop | same | 1119 |
| 02 | MSG | b str | 0BE4 | text line = level string (0 = clear) (`0FA4:081B`) | same | 447 |
| 03 | SOUND | b snd, b count, w rate | 0C24 | snd > 0x7F → 0x100−snd (music-driver FX). snd < 100 = level list, ≥ 100 = ALL list; 0 = stop. Plays only if the source set by op 0x38 is visible (`2C81:000E`) or in the drawn list `[0x4186]`. A lower-priority sample (first digit of the name) does not interrupt (`031F:0004`) | **changed**: GE 5 bytes `b,w vs,w rate`; the source moved to op 0x38 | 58 |
| 04 | ZONE_OFF | b id | 0CE8 | zone id += 100 (0 = current zone) | same | 99 |
| 05 | ZONE_ON | b id | 0D5B | −100 | same | 53 |
| 06 | ZONE_FIRE | b id | 0DD2 | zone_contact on every zone with that id | same | 0 |
| 07 | ACTION | w obj, b code | 0ECA | raise action | same | 63 |
| 08 | WAIT | w ms | 0E1D | busy wait (`21A9:0FB9`); 0 = flush input | same | 0 |
| 09/0A/0B | STAT_ADD/SUB/SET | b i, b v | 0E55.. | player stat word `[0x204+2i]`, then HUD (`0A2D:0008`). New-game values: stat1 10, stat2 39, stat3 215, stat5 39, stat6 10 (`116C:1429`). Stat 3 drains over time; 0 = death → level 9 (`14D0:0F5D`) | same; stat base moved (GE `[0xD90]`) | 94 |
| 0C | CALL | b label | 0EB2 | first label trigger | same | 182 |
| 0E | HIT | w obj, b kind | 0F1F | raise hit | same | 0 |
| 11 | FX | b bit, b val | 0F74 | `1631:0936` on self | same encoding | 359 |
| 12 | FX_OBJ | w obj, b bit, b val | 0F8F | same on obj | same | 216 |
| 13 | – | – | error | GE REDRAW, **removed** | removed | 0 |
| 14 | EXTERN | w sub, w a, w b | 104C → `397C` | 12 sub-functions (below); unknown → "inconnu :EXTERN" | GE SPECIAL (5 subs), **rewritten** | 111 |
| 16 | ITEM_PUT | b item | 10D0 | global item → inventory (`+8` = 1); NPCs holding it lose it (`+0x23` = 99, class −10); hides its object if it is in this level | same idea, global items | 20 |
| 17 | ITEM_TAKE | b item | 11A7 | out of the hand slots `[0x80D/80F/811]` (sends action 0x55 "switched off" first), `+8` = 0; object shown and moved to the player (`2C81:01CB`) | same | 26 |
| 18 | MOVE_SELF | L x,y,z | 12E5 | position of self | same | 0 |
| 19 | MOVE | w obj, L x,y,z | 12C8 | position; moving the player object 1 also moves the camera (`07B9:0DD6`) | same | 30 |
| 1C | ACTOR_START | w obj | 1600 | actor table `[0xD44]` (0x66 bytes) → `1DEE:1A21(3,…)` | same | 1 |
| 1D | ACTOR_STOP | w obj | 160A | `1DEE:1A21(2,…)`, `+0x56` = −1 | same | 17 |
| 1E | ACTOR_GOTO | w obj, b label | 1724 | jump the behaviour script to label (3DW op 8). obj<0 → `1631:43CE` | same | 212 |
| 1F/20 | SOLID_ON/OFF | w obj | 188B/1890 | `[0x18F2+idx]` = 1/0 and `0600:0283` | same | 72 |
| 21/22 | ACTOR_FWD/REV | w obj | 1923/1928 | actor `+0x62` = ±1 | same | 24 |
| 23 | SET_VAR | w obj, b v | 19F4 | object `+0xA` = (old & 0x80) \| v | same (bit 7 now preserved) | 343 |
| 24 | IF_VAR | w x, b v | 2990 | x<0: object var (low 7 bits); **x>0: global var `[0x24EB+x]`**; 0 = self. Skip next if ≠ | **changed** (GE x>0 = object id) | 354 |
| 25 | SKIP | b n | 2A05 | skip n instructions | same | 205 |
| 26 | IF_YESNO | b want | 2861 | wait for a key. Yes = Y/J/O/S (en/de/fr/it-es); No = N; Enter → Y, Esc → N | same, more letters | 14 |
| 27 | MOVE_NEAR_PLAYER | w obj, w dx,dy,dz | 1CC8 | object (index ≥ 0, else "CLOSE : numéro positif") placed at player position + offsets | new | 0 |
| 2B | SET_FLAG80 | w obj, b on | 1BF8 | object `+0xA` bit 7 | new | 15 |
| 2C | NPC_GIVE | b npc, b item | 1E0B | npc.held_item = item; the item leaves the inventory (no drop) | new | 2 |
| 2D | MOVE_TO_OBJ | w obj, w src | 1AD6 | obj (index ≥ 0, else "MOVE_OBJ : numéro positif") gets src's position (0 = self) | new | 36 |
| 2E | PALETTE | c idx, c r, c g, c b, b – | 1ED1 | idx 0..15 set colour (and remember it at `[0x24BA]`); idx<0 add to base colour −idx−1; 20 = restore the saved palette; 21 / 22 = sky / ground colours (`[0x85A]`, `[0x85B]` + RGB, saved in saves). Scripts use it for day/night cycles | new | 455 |
| 30 | STASH | b first, b last | 20CB | confiscate inventory items first..last into `[0x2890]` (max 50) | new | 35 |
| 31 | UNSTASH | – | 2811 | give them back | new | 2 |
| 33 | ANIM_START | b seq, b flags, b link | 21B5 | 2D overlay animation table `[0xF6]` (16 bytes per sequence; player `0357:06D4`). flags: 1 loop, 2 start seq `link` at end, 4 draw while stopped, 8 CALL label `link` at end | new | 141 |
| 34 | ANIM_SET | same | 21B5 | set flags/link without restarting | new | 13 |
| 35/36 | ANIM_STOP/RESUME | b seq | 2250/226F | | new | 58 |
| 37 | HOTSPOT | b i, b on | 22B4 | enable/disable 2D hotspot rectangle i (sign of its x2, `[0x18DC]`) | new | 9 |
| 38 | SOUND_SRC | w obj | 2334 | source object for the next SOUND (`[0x18D8]`) | split from GE SOUND | 0 |
| 39/3A | SOUND_LOAD/FREE | b snd | 2355/2369 | preload / free a sample (`031F:00D7` / `01CF`) | new | 10 |
| 3B | PICTURE | b str, b y, b h | 275E | load the picture whose file name is level string `str` (0 = default `DS:24AA`) and copy its rows 0..h−1 into rows y..y+h−1 of the **world sprite-sheet surface** `world+0x5E` (`2524:088F`). The scripts swap the creature/NPC bands (`1H*`/`1B*` at y 68/69 and 134/135) on the district entry actions WORLD 100..110, and whole sheets (`1MOND1`, `1MOND2B/C`). Corrected 2026-10-03; it was read as "HUD side panels" | new | 60 |
| 3C | VIEW_MODE | b m | 237F | `[0x2832]` 0/1/2; switches the 3D view off/on (`0BE3:05CD` / `057C`); saved | new | 117 |
| 3E | SET_ENTRY | b code | 23CD | re-entry code `[0x25DA]` (section 5) | new | 28 |
| 3F | SAY | w dlg, w radius | 23DC | queue a `DIALOG<L>.DAG` line (queue of 10, `[0x27F6]`). It plays while the player stays within `radius` of the place where it was queued (`0FA4:1021` → `0306:0005`) | new (GE dialogue was NPC-driven) | 93 |
| 40 | SAY_CLEAR | – | 2650 | empty the queue | new | 19 |
| 41 | SET_GVAR | b n, b v | 1AB7 | global var n (1..100, `[0x24EB+n]`) = v | new | 113 |
| 42 | CALL_VAR | w x, b base | 25D2 | CALL label (var(x) + base): a switch on a variable | new | 27 |
| 43 | INC_VAR | w x | 2483 | x<0 object var ++, x>0 global var ++ | new | 34 |
| 44 | SET_CLICK_ACTION | w x | 25D2 | `[0x254A]` = var(x) + 50: the action code sent by 2D hotspot clicks (default 99, `0357:06BC`) [L] | new | 5 |
| 45 | SET_GLOBAL_TIMERS | b v | 2475 | `[0x280C]`: enables key-0 AT triggers; saved | new | 8 |
| 46 | AFTER | b frames, b label | 265E | one-shot CALL after n frames (list of 10, "Trop de AFTER") | new | 34 |
| 47 | NOP | – | 2A9F | the common next-instruction exit (END is tested before dispatch) | new | 1 |
| 48 | ACTOR_ATTACH | w obj, w v | 24FD | actors of obj: `+0x5E` = v (0 → −1). 1 sets `[0x1B1]` (player carried by the actor: lifts, vehicles); leaving state 1 calls `07B9:269B` [L] | new | 20 |
| 4A | AFTER2 | b t, b label | 26CC | one-shot CALL after t timer units (clock `[0x268E]`, list of 10, "Trop de AFTER2") | new | 23 |

Error slots: 0x01, 0x0D, 0x0F, 0x10, 0x15, 0x1A, 0x1B (the event numbers, as in GE), 0x13, 0x28, 0x29, 0x2A,
0x2F, 0x32, 0x3D and 0x49.

**EXTERN sub-functions (`1631:397C`, jump table `cs:3D15`).** If sub is 4 or 5, the calling script stops
(`10BD..10CD`).

**Corrected 2026-10-03** (jump table `cs:3D15` read from EMPIRE.bin; the first version had subs 7..12 shifted by
one). Full table with handlers: [opcodes_age.md](opcodes_age.md).

| sub | action | GE SPECIAL |
|---|---|---|
| 1 | NPC[a].fire_period (`+0x1B`) = b | 1 = aggression += v |
| 2 | NPC[a].sway (`+0x16`) = b | 2 = fear += v |
| 3 | `[0x245C]` = −2: leaves the game loop, end of game. **Unused in the data** | 3 = end of game |
| 4 | go to level (a, b) and first **cache the current level** in SAVED.GAM (`[0x278A]` = 1 → `14D0:0FC5 → 116C:2951(-1)`). Ignored while `[0x806]` (dead) | 0 = teleport (planet, badge) |
| 5 | go to level (a, b) without caching (the level is fresh next time) | – |
| 6 | global var[a+1] = b | – |
| 7 | NPC[a].mode = b immediately (`3A10`) | – |
| 8 | NPC[a].mode = b once the dialogue queue is empty (immediately if the mode is already 0); one pending change (`39CE`, applied at `0FA4:11D3`) | – |
| 9 | time of day `[0x96F]` = a (`3A84`) | – |
| 10 | `[0x863]` = a: 1 freezes the player keys/HUD (`07B9:13CA`) and movement (`07B9:04CB`) for cut-scenes; also set on death (`3A8D`) | – |
| 11 | reload the world sprite sheet and its RXY from level string a (`3B8B`); unused in the data | – |
| 12 | hide every dead NPC and dead creature (hp = 0) (`3A96`) | – |
| – | – | 4 = hide two objects on the 2nd visit |

**FX** (`1631:0936`). The bit/val encoding matches GE: 99/99 clears; bit 0 is visibility through instance
flag 0x8000, val 0 hides; bit 5 sets the global `[0x861]` (0, 99 → −1), now a blinking countdown
(`1DEE:1881`). AGE keeps flags for only **4 objects at a time** (LRU slots `[0x2682..0x2688]`, flags
`[0x25E6]`, values `[0x2786]`, params `[0x25EE]`). A fifth FX object evicts the oldest. As in GE, bits 3/8/11 start the
parameter at 0x20 and bits 4/10 start it at 0x80 (`cs:0BA8`).

## 7. Levels

The "planet" digit is really an area number. Sizes are of the numeric file; strings are per language
(A shown). 3D levels have a `.3DW`. `M2_09.3DW` has no DAT: `0357:000D` loads it as a stand-alone 3D
scene during some transitions [L]. ✔ = sets re-entry codes.

| level | DAT bytes | type | NPCs | triggers | code | role (from strings and scripts, paraphrased) |
|---|---|---|---|---|---|---|
| M3_00 | 780 | 2D (h 150) | 0 | 4 | 36 | **game start** (default start level `[0x245C]` = 3, `10C3:0030`): arrival sequence with two dialogue lines. At the end of the sequence → M1_00. Esc probably skips to M1_00 (`0357:0E5C` sets level 1/0) [L] |
| M1_00 | 10648 | 3D | 35 | 282 | 5783 | capital city on the planet Kaiser (guards, merchants, Teknos, Rachnou priests, Gremlins, Kali mercenaries; express/TK transit stations; distributors; day/night palette cycle). Doors to the bar, Tekno district, governor's palace (cache) and Rachnou church. ✔ 100..110 |
| M1_01 | 1266 | 3D | 2 | 17 | 305 | prison block (a mercenary guard, the prisoner priest Saar Soufi) → M6_03 (interrogation) or M6_04 |
| M6_00 | 2190 | 2D (h 140) | 0 | 79 | 708 | Centaurians bar: contact who tells that the player's friend Dale has vanished and that a Gravitik bomb is needed → M1_00 |
| M6_01 | 1379 | 2D | 0 | 34 | 347 | Tekno district: the Teknopopesse wants the DARC (anti-robot disruptor) in exchange for the Gravitik bomb; gives a fusion gun → M1_00, or M5_00 |
| M6_02 | 1532 | 2D | 0 | 40 | 440 | governor Konrad Lonasi's palace: audiences, warnings, punishment → M1_01 (prison) or M1_00 |
| M6_03 | 1253 | 2D | 0 | 24 | 321 | interrogation room → M1_00 |
| M6_04 | 1436 | 2D | 0 | 36 | 384 | Rachnou church: the priests send the player to Monh the hermit in the desert and to free Saar Soufi → M5_00 or M1_00 |
| M5_00 | 886 | 2D (h 140) | 0 | 8 | 114 | transport ship view: three routes, chosen from gvar 21/23/45 (desert M4_00, back to the city M6_04/M6_01, or near General Massadeh's fortress M2_00, which sets gvar100) |
| M4_00 | 5123 | 3D | 5 | 123 | 2988 | desert / island: Monh the hermit, wildlife, missiles, tracer; → M4_01 (obj 8) or the ship M5_00. ✔ 100..105 |
| M4_01 | 2596 | 3D | 7 | 61 | 1005 | robot complex: combat and guard robots, "U.B. 42", DARC operation; on success → M5_00. ✔ 100 |
| M2_00 | 8429 | 3D | 26 | 205 | 4676 | General Massadeh's fortress area: mines, quicksand, cameras, "lying contacts" logic puzzles, cops and polymorphs; a farewell line → M2_01. ✔ 100..108 |
| M2_01 | 760 | 2D (h 175) | 0 | 3 | 15 | final sequence: one dialogue (900) and an actor sequence; no exit, so this is probably the ending [L] |
| M9_00 | 715 | 2D (h 200) | 0 | 2 | 3 | death screen with random epitaph lines; forced by the engine when stat 3 reaches 0 (`14D0:04C8`, `0BC2`) |

**Story order (inferred from the transitions and global variables).**
1. Intro M3_00.
2. City M1_00, the bar M6_00 (the friend is missing), the palace M6_02 (governor).
3. The Tekno district M6_01 (the bomb is promised for the DARC) and the church M6_04 (go to the hermit, free
   the priest).
4. Prison M1_01 and interrogation M6_03 in some branches.
5. Ship M5_00 → desert M4_00 (hermit) → robot complex M4_01 (DARC) → ship.
6. Back to the city and the Teknos (bomb).
7. Ship → Massadeh's fortress M2_00 → ending M2_01.

Global variables track the progress: 20..24 per plot thread, 40/41 pending arrivals, 45 "DARC done",
90, 100 "Massadeh".

Level changes use **only EXTERN 4/5** (and the engine's death → 9). They are a level jump: they need no
item, unlike GE's teleport `SPECIAL 0` with a badge. Item checks are done before the jump with `IF_VAR` or
`IF_YESNO`, or by triggers keyed on the item use code (for example passes of kind 19/20/22 used on a door
object).

## 8. Saves and SAVED.GAM (`116C:2951` write, `116C:0991` read) [C]

Every save file is a fixed **22000-byte (0x55F0)** block. The writer errors with "Overflow Sauvegarde : %ld"
if the data is larger.
* `SAVED.GAM` (DS:0705) is the **one-level cache**:
  * It is written when a level is left with EXTERN 4 (`slot = −1`).
  * `[0x25C4]` = the cached level code and `[0x25DC]` = 1.
  * It is read back only if the player re-enters that same level in this session (`116C:09E6..09FF`).
  * The shipped `original age/SAVED.GAM` holds level 2/0 (M2_00), version 9. It is a developer left-over and
    is ignored, because `[0x25DC]` starts at 0.
* `EMPIRE_%d.SAV` (DS:070F) is a player slot. Loading reads it into memory (`116C:3543`), jumps to its level,
  writes it out as `EMPIRE.TRS` (DS:071D, `116C:1346`) and restores from that copy.

Layout. "slot only" fields are absent from SAVED.GAM.

| field | size | notes |
|---|---|---|
| planet, sub | u8, u8 | |
| *slot only*: global item table | 96 × 22 | ALL.DAT records with runtime state |
| version | u16 = **9** | else "Version Sauvegarde incorrecte." |
| player position | 3 × s32 | `[0x1AF2..0x1AFD]` |
| stash count `[0x864]`, `[0x96F]` | u16, u16 | |
| sky/ground colour overrides | 6 × u8 | `0x85A, 0x27F4, 0x27F5, 0x85B, 0x2822, 0x2823` (PALETTE 21/22) |
| stash list | 50 × u8 | op 0x30 |
| *slot only*: global vars | 100 × u8 | `[0x24EC]` |
| solid flags | 512 × u8 | `[0x18F2]`, per object |
| NPCs | u16 n + n × 38 | the whole NPC table |
| marker | u16 = **1234** | "Erreur de checksum" if wrong (checked 5 times) |
| actors | {u16 idx; 0x56 bytes of actor state from `+0x10`; s16 obj; s16 obj2}…, u16 −1 | only actors whose object is "dynamic" (`116C:0335`) |
| marker | 1234 | |
| zones | per zone: u8 (unused), u8 `+0x12`, u16 `+0x10` (id ±100 = on/off) | |
| marker | 1234 | |
| objects | {u16 idx; u16 flags `+8`; u8 var `+0xA`; u8 `+0xB`; transform (size by type, `[0x138C]`)}…, u16 −1 | |
| marker | 1234 | |
| re-entry code `[0x25DA]`, `[0x2832]` view mode, `[0x280C]` | u16, u8, u8 | |
| creatures | n × 26 | `[0x282A]` |
| player stats | 7 × u16 | `[0x204..0x211]` |
| *slot only*: hand slots | 3 × u16 + 2 × u8 | `[0x80D/80F/811]`, `[0x813]` twice (a bug: the same byte) |
| marker | 1234 | then zero padding up to 22000 |

Offsets in a slot file (checked 2026-10-04 on a 22000-byte `EMPIRE_n.SAV`): items 2..2113, version 2114, the
header position 2116 (s32 x, y, z in 1/256 units), stash count 2128, **clock `[0x96F]` 2130**, flash colours
2132..2137, stash 2138..2187, gvar n at 2187 + n; the player stats are the 7 words ending 8 bytes before the last
1234 marker (oxygen = marker - 18, survival = marker - 16). Loading puts the player at object 1's record in the
objects section (x, y, z as s32 units right after its index / flags / var bytes and 7 more bytes), not at the
header position. A slot file created on the host after DOSBox mounted the folder needs `RESCAN` (else
System_Err(-1)).

**Restoring.**
* The level is rebuilt from its DAT and 3DW, then this state is overlaid.
* `116C:0991` returns −2 if there is nothing to restore. That makes `116C:2551` fire 99/98 instead of the
  re-entry code + 89/88.
* After restoring, objects in state 2 receive `action 95` (`116C:1151`).

**Comparison with GE** (`SAVE_%02d.INF` + `EMPIRE.SAV` slot index):
* GE dumped the whole MONDE .DAT image, because the file *was* the state.
* AGE never writes the DAT. It saves a compact state stream with version and checksum markers, plus the global
  item table and 100 global variables.
* AGE adds the automatic per-level cache (SAVED.GAM), which GE did not need with only 3 worlds.
* EMPIRE.TRS is new.
* The overlap analysis puts GE `0C0D` (save code) at only ~20 % shared code, which agrees with this.

## 9. Parse status of the GE tools on AGE files

| tool | result |
|---|---|
| `reveng ge/tools/monde_dat.py` | **fails** on every file. `parse()` dies on the file name (it expects `MONDE<n><v>`). `detect_layout()` rejects all 14 files ("unrecognised MONDE layout"), because the damage matrix is gone and the table order differs |
| `reveng ge/tools/pgm_disasm.py` | `parse()` "succeeds" on M1_00 but reads garbage: the 0x70-byte matrix + GE order gives 211 bogus triggers and leaves 8302 bytes unread. It raises `struct.error` on M6_00 |
| `reveng ge/tools/world3dw.py` (for object names) | rejects every AGE `.3DW` ("not a v10 .3DW"), so the AGE listings show raw object numbers |
| `reveng age/tools/level_dat.py` (new) | all 14 levels + ALL.DAT consumed exactly; every script decodes and every trigger offset is valid. The operand lengths agree with the exe's own skip table `cs:2AAE` (asserted per instruction) |

## 10. Key addresses

| address | role |
|---|---|
| `116C:1201` | level loader (file names, 3DW, DAT, entry events `116C:2551..2597`) |
| `1631:082D` / `1631:0000` | read level DAT + strings / walk tables |
| `1631:085E` / `1631:071B` | read ALL.DAT + ALL_<L> / walk |
| `1631:08CC`, `1631:088F` | free level / free global buffers |
| `1631:0BBA` | VM (jump table `cs:2B44`, skip lengths `cs:2AAE`) |
| `1631:0936` | FX |
| `1631:2D57` | trigger key matcher (id folding) |
| `1631:2BDA` `2C6B` `2CFC` `2DFF` `30AB` `3678` `3702` `389C` `390C` | event dispatchers ZI ZO label A Z O D ES EP |
| `1631:31DD` / `1631:32B2` | AFTER2 / AFTER + EV/AT processors (per frame from `14D0:0295`) |
| `1631:397C` | EXTERN |
| `116C:2951` / `116C:0991` / `116C:3543` | save write / state restore / slot load |
| `2011:0000` | NPC AI |
| `0357:06D4` | 2D animation sequencer (ops 0x33..0x36) |
| `0FA4:1021` | dialogue queue (op 0x3F) |
| `14D0:0F56..1011` | level-change and death handling in the main loop |
