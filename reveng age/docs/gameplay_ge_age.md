# Gameplay subsystems: Galactic Empire (1990) vs Advanced Galactic Empire (1991)

Scope: dialogue, combat, AI, HUD / items / radar, 2D scenes, day/night, flow, debug. Level DAT / script VM / save,
3D formats and 2D / audio / intro are covered by other documents.

Conventions: AGE addresses are `EMPIRE.EXE` with DS = `3685` (listing `asm/EMPIRE.rd.asm`). GE addresses are
prefixed **GE** (DS = `3D54`, `reveng ge/docs/game_rules.md`). Globals are DS offsets. Pseudo-C was produced with
`reveng ge/tools/lift16.py`. Confidence: **[C]** read from code, **[D]** from data/docs, **[I]** inference.
Internally the program calls itself "Galactic Empire II" (start-up banner DS:04A9; credits "(P) M.D.O.",
"(p) Mathieu", "(C) C.V.S 1991", 0FA4:06B0).

Summary table:

| subsystem | verdict | GE | AGE |
|---|---|---|---|
| Main loop, 70 ms tick, adaptive view range | **shared** (rewritten) | 1B7D:060C | 14D0:0295 |
| Worlds → levels `M<p>_<nn>`, scripted travel | **changed** | 3 worlds, teleport badges | 8 levels + game-over level, `EXTERN 4/5` |
| Dialogue | **replaced** | mood/mask conversation (17E4) | scripted monologues `DIALOG?.DAG` (0306, 0FA4) |
| Player stats | **changed** | shield, temp, O2, life, fatigue, charge | heat, O2, survival, combat dose, screen level |
| Damage | **changed** | 8×14 damage matrix × armour | `amount × (power − protection)` |
| Armour | **replaced** | armour items, F9/F10 | the formec's adjustable stasis screen |
| Weapons | **mostly shared** | 14 types | 7 types (5 laser grades), same type numbers |
| Human NPC AI | **simplified** | A/P moods, hunt/flee states, projectiles | chase + hit-scan shot, attitude byte |
| Animals | **replaced** | parts, races, steaks, eggs, moods (03A5) | "creatures": race table, chase + contact attack |
| Projectiles | **changed** | NPC shots + thrown items (20) | thrown items only (10) |
| Mines, bump events | **shared** | 1585:249E | 2011:1859 |
| Hands / inventory | **changed** | tool + weapon + armour hands, 3 lists | 1 selector + 2 preselected, 20-slot grid |
| Radar | **changed** | north-up, model edges | heading-up dots, 15 colour classes |
| Doc computer (FORMEC, weapons, maps) | **new** | – | 0C52 (DOCS.STK) |
| 2D scenes `S<p>_<nn>` | **new** | – | 0357 |
| Day/night, sun | **new** | – | 1DEE:0BDD, 1DEE:0EE5 |
| Missile mode, external view | **new** / shared | B key (ext. cam) | F2 missile, F3 outside view |
| Rest, fatigue, psycho | **removed** | 07A4:0FD4 | – |
| Debug unlock C+A+I, cheat menu | **shared** (items changed) | 07A4:1616, 12CE:1B99 | 07B9:141F, 0FA4:00E2 |

---

## 1. Program flow

### 1.1 Start-up [C]

* Hardware switches (`241B:0009`, Coktel library, same family as GE `39E0`): `NOSOUND/SOUND/ADLIB/BLASTER/MEDIA/
  SCARD` → `[0A80]`; `MOUSE/KEY` → `[0A96]`; `VGA/EGA/CGA/HGC` → video mode `[35DC]`; `LPT2/BPLT`, `SLOWCD`,
  `EXTERN`, `COM1/COM2`, `VIDEO`; `DEBUG` and the environment variable `_DEBUG_` → `[0A62]`; `_BREAK_`/`BREAK`;
  `RECORD` → `[0C12]` (input recording; the shipped `REC_0x.REC` files belong to `DEMO.EXE`); `CHK_MEM`;
  **`LG_GB/FR/DE/IT/SP`** → language `[0AA9]` = 2/0/1/4/3 (letters A/B/E/C/D, table DS:00C4 `"BEADC"`).
  GE only had `DEBUG/CHK_MEM` (+ a version index passed by GO.EXE).
* Game switches parsed by the program main `10C3:0005` (all new):

  | switch | effect |
  |---|---|
  | `W<p>[<nn>]` | start level: planet `[245C]` (default **3**) and sub-level `[24A4]` |
  | `X:<n>` `Z:<n>` | start position (`[245E]`, `[2462]`; default sentinel 1234) |
  | `DB` | `[0814]` = 0: disables the `DATA.STL` hook around world loading (`24FB:0205`/`025F`) [C; purpose I] |
  | `FS+` / `FS-` | `[0A3C]` → `[277E]`: large 3D view variant (affects view size `[0D32]` 12/8, crosshair, sun) |
  | `DOC` | open the documentation computer at start (`[2456]`) |
  | `CUT` | `[1396]`: compact cockpit panel variant |
  | `SQ` | `[254F]` (= gvar100)/`[080C]`: play the `M2_09.3DW` "BIT01" 3D sequence before the first level (`0357:000D`; M5_00 sets gvar100 for the fortress) |
  | `RAM` | print free memory and exit |
  | `SP` | skip a port write at start |

