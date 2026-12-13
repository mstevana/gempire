# MONDE*.DAT — world logic / game-state file (Galactic Empire, Coktel Vision 1990)

Files: `MONDE{1,2,4}{A..E}.DAT` in `EMPIRE.STK` (extracted to `extracted/EMPIRE/`).
Parser: `tools/monde_dat.py` → `assets/worlds/MONDE<n><v>_entities.json` (all tables, named fields,
per-trigger disassembly), `MONDE<n><v>_summary.csv` (one row per NPC / item / trigger) and
`MONDE<n><v>_script.txt` (readable script listing annotated with 3DW model names).
The parser consumes all 15 files to the last byte.

Addresses refer to `asm/EMPIRE.asm` (DS = 0x3D54). EMP2.EXE and EMP3.EXE contain the same loader and
the same script interpreter (EMP2 `0E54:xxxx` = EMPIRE +1 byte, EMP3 `0DE2:xxxx` = EMPIRE `0E4F` +7 bytes;
jump tables identical), so everything here applies to all three planets.

Confidence tags: **[C]** certain (read directly from the code), **[L]** likely (strong evidence),
**[G]** guess.

## 1. What the file is

`1B7D:060C` (world loader) builds `"MONDE%d%c"` (`1E5D:0D81`, `%d` = planet, `%c` = language letter) and loads
`<name>.3DW` (geometry and objects, see `format_3dw.md`), then `<name>.DAT` via `0E4F:0363`:

* `33B7:0FFD` returns the file size (kept in `[0x258E]`), `359B:000F` reads the whole file into one buffer
  (`[0x256C]`), and `0E4F:0005(buf, alloc=1)` walks it and stores far pointers to every table in globals.
  **Nothing is copied: the game plays directly on the file image.**
* Saving writes `[0x258E]` and the whole buffer back unchanged (`0E4F:0300`, called from `0C0D:1C22`).
  Loading a save reads it back and re-runs `0E4F:0005(buf, 0)` (`0E4F:0326`, from `0C0D:09E9`).
  So MONDE*.DAT is the *initial game state* of a planet: NPC hit points and moods, item locations,
  runtime fields (all 0 in the files), and the planet's event script.

Language letter (`1E5D:0D4B`, table at `cs:1082`): command-line `L0`→`B`, `L1`→`E`, `L2`→`A`, `L3`→`D`,
`L4`→`C`. GO.EXE (`0622:0156`) only offers "[A] Français" → `L0` and "[B] Deutsch" → `L1`, so the shipped game
only ever loads **B (French)** and **E (German)**. A/C/D are left-overs from an older build (section 9).

## 2. Layout (loader `0E4F:0005`) [C]

All values are little-endian, and there is no padding between tables.

| # | size | global | content |
|---|---|---|---|
| 1 | 0x70 | `[0x2574]` | **damage-multiplier matrix** u8[8][14] (section 3) |
| 2 | u16 | `[0x2558]` | always 525. Read by `2243` only: unknown [G] |
| 3 | 0x64 | `[0x2230]` | **params block**, 50 × s16 (section 4) |
| 4 | u16 n + n×s16 | `[0x2556]`/`[0x2560]` | **list A**: object ids (section 7) |
| 5 | u16 n + n×s16 | `[0x255A]`/`[0x2564]` | **list B**: object ids (section 7) |
| 6 | u16 n + n×46 | `[0x2D7C]`/`[0x2D78]` | **NPC table** (section 5) |
| – | u16 | – | *old A/C/D layout only*: an extra word (always 0) |
| 7 | u16 n + n×4 | `[0x257C]`/`[0x2580]` | **zone spawn weights** (section 7) |
| 8 | u16 nMsg, u16 nSnd | `[0x3274]` = nSnd | string counts (the strings themselves come last) |
| 9 | u16 n + (n+60)×14 | `[0x2BD2]`/`[0x2594]` | **item table**, n used and 60 spare slots (section 6) |
| 10 | u16 n + n×8 | `[0x2578]`/`[0x21C8]` | **table E** (section 7) |
| 11 | u16 n + n×4 | `[0x21CC]`/`[0x2228]` | **table F** (section 7) |
| 12 | u16 n + n×6 | `[0x90]`/`[0x222C]` | **table G** (section 7) |
| 13 | u16 n + n×10 | `[0x257E]`/`[0x258A]` | **table H** (section 7) |
| 14 | u16 n + n×6 | `[0x2588]`/`[0x2568]` | **trigger table** (section 8) |
| 15 | u16 len + bytes | `[0x2584]` | **event-script bytecode** (section 8) |
| 16 | nMsg × ASCIIZ | `[0x2570]` (far-ptr table, allocated) | messages / item and NPC names (CP437) |
| 17 | nSnd × ASCIIZ | `[0x255C]` | sound table: `"*NNNAME.SND"`, NN = sample slot (`20C2:0099`); "" = none |

At load time the loader also clears NPC `+0x28` and `+0x1E` (`0E4F:02B5`) and adds params `+0x2A` to player
stat 5, clamped to 63 (`0E4F:02E1`). The world loader then grows the item count by 40 + 20 spare slots
(`1B7D:1011`, `1B7D:10B8`), and a restored save gets +60 (`0E4F:035D`).

**Garbage bytes.** B and E differ in some bytes that no code reads: item byte 13, zone-weight byte 3 and
table-H byte 9. They hold uninitialised memory from the editor, which wrote word-aligned C structs. Records
of 13, 3, 9 and 45 bytes were each padded to an even size.

## 3. Damage-multiplier matrix (bytes 0x00–0x6F) [C]

`1585:1CB3(weaponType, armourClass)` returns `hdr[armourClass*14 + weaponType - 1]`.
`1585:1F3F` (projectile hit on an NPC) applies `damage = multiplier × weapon_damage`, where weapon_damage is
NPC `+0x24`, or the player's weapon item. Rows are the NPC armour classes (NPC `+0x05`) and columns are weapon
types 1..14 (item `+8` / NPC `+0x22`). Columns 7 and 8 hold 200/240 for most classes, so those weapons kill
almost instantly. Kills by types 7/8 raise the *neutralised* event (0x60) instead of *killed* (0x62).

MONDE1B row 0: `1 1 6 1 10 6 200 240 2 4 20 6 10 12`.


## 4. Params block (0x64 bytes, `[0x2230]`), s16 by byte offset

Values are given as MONDE1B / 2B / 4B. Offsets 0x2C..0x62 are 0.

| off | 1B/2B/4B | name | evidence | conf |
|---|---|---|---|---|
| 00 | 300 | animal_detect_range | → `[0x2328]`, `03A5:3A36` | L |
| 02 | 25 | animal_contact_range | → `[0x232A]`, `03A5:1320` ("No Steak !") | L |
| 04 | 30/20/15 | animal_state_timer (u8) | → animal +0xB on hit/contact, `03A5:1CB9` | G |
| 06 | 1/3/1 | turret_laser_damage (u8) | damage of the kind-12 shot fired by laser turrets (zones ≥ 300), `1F65:107B`; the only reader. Not a fence-touch shock | C |
| 08 | 75 | talk_range | `07A4:09C1` ("Interlocuteur hors de portée") | L |
| 0A | 75 | reach_range | `07A4:1F1C` ("Objet hors d'atteinte") | C |
| 0C | 180/180/200 | npc_sight_range | `1585:03E7` | L |
| 0E | 30/20/150 | npc_fire_cooldown (u8) | → NPC +0x23, `1585:1040` | L |
| 10 | 175 | oxygen_drain_period | ticks per oxygen point, `1B7D:02A9` | C |
| 12 | 3 | fatigue_period | `07A4:02A6` | G |
| 14 | 50 | proximity_margin | margin of the proximity action 97: fires when \|dx\| and \|dz\| < model `+0x12` (.3D header word 5) + this, `1B7D:1DBF` | C |
| 16 | 5/5/10 | damage_base | → `[0x257A]`; damage = matrix × base (`1585:1D94`) | C |
| 18 | 180 | animal_react_range | `03A5:1826` | L |
| 1A | 10 | max_objects_carried | `102F:2506` ("Plus de place dans l'inventaire") | C |
| 1C | 10 | max_weapons_carried | `102F:250F` | C |
| 1E | 5 | – | no reference found | ? |
| 20 | 120 | stun time, weapon kind 1 (Sphérogel) | `1585:1E13`, `1FE6`, `2397` | C |
| 22 | 60 | stun time, kind 2 (needles, sub-effect 0) | `1585:1E03` | C |
| 24 | 45 | stun time, kind 4 (Arachnopistol) | idem | C |
| 26 | 90 | stun time, kind 9 (Etourdisseur) | idem | C |
| 28 | 48 | stun time, kind 10 | idem | C |
| 2A | 64 | energy_bonus_on_load | added to energy (stat 5), clamped to 63, `0E4F:02E1` | C |

Stun times go to `[0x2348]` for the player, to NPC `+0x1E`, and to animal `+0x14`.
The word at 0x70 (`[0x2558]`, value 525 in every file) is a **horizon threshold**: `2243:15DA` draws the
far backdrop (`2D3F:0091`) only when the view range `[0x1280]` exceeds it [L].
## 5. NPC table (46-byte records, `[0x2D78]`) [C unless noted]

Humans and robots only. Animals live in a separate runtime array (22-byte records at `[0x2234]`, with
per-animal pointers at `[0x2150]`). The debug strings "Paral/Imob/Coll/CollJ/Steaking/SteakT/View/Turn/Attak"
and "A:%02d P:%02d B:%02d G:%02d" (`03A5:34D5`) belong to that animal AI. The AI is `1585:0042`, damage is
handled by `1585:1EC9`, dialogue by `17E4:2917`, and hover/HUD by `0A2F:1577` / `12CE:24BB`.

| off | type | name | meaning / evidence |
|---|---|---|---|
| 00 | u16 | obj_index | 3DW object index of the NPC's body (world+0 pointer array): position, heading, hit tests (`07A4:0923`, `1585:017A`, `1F65:0CEC`) |
| 02 | u8 | colour | EGA colour written into the model when drawn (`0A2F:15FA`). Alerted NPCs use colour 2 [L] |
| 03 | u8 | dialogue_char | speaker id matched against the character byte of the `DLG<n><v>.DAT` records (`17E4:0291`, `17E4:2B3E`). Also picks the talking-head library (`17E4:1AEC`): 1→FIGURD, 2→FIGURC, 3→FIGURB, 4→FIGURJ, 5/11→FIGURK, 6/9/12→FIGURL, 7/10/13→FIGURM, other→FIGUR |
| 04 | u8 | name_str | message index of the NPC's type name ("Human:%s (%03d/%03d)" `12CE:24FF`; `%s` in dialogue `17E4:023A`) |
| 05 | u8 | armour_class | row of the damage matrix |
| 06 | u8 | hp | life; 0 = dead (skipped everywhere) |
| 07 | u8 | hp_max | regeneration cap |
| 08 | s16 | rt_saved_heading | *runtime*: heading saved while the patrol path is suspended (`1585:033F`) |
| 0A | 18 bytes | rt_saved_orient | *runtime*: saved object orientation (`1585:0355`) |
| 1C | s16 | rt_target_heading | *runtime*: heading being turned to |
| 1E | s16 | rt_stun_timer | *runtime*: ticks the NPC stays frozen; stun weapons add params +0x20..+0x28 (`1585:1FA5`). Cleared at load |
| 20 | u8 | rt_engaged | *runtime*: 1 = patrol path (3DW behaviour script) suspended |
| 21 | u8 | aggression "A" | 0..10 (clamped in `1585:0001`). At 10 the NPC attacks and refuses to talk (msg "REFUS DE COMMUNICATION"). Rises while the player is near. Changed by dialogue and by script `SPECIAL 1` |
| 22 | u8 | weapon_type | 0 = unarmed; projectile kind (`1585:1CCF`) and damage-matrix column |
| 23 | u8 | rt_fire_cooldown | *runtime*: reloaded from params +0x0E after each shot |
| 24 | u8 | weapon_damage | damage per shot, before the multiplier |
| 25 | u8 | aim_tolerance | fires only when \|heading − target\| < value (degrees) |
| 26 | u8 | regen_rate | per tick: `random(18) < value` → hp+1 |
| 27 | u8 | move_speed | step = direction × speed >> 14 (robots 0–4, humans 5–7) |
| 28 | u8 | rt_talk_count | *runtime*: conversations so far; 0 = first-meeting text. Cleared at load |
| 29 | u8 | fear "P" | 0..10. At 10 the NPC flees and refuses to talk. A and P place the mood cursor in the dialogue window (`17E4:2824`) |
| 2A | u8 | ai_state | 0 idle/patrol, 1 attack, 2–9 walk countdown, 10 turning, 20 flee, 21–29, 30 avoid-turn |
| 2B | u8 | held_item | item index the NPC carries, sells or gives (`17E4:0A4C`); dropped at the body on death (`1585:2117`); 99 = none |
| 2C | u8 | unused | always 0, never read [L] |
| 2D | u8 | pad | alignment padding; absent in the 45-byte A/C/D records [L] |

When an NPC dies (`1585:1EC9`): hp = 0, its path stops, its 3DW object id is cleared (id 88 = "NPC"), the
`hit` event fires with param 0x62 (0x60 for weapons 7/8), and held_item is dropped.

## 6. Item table (14-byte records, `[0x2594]`)

The file stores `n` used records followed by 60 spare slots, which are zero in the file. At world load
(`1B7D:0D88..10CD`):
* The first 40 spares receive the inventory carried over from the previous planet (list `[0x30E2]`,
  `[0x9AD]` ≤ 40). Class ≥ 10 loses 10, and `+0xB` is set to 1.
* The last 20 spares are bound to 20 freshly allocated world objects (`[0x3134]`) for dynamic drops such as
  meat.
* Armed mines (class 1, object id 87) are listed in `[0x2EE0]`. They explode within 50 units (`1585:249E`).

| off | type | name | meaning / evidence | conf |
|---|---|---|---|---|
| 0 | u16 | class | inventory pocket: 0 object, 1 weapon, 3 armour, 4 detector (`102F:0083`). **+10 = held by an NPC** (NPC `+0x2B` points back to it); trading, giving or confiscating moves it ±10 (`17E4:0A48..0DD9`) | C |
| 2 | u16 | world_obj | 3DW object index of the item's model. 0 = virtual item ("Steak"/meat) (`0A2F:0DBA`, `0E4F:0AB0`) | C |
| 4 | u16 | name_str | message index (`0A2F:0E31`, `12CE:25CD`) | C |
| 6 | u16 | sound | sound played on use/fire, index into the sound table (`07A4:20AE`). ≥ 0x80 = music-driver effect 0x100−v | C |
| 8 | u16 | kind | per class: **weapon** = damage-matrix column (1 Sphérogel, 2 Lance-aiguilles, 3 Lance-gaz, 4 Arachnopistol, 5 Fusil à fusion, 6 Lance-flammes, 7 Grenade, 8 Mine, 9 Etourdisseur, 10 ?sonic, 11 NPC-only, 12 Laser léger, 13 Laser lourd, 14 Fusil Gauss; fired by `102F:1220`). **armour** = damage-matrix row (1 antichoc, 2 antigaz, 3 antison, 5 antifeu, 6 antilaser, 7 = antichoc in world 2). **object** = use handler (`07A4:2551`, table `07A4:27F3`): 1 traceur (radar beacon), 2 oxygen, 3 psycho, 4 recharge, 5 thermal regulator, 6 sets `[0xE28]`, 8 key, 9 badge, 10 exit badge, 11–17 access cards, 20 pass, 21 meat. Key-type kinds are what an `action` trigger receives as its param when the item is used on an object (`07A4:20D7`) | C |
| A | u8 | charge | object: units left (oxygen 40, recharge 64) or energy cost (psycho, regulator). Weapon: energy per shot. Armour: stored armour charge ↔ stat 0 (`102F:0004`) | C |
| B | u8 | in_inventory | 1 = carried by the player (`102F:249A`; script ITEM_PUT/ITEM_TAKE; teleport check). The starting weapon (Etourdisseur, 1B item 6) has 1 | C |
| C | u8 | param | detector: detector-mode index (table H). Weapon kind 2 sub-effect: 0 stun, 1 NPC forgets (talk count = 0), 2 aggression −1, 3 aim ×2. Mine: blast parameter `[0x2D76]`. Other classes: not read | C (classes 4 and 1) |
| D | u8 | pad | garbage | C |

## 7. Other tables

**List A** (`[0x2560]`): object ids of the **rooms** (house interiors: MAISON/MAISNEW/MAIMAIRE/HOME2). Their
objects get a precomputed world-space XZ box (`20C2:06AC`). `20C2:031E` is not a collision test: it tags every
moving or visible object with the room it stands in (instance `+0xB` = room + 1), and the renderer uses the tag.
Values: 1B/2B = 151/183, 150; 4B = 150. [C]

**List B** (`[0x2564]`): object ids drawn in the first, unsorted render pass as ground/backdrop.
`20C2:02DB` sets object +0xB = 0xFF, and the renderer checks it at `2877:05D7`. [L]

**Zone spawn weights** (`[0x2580]`, 4 bytes): `{s16 zone_id; u8 weight; u8 pad}`. `03A5:3777` sums the
weights of the 3DW zones containing a candidate animal spawn point, and uses 50 when no zone matches.
1B: zone 99 → 0, zone 103 → 100. 2B: none. 4B: zones 21–24 and 50. [L]

**Animals** (runtime: 8 slots of 22 bytes at `[0x2234]`). Animals are assembled from 3 "part" objects
that sit in the off-map store.
* **Table E**, animal variants (8 bytes), used by the spawner `03A5:29xx`:
  `{u8 e0 (→ animal +0xC, unknown); u8 behaviour_mode (→ +0xF, switch at 03A5:098D);
  u16 part1_obj (also the race key); u16 part2_obj; u16 part3_obj}`.
* **Table F**, part → value (4 bytes): `{u16 part_obj; s16 value}`, looked up by `03A5:03E4`
  (error "Partie d'animal non définie"). For part2 the value is the animal's damage-matrix row (+7);
  for part3 (the legs) it is the animal's **movement speed** (+9, `03A5:29F5..2A10`): each step is
  `m · speed >> 14` (`03A5:09DC..09F9`).