* GO.BAT runs `INTRO`; the intro program launches EMPIRE (intro agent's area).

### 1.2 Main loop `14D0:0295` (GE `1B7D:060C`) [C]

```
load level M<planet>_<sub> (116C:1201, mode -2 = new game)
if level header byte != 0: 2D scene -> 0357:1506 (section 6)
loop per frame:
    render (1DEE:131D), HUD radar (1DEE:0000), keys/HUD (07B9:13CA)
    ticks = min(elapsed_ms / 70, 5) + 1                      // same 70 ms game tick as GE
    repeat ticks:
        mouse (0BC7:0007), player movement/keys (07B9:04CB)
        copy player X/Y/Z to [2602]/[2606]/[260A]
        zones & collision (0600:1322), active tool (07B9:235B)
        mines vs player (2011:1859 -> 2011:1074 type 8)
        sort visible objects: model 2..30 -> creature list [2750], 31..60 -> Being list [2692]
        bump (14D0:0802..08FF): every drawn object ([0x4186], node kind != 3) with |dx|, |dz| < radius (+0x12)
              + params[0x14] from [0x2602] -> A(-index, 0x61), every tick while near (proximity, no solid test)
        environment tick 14D0:0109 (section 3.2) -> Beings AI, projectiles, creatures
    every 1000 ms: timer scripts (1631:32B2)
    adaptive view range [0D26] ±30 within 300..900 by frame time (GE "optimal mode")
    death handling, level change requests, pending load
```

### 1.3 Levels and travel [C+D]

* Files: `M%1d_%02d.3DW`, `M%1d_%02d.DAT` (language-neutral) + `M%1d_%02d%c.DAT` (language text),
  `NUIT_%d.CLT`/`JOUR_%d.CLT` per planet (`116C:1447..1974`). Shipped: M1_00/01, M2_00/01/09, M3_00, M4_00/01,
  M5_00, M6_00..04, M9_00 (WORLD.STK).
* Player body: a **FORMEC** (user-confirmed), drawn with VEHIC01.3D (the id-1 object); eye height, speed and controls
  are in player_travel_story.md §1.
* Level change is **scripted**: `EXTERN 4 (p, n)` / `EXTERN 5 (p, n)` (`1631:3A31`/`3A54`) set `[278C]`, `[278E]` and
  `[278A]` = 1 / 0. The main loop (`14D0:0FB8..1003`) then: if `[278A]` = 1 store the current level's state
  (`116C:2951(-1)`) so it can be resumed, unload (`116C:262C`), load the new level (`116C:1201(p, n, -1)`). GE
  moved between 3 worlds with exit badges and the teleporter; AGE travels between **levels** (cities, prison,
  desert, Tekno factory…) by script, with persistent per-level state. The PLANET / GALAXY / SYSTEME / CARTES / CITY
  screens of the documentation computer are information only (no travel code, `0C52:1AA3`, `242F`, `2C15`).
* New game (`116C:1201` mode −2): stats reset (heat 10, survival 215, O2 39, combat dose 39 + params[0x2A] capped
  79, screen level 10), selectors emptied, time of day 90. Stats otherwise carry over between levels; there is no
  arrival heal like GE's.
* The game starts in **M3_00** (default `W3`): the arrival on board the vessel (DAG 500/499, computer briefing; on
  planet 3 messages are 2 s shorter and **Esc** jumps straight to M1_00, `0357:0E4B`). M1_00 is the first city
  (computer tutorial DAG 501–521).
* Ending [C+D]: M2_01 queues DAG 900 (congratulations by the computer, radius 10000) and is a 2D scene that opens
  the game menu (`0357:0E72..0EB5`). `EXTERN 3` sets `[245C]` = −2, which leaves the main loop and returns to the
  launcher. GE's scrolling `FINAL?.PGM` ending is gone.
* Death [C]: when survival `[020A]` reaches 0 the damage routine fires `D(player, 0x60 grenade/mine | 0x62)`; the
  main loop (`14D0:044C..04D3`) shows "YOU'RE DEAD!" for 15 frames, waits for the music routine, then loads
  **M9_00**, a 2D game-over scene that prints a random pair of epitaphs from its text table (`0357:0BFA..0CC4`) and
  opens the menu. GE showed an orbiting camera around the body instead.

---

## 2. Dialogue — replaced

See `dialogue_age.md`. GE's mood-driven conversation (GE `17E4`) is replaced by: select a Being (click it), press
Communication twice (`07B9:0096`) → script event `A(being, 0x4D)` → script opcode **0x3F `SAY id, radius`**
(`1631:23DC`) queues `DIALOG?.DAG` monologues (10-slot queue) shown in the message strip (`0FA4:081B/09B5/1021`),
3–5 s per line, cancelled if the player walks out of `radius`. Being byte `+0x22` = 0 refuses (and is hostile).

---

## 3. Player statistics

### 3.1 Variables [C] (`0A2D:0008` clamp, `0A2D:00E8` HUD meters; GE `20C2:0FE0`/`20C2:10FC`)

| AGE | range | HUD (doc text `TABLEAU`) | GE counterpart |
|---|---|---|---|
| `[0206]` heat | 0..20, comfort 5..15 | thermometer bar (84..123, 3..7) centred on 10; cold/heat counters blink | temp `[D92]` 0..19 |
| `[0208]` oxygen | 0..39 | bar (168..207, 4..5) colour 3; counter blinks < 5 | oxygen `[D94]` 0..19 |
| `[020A]` survival (life) | 0..215 | green bar (96..311, 12..14); counter blinks < 30 | life `[D96]` 0..137 |
| `[020E]` combat dose | 0..79 | bar (232..311, 4..5) colour 1; counter blinks < 20 | charge `[D9A]` 0..63 |
| `[0210]` screen level | 0..19 | double gauge (198..212, 170..190): blue = screen `[0210]`, red = weapon power `19 − [0210]` | (armour shield `[D90]`) |
| – | | | fatigue `[D98]` **removed** |

Clamp side effects: combat dose < 0 → 0 and screen level forced to 0; oxygen = 0 → every 4th clamp survival −1
with an alarm beep every 8th; "Illimited life" `[0203]` forces survival 215.

### 3.2 Environment tick `14D0:0109` (GE `1B7D:0231`) [C]

```
every 2nd tick: if heat < 5 or heat > 15: text 17/18 (temperature too high/low) + alarm; survival -= 1
O2 counter++ ; when >= params[0x10]: oxygen -= 1 (per-level rate: "consumption varies where you are");
               oxygen <= 0 -> text 19 (oxygen finished) + alarm
if screen level > 0: counter++ ; when >= params[0x16] * (20 - screen): combat dose -= 1   // stronger screen drains faster
then Beings AI 2011:0000, projectiles 2011:0978 (if any), creatures 055F:0007 (if any), HUD redraw
```

The radar also drains survival by 1 every N calls while it is on (N = word +2 of the radar record `[28E8]`,
`1DEE:008E..00AA`) [C, meaning I].

### 3.3 Consumables (active selector item, `07B9:235B`; GE `07A4:2551`) [C]

Same scheme as GE (per tick while the item is activated, units in item byte `+7`): subtype 2 oxygen sphere →
oxygen +1; subtype 4 → combat dose +1 (GE: recharge); subtype 5 "Régul'Air" → heat one step toward 10, costs
combat dose; **subtype 12 → survival +1** (survival / medikit doses, new). Each step fires `O(item, 3)`. GE's
subtype 6 field item and the psycho are gone. There is **no rest** command (GE `07A4:0FD4`).

---

## 4. Combat

### 4.1 Damage formula — changed [C]

`2011:105A(amount, power, protection) = max(0, amount × (power − protection))`. There is **no damage matrix**
(GE `1585:1CB3`, 8×14 bytes at the top of MONDE.DAT, indexed by armour subtype).

| victim | routine | amount | power | protection |
|---|---|---|---|---|
| player | `2011:1074` (GE `1585:1D3F`) | weapon item `+0x0C` / `[34DE+2·type]` | attacker | `[0210]` if combat dose > 0, else 0 |
| Being (models 31–60) | `2011:1426` (GE `1585:1EC9`) | weapon `+0x0C` | `19 − [0210]` (player) | Being `+0x1E` |
| creature (models 2–30) | `2011:1261` (GE `1585:230E`) | weapon `+0x0C` | `19 − [0210]` | race record `+9` |
| anything else | event `D(obj, type)` (`1A7E:2BAF`) | | | |

* Type −1 (generic) = flat 2. Every hit on the player costs 1 combat dose first (`2011:108E`).
* Player hit side effects, as GE: stun timer `[1B00]` = params `0x20/0x22/0x24/0x26/0x28` for types 1 / 2 (unless
  flagged) / 4 / 9 / 10; script event `D(player, type)`; text 52 "ATTACKED! <n>"; red palette flash; death at 0.
* Being/creature hit: same paralysis params added to `+0x17`; text 51 "DAMAGED! <n>". At HP ≤ damage: HP 0, the
  message queue is cleared, linked path objects are triggered (`1DEE:1A21(2, …)`, e.g. a gate held by a guard),
  `D(obj, 0x60 for grenade/mine else 0x62)`, and the carried item (`+0x23`, 0x63 = none) is dropped at the body.
  With the debug flag + Alt held, a hit does 999 (`2011:15A2`).

### 4.2 Screen protection replaces armour [C+D]

The formec has one adjustable stasis screen: `[0210]` 0..19 set with **F7/F8** or the four HUD buttons
(`07B9:15DE..1601`, `07B9:1A4C..1BA7`). The same number is the player's protection and `19 − it` the weapon power,
so a strong screen weakens the guns and drains combat dose faster (TABLEAU help texts 26–31). GE's armour items
(class 3, F9/F10, matrix rows "antichoc/antigaz/…") are gone; only an "anti-gas screen" item remains in the
object names [D].

### 4.3 Weapons [C+D]

Documented in DOCS `ARME.TXx` (sections `[LASER] [ETOUR] [GAZ] [FUSION] [SPHEROGEL] [GRENADE] [MINE]`) and named in
`ALL_x.DAT`. The damage-type numbers of GE are kept (paralysis params, grenade/mine = 7/8, lasers 12/13):

| weapon | doc energy | type (GE numbering) | notes |
|---|---|---|---|
| Laser A–E, flight laser | 10 % | 12/13 [I] | five grades; NPCs "increase your laser's power" = swap to a better grade (script) [I]; required for missile mode (subtype 12/13 test `07B9:0312`) |
| Stunner (étourdisseur) | 10 % | 9 | paralysis |
| Gas projector | 20 % | 3 | doc: destroys nearby oxygen (script side effect) |
| Fusion gun | 30 % | 5 | doc: raises internal temperature |
| Spherogel (new name for GE's type 1) | 10 % | 1 | freeze / paralysis, freezes fragile mechanisms |
| Grenade | 0 | 7 | thrown sprite, consumed |
| Mine | 0 | 8 | cannot be fired (`07B9:1FE6`); proximity 50 units, like GE |
| Gravitik bomb | – | – | object name only [D] |

GE's needle gun, arachnopistol, flame-thrower, sonic, missile and Gauss gun are absent.

### 4.4 Player fire `1A7E:2305` (GE `102F:1220`) [C]

* Click in the 3D view with an armed weapon (`[0813]` = 2): cost = item byte `+7` from combat dose; not enough →
  text 6 "NO MORE COMBAT ENERGY!" (`07B9:1FFF..2088`). Free in missile mode and with debug+Alt.
* Hit-scan with a 2D animation, **identical geometry to GE**: beams from both bottom corners of the 3D view
  (25,120) and (294,120) to the cursor (`32D0:000E` ×2); grenades fly a 32×32 sprite from (18,121) in
  max(4, dist/10) steps. Then damage per 4.1 and `O(weapon, 3)`.

### 4.4b The player hit, as seen (`2011:1074`) [C, DOSBox 2026-10-04]

"ATTACKED! n" in the message strip; when the damage is not 0, `2011:11A9..1259` brightens DAC entries
0x10..0xDF (copy `[3608/3708/3808]`) x k / 20 for k = 20, 36, 52, 68 (clamped to 63), one vertical retrace
each (`276C:0213` waits on port 0x3DA), then writes all 256 back: three bright frames (~43 ms at 70 Hz). Entries
0..15 (flat model colours, the font) and 0xE0..0xFF (sky / ground) do not change, so in M1_00 the brass dashboard
(ramp 0x70) flashes gold-white while the view barely changes. Not red. NPC shots draw nothing (hit-scan). A
player shot: two lines in colour 1 from (25, 120) and (294, 120) to the aim for one frame; with a weapon armed
the aim is a green box and the selector screen 232..302 x 135..181 is red behind the item.

### 4.5 Projectiles `2011:0978`, spawn `2011:0F06` (GE `1585:113D`) [C]

16-byte records at `[3436]`, count `[09A6]`, **max 10**: `{dx, dz, ttl, item (0xFF = harmless), instance,
pointer, shooter}`. Used for thrown/ejected items (`07B9:1089`, ttl 6). Hits: player within 30 → `2011:1074`,
Being within 40 → `2011:1426`, wall → stop. NPCs no longer shoot projectiles (4.6/5.1).

### 4.6 Mines `2011:1859` (GE `1585:249E`) [C]

Mine list `[26CE]` (count `[277A]`); armed (state 1..3) and visible mine within 50 on X and Z → `[274E]` = damage,
`[34D6]` = power, event `D(mine, 0x62)`; victim: player (main loop), Beings (`2011:00F8`), creatures (`055F:091B`).
Same rule as GE.

---

## 5. AI

### 5.1 Beings (human/alien NPCs, models 31–60) `2011:0000` (GE `1585:0042`) [C]

38-byte records `[34D8]`, count `[34DC]` (GE: 46-byte formec records with A/P moods). Fields used:

| off | meaning |
|---|---|
| `+00` | HP |
| `+02` | vertical bob counter (±0x80 per tick: hovering) |
| `+08` | lateral sway counter (amplitude `+0x1A`·64) |
| `+0A` | instance |
| `+14` | desired heading |
| `+16`, `+1B` | move parameter / fire period (`EXTERN 2` / `EXTERN 1`) |
| `+17` | paralysis timer |
| `+18`, `+19` | fire counter, 10-tick wind-up |
| `+1C`, `+1D` | weapon power, weapon type (damage amount = `[34DE + 2·type]`, from weapon items of class 1/2/11/12, `116C:0562`) |
| `+1E` | protection |
| `+22` | attitude: 0 hostile (refuses talk, shoots), 1 friendly moving, 2 friendly static |
| `+23` | carried item (0x63 none) |
| `+24` | 1 = "waiting": when the player comes within params[0x18], opens the linked path object and becomes active |

Behaviour: only Beings drawn last frame are processed. Paralysed → count down. Every 500 ms the heading is
re-chosen by testing headings (minimum |dx|+|dz| to the player, like GE's 5° search); within 100 units the height
is adjusted; movement uses mover collision `0600:10C5`; stop distance params[0x0C]. If hostile and the player is
within params[0x0E] on X and Z: `+18` counts to `+1B`, then a 10-tick wind-up (nothing on screen: the
`0000:18CD` call there is Borland's `_fmemset` in an anti-debugger trap, see 4.7), then **hit-scan**
damage to the player (`2011:095B`). No aggression/fear, no flee states, no talk-count, no shots as projectiles.

### 5.2 Creatures (models 2–30) `055F:0007` — replaces GE animals [C]

GE's animal module (GE `03A5`: body built from part models, races, steaks/food, eggs, moods, 8 slots) has no
counterpart (11 % generic overlap). AGE creatures: 26-byte records `[282A]` (count `[28DE]`; HP `+0`, paralysis
`+17`, counters `+18/+19`, instance `+0A`) plus a **race table** `[28D2]` of 32 × 14 bytes loaded with the level
(`1631:00B2`): `+2` speed, `+6` attack period, `+7` attack power, `+8` attack type, `+9` protection, `+0A`
aggressive flag, `+0B/+0C` animation states. AI: same heading search every 400 ms in 5° steps, mover collision,
mines; aggressive races attack in contact range params[0x0E] with the same counter + 10-tick wind-up →
`2011:1074`. Kills fire `D(obj, 0x60/0x62)`. No steaks, no eating, no corpses to carry. Names in the level text
tables: sand jellyfish, shark-lion, Bouyonkub, crabs, worms… [D].

### 5.3 Rendering hook

`1631:3D2D` (renderer callback) chooses per-frame animation states for Beings (`+1F/+20`) and creatures (race
`+0A/+0B`); the sprite/model side belongs to the 3D/2D agents.

---

## 6. 2D scenes (new) — segment `0357` [C]

* A level is a 2D scene when the first byte of its DAT header is non-zero (`1631:0081..00A3`): `[25D8]` = 0 and
  `[28CC]` = that byte = height of the 3D band. Otherwise `[25D8]` = 1 (normal walking level). Shipped scenes:
  S2_01 (= M2_01, ending), S3_00 (arrival, palette only), S5_00, S6_00..04 (with `ZONE_6xx.RXY` / `BMP_6xx.ANI`),
  S9_00 (game over).
* Entry `0357:1506` → `0357:08C4`: `[18E2]` = 1 (2D mode), loads `1S%d_%02d.RXY` + `2S%d_%02d` background
  (`.IMS`/`.CLT`), `ZONE_%1d%02d.RXY` (hot-spot rectangles, count `[18E0]`, 8 bytes each), `BMP_%1d%02d.ANI` (looping
  animations), fires `A(-999, …)` start event. The 3D world of the level is still rendered (objects over the
  backdrop, `2CAA:000D`), pointer-only control.
* **Room loop draw order (traced 2026-10-04, AGE step 8; `0357:0EFA..1225`):** behaviour tick (`2ED1:093F`, once
  per pass, no 70 ms gate); the backdrop rows 0..h-1 blitted into the 320 x h buffer `[0x2436]` (`2524:044D`), or,
  with no backdrop (M3_00), the sky / ground ramps (`1DEE:1176`, world +0x36 / +0x38); the world's ground polygons
  (`33B9:01C4`, culled per polygon against a range); the ANI layers (`0357:06D4`); then the objects
  (`2CAA:000D(world+0x1C, world, camera [0x2446], buffer, 0, flag)` from `0357:101A` on a click, `1220` else): the 3D
  levels' view-range culling, far interlace and painter, with the first id-1 object as the camera. Objects are
  thus drawn over the backdrop and over the animations. Worlds with drawable objects: M3_00, M2_01 (VAISSEAU into
  the bay), M5_00 (VAISSEAU's crossings), M9_00 (VAISSEAU / VEHIC01, beyond the camera's view range: not drawn);
  M6_00..04 only NULOS markers and the hidden camera FORMEC.
* **M2_01 / M9_00 menu (`0357:0E35..0EB5`):** in these two levels the loop polls the mouse (`0BC7:00C4` -> `[0x235A]`)
  and opens the game menu `0FA4:00E2` (New / Load / Save / Quit / About / Pause) while a button is down; M9_00 also
  after 3 sequence ends (`[0x2B52]`, counted by the ES handler `1DEE:1AA3`). The keyboard buffer is flushed every
  pass (`21A9:0E9B`): keys do nothing there (Esc skips only M3_00, `0357:0E46`). Nothing ends the game or returns
  to DOS but the menu's Quit.
* Click: a hot-spot i → `[13B0]` = 1000 + i; else the picked 3D object. `0357:050F`: objects must be within reach
  params[0x0A] (else "Object out of reach"); then event `A(-target, action)`. Right button → `A(-999, 0x46)`.
* Leave: a script level change (`EXTERN 4/5` set `[18E3]`), load/new game, or Esc on planet 3. Messages in 2D mode
  are drawn in a two-row box at the top, +3 s display time.
* `0357:000D` is a separate 3D sequence (M2_09.3DW framed by `1BIT01`, palette `2BIT01.CLT`; on event cmd 0
  value 1 (behaviour op 0x17 d = 1, FLYMEC01's script) the 1OMPTEUR cockpit slides in, 0357:02E8..036D; the end of
  sequence 4 (cmd 7, value 4) ends it, 1DEE:1A21; details below) played by the level loader
  (0357:1506 -> 1591) before the next level whenever `[0x254F]` = gvar100 is set, which it then clears: the `SQ`
  switch sets it at start, and M5_00's drop at the fortress (T7) sets it: the approach to Massadeh's fortress
  (DOSBox 2026-10-04, player_travel_story.md §7) [C].

---

## 7. Items, hands, inventory, HUD

### 7.1 Object record [C]

ALL.DAT / level DAT objects are **22-byte** records `[28EE]` (GE 14). Fields used here: `+0` instance, `+3` class
(1/2 player weapons, 11/12 NPC weapons; others tools), `+4` sound, `+5` subtype (= damage type for weapons),
`+6` inventory slot (0xFF = not carried), `+7` units / firing cost, `+8` state, `+0x0C` damage amount.

### 7.2 Selector instead of hands — changed [C]

GE had a tool hand `[181]`, weapon hand `[183]`, armour `[185]` with separate lists (F4/F5/F9). AGE:
**principal selector** `[080D]` + two **preselected objects** `[080F]`, `[0811]` (click swaps with the selector,
`07B9:173B`, `1973`). Activation `[0813]`: 0 off, 1 tool on, 2 weapon armed (class 1/2), toggled by F1 or a click
on the selector screen (`07B9:0000`), firing `A(item, 0x54/0x55)` like GE. The **inventory** (F5, `1A7E:0293`) is
a 20-slot grid of rotating 3D object views (30-px cells); slots 20–22 are the three selectors; "INVENTORY FULL"
text 21. Pick up = click an object with nothing active (`07B9:20B7` → `1A7E:2BBC`). Throw = F10 / button
(`07B9:1089`, a projectile with ttl 6).

### 7.3 Keys and HUD buttons (`07B9:13CA`; GE `07A4:113B`) [C]

| key | HUD rect (x1,y1–x2,y2) | action |
|---|---|---|
| F1 | 232,135–302,181 selector screen | activate / deactivate selector item |
| F2 | 122,162–139,177 | **missile mode** (`07B9:02F8`, `[01B2]`): fly a camera object; with a laser active shoot the oxygen spheres in orbit (radar shows model 650) |
| F3 | 122,180–140,197 | **outside view** toggle (`07B9:1337`, `[01AB]`) |
| F4 | 147,182–163,196 | documentation computer (`0C52:307D`, level swapped out to disk while open) |
| F5 | 147,163–163,177 | inventory |
| F6 | 171,182–187,196 | communication |
| F7 / F8 | 193/207,163–169 / 193/207,191–197 | screen level +1 / −1 |
| F9 | 204,133–217,147 | empty the selector |
| F10 | 204,147–217,159 | throw selector item |
| – | 125,131–139,146 / 169,131–183,146 | preselected objects |
| – | 16,136–69,188 | radar on/off (`[2B54]`) |
| – | 171,162–188,177 | game menu |
| Ctrl+P / Ctrl+O / Ctrl+N / Ctrl+L / Ctrl+S | | pause / menu (cheat list first when unlocked) / new / load / save (`0FA4:00E2(arg)`) |
| Ctrl+Q | | quit (`[3571]`+`[3572]`) |
| Backspace | | next message line |

Key-state table at `[3554 + scancode]` (INT 9 handler `276C`). Game menu items (ALL_x.DAT 7–13): New, Load, Save,
Quit, About, Pause; Save and Pause are greyed while dead or in a 2D scene, Save also in missile mode.

### 7.4 Message line and info line [C]

Top strip (16..303, 21..29), 6-px font `EMPIRE8.LET`, centred; 3 s base time (GE: `12CE:2251`, no timer queue).
`0FA4:0CC0` builds the clicked object's name ("%s"; an item of subtype 2 / 4 / 12 "%s (%d)" with its units; with
debug on also the instance/`Rxy` and a Being's "Life:%s (%03d/%03d)") and hands it to `0FA4:081B`, the **message
strip** above (not the info line).

**Info line** (`1DEE:0AA4`, the selector redraw, also called each frame for the rotating views) [C, DOSBox
2026-10-04]: `1DEE:083A` draws the selector screen 232..302 x 135..181 (filled with colour 1 when `[0813]` != 0,
i.e. a tool switched on or a weapon armed, else 0; then the item's rotating 3D view) and the two preselected views
125..139 / 169..183 x 131..146; then 224..314 x 188..195 is cleared to colour 0 and, when the selector `[080D]`
holds an item, its name (ALL message [item +2]) is printed with font 0 (EMPIRE8.LET, colour 1 = red) at
x = 269 - 3 x strlen, y = 188. Empty selector = empty line (the M1_00 start); "Laser E" once the laser is in the
selector.

**The three 3D object views** (`1DEE:083A(item, l, t, r, b, scale, fill, view)`) [C, DOSBox 2026-10-04 capture]:
calls for the selector (`[080D]`, 232..302 x 135..181, scale 16, fill `[0813]`, view DS:094C), preselected 1
(`[080F]`, 125..139 x 131..146, 32, 0, DS:0954), preselected 2 (`[0811]`, 169..183 x 131..146, 32, 0, DS:095C); the
view words (DS initial data) are 234,135,302,181 / 125,131,139,146 / 169,131,183,146. Item -1: the rect filled with
colour 0 (`2524:0622`), nothing else. Else: model = model table[`[28EE]`[item].+0]; the scratch instance `[246A]`
(made at startup `10C3:07ED`: a type-0 frame, identity matrix, never turned) gets it, flag +8 |= 0x8000;
z = R x scale / 2 (R = `31D2:06E8`: max |x|, |y|, |z| over the vertices), y = -(sum y / n), x = -(sum x / n) (long
division, truncated); model +0x14 (w7) saved and set to -1, +0x18 (w6) saved and set to 0; `[13B4]` = 1 (normal
fill, no interlace), `[027C]` = 1, `[0278]` = 0, pitch `[0D30]` = 0; the rect filled with colour 1 if fill != 0 else
0; `2B22:0091(1, &[246A], camera [3430] (identity, origin), screen, view)` draws it: viewport = the view rect,
centre column l + (w >> 1), centre row t + (h >> 1), the level's focal (`[0D2E]` -> `3316:09BE` cs:[0A0A], the same
on both axes); then everything is restored and `[0D30]` = world +0x3A. The views are redrawn only when `[0967]` is
set (a selection change; 22 writers), from the main loop `1DEE:1389`: they do not rotate. LAZLEGER (Laser E):
R 10, at (2, 2, 80): DOSBox rows 146..163, x 247..277 (its tip, colour 1, vanishes on the red fill).

**Far objects interlaced** [C + DOSBox step-2 capture of M4_01, 2026-10-04; remake README "AGE DOSBox check
step 5"]: `2B22:0531..0546` sets `[435F]` = 1 when an object's depth - radius > `[0D22]`: depth = the view-space z
of the object's origin (`3316:0164` rotation of position - camera, original units; the pitch is a projection-centre
shift, not part of it), radius = model +0x12 (header word 5; a sprite's radius slot). `[0D22]` = low word of
(`[0D26]` view range x `[0D32]`) >> 4 (`2CAA:01E4`, at each visible-list build); `[0D32]` = 12 when `[277E]`
(high detail; `[0A3C]` from `FS+`/`FS-`, default 2 = auto: CPU benchmark `21A9:13DC` <= 0x546 -> 1), 8 otherwise
(`10C3:0854`, `116C:12A6`, `14D0:05CF`), 16 while the missile flies (`07B9:035E`). `[435F]` is cleared after each
object (`2B22:0A20`). Both polygon fills (`32D0:0000` tail `0198`, `32D0:01C4` tail `039C`) then call `350F:0CB4`
instead of `350F:07FB` when `[435E]` (no writer found) or `[435F]` is set and `[13B4]` = 0. `350F:0CB4` (VGA path,
surface type 0x13): first row `[048A]` made odd (cs:[8] != 1; cs:[8] is 0 in the image and no writer exists: GE's
per-frame parity flip is gone), then every second row (`add si, 2`, pitch x 2 patched in by `350F:119E`), each span
filled with `colour & 15` (`[0486]`): no gradient, no edge blend. Odd view rows = even screen rows (view row 0 =
screen row 31): DOSBox M4_01 `S W401` shows COLONE (-560, 160), 600 ahead (600 - 100 > 600 x 12 >> 4 = 450), on
rows 32, 34 .. 76 in its flat colours, COLONE (-560, 460) 300 ahead solid. Skipped rows are left as painted
before (sky / farther objects). Not interlaced: lines and points (2-point and 1-point polygons go to
`27B1`/`2A59`/`2B16`/`2524:0750`), degenerate quads (`2524:0622`), sprites (blitted by `2524:044D` from
`2B22:06E1`), the dashboard object views (`[13B4]` = 1, `1DEE:09E3`).
**Adaptive view range** [C]: `[0D26]` is set from the world (+0x28) at load (`2C81:0033`) and then adjusted every
6th frame (`14D0:0BD3..0CF0`, counter `[0825]`): elapsed RTC time since the last check (`21A9:1DCE`, `[0827]`) >
714 -> -30 while above 300 (450 in missile mode, `[01B2]` && !`[1B02]`); < 555 -> +30 while below 900. `[0D26]`
also drives the culling box and the repeater box. GE's "Optimal mode" is the same idea (150/225..2000).
**GE** has the same interlace: `2701:058B..05A0` sets `[3E37]` when depth - radius > `[127E]` = `[1280]` x `[128C]`
>> 4 (`2877:025C..0277`; `[128C]` = 12 at a new game `12CE:10CA`, +/-1 in 1..16 from the options screen
`12CE:0E42` / `0EAB`), `2EB6:0189` / `0309` call `2DAF:07CC` (every other row, all paths) unless `[186C]`; row parity
cs:[4] is set by `2DAF:0007`, which `1B7D:01A3..01B8` flips on each pass (each drawn frame, presumably) when the options' "Turbo Fog: Half" toggle
`[05F9]` is on (Radar `[05FB]`, View `[05FA]` not traced). So GE's "Turbo Fog" and its `[128C]` "fog" factor are
this interlace, not a depth fog.

### 7.5 Radar `1DEE:0000` (GE `2243:02BF`) [C]

* Radar record `[28E8]`: word 0 = background colour, word 1 = survival-drain period, then 15 entries
  `{min model, max model}`; an object whose model id falls in entry k is drawn in **colour k** (the doc: you = red
  centre, blue = Beings, green = animals, white = oxygen in orbit).
* Objects with instance flags `0xC000` set (visible + radar-marked; the level loader marks every object whose id
  is in one of the 15 ranges, `116C:24D4..254F`; the unused entries (0, 0) therefore mark id 0, colour 4) inside
  the range box are collected (max 20, object order, colour = the first range k holding the id) when the list is
  rebuilt (`[0979]` counts calls, every 21st sets `[0976]`), then drawn as **single dots**, rotated by the player
  heading (heading-up), at most once a second (`[268E]` ms timer vs `[2AEE]`, unless rebuilt) [C, DOSBox
  2026-10-04: the M1_00 start's three dots match].
* Exact maths [C]: shift s = 6 (missile mode 8, `1DEE:0164`); range R = 27 << s (1728); the centre = the player
  `[2602]` / `[260A]` (missile mode: the camera object). Per object dx, dz (raw units) must lie in [-R, R]; then with
  the yaw word h (+0x18) and the tables sin = DS:10BC[h], cos = DS:0DEC[h] (16384 scale, trunc(16384 sin)):
  Z = (dx sin >> 14) + (dz cos >> 14), X = (dz sin >> 14) - (dx cos >> 14), again in [-R, R]; pixel
  px = 27 + ((-X) >> s), py = 25 - (Z >> s), drawn only for 0 < px <= 51 and 0 <= py <= 50 (`2524:0750` putpixel)
  into the 54 x 51 buffer `[2442]` (made at level load from the screen at (16, 137), `116C:2244`, so its edge
  columns 0 / 53 keep the panel art), whose columns 1..52 x rows 0..50 were first filled with radar word 0 (= 0,
  black). Last the centre pixel (27, 25) in colour 1, and the buffer is blitted to (16, 137). Radar off
  (`[2B54]` = 0): screen 17..68 x 137..187 filled with 0 (black), no dots.
* GE drew model edges north-up with selectable detector items (F6–F8). AGE has one radar per level record; zoom
  keys are gone.

### 7.6 Compass

`0A2D:080A..09EC` prints `"%2s %03d %2s"` at (5, 4), left-aligned, after clearing 6..60 x 4..11, in the font's
colour 1 [U DOSBox 2026-10-04: "E  180  W", "S  216 SW"]. The side strings are a fixed table by heading range
(DS:023E..0264, font glyphs 0x99 W, 0x9A S, 0x9B E, 0x9C N), not the two nearest octants: 0 W/E, 1..44 N/NE,
45 N/E, 46..89 NE/E, 90 N/S, 91..134 E/SE, 135 E/S, 136..179 "ES"/S (sic: bytes 9B 9A), 180 E/W, 181..224 S/SW,
225 S/W, 226..269 SW/W, 270 S/N, 271..314 W/NW, 315 W/N, 316..359 NW/N (a single letter is padded on the inner
side: "N  030 NE").

### 7.7 Documentation computer (new) — `0C52`, DOCS.STK [C+D]

Menu `MENU.MNx`: Formec, Weapons, Maps, Systems, Initiation. Sub-screens: FORMEC (`0C52:0DE6`, sections
`[ANTIGRAV] [PROTECT] [MAINTIEN] [MOTEUR] [TABLEAU]` of `FORMEC.TXx` with `FORMEC.ANI` animations: the suit's
anti-grav generator, protection screen, life maintenance, motor block, control panel), Weapons (`ARME.TXx`),
TABLEAU (`0C52:1517`, hover help on the HUD using `HELP.RXY` rectangles and `TABLEAU.TXx` entries), planets /
galaxy (`0C52:1AA3`, `GALAXY.TXx [PLANET0..6]`), system (`0C52:242F`, `2SYSTEME`), city maps (`0C52:2C15`,
`2CARTES` + `CITY.MNx`). Purely informational; entering saves the level to disk and reloads it on exit
(`0C52:144C`/`147F`).


### 7.8 Missile mode (F2) — flight, bank and look `07B9:02F8`, `07B9:04F3`, `327B:0000` [C, confirmed in DOSBox 2026-10-04]

* **Launch** `07B9:02F8`: `[0x1B02]` = laser (selector subtype 12/13 switched on), else a switched-on item is
  switched off; `[0x1B2]` = 1; speed `[0x1B3]` = 0. The camera object `[0x1B04]` goes to the player's x/z at
  y = −15, then 50 units back along his forward axis. `2D24:000B` snaps the player's matrix when his angles are
  (0, multiple of 90, 0); `0:1885` = **memcpy(dst, src, n)** copies the player's matrix into `[0x2620]`
  (`07B9:0404`); his yaw word (+0x18) is copied to the camera (`07B9:03EE`; the heading readout `0A2D:0811` prints
  this word). The camera's own matrix is not set here.
* **Per tick** `07B9:04F3..06EC`: x/z += m02/m22 of `[0x2620]` × speed >> 14; climb 1 a tick to −(params
  +0x34); speed +1 every 4th tick to params +0x36 (× 3/8 without a laser). Then **`07B9:05F7` memcpy(camera +0x1C,
  `[0x2620]`)**: the camera matrix is replaced by the flight matrix (at the first tick: the player's, so every
  flight starts along the player's heading). Steering word `[0x80A]` = (pointer x − 160) / 6 when the pointer is
  off 160 (`[0x2356]`), ±1 for the arrows (`[0x35A1]` / `[0x359F]`, pointer put back at 160), else decays by 1;
  clamp ±18. `324A:000C(axis 1, [0x80A] / 4)` yaws the camera (angle word += a, M = M × R via `3316:00B3`),
  `07B9:06B8` copies the camera matrix back to `[0x2620]`, then `324A:000C(axis 2, [0x80A])` **rolls the camera
  only**. The roll is dropped at the next tick's copy: the drawn bank = the current steering word in degrees, the
  flight stays level.
* **DOSBox 2026-10-04** (M1_00 start (−3744, 3206), heading 180): readout 180, flight straight at EGLISE; a held ←
  banked the horizon by 17.6° at once (2x frames), constant, heading 180 → 120 in about 1 s (−18 / 4 = −4 a tick).
  The snap back to level at the release (and the readout swings 110 / 138 / 120) come from the pointer: DOSBox's
  mouse follows the Windows cursor, so `[0x2356]` was off 160 and set the word directly.
* **Look** (`1DEE:148F`): in missile mode the background is `327B:0000(camera, view, world+0x38, world+0x36)`, not
  the sky/ground gradients `1DEE:1176`: one flat colour on each side of the camera's true horizon (two horizontal
  directions, forward ± a quarter sideways, transformed by the camera matrix `3316:0164` and projected
  `3316:039F`; |m12| > 0x3A98 fills the whole view). M1_00 / M3_00 / M4_00: sky 3 (0 0 63 blue), ground 9; M2_00:
  sky 1. The grey models come from the levels' A(WORLD, 1) script: CALL 98 sets PALETTE 4..14 to greys (9 =
  6 6 6, the ground (24, 24, 24) as captured) and 21/22 (flashes not drawn in this mode); colours 1–3 and 15 keep
  their hue. A(WORLD, 2): PALETTE 20 then label 97 restore. Sprites off (`[0x85D]` = 0). Objects are drawn through
  `2CAA:000D` (= `2CAA:003E` with `[0xD39]` = 1). The laser flight looks the same; only speed, the orbit spheres
  (`[0xD34]`) and the adaptive draw distance floor (`14D0:0BF2`: 450 without a laser, 300 with) differ.

---

## 8. Day/night and time (new) [C]

* `[096F]` = time of day 0..359 (degrees). It advances by 1 every 32 × 45 ms ≈ 1.44 s of play (`1DEE:0F78..0FC1`),
  a full day ≈ 8.6 min. New game starts at 90 (day); `EXTERN 9` sets it. Debug unlocked + Alt + RShift / LShift = ±1
  with a "Time:%3d" readout.
* `1DEE:0BDD` recomputes the palette when the time changes (day 17..163, dusk 164..196, night 197..343, dawn
  344..16; format_3d.md §2): the sky ramp, and the 16-colour ground ramp blended
  between the planet's `NUIT_<p>.CLT` and `JOUR_<p>.CLT` (copied to `[32FE]` and `[2AF2]` at level load), applied
  only in outdoor levels (sub-level 0 draws the sky/ground gradients, `1DEE:1176`).
* `1DEE:0EE5` draws the sun/moon sprite on the sky at an elevation from the sine tables (only with the large-view
  setting and outdoors). GE had no time of day.

---

## 9. Debug and cheats [C]

* Unlock: hold **C + A(AZERTY, scancode 0x10) + I** (`07B9:141F`), five beeps, "Programming:MARCIACQ
  Mathieu.Menu Unlocked!", `[01AA]` = 1. Same as GE (`07A4:1616`).
* Cheat list shown by Ctrl+O when unlocked (`0FA4:0109..031A`):
  1. Illimited life: `[0203]` = 1 and heat 10, survival 215, oxygen 39, combat dose 39;
  2. Collision Map (`0600:1804`; GE "View Collision");
  3. **Display Vars**: pages of script variables `[%2d]=%d` (new; GE item 2 "All the objects" is gone);
  4. No Collision `[01B0]`;
  5. Info Mode `[0974]` (script event trace, as GE).
* With the flag set: Alt makes shots free and one-shot kills (999 damage); Alt+Shift changes the time; Tab shows free
  RAM (Tab+LShift / +RShift: debug image / palette grid); `[03A5]` overlay prints frame timing "%04d %04d" and
  fps "%02d.%01d" (`14D0:0C5C`, `0D4C`).

---

## 9b. Speed in DOSBox [DOSBox 2026-10-04]

The main loop (`14D0:06E3..0764`) reads an RTC-interrupt counter (`21A9:1DCE`, CMOS ports 0x70 / 0x71) and runs
min(elapsed / 70, 5) + 1 game ticks per frame (with `[0x277E]` set; else the environment tick once a frame).
In DOSBox 0.74-3 at cycles fixed 20000 that is always 6: ~130 ticks a second instead of ~14 (turning ~720
degrees a second, oxygen -1 every 2.3..2.65 s for params 0x10 = 350, survival -72.6 a second with no oxygen =
0.52 a tick, i.e. ~2.1 clamp calls a tick: environment + player routine every tick, the per-frame callers every
6th). The scripts' timings (the arrival's monologue timers) show that the design pace is the 70 ms tick.

## 10. Open points

* Exact semantics of creature race bytes `+0B/+0C` and Being `+16`, `+1F/+20`.
* The meaning of the per-radar survival drain (word +2 of `[28E8]`) — confirm against the level data.
* Which ALL.DAT subtype numbers belong to Laser A–E vs survival doses (subtypes 12/13 are tested both as laser
  and as survival dose in different classes).
* `1H*.CMP` vs `1B*.CMP` sprite sheets (named in the level text tables): role of the H/B prefix (2D agent).

### 0357:000D, the M2_09 interlude, in full (read 2026-10-04, AGE step 7; DOSBox player_travel_story.md §8) [C]

* Setup: 1OMPTEUR loaded (15F7:000B), `[0x966]` = 1 (1DEE:1A21 then only sets `[0x18EC]`: cmd 0 value 1 -> 2,
  cmd 7 value 4 -> 1, every other event dropped), the view off (0BE3:057C), M2_09.3DW loaded (2D24:00FF, DATA.STL
  hook around it), object 0 hidden (`+8 &= 0x7FFF`), 1BIT01 loaded and stored as the world's sprite sheet
  (`world+0x5E`) and as the backdrop source, every object's `+0xB` = 0, the camera = the first object whose id
  (`world+0x14[i]`) is 1, hidden ("Moi introuvable." fatal without one), 2ED1:2128(world, camera, 4), palette
  2BIT01.CLT, three behaviour ticks (2ED1:093F), a 320 x 150 buffer.
* Loop (0357:020B), one pass per frame: a behaviour tick; the backdrop into the buffer (layout by `[0x18EC]`: 0 ->
  rows 0..149; 0x63 / 1 -> rows 6..95 into a 320 x 90 buffer); `[0xD30]` (the pitch word) = `[bp-6]` (0x3D, then
  0xA9); the world drawn (2CAA:000D); the buffer to the screen at row 25 (150 rows) or 31 (90 rows).
* `[0x18EC]` = 2 -> 0x63, the slide (0357:02E8..036D): buffer freed; each step waits a retrace (276C:0213 polls
  0x3DA for the start then the end of vertical retrace, any adapter but 7: a whole frame), blits strip 0 at y =
  di, waits again, blits strip 1 at y = `[bp-0xE]`; then di += 1 until 0 (from -80), `[bp-0xE]` -= 1 until 0x78
  (from 300); the loop ends as both arrive, so the last blits are at (0, 121): 180 steps, 2 frames each (35 Hz).
  Then 0A2D:077E(1) (the compass with heading 0 under `[0x966]`, the meters), a 320 x 90 buffer, 32D0:0416,
  object 8 hidden, `[bp-6]` = 0xA9.
* `[0x18EC]` = 1 -> 50 frames (0357:03CA..0485): tick, backdrop rows from 6 + `[bp-8]`, `[0xD30]` = `[bp-6]`, draw,
  blit at row 31; then `[bp-8]` = i, `[bp-6]` = (49 - i) x 143 / 50 + 26.
* End: `[0x281]` = 0, the world freed (2D24:18D2), 2ED1:28C7, `[0x966]` = 0, the view on, 1OMPTEUR freed, a screen
  rect (16..69 x 137..187) saved into `[0x2442]`. No key is read anywhere in it.