* **Table G**, races (6 bytes): `{u16 race_obj; u8 satiety (→ +0xD, 0..20, meat +10);
  u8 aggressiveness (→ +0xE, 0..10);
  u8 attack_kind (→ +0x10, projectile kind: 3 gas, 2 needles, 4 web, 6 flame); u8 pad}`, looked up by
  `03A5:0433` (error "Race d'animal non définie").
* **Race alarm** when the player shoots an animal (`102F:1CB9..1E2C`): every *other* used animal slot
  (`[0x21E2+i]` ≠ 0, no hp test, so corpses and eggs count) with the same variant byte `+2` as the shot animal:
  aggression `+0xE`: unchanged if it is 11, else `a = ((a+1)·6)/5` capped at 10; mood `+0xD`: −1 unless it is 20,
  and a value below 0 wraps to +20. [C]
* The debug line "A:%02d P:%02d B:%02d G:%02d" (`03A5:34D5`) prints animal +0xE, +0xD, +0xB and +1.
* The animal AI states "Paral/Imob/Coll/CollJ/Steaking/SteakT/View/Turn/Attak" are traces in `03A5:0906..1E82`.
* Confidence: C for the lookups, L/G for the individual meanings.

**Table H**, detector/radar modes (10 bytes), drawn by `2243:03C0..0EC9`:
`{u16 name_str; u16 min_id; u16 max_id; u8 flags; u8 bg_colour; u8 blip_colour; u8 pad}`.
* The detector shows every object whose id is between min_id and max_id. Index 0 is a null entry.
* flags: 1 blink, 2 dots vs shapes, 4 redraw on move, 8 invert, 0x10 track position [L].
* World 2 modes: Radar 150–199, animals 99, formecs (NPCs) 88, weapons 900–989, mines 87,
  material 798–899, projectiles 997.

## 8. Triggers and event scripts [C]

> **Correction (coordinator, 2026-09-28): the polarity of instance flag 0x8000 is "present/visible", not "hidden".**
> Every instance is allocated with 0x8000 set (`2CB1:00AE`). The radar draws only objects with it set (`2243:06BC`),
> and actor teardown sets it on all objects (`2A8E:1CA9`). At load, `1B7D:122D` clears it for the player body and
> `1B7D:137B` clears it for objects of items held by NPCs or carried. So:
> * **FX bit 0:** val 0 **hides**, val ≠ 0 shows.
> * **ITEM_PUT:** puts the item in the inventory and **hides** its object.
> * **ITEM_TAKE:** takes it out of the inventory and **drops it, visible**, at the player.
> * **SPECIAL 4:** on the second visit to planet 4, **hides** objects i and v: the teleporter terminal (124) and the cave
>   (228) that blocks the way to the Malkout. The B scripts call it as `SPECIAL 4 141 124` and `SPECIAL 4 228 0`,
>   so objects 141, 124 and 228 are hidden (object 0, the player placeholder, is already hidden).
>
> The rows of §8.2 and §10 below now use this polarity (updated 2026-09-30).
>

### 8.1 Trigger table (6-byte records, `[0x2568]`)

`{ s16 key; u8 event; u8 param; u16 script_offset }`. The offset is into the bytecode (row 15 of the section 2 table).

Each event has its own dispatcher. The dispatcher scans the table and runs matching entries through the
interpreter `0E4F:050E(offset, key, arg)`. **zone_contact, action, item, zone_enter and zone_leave run every
matching entry. hit and label run only the first match**: `hit` with a key ≤ 0 returns after the first match
(`0E4F:1C4C`), and with a positive key it runs the first match per object of that id and then moves to the next
object (`0E4F:1B93`); `label` returns after the first match (`0E4F:17A4`). So a specific `hit` trigger earlier in
the table hides a generic `hit key=0` handler behind it. When debugging is on (`[0xE2A]`), it prints a trace
string, and those strings give the event names:

| event | trace | dispatcher | key | param | raised by |
|---|---|---|---|---|---|
| 0x01 zone_contact | `Z%d %d` | `0E4F:19A3` | zone id | object (0 = any) | `1F65:1180` (object moving inside a zone), script `ZONE_FIRE` |
| 0x0D label | – | `0E4F:1755` | label number | – | script `CALL` (not used in shipped data) |
| 0x0F hit | `D%d %d` | `0E4F:1AC2` | object | damage kind: 1..14 weapon type, **98 = killed**, **96 = neutralised** (weapon 7/8), 0 = any | `1585:1DA4` (player hit), `1585:1F6A`/`2387` (NPC hit), `1585:20EF`/`241F`/`2431` (NPC death), `03A5:3406` (animal death) |
| 0x10 action | `A%d %d` | `0E4F:180B` | object | action code, 0 = any | see below |
| 0x15 item | `O%d %d` | `0E4F:1A38` | item index | 1 = picked up (`102F:20FB`, `25CA`), 2 = put away/dropped (`07A4:0D10`), 3 = used (`07A4:20C2`, `2181`, `25B4`, `17E4:2B0F` given in trade) | inventory code |
| 0x1A zone_enter | `ZI%d` | `0E4F:164F` | zone id (3DW zone +0x10) | 0xFF (unused) | `1F65:11AF`, player entering a 3DW zone |
| 0x1B zone_leave | `ZO%d` | `0E4F:16D2` | zone id | 0xFF | `1F65:11DC` |

Action codes (`param` of event 0x10):
* **99 use/touch**: the player clicks the object with an empty hand (`07A4:20DE`), or the world starts as a
  new game (`key = -999`, `1B7D:1A10`).
* **98 low-detail world init**: `key = -999`. At world entry `1B7D:1A09` fires 99 when the detail setting
  `[0x1934]` ≠ 0 and 98 when it is 0 (`[0x1934]` is set by the CPU benchmark `33B7:1A6A`). It is not a
  "restored from a savegame" event: it fires at every world entry, *before* a pending save is loaded
  (`1B7D:1A29 → 0C0D:08EF`), and the load itself fires no script event.
* **97 near**: an object comes within a distance of the player (`1B7D:1E06`).
* **84 / 85 switched on / off**: the item selected in the weapon/object/armour slot is activated or
  deactivated. The key is the item's 3DW object (`07A4:085A`, `08C6`, `13B6`, `1DA3`).
* **other values** (9..20 in the data): item *use code* (item `+8`) when the player uses an inventory item
  on the object (`07A4:20D7`). Examples: a card or badge on a card reader, laser-link card 13/14/12 on the
  generator tables.

**Key convention** (`0E4F:17B0`, and the loops in every opcode that takes an object):
* **negative key**: `-index` of one 3DW object.
* **positive key**: object *id* (world+0x14), i.e. every object of that class.
* **0** as a trigger key matches any key (`0E4F:17BB`). As an object operand inside a script it means "the key the
  script was called with" (the `key` argument of `0E4F:050E`). That is "self" (the object) only for **action**
  and **hit** scripts. In zone scripts it is the zone id (or the zone *index*, when raised by `ZONE_FIRE`), and in
  item scripts it is the item index; no shipped script relies on that.
* **-999**: the world itself.
* In `FX`/`FX_OBJ`, **−12345** means the player's body object `[0x30E0]`, which is the id-99
  FORMEC01 object: #225 in MONDE1, #56 in MONDE2, #21 in MONDE4. Only the negative form works: a negative operand
  is negated and `0E4F:03CE` then swaps 12345 (0x3039) for `[0x30E0]` (`0E4F:0989..0994`, `03D5`); a positive
  12345 is looked up as an object id and matches nothing.

### 8.2 Bytecode (`0E4F:050E`)

Fetch `op = code[pc++]` and dispatch through the table at `cs:0x1601` (39 entries). `op 0` ends the script.
Ops 1, 0x0D, 0x0F, 0x10, 0x15, 0x1A and 0x1B abort with "Fichier PGM error.". Words are little-endian,
except the three 32-bit coordinates of MOVE, which are **big-endian**. The skip table at `cs:0x15B7` gives
each operand length. That table has 1 byte for op 0x11 and 3 for 0x12, but the handlers read 2 and 4 bytes:
an original bug, harmless because no script skips over them. Starting from byte 0, every trigger offset in
every file lands on an instruction start.

| op | mnemonic | operands | action (handler) |
|---|---|---|---|
| 00 | END | – | return |
| 02 | MSG | u8 m | show message m in the text line (`12CE:2251`) |
| 03 | SOUND | u8 s, s16 vs, s16 rate | play sample s from the sound table (`20C2:0008`). `\|vs\|` = count×1000 + source object (count = how many times the sample plays back to back, driver repeat `cs:[7F0]`; 0 = 0x7FFF, loops until the next sound; `0E4F:05B2`, `3909:00AD`): src 0 = self, **only if self is drawn** (src is replaced by self and goes through the same test, `0E4F:05CC..05ED` / `0610..0625` → `2851:0007`); 999 = anywhere (no test); otherwise the sound plays only when src is in the drawn-object list of the last frame (`[0x37DE]`, count `[0x39E4]`; `2851:0007` for an index, the inline id scan `0E4F:062F..0670` for an id). A source that is not drawn skips the sound and the script continues. For vs<0, src is an object index; for vs>0, src is an object id. `rate` = playback rate in Hz. Sound 2 plays with probability 1/20 |
| 04 | ZONE_OFF | u8 id | disable every 3DW zone with that id: id += 100 (0 = current zone) |
| 05 | ZONE_ON | u8 id | re-enable: id − 100 |
| 06 | ZONE_FIRE | u8 id | raise `zone_contact` for each zone with that id |
| 07 | ACTION | s16 obj, u8 a | raise `action` (a) on obj (0 = self) |
| 08 | WAIT | s16 ms | busy-wait ms (`33B7:1249`); 0 = flush pending key/mouse input instead (`0A2F:1A64`/`1A58`) [L] |
| 09/0A/0B | STAT_ADD/SUB/SET | u8 i, u8 v | player stat `[0xD90+2i]` += / −= / = v, then clamp and refresh the HUD (`20C2:0FE0`). Stats: 0 armour charge (0..49), 1 temperature (0..19, 10 = comfortable), 2 oxygen (0..19), 3 health (0..137), 4 fatigue? (kept ≤ health), 5 energy (0..63). Names are L, ranges C |
| 0C | CALL | u8 label | run the **first** `label` (0x0D) trigger with key = label (`0E4F:17A4`) |
| 0E | HIT | s16 obj, u8 kind | raise `hit` (kind) on obj |
| 11 | FX | u8 bit, u8 val | `0E4F:03CE(self, bit, val)` visual/state flag on self (see below) |
| 12 | FX_OBJ | s16 obj, u8 bit, u8 val | same on obj (−12345 = player; +12345 is a no-op) |
| 13 | REDRAW | – | redraw the 3D view and HUD |
| 14 | SPECIAL | s16 sub, s16 i, s16 v | `0E4F:1C5E`. sub 0: **teleport**. If item i is in the inventory (item `+0xB`), prompt "PRET POUR LA TELEPORTATION? O/N"; on Y clear it and set the next planet `[0x31CA]` = v (v = 4 also increments the Tiph-Ether visit counter `[0x3BA]`). Otherwise show msg 41 "ALLEZ CHERCHER LE BADGE!". sub 1: NPC[i].aggression += v. sub 2: NPC[i].fear += v (both clamp to 0..10, `1585:0001`). sub 3: **end of game** (`[0x31CA]` = −2). sub 4: if `[0x3BA]` ≥ 2, **hide** objects i and v (clear 0x8000, `0E4F:1DBB..1DED`; second visit to Tiph-Ether) |
| 16 | ITEM_PUT | u8 i | item i: `+0xB` = 1 (into the inventory), **hide** its 3DW object (item `+2`) |
| 17 | ITEM_TAKE | u8 i | item i: remove it from the hand/armour slots, `+0xB` = 0, make its object **visible** and move it to the player (`2851:01E7`) |
| 18 | MOVE_SELF | s32be x,y,z | set self position |
| 19 | MOVE | s16 obj, s32be x,y,z | set position of obj (index or every object with the id) |
| 1C | ACTOR_START | s16 obj | start the obj's 3DW behaviour script (actor `[0x129E]`, `2243:1C52(3,…)`) |
| 1D | ACTOR_STOP | s16 obj | stop it (`2243:1C52(2,…)`, actor+0x5A = −1) |
| 1E | ACTOR_GOTO | s16 obj, u8 label | jump the behaviour script to its `label d` instruction (3DW op 8), then start it. Fatal error −85 if not found. Doors use label 1 = open and label 2 = close |
| 1F / 20 | SOLID_ON / SOLID_OFF | s16 obj | add or remove the object in the collision map (`1F65:067C(world,obj,1/0)`). Used to open doors and to switch laser fences |
| 21 / 22 | ACTOR_FWD / ACTOR_REV | s16 obj | actor+0x64 = +1 / −1 (`0E4F:12C9..1387`). Read only by 3DW op 09 (stop): when the script stops, +1 makes the object solid and −1 removes it from the collision map (`1F65:067C` mode 1 / 0), then +0x64 is cleared (`2A8E:0668..06DA`). 3DW op 1A does not read it [C] |
| 23 | SET_VAR | s16 obj, u8 v | object instance byte +0xA = v. A per-object script variable, e.g. door open state or distributor used [C store, L meaning] |
| 24 | IF_VAR | s16 obj, u8 v | if obj.var ≠ v, skip the next instruction |
| 25 | SKIP | u8 n | skip the next n instructions |
| 26 | IF_YESNO | u8 want | wait for a key (O/Y/Enter = 1, N/Esc = 0). If the answer ≠ want, skip the next instruction |

**FX flags** (`0E4F:03CE`). Per object the game keeps a flag word `[0x2E94]`, a value byte `[0x2E90]` and
a parameter byte `[0x2E98]`:
* **bit, val = 99, 99**: clear all flags.
* **bit 5**: not per object; sets global `[0x3B8]` (0 → 0, 99 → −1, otherwise val).
* **other bits**: set the bit if val ≠ 0, clear it if val = 0, and store val. The renderer `0A2F:00F1..`
  reads the bits:
  * **bit 0**: visibility (instance flag 0x8000): val 0 **hides** the object, val ≠ 0 shows it.
  * **bits 3 / 8**: colour-cycling shade, using `[0x2E98]`.
  * **bits 6 / 7 / 9**: force colour 7 / 8 / 6.
  * **bit 11**: shrink toward the centroid by `[0x2E98]`/32.
  * **bits 1 / 12**: outline/edge drawing.
  * **bits 2 / 4**: blink.
  * Bits 3/8/11 start the parameter at 0x20, and bits 4/10 at 0x80.
  Scripts use these as visual effects. A dying NPC gets `FX 99 99; FX 9 99; FX 1 99; FX 12 99; FX 11 99`
  (brown, outlined, shrinking). [C mechanism, L/G per-bit look]

Typical patterns (MONDE1B):
```
T29 on action key=154 (door id 154) param=99
  IF_VAR 0 1 / SKIP 6            ; closed?
  SOLID_OFF 0 / ACTOR_GOTO 0 1 / SET_VAR 0 1 / SOUND 4 3154 0 / MSG "ATTENTION! ZONE INTERDITE!" / END
  ACTOR_GOTO 0 2 / ACTOR_FWD 0 / SOUND 4 2154 0 / SET_VAR 0 0 / END      ; close again
T4  on hit key=-299 (Officier des douanes body) param=98 (killed)
  FX 99 99 / FX 9 99 / FX 1 99 / FX 12 99 / FX 11 99 / SPECIAL 1 0 10 (soldier #0 aggression +10) / MOVE -369 ...
```

## 9. Language / version variants

**B (French) vs E (German): identical logic.** Every table, NPC record, trigger and script byte is the
same. The differences are:
* the translated message strings (same count and order),
* uninitialised padding bytes (item byte 13, zone-weight byte 3, table-H byte 9), which no code reads.

Sound names are identical. A remake can use one data set and swap only the string table.

**A = C = D (byte-identical): an older build.** They are French and cannot be loaded by the shipped
EXEs:
* **Format.**
  * NPC records are 45 bytes: the same fields without the trailing pad byte.
  * An extra u16 (always 0) follows the NPC table.
  * Everything else is identical.
  * `tools/monde_dat.py` detects this automatically: layout `old`.
* **Balancing** (params block, see section 4):
  * animal_state_timer: 15 → 30/20.
  * talk_range: 225 → 75.
  * npc_fire_cooldown: 20 → 30 (world 1), 30 → 150 (world 4); npc_sight_range 180 → 200 (world 4).
  * stun times for kinds 1/2/4/9: 60/24/24/36 → 120/60/45/90.
  * Damage matrix row 1, column 2: 1 → 0.
  * World 4 row 0, weapon 11: 20 → 10.
  * World 4 robots got +60 hp and regen 2 → 12. The stationary guard became an aimed weapon-11 turret
    (aggression 2 → 10).
  * The Malkout goes from fleeing (P 10, speed 6) to standing its ground (P 1, speed 2).
  * World 2 soldiers #10/#11 swapped armour and weapon.
* **Logic added in B:**
  * Every world gets an `action key=-999 param=98` handler: the **low-detail world init** (fired instead of 99
    when the detail setting `[0x1934]` is 0, `1B7D:1A09`), so low-detail machines get the same start-up
    state. It is not a savegame-restore handler.
  * World 1 and 2 get a "Objet d'art, ne pas toucher!" handler for id 270.
  * World 1: the trap (PIEGE, obj 303) is triggered by *use* (99) instead of *item switched on* (84).
  * World 2: the two counterweights ("Contrepoids" items 38/39, picked up) are replaced by *use* on the POID
    objects 472/474. An extra zone-118 handler is added. The `hit key=999 param=1..14` block is removed.
    The unused Malkout-voice strings ("LAISSE-MOI-NOUS TRANQUILLES, HUMAIN!", "Malkoutiach",
    "Malkoutardent", "Malkoutatops", "Malkoution") are blanked.
  * World 4:
    * A PSYCHO (psycho-amplifier) *switched off* handler.
    * Zone 130 opens a blind.
    * Leaving zone 113 shows "ZONE INTERDITE". That message was empty in A.
    * Leaving zone 115 (the world edge) drains health, oxygen and temperature (instant death).
    * The `hit key=184 param=7` handler is removed.

## 10. Entity catalogue (B/E data)

Positions are 3DW world units (Y points down). "obj" is the 3DW object index, cross-referenced with
`assets/worlds/MONDE<n>.json`. Objects at |x| or |z| > 1500 sit in the off-map *store*: they appear only
after a script `MOVE`, a trade, or a death drop. Complete per-trigger scripts are in
`assets/worlds/MONDE<n>B_script.txt`.

**Planet sequence (from the teleport scripts).**
* Planet 1 → planet 4: needs the exit badge, item 38.
* Planet 4 → planet 2: exit badge, item 10.
* Planet 2 → planet 4: exit badge, item 21.
* On the second arrival on planet 4 (`[0x3BA]` ≥ 2), `SPECIAL 4` **hides** objects 141/124/228 (the teleporter
  terminal and the cave that blocks the way to the Malkout), which opens the way to the Malkout.
* The game ends (`SPECIAL 3`) when the player uses the **Psycho** (object kind 3) on the Malkout
  (4B T75, "TU NOUS-M'AS DONC TROUVE, HUMAIN!").
* The start messages disagree with README's planet names: MONDE2 says "VOUS ETES DANS TIPH-ETHER" (the city)
  and MONDE4 says "VOUS ETES SUR ETHER" (the wilds, where the Malkout lives).

**Planet 1 logic highlights (MONDE1B).**
* **Arrival.** Zone 105 is the customs gate: it opens on enter and closes on leave with "VEUILLEZ PASSER A
  LA DOUANE". Zone 109 shows "PASSAGE OBLIGATOIRE AU BATIMENT NORD" until access card 41 is picked up.
* **House doors** (MAISON/MAISNEW, id 151) open their PORTE objects: astroport exit, customs, and the
  "FOUILLE OBLIGATOIRE" search building.
* **Badge readers** (BLIND01 obj 141/23/190/361) accept object kind 9 (badge) and remove the matching red
  laser fence (FILROUGE, id 163). Using reader 361 makes soldiers 4 and 18 hostile.
* **Card tables** (TABLE, id 807) accept access-card kinds 11/12/13/14. Each one drops a fence, consumes
  the card and hides its model.
* **Animal reserve.** Zone 111 warns on entry. Using the trap PIEGE (obj 303) frees the animals: laser id 168
  goes off and soldier 18 becomes hostile.
* **Distributors.** 7 DISTRIBU objects (id 202) each deliver one stored oxygen or recharge item once
  (`IF_VAR`/`SET_VAR`, `MOVE`).
* **Medi-bloc** (MEDIBL01, id 206) offers a "REVISION COMPLETE" that refills every stat.
* **Theft.** Picking up the radar (item 0), grenades or recharges raises the aggression of the soldier or
  merchant who owns them.
* **Kills.** Killing the customs officers (obj 299/300) brings reinforcements from the store (obj 368/369)
  and angers the other soldiers.
* **Hit handlers.** The player's body (obj 225) reacts to each weapon kind: freeze lowers temperature, gas
  drains oxygen, flame raises temperature. There are also handlers for every NPC (id 88) and every animal
  (id 999).

**Planet 2 (Tiph-Ether city) highlights.**
* The city is closed by laser fences (FILASER id 162/168, FILROUGE id 163).
* **Card tables** (id 807) take card kinds 11–17 and the pass (kind 20).
* **Generators** (GENER01, id 811) switch off force fields: zones 124, 117 and 123.
* **Tractor beams** (chamtrac, id 815) toggle zones 112/115. Those zones move the player's body along a
  behaviour path, with "ADIEU, SALE ESPION!".
* **Counterweights** (POID, id 893) open walls.
* The bridge (PONT00 obj 354) needs the key (kind 8).
* Invisible NULOS markers (id 899) drain oxygen or change temperature when the player is near: gas and
  heat areas.
* Many pickups raise a specific NPC's aggression (theft).
* Killing certain soldiers calms their partners (aggression −10).

**Planet 4 (Ether surface / Malkout) highlights.**
* Four Logimec guard robots start in the far corners (±2000) and are activated through their behaviour
  scripts when the Psycho is switched on or off (id 806).
* The mines (id 87) and a grenade (id 950) have hit handlers.
* **Teleporter terminal** (BORNE obj 124): "POSSEDEZ-VOUS UN BADGE DE SORTIE?" leads to planet 2.
* The medi-bloc is at zone 120.
* Leaving zone 115 (world edge) is fatal.
* Using the Psycho on any animal gives the Malkout's voice ("LAISSE-MOI-NOUS TRANQUILLES, HUMAIN!").
  Using it on the Malkout (obj 173) ends the game.
* **Animals.** 72 variants built from 3 parts. Races are keyed by objects 1/3/5/7/9/11. Spawning is
  weighted by quadrant zones 21–24 and 50.
* All 25 planet-4 item records start in the store. They reach the map only through trades, drops or
  scripts; the robots carry items 10, 16, 23 and 24. The player's own inventory arrives in the spare slots
  (section 6).

### Planet 1

Player start: obj #225 at [50, -10, 71], angles [0, 90, 0].

**NPCs**

| # | name | obj | pos (x,y,z) | head | hp | armour | weapon/dmg | A | P | speed | carries |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 0 | Soldat | 37 | (785, 0, -200) | FIGURD | 72 | 6 | 12/5 | 6 | 1 | 7 | - |
| 1 | Soldat | 38 | (-500, 0, -900) | FIGURD | 138 | 6 | 7/7 | 7 | 1 | 6 | - |
| 2 | Soldat | 39 | (-800, 0, 860) | FIGURD | 156 | 1 | 12/10 | 10 | 1 | 7 | - |
| 3 | Soldat | 40 | (-620, 0, 640) | FIGURD | 114 | 3 | 12/7 | 6 | 5 | 6 | - |
| 4 | Soldat | 298 | (475, 0, -500) | FIGURD | 132 | 1 | 11/10 | 9 | 1 | 7 | - |
| 5 | Soldat | 307 | (-760, 0, 410) | FIGURD | 132 | 6 | 3/10 | 2 | 1 | 6 | - |
| 6 | Officier des douanes | 299 | (735, 0, -200) | FIGURB | 72 | 0 | 12/5 | 4 | 4 | 1 | 40 Carte d'accès |
| 7 | Officier des douanes | 300 | (50, 0, 825) | FIGURJ | 108 | 0 | 12/5 | 4 | 4 | 6 | 7 Badge |
| 8 | Citoyen éthérien | 302 | (-100, 0, 600) | FIGUR | 126 | 0 | 3/10 | 4 | 4 | 6 | - |
| 9 | Citoyen éthérien | 308 | (-650, 0, -250) | FIGUR | 156 | 0 | 1/10 | 2 | 5 | 6 | - |
| 10 | Soldat | 309 | (-760, 0, 290) | FIGURD | 132 | 6 | 4/10 | 2 | 1 | 7 | - |
| 11 | Citoyen éthérien | 310 | (890, 0, 0) | FIGUR | 156 | 0 | 6/10 | 3 | 7 | 6 | - |
| 12 | Marchand | 311 | (835, 0, -800) | FIGURL | 108 | 0 | 4/5 | 4 | 6 | 6 | 36 Recharge |
| 13 | Marchand | 19 | (685, 0, -800) | FIGURM | 108 | 0 | 4/5 | 5 | 5 | 6 | 34 Recharge |
| 14 | Marchand | 85 | (-700, 0, -500) | FIGUR | 108 | 0 | 12/5 | 6 | 4 | 6 | 10 Détecteur d'animaux |
| 15 | Marchand | 43 | (-770, 0, -50) | FIGURL | 108 | 0 | 12/5 | 7 | 3 | 6 | 35 Recharge |
| 16 | Marchand | 35 | (-618, 0, -800) | FIGURM | 108 | 0 | 3/5 | 8 | 2 | 6 | 5 Ecran antichoc |
| 17 | Marchand | 22 | (-725, 0, 770) | FIGURK | 108 | 0 | 12/5 | 5 | 5 | 6 | 38 Badge de sortie |
| 18 | Soldat | 90 | (20, 0, -345) | FIGURD | 90 | 6 | 4/5 | 9 | 1 | 7 | 4 Carte d'accès |
| 19 | Soldat | 368 | (-1824, 0, 844) | FIGURD | 156 | 6 | 12/10 | 9 | 1 | 7 | - |
| 20 | Soldat | 369 | (-1872, 0, 844) | FIGURD | 156 | 6 | 12/10 | 9 | 1 | 7 | - |
| 21 | Logimec d'entretien | 1 | (570, 0, -880) | FIGURL | 156 | 4 | 12/10 | 10 | 0 | 3 | - |
| 22 | Logimec gardien | 301 | (410, 0, 865) | FIGURL | 156 | 4 | 6/10 | 10 | 0 | 3 | - |
| 23 | Citoyen éthérien | 326 | (224, 0, -52) | FIGURK | 156 | 0 | 0/10 | 1 | 5 | 6 | 37 Recharge |

**Items** (used slots; `store` = parked off-map until moved by a script or a trade)

| # | name | class | kind | charge | obj | pos | state |
|---|---|---|---|---|---|---|---|
| 0 | Radar | detector | 2  | 0 | 34 | (720, 0, -460) |  |
| 1 | Oxygène | object | 2 oxygen | 40 | 33 | (-1940, 0, 649) | store |
| 2 | Grenade | weapon | 7 Grenade | 1 | 30 | (-350, 0, -450) |  |
| 3 | Recharge | object | 4 recharge | 64 | 32 | (-2052, 0, 474) | store |
| 4 | Carte d'accès | object | 11 access card | 0 | 27 | (-1792, 0, -308) | held by NPC 18 |
| 5 | Ecran antichoc | armour | 1 antichoc | 50 | 28 | (-1743, 0, 736) | held by NPC 16 |
| 6 | Etourdisseur | weapon | 9 Etourdisseur | 2 | 36 | (-1871, 0, 745) | player starts with it; store |
| 7 | Badge | object | 9 badge | 0 | 26 | (-1806, -3, -490) | held by NPC 7 |
| 8 | Laser léger | weapon | 12 Laser leger | 3 | 322 | (680, 0, -460) |  |
| 9 | Ecran antilaser | armour | 6 antilaser | 50 | 29 | (-720, 0, 740) |  |
| 10 | Détecteur d'animaux | detector | 2  | 0 | 356 | (-1720, 0, 40) | held by NPC 14 |
| 11 | Oxygène | object | 2 oxygen | 40 | 150 | (-1940, 0, 602) | store |
| 12 | Oxygène | object | 2 oxygen | 40 | 285 | (-1940, 0, 414) | store |
| 13 | Oxygène | object | 2 oxygen | 40 | 286 | (-1940, 0, 466) | store |
| 14 | Oxygène | object | 2 oxygen | 40 | 287 | (-1940, 0, 550) | store |
| 15 | Steak | object | 21 steak (meat) | 0 | - | - | virtual (meat) |
| 16 | Recharge | object | 4 recharge | 64 | 312 | (-2048, 0, 588) | store |
| 17 | Recharge | object | 4 recharge | 64 | 313 | (-2048, 0, 524) | store |
| 18 | Lance-gaz | weapon | 3 Lance-gaz | 3 | 31 | (240, 0, -612) |  |
| 19 | Arachnopistol | weapon | 4 Arachnopistol | 1 | 320 | (-784, 0, 780) |  |
| 20 | Lance-flamme | weapon | 6 Lance-flammes | 3 | 321 | (784, 0, -932) |  |
| 21 | Steak | object | 21 steak (meat) | 0 | - | - | virtual (meat) |
| 22 | Steak | object | 21 steak (meat) | 0 | - | - | virtual (meat) |
| 23 | Steak | object | 21 steak (meat) | 0 | - | - | virtual (meat) |
| 24 | Steak | object | 21 steak (meat) | 0 | - | - | virtual (meat) |
| 25 | Etourdisseur | weapon | 9 Etourdisseur | 2 | 327 | (385, 0, 880) |  |
| 26 | Grenade | weapon | 7 Grenade | 1 | 318 | (370, 0, -150) |  |
| 27 | Grenade | weapon | 7 Grenade | 1 | 319 | (753, 0, 457) |  |
| 28 | Grenade | weapon | 7 Grenade | 1 | 314 | (-770, 0, -80) |  |
| 29 | Grenade | weapon | 7 Grenade | 1 | 315 | (-770, 0, -20) |  |
| 30 | Grenade | weapon | 7 Grenade | 1 | 316 | (700, 0, -770) |  |
| 31 | Grenade | weapon | 7 Grenade | 1 | 317 | (700, 0, -830) |  |
| 32 | Grenade | weapon | 7 Grenade | 1 | 53 | (-463, 0, 841) |  |
| 33 | Recharge | object | 4 recharge | 64 | 331 | (-620, 0, -830) |  |
| 34 | Recharge | object | 4 recharge | 64 | 330 | (-2048, 0, 652) | held by NPC 13 |
| 35 | Recharge | object | 4 recharge | 64 | 328 | (-2052, 0, 442) | held by NPC 15 |
| 36 | Recharge | object | 4 recharge | 64 | 329 | (-2052, 0, 410) | held by NPC 12 |
| 37 | Recharge | object | 4 recharge | 64 | 332 | (-2048, 0, 716) | held by NPC 23 |
| 38 | Badge de sortie | object | 10 exit badge | 0 | 354 | (-1728, 0, -436) | held by NPC 17 |
| 39 | Carte d'accès | object | 12 access card | 0 | 355 | (-820, 0, 350) |  |
| 40 | Carte d'accès | object | 13 access card | 0 | 347 | (-1792, 0, -404) | held by NPC 6 |
| 41 | Carte d'accès | object | 14 access card | 0 | 357 | (24, 0, 812) |  |

**Animals**: 8 variants (table E). Races (G): obj 7: satiety 10, aggr 5, attack kind 3, obj 9: satiety 10, aggr 5, attack kind 2, obj 11: satiety 10, aggr 1, attack kind 4, obj 13: satiety 20, aggr 10, attack kind 6. Zone spawn weights: zone 99 = 0, zone 103 = 100.

Part models: heads (part1) {TETE01.3D, TETE03.3D, TETE09.3D, TETE11.3D} × bodies (part2) {CORPS01.3D, CORPS04.3D} × legs/wings (part3) {PATTES01.3D}, 8 combinations.

**Detector modes (H)**: 1 "Radar" ids 149-199, 2 "Détecteur d'animaux" ids 99-99

### Planet 2

Player start: obj #56 at [0, -10, -30], angles [0, 0, 0].

**NPCs**

| # | name | obj | pos (x,y,z) | head | hp | armour | weapon/dmg | A | P | speed | carries |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 0 | Officier de police | 278 | (0, 0, -175) | FIGURB | 132 | 6 | 11/10 | 6 | 0 | 7 | - |
| 1 | Soldat | 390 | (752, 0, -39) | FIGURD | 150 | 6 | 12/10 | 10 | 0 | 5 | - |
| 2 | Soldat | 279 | (520, 0, 450) | FIGURD | 132 | 3 | 3/5 | 10 | 0 | 5 | - |
| 3 | Soldat | 281 | (595, 0, 600) | FIGURJ | 132 | 1 | 7/5 | 9 | 1 | 5 | - |
| 4 | Officier de police | 282 | (906, 0, 138) | FIGURB | 114 | 1 | 11/5 | 6 | 0 | 5 | - |
| 5 | Soldat | 165 | (150, 0, 850) | FIGURJ | 114 | 6 | 12/5 | 9 | 4 | 5 | - |
| 6 | Soldat | 434 | (250, 0, 750) | FIGURD | 114 | 3 | 4/5 | 10 | 3 | 5 | - |
| 7 | Soldat | 262 | (-110, 0, 896) | FIGURD | 114 | 6 | 12/5 | 9 | 0 | 5 | - |
| 8 | Citoyen ethérien | 280 | (350, 0, 560) | FIGUR | 114 | 6 | 7/5 | 2 | 8 | 5 | 41 Grenade |
| 9 | Marchand | 266 | (-810, 0, 510) | FIGURC | 114 | 3 | 6/5 | 5 | 4 | 5 | 7 Badge |
| 10 | Soldat | 269 | (-248, 0, -500) | FIGURD | 114 | 6 | 7/5 | 10 | 0 | 5 | - |
| 11 | Soldat | 270 | (-120, 0, -455) | FIGURJ | 114 | 1 | 12/5 | 9 | 1 | 5 | - |
| 12 | Marchand | 276 | (458, 0, 170) | FIGURC | 114 | 3 | 7/5 | 4 | 5 | 5 | 40 Grenade |
| 13 | Marchand | 277 | (668, 0, 170) | FIGUR | 114 | 1 | 7/5 | 4 | 5 | 5 | 50 Lance-aiguilles |
| 14 | Officier de police | 264 | (-384, 0, 809) | FIGURB | 114 | 3 | 12/5 | 6 | 5 | 5 | - |
| 15 | Marchand | 267 | (-815, 0, 210) | FIGURK | 114 | 3 | 3/5 | 5 | 4 | 5 | 30 Carte d'accès |
| 16 | Marchand | 268 | (-535, 0, -400) | FIGURL | 114 | 1 | 6/5 | 6 | 3 | 5 | 33 Carte d'accès |
| 17 | Marchand | 271 | (265, 0, -700) | FIGURM | 114 | 1 | 11/5 | 7 | 3 | 5 | 48 Psycho |
| 18 | Soldat | 272 | (650, 0, -850) | FIGURD | 114 | 6 | 1/5 | 10 | 0 | 5 | - |
| 19 | Soldat | 273 | (420, 0, -875) | FIGURJ | 114 | 6 | 5/5 | 9 | 1 | 5 | - |
| 20 | Soldat | 274 | (770, 0, -710) | FIGURJ | 114 | 3 | 12/5 | 9 | 1 | 5 | - |
| 21 | Marchand | 275 | (620, 0, -220) | FIGURM | 114 | 1 | 11/5 | 7 | 3 | 5 | 21 Badge de sortie |
| 22 | Soldat | 263 | (-850, 0, 900) | FIGURJ | 132 | 6 | 3/5 | 9 | 1 | 7 | 22 Radar projectiles |
| 23 | Soldat | 265 | (-680, 0, 525) | FIGURJ | 144 | 7 | 7/10 | 9 | 1 | 5 | - |
| 24 | Marchand | 415 | (0, 0, -120) | FIGURC | 108 | 3 | 7/6 | 2 | 8 | 5 | 0 Carte d'accès |
| 25 | Soldat | 429 | (-856, 0, -455) | FIGURD | 114 | 6 | 13/5 | 1 | 10 | 5 | - |
| 26 | Marchand | 431 | (105, 0, 650) | FIGURL | 114 | 1 | 7/5 | 2 | 8 | 5 | 34 Régulateur thermique |
| 27 | Soldat | 251 | (-1675, 0, 561) | FIGURJ | 126 | 6 | 12/5 | 10 | 0 | 5 | - |
| 28 | Soldat | 515 | (20, 0, -864) | FIGURD | 162 | 6 | 3/10 | 2 | 10 | 7 | - |

**Items** (used slots; `store` = parked off-map until moved by a script or a trade)

| # | name | class | kind | charge | obj | pos | state |
|---|---|---|---|---|---|---|---|
| 0 | Carte d'accès | object | 11 access card | 0 | 241 | (-1728, 0, 396) | held by NPC 24 |
| 1 | Carte d'accès | object | 13 access card | 0 | 242 | (125, 0, 620) |  |
| 2 | Carte d'accès | object | 12 access card | 0 | 243 | (380, 0, 550) |  |
| 3 | Clé | object | 8 key | 0 | 244 | (580, 0, 570) |  |
| 4 | Mine | weapon | 8 Mine | 1 | 454 | (560, 0, -564) |  |
| 5 | Mine | weapon | 8 Mine | 1 | 432 | (30, 0, 750) |  |
| 6 | Mine | weapon | 8 Mine | 1 | 433 | (-30, 0, 750) |  |
| 7 | Badge | object | 9 badge | 0 | 248 | (-1578, 0, -499) | held by NPC 9 |
| 8 | Laser léger | weapon | 12 Laser leger | 3 | 416 | (-1620, 0, -100) | store |
| 9 | Ecran antigaz | armour | 2 antigaz | 50 | 306 | (-337, 0, 546) |  |
| 10 | Sphère d'oxygène | object | 2 oxygen | 40 | 396 | (-1600, 0, 908) | store |
| 11 | Sphère d'oxygène | object | 2 oxygen | 40 | 397 | (-1536, 0, 908) | store |
| 12 | Sphère d'oxygène | object | 2 oxygen | 40 | 398 | (-1472, 0, 908) |  |
| 13 | Sphère d'oxygène | object | 2 oxygen | 40 | 399 | (-1600, 0, 844) | store |
| 14 | Sphère d'oxygène | object | 2 oxygen | 40 | 400 | (-1536, 0, 844) | store |
| 15 | Recharge | object | 4 recharge | 64 | 391 | (-1600, 0, 1036) | store |
| 16 | Recharge | object | 4 recharge | 64 | 392 | (-1600, 0, 972) | store |
| 17 | Recharge | object | 4 recharge | 64 | 393 | (-1536, 0, 972) | store |
| 18 | Recharge | object | 4 recharge | 64 | 394 | (-1536, 0, 1036) | store |
| 19 | Recharge | object | 4 recharge | 64 | 395 | (-1472, 0, 1036) |  |
| 20 | Détecteur de mines | detector | 2  | 0 | 440 | (624, 0, 160) |  |
| 21 | Badge de sortie | object | 10 exit badge | 0 | 441 | (-1568, 0, -404) | held by NPC 21 |
| 22 | Radar projectiles | detector | 2  | 49 | 442 | (-1536, 0, 188) | held by NPC 22 |
| 23 | Ecran antichoc | armour | 7 (row 7) | 50 | 443 | (-1568, 0, -52) | store |
| 24 | Ecran antilaser | armour | 6 antilaser | 50 | 444 | (-1632, 0, -52) | store |
| 25 | Etourdisseur | weapon | 9 Etourdisseur | 2 | 445 | (-1632, 0, -148) | store |
| 26 | Grenade | weapon | 7 Grenade | 1 | 446 | (-1632, 0, -212) | store |
| 27 | Lance-flammes | weapon | 6 Lance-flammes | 3 | 439 | (-1568, 0, -148) | store |
| 28 | Mine | weapon | 8 Mine | 1 | 253 | (-675, 0, 375) |  |
| 29 | Mine | weapon | 8 Mine | 1 | 254 | (-145, 0, -855) |  |
| 30 | Carte d'accès | object | 14 access card | 0 | 422 | (-1696, 0, -410) | held by NPC 15 |
| 31 | Carte d'accès | object | 15 access card | 0 | 427 | (-280, 0, 349) |  |
| 32 | Carte d'accès | object | 16 access card | 0 | 428 | (-792, 0, -20) |  |
| 33 | Carte d'accès | object | 17 access card | 0 | 421 | (-1692, 0, -499) | held by NPC 16 |
| 34 | Régulateur thermique | object | 5 thermal regulator | 0 | 239 | (-1705, 0, 202) | held by NPC 26 |
| 35 | Passe | object | 20 pass | 0 | 240 | (79, 0, -693) |  |
| 36 | Sphèrogel | weapon | 1 Spherogel | 3 | 458 | (-32, 0, 428) |  |
| 37 | Détecteur de formecs | detector | 2  | 0 | 436 | (576, 0, -226) |  |
| 38 | Steak | object | 21 steak (meat) | 0 | - | - | virtual (meat) |
| 39 | Steak | object | 21 steak (meat) | 0 | - | - | virtual (meat) |
| 40 | Grenade | weapon | 7 Grenade | 1 | 475 | (-1568, 0, -212) | held by NPC 12 |
| 41 | Grenade | weapon | 7 Grenade | 1 | 476 | (-1632, 0, -244) | held by NPC 8 |
| 42 | Détecteur d'animaux | detector | 2  | 0 | 437 | (-1632, 0, 188) | store |
| 43 | Radar | detector | 2  | 0 | 438 | (-1632, 0, 124) | store |
| 44 | Scanner de matériel | detector | 2  | 0 | 477 | (-1568, 0, 124) | store |
| 45 | Scanner d'armes | detector | 2  | 0 | 478 | (-816, 0, 476) |  |
| 46 | Ecran antifeu | armour | 5 antifeu | 50 | 479 | (-824, 0, -44) |  |
| 47 | Ecran antison | armour | 3 antison | 50 | 480 | (-432, 0, 828) |  |
| 48 | Psycho | object | 3 psycho | 1 | 481 | (-1696, 0, -580) | held by NPC 17 |
| 49 | Traceur | object | 1 traceur (radar beacon) | 1 | 482 | (-1632, 0, -580) | store |
| 50 | Lance-aiguilles | weapon | 2 Lance-aiguilles | 1 | 483 | (352, 0, 924) | held by NPC 13 |
| 51 | Laser lourd | weapon | 13 Laser lourd | 5 | 484 | (-880, 0, 508) |  |
| 52 | Fusil Gauss | weapon | 14 Fusil Gauss | 6 | 485 | (-1632, 0, -356) | store |
| 53 | Fusil à fusion | weapon | 5 Fusil a fusion | 5 | 486 | (608, 0, -388) |  |
| 54 | Arachnopistol | weapon | 4 Arachnopistol | 1 | 487 | (-1632, 0, -292) | store |
| 55 | Lance-gaz | weapon | 3 Lance-gaz | 3 | 488 | (-1568, 0, -292) | store |
| 56 | Grenade | weapon | 7 Grenade | 1 | 516 | (-832, 0, 172) |  |
| 57 | Grenade | weapon | 7 Grenade | 1 | 517 | (-832, 0, 236) |  |
| 58 | Grenade | weapon | 7 Grenade | 1 | 518 | (-304, 0, 716) |  |
| 59 | Grenade | weapon | 7 Grenade | 1 | 519 | (-512, 0, -852) |  |

**Animals**: none (tables E/F/G empty).

**Detector modes (H)**: 1 "Radar" ids 150-199, 2 "Détecteur d'animaux" ids 99-99, 3 "Détecteur de formecs" ids 88-88, 4 "Scanner d'armes" ids 900-989, 5 "Détecteur de mines" ids 87-87, 6 "Scanner de matériel" ids 798-899, 7 "Radar projectiles" ids 997-997

### Planet 4

Player start: obj #21 at [-256, -10, 64], angles [0, 180, 0].

**NPCs**

| # | name | obj | pos (x,y,z) | head | hp | armour | weapon/dmg | A | P | speed | carries |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 0 | Logimec gardien | 153 | (-2000, 0, -2000) | FIGUR | 204 | 6 | 13/10 | 10 | 0 | 4 | 24 Laser lourd |
| 1 | Logimec gardien | 154 | (2000, 0, -2000) | FIGUR | 192 | 1 | 5/8 | 10 | 0 | 5 | 23 Fusil à fusion |
| 2 | Logimec gardien | 155 | (-240, 0, -500) | FIGUR | 114 | 4 | 11/5 | 10 | 1 | 0 | 10 Badge de sortie |
| 3 | Logimec gardien | 156 | (2000, 0, 2000) | FIGUR | 174 | 5 | 11/5 | 10 | 0 | 6 | 16 Ecran antifeu |
| 4 | Malkout | 173 | (-3822, 0, -700) | FIGUR | 156 | 7 | 5/12 | 10 | 1 | 2 | - |

**Items** (used slots; `store` = parked off-map until moved by a script or a trade)

| # | name | class | kind | charge | obj | pos | state |
|---|---|---|---|---|---|---|---|
| 0 | Détecteur de formecs | detector | 1  | 0 | 140 | (-4784, 0, -340) | store |
| 1 | Oxygène | object | 2 oxygen | 50 | 135 | (-4752, 0, -276) | store |
| 2 | Grenade | weapon | 7 Grenade | 1 | 131 | (-4752, 0, -212) | store |
| 3 | Recharge | object | 4 recharge | 64 | 143 | (-4784, 0, -372) | store |
| 4 | Carte d'accès | object | 1 traceur (radar beacon) | 0 | 144 | (-4752, 0, -372) | store |
| 5 | Ecran antichoc | armour | 1 antichoc | 50 | 125 | (-4752, 0, -116) | store |
| 6 | Etourdisseur | weapon | 9 Etourdisseur | 3 | 130 | (-4784, 0, -212) | store |
| 7 | Badge | object | 9 badge | 0 | 123 | (-4752, 0, -84) | store |
| 8 | Laser léger | weapon | 12 Laser leger | 3 | 133 | (-4752, 0, -244) | store |
| 9 | Ecran antilaser | armour | 6 antilaser | 50 | 126 | (-4784, 0, -148) | store |
| 10 | Badge de sortie | object | 10 exit badge | 0 | 141 | (-4752, 0, -340) | held by NPC 2 |
| 11 | Lance-flamme | weapon | 6 Lance-flammes | 3 | 132 | (-4784, 0, -244) | store |
| 12 | Mine | weapon | 8 Mine | 1 | 134 | (-4784, 0, -276) | store |
| 13 | Régulateur thermique | object | 5 thermal regulator | 0 | 122 | (-4784, 0, -84) | store |
| 14 | Passe | object | 20 pass | 0 | 136 | (-4784, 0, -308) | store |
| 15 | Sphèrogel | weapon | 1 Spherogel | 2 | 137 | (-4752, 0, -308) | store |
| 16 | Ecran antifeu | armour | 5 antifeu | 50 | 127 | (-4752, 0, -148) | held by NPC 3 |
| 17 | Ecran antison | armour | 3 antison | 50 | 128 | (-4784, 0, -180) | store |
| 18 | Ecran antigaz | armour | 2 antigaz | 50 | 129 | (-4752, 0, -180) | store |
| 19 | Lance-gaz | weapon | 3 Lance-gaz | 3 | 146 | (-4752, 0, -404) | store |
| 20 | Arachnopistol | weapon | 4 Arachnopistol | 1 | 145 | (-4784, 0, -404) | store |
| 21 | Lance-aiguilles | weapon | 2 Lance-aiguilles | 1 | 147 | (-4784, 0, -436) | store |
| 22 | Fusil Gauss | weapon | 14 Fusil Gauss | 6 | 148 | (-4752, 0, -436) | store |
| 23 | Fusil à fusion | weapon | 5 Fusil a fusion | 5 | 149 | (-4784, 0, -468) | held by NPC 1 |
| 24 | Laser lourd | weapon | 13 Laser lourd | 5 | 150 | (-4752, 0, -468) | held by NPC 0 |
| 25 | Psycho | object | 3 psycho | 0 | 151 | (-4672, 0, -436) | store |
| 26 | Traceur | object | 1 traceur (radar beacon) | 0 | 152 | (-4672, 0, -372) | store |
| 27 | Mine | weapon | 8 Mine | 1 | 165 | (336, 0, 24) |  |
| 28 | Radar | detector | 1  | 0 | 138 | (-4832, 0, -340) | store |
| 29 | Détecteur d'animaux | detector | 1  | 0 | 139 | (-4864, 0, -340) | store |
| 30 | Scanner d'armes | detector | 1  | 0 | 174 | (-4864, 0, -364) | store |
| 31 | Scanner de matériel | detector | 1  | 0 | 175 | (-4832, 0, -364) | store |
| 32 | Détecteur de mines | detector | 1  | 0 | 176 | (-4808, 0, -364) | store |
| 33 | Radar projectiles | detector | 1  | 0 | 177 | (-4808, 0, -340) | store |
| 34 | Clé | object | 21 steak (meat) | 0 | 239 | (-4784, 0, -500) | store |

**Animals**: 72 variants (table E). Races (G): obj 1: satiety 1, aggr 5, attack kind 3, obj 3: satiety 10, aggr 5, attack kind 2, obj 5: satiety 0, aggr 0, attack kind 5, obj 7: satiety 5, aggr 1, attack kind 1, obj 9: satiety 10, aggr 1, attack kind 4, obj 11: satiety 20, aggr 10, attack kind 6. Zone spawn weights: zone 21 = 50, zone 22 = 20, zone 23 = 50, zone 24 = 20, zone 50 = 0.

Part models: heads (part1) {TETE01.3D, TETE03.3D, TETE05.3D, TETE07.3D, TETE09.3D, TETE11.3D} × bodies (part2) {CORPS01.3D, CORPS02.3D, CORPS03.3D, CORPS04.3D} × legs/wings (part3) {AILES02.3D, PATTES01.3D, PIEDSA.3D}, 72 combinations.

**Detector modes (H)**: 1 "Radar" ids 150-199, 2 "Détecteur d'animaux" ids 99-99, 3 "Détecteur de formecs" ids 88-88, 4 "Scanner d'armes" ids 900-989, 5 "Détecteur de mines" ids 87-87, 6 "Scanner de matériel" ids 798-899, 7 "Radar projectiles" ids 997-997

## 11. Open questions

* Params +0x1E (value 5) has no code reference. The animal-state timer (+0x04) and fatigue period
  (+0x12) are guesses.
* Player stat 4 (`[0xD98]`) is probably "fatigue", but that is not proven.
* NPC `+0x2C` is never read. Table E byte 0 (animal +0xC) was not traced.
* FX flags: the mechanism is certain, but the exact look of each bit (colour cycling, outline, blink) was
  inferred from the renderer branches, not observed.
* `ACTOR_FWD`/`ACTOR_REV` (actor +0x64) are assumed to set the morph/animation direction (3DW op 0x1A).
* Why the older A/C/D layout has an extra zero word after the NPC table is unknown. It may be a table that
  was later dropped.
* Planet naming: README (`EMP3` = MONDE4 = Tiph-Ether) contradicts the data. MONDE2 says "TIPH-ETHER" and
  MONDE4 says "SUR ETHER". Which EXE runs which MONDE number (GO.EXE chain) was not checked here.
* The player start is not in the .DAT. It is the first .3DW object with id 99 (`1B7D:1202..1277`): its
  position and orientation become the camera, `[0x30E0]` = its index, and `[0x31B2]` = its node.
  1: obj 225 (50,−10,71), yaw 90. 2: obj 56 (0,−10,−30), yaw 0. 4: obj 21 (−256,−10,64), yaw 180.
  The tool copies it into `player_start` in the JSON.

## 12. Function index (EMPIRE.EXE)

| address | role |
|---|---|
| `1B7D:060C` | world loader (3DW + DAT, item-table growth, player placement `1B7D:1202`) |
| `0E4F:0363` / `0E4F:0005` | load MONDE*.DAT / bind table pointers |
| `0E4F:0300` / `0E4F:0326` | save / restore the DAT blob in savegames |
| `0E4F:050E` | event-script interpreter; operand skip table `cs:15B7`, jump table `cs:1601` |
| `0E4F:03CE` | FX flag setter (ops 0x11/0x12) |
| `0E4F:1C5E` | SPECIAL (teleport, NPC mood, end game, second-visit hide) |
| `0E4F:164F`/`16D2`/`1755`/`180B`/`19A3`/`1A38`/`1AC2` | event dispatchers ZI / ZO / label / A / Z / O / D |
| `0E4F:17B0` | object key match (index vs id) |
| `1585:0042` | NPC AI; `1585:1EC9` NPC damage/death; `1585:1CB3` damage-matrix lookup |
| `17E4:2917` | NPC dialogue |
| `03A5:*` | animal AI and spawner (tables C/E/F/G) |
| `2243:03C0..0EC9` | radar/detector drawing (table H) |
| `20C2:0008` | play sound; `20C2:0FE0` clamp player stats |
| `07A4:2551` | use-object handler (item kinds) |
| `102F:1220` | fire weapon |
