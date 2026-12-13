# Galactic Empire (Coktel Vision, 1990): game rules and main loop

This document reconstructs the runtime rules from `EMPIRE.EXE` (VGA build) for a remake. Addresses are
`SEG:OFF` in the unpacked image (`exe/EMPIRE.bin`, DS = 0x3D54), in the same segment numbering as `asm/EMPIRE.asm`.
Globals are written `[0xNNNN]` (DS offsets).

**Certainty tags:** **[C]** means confirmed by reading the code. **[D]** means confirmed from data files
(MONDE*.DAT, scripts). **[I]** means inferred (naming, purpose or gameplay meaning is a reasoned guess).

**Tools written for this pass** (in `reveng ge/tools/`):

- `rd16.py`: a recursive-descent disassembler. It follows calls, jumps and Turbo C switch tables. The linear
  `asm/*.asm` listings lose sync after inline jump tables, so for example `33B7:1AB1 random()` is missing from
  `EMPIRE.asm`. Its output is `asm/*.rd.asm`.
- `lift16.py`: a crude pseudo-C lifter over the `.rd.asm` listings. It helps reading but is not a decompiler.
  Post-increments are shown as pre-increments, and registers reset at labels.
- `pgm_disasm.py`: a MONDE*.DAT parser (layout from `0E4F:0005`) and a disassembler for the trigger and script
  bytecode. Dumps of the scripts and object tables for worlds 1, 2 and 4 are in `reveng ge/docs/scripts/`.

---

## 0. Correction to an earlier assumption: EMPIRE, EMP2 and EMP3 are video builds, not worlds

`GO.EXE 0622:003E` picks the executable from the detected or chosen video mode ([C]):

| video (`[0x1702]`) | exe |
|---|---|
| 0x13 VGA 256 (falls back to EGA if memory < ~360 KB) | `EMPIRE.EXE` |
| 0x0D EGA 16 | `EMP2.EXE` |
| 5 CGA / 7 Hercules | `EMP3.EXE` |

GO starts the game with `execl` (`093E:000E`) and then `exit(1)`. The command line is
`<exe> EXTERN PIM <VGA|EGA|CGA|HGC> <MOUSE|KEY> <SCARD|SOUND|NOSOUND>[ VIDEO] L<n>`. The language menu offers
only French (A), which passes `L0`, and German (B), which passes `L1` (GO jump table at `0622:02EB`). `L<n>` maps
to the data-file suffix through the table at `1E5D:1082`/`1B7D:2750`: L0 is B (French), L1 is E (German),
L2 is A, L3 is D, L4 is C.

Every build contains the whole game (worlds 1, 2 and 4, all `MONDE%d%c`, `INTER%d%c.PGM` and `FINAL%c.PGM`
strings). The three builds share the same game code. EMPIRE (VGA) additionally has the debug strings
(Paral/Imob/… and `A:%02d …`). No handover between executables happens during play. `EMPIRE.SAV` is only the
save-slot index (§9).

Command-line switches understood by `EMPIRE.EXE` (`1E5D:018D`) ([C]):

- `W<n>` starts directly in world n (`[0x31CA]`, `[0xAFE]=1`).
- `L<n>` sets the language.
- `DB` sets `[0x9B1]=0`, which stops `DATA.STL` models from loading.

---

## 1. Main loop and state machine

### 1.1 Program start (`39E0:000F` → `1E5D:018D` main) [C]

1. The startup code parses the hardware switches (`39E0:000F`), then calls the game main `1E5D:018D`.
2. Main loads fonts, `MORE.STK` and `FIXE.STK`, and the projectile and effect models: STEAK, FROID, AIGUIL,
   FUSIONP, FLAMME, ARACH, GAZ, LAZER02R, ROBOTT, GRENADE, MISSIL, ETOUR and OEUF. Their far pointers are at
   `[0x313A]`, `[0x2EAC..0x2ED4]` and `[0x314A]`. It then loads the HUD sprites and music (`EMPIRE.TBR`/`.MDY`).
3. It enters the **world loop**:

```
world = [0x31CA] (default 1)
do {
    [0x3208] = world                                   // current world
    if prev ([0xAFE]) == -1: show EMPFD.CMP             // new game: no briefing
    else: show PERFD256 (VGA world 4) or J16.CMP, then INTER<world><lang>.PGM text (1E5D:0003)
    [0xAFE] = world
    play_world("MONDE<world><lang>")                    // 1B7D:060C, returns when [0x31CA] != 0 or quit
    if ([0x31CA] == -1  /*New game*/  ||  [0x9AF] != -1 /*load from other world*/) {
        reset stats: shield=0 temp=6 oxy=6 life=0 fatigue=0 charge=0, [0x3BA]=0, [0xAFE]=-1
        if [0x9AF] == -1: world = 1                     // New game
        [0x9AD] = 0; [0x3140] = 0                       // no inventory carry-over
    } else [0x3140] = 1                                 // teleport: carry inventory
} while (world != 0)                                    // 0 = quit (Ctrl+Q) or after the ending
```

### 1.2 `play_world` (`1B7D:060C`) [C]

**Load:**

- `.3DW` (`2953:00F2`) into `[0x31BE]`. World header offsets: `+0x1C` = static instance count,
  `+0x14` = model-id per instance, `+0x0C` = zone table (19-byte records), `+0x20` = zone count,
  `+0x3A` = view pitch, `+0x3C` = zoom (FOV).
- `.DAT` (`0E4F:0363`/`0E4F:0005`, see §7.1).
- 20 dynamic "steak" slots are appended after the static instances (`[0x3134]` = first slot). A further
  20 + 20 slots hold moving objects (projectiles and thrown items, list at `0x2C36`) and animal bodies.
  At load (`1B7D:08DD..0C6D`) 40 slots are appended and the world's object count `+0x1C` raised by 40, then the
  20 projectile slots (pool `[0x2C40]`, first index `[0x2D7E]`) with instance id **997** (`1B7D:0AE5`) and
  `+0x1C` raised by 20; so the radar's id test (§8) covers them.
- **Carry-over:** the inventory from the previous world (the list `0x30E2`, `[0x9AD]` items, stored as model ids)
  is re-created as owned objects. If the new world has no object with that model id, the game aborts with
  "Objet absent : %d".

**Initialisation:**

- The player instance `[0x30E0]` is the instance whose model id is 0x63 (99).
- The initial stats are set (see §4.5).
- The arrival counter `[0x3286]` is set to 0x13 (teleport-in effect and heal, §4.5).
- The event `A(-999, 99)` fires in normal detail, or `A(-999, 98)` in low detail (`[0x1934]==0`). The world
  script's init trigger uses it to place blockers and hide decoration.
- If a save is pending (`[0x9AF] != -1`), `0C0D:08EF` loads it.

**Per rendered frame** (the loop at `1B7D:1AB4`):

```
poll keyboard/mouse (33B7:117F, 1B7D:030A = death handler)
render 3D (2243:02BF radar + 2243:14DF view/effects)
07A4:113B  key & HUD command handler (§2)
RMB toggles pointer mode [0x9AC]
ticks = min(elapsed_ms / 70, 5) + 1                    // 33B7:1D60 = ms clock (RTC 1024 Hz or ftime)
repeat ticks times:                                     // GAME TICK = 70 ms (~14.3 Hz), 1..6 per frame
    1B7D:0231  environment tick (§4) → also NPC AI 1585:0042, projectiles 1585:113D, animals 03A5:319C
    0A2F:1A7A  read mouse
    07A4:000D  player movement (§3)
    07A4:2551  active tool effect (§6.3)
    1585:249E  armed mines within 50 units → D(mine,0x62) + player damage type 8 (§5.2b)
    for each object drawn last frame (list 0x37DE): if |dx| and |dz| < model word5 (+0x12) + params[0x14] → A(obj, 0x61)
2243:14DF  frame effects (status overlays, arrival heal, radar ping)
every frame (1B7D:1B79) and every 5th frame: the copy-protection check on the INT1/INT3 vector bytes GO.EXE wrote (§12; ignore)
"Optimal mode": adapt view range [0x1280] (150/225..2000) to frame time
exit loop if [0x31CA] != 0, or Ctrl+(scancode 0x1E, i.e. 'Q' on AZERTY)
```

**Exit:**

- The inventory is collected into `0x30E2`, with at most 40 items (`[0x9AD]`).
- If `[0x31CA] == -2`, the **ending** plays: `FINAL<lang>.PGM` scrolls, then `[0x31CA] = 0` and the game quits.

`[0x31CA]` ("next world") values [C]: **0** = keep playing (or quit if the quit key was pressed), **1/2/4** =
teleport to that world, **-1** = New game, **-2** = ending.

### 1.3 World progression [D]

From the world scripts (`docs/scripts/*_pgm.txt`):

| from | trigger | requirement | to |
|---|---|---|---|
| World 1 (arrival zone, `MONDE1`) | activate teleporter instance 348 (`A(-348,99)`, trigger 116) | "POSSEDEZ-VOUS UN BADGE DE SORTIE? O/N". Answering Y leads to "PRET POUR LA TELEPORTATION? O/N", then `SPECIAL 0` needs item 38 "Badge de sortie" in the inventory. The badge is consumed. | **World 4** (Tiph-Ether city) |
| World 4 | instance 124 (trigger 72) | item 10 "Badge de sortie" | **World 2** (surface) |
| World 2 | instance 491 (trigger 134) | item 21 "Badge de sortie" | **World 4** (second visit) |
| World 4 | `A(-173, 3)`: use a tool of subtype 3 ("Psycho") on instance 173 | "TU NOUS-M'AS DONC TROUVE, HUMAIN!", then `SPECIAL 3` | **Ending** |

- `SPECIAL 0` increments `[0x3BA]` when the destination is world 4 (`0E4F:1C5E`).
- World 4's init trigger runs `SPECIAL 4` ("if `[0x3BA]` >= 2 show instances 141/124 and 228/0"). This opens
  the way to the Malkout only on the **second** visit to world 4.
- The exit badges are class 10 objects: not in the world initially, carried by an NPC (§6.1, dropped on death) or
  obtained another way (dialogue/scripts; see open questions). [I]
- Using Psycho on any Malkout body (model 999) gives "LAISSE-MOI-NOUS TRANQUILLES, HUMAIN!".

### 1.4 Death and game over [C]

- Life (`[0xD96]`) reaching 0 in the damage routine fires `D(player, 0x62)`.
- `1B7D:030A` runs while life == 0:
  - the player body becomes visible and the hands are emptied;
  - "VOUS ETES MORT!" is shown;
  - the camera orbits the body (`[0xA36]` += 4°/frame);
  - the environment keeps ticking.
- On RMB it opens the main menu `12CE:1B99(0)`. While dead only **New** and **Load** are enabled; Save and the
  other items are greyed.
- There is no lives counter. The cheat "Illimited life" (`[0xD8F]`) forces life = 100 at every clamp.

---

## 2. Controls [C]

The keyboard is read through a scancode-indexed state table (`[0x40A8 + scancode]`, filled by the INT 9
handler in segment `35DC`). The layout assumes an **AZERTY** keyboard: scancodes 0x10/0x11/0x1E are "A"/"Z"/"Q"
on AZERTY.

| key (scancode) | action | code |
|---|---|---|
| **KP+ (0x4E)** or **LMB in mouse-steer mode** | walk forward | `07A4:000D` |
| KP− (0x4A) | walk backward | `07A4:000D` |
| ← / → (0x4B/0x4D) | turn left/right 6°/tick (clamped ±30/tick for mouse turns) | `07A4:000D` |
| Ctrl + ← / → | strafe left/right | `07A4:000D` |
| ↑ / ↓ (0x48/0x50) | view pitch (horizon offset `world+0x3A`) +16/−16, clamp −160..500 [I: pitch] | `07A4:000D` |
| Space (0x39) | re-centre pitch (steps of 20) | `07A4:000D` |
| End / PgDn (0x4F/0x51) | zoom (`world+0x3C`) +10 / −10, clamp 10..400 [I: FOV] | `07A4:000D` |
| either Shift | suppresses arrow and KP movement | |
| **RMB** | toggle mouse mode (`[0x9AC]`): steer mode (mouse X turns (x−160)/3 per tick, LMB walks, pitch auto re-centres) ↔ pointer mode (cursor for HUD and 3D clicks) | `1B7D:1B2D` |
| LMB on 3D view (pointer mode) | interact, fire or pick up (§5, §7) | `07A4:1DD8` |
| F1 (0x3B) | put the held/picked item away ("Rangement") / clear the active hand | `07A4:113B`, `102F:23E9` |
| F2 | eject (throw) the current hand item | `07A4:0CB7` |
| F3 | activate/deactivate the current hand item (fires `A(item, 0x54 on / 0x55 off)`) | `07A4:0816` |
| F4 | weapon inventory → weapon hand `[0x183]` | `102F:0083(1)` |
| F5 | object inventory → tool hand `[0x181]` | `102F:0083(0)` |
| F6 / F7 | radar zoom + / − | |
| F8 | next radar | |
| F9 | armour inventory → `[0x185]` | `102F:0083(3)` |
| F10 | activate/deactivate armour (`[0xD9C]`), fires `A(armour, 0x54/0x55)` | |
| F11 (0x57) | show X/Y/Z of the player (debug) | |
| C (0x2E) | talk to the selected NPC (dialogue) | `07A4:08EC` |
| Z (AZERTY; sc 0x11) | rest | `07A4:0FD4` |
| B (0x30) | toggle external (3rd-person) camera (only if `[0x1286]==-1`) | |
| H (0x23) | main menu | `12CE:1B99(1)` |
| Ctrl+P / Ctrl+H / Ctrl+O | pause / help overlay / options | `12CE:1369`, `12CE:2899`, `12CE:018F` |
| Ctrl+S / Ctrl+L / Ctrl+N | save / load / new game | `0C0D:2253`, `0C0D:23B4`, `[0x31CA]=-1` |
| Ctrl+Q (AZERTY; sc 0x1E) | quit to DOS | |
| Alt (0x38), when debug is unlocked | on-screen AI debug text (states, `A:P:B:T`) | |

Every key has a matching **HUD button**. The rectangles come from `HELP.RXY` and match the hit tests in
`07A4:113B`. The coordinates are x1–x2, y1–y2 on the 320×200 screen:

| zone | label | action |
|---|---|---|
| 22–297, 0–8 | communication window | message line |
| 31–96, 139–172 | control screen | current hand item. Click = F3. |
| 31–97, 132–135 | charge indicator | charge `[0xD9A]` bar |
| 223–272, 139–172 | radar screen | |
| 83–101, 19–28 | armour inventory | F9 |
| 217–236, 20–28 | armour activation | F10 |
| 104–215, 20–25 | armour level | shield `[0xD90]`, drawn as two mirrored bars |
| 5–18, 138–152 | store | F1 |
| 6–18, 154–167 | eject | F2 |
| 31–49, 175–184 | weapons | F4 |
| 53–71, 175–184 | objects | F5 |
| 276–289, 139–146 / 147–154 | radar + / − | F6 / F7 |
| 276–288, 157–172 | change radar | F8 |
| 231–273, 176–184 | compass | |
| 188–201, 123–136 | HELP menu | H |
| 116–129, 123–136 | rest | Z |
| 152–166, 134–146 | dialogue | C |
| 108–115, 166–192 | heat meter | `[0xD92]` |
| 204–210, 166–193 | oxygen meter | `[0xD94]` |
| 88–230, 192–199 | energy meter | life `[0xD96]` with fatigue `[0xD98]` |
| 0–319, 31–120 | 3D window | |

**Debug menu unlock** (`07A4:1616`) [C]: hold **C + A + I** at the same time (scancodes 0x2E, 0x10, 0x17; "A" is
the AZERTY key in the QWERTY "Q" position). GO.EXE's credits hint at this: "TRY TOO TO PRESS KEYS C,I,A DURING
GAME...". Five beeps play, the message "Programming:MARCIACQ Mathieu.Menu Unlocked!" appears, and `[0x18B]=1`.
From then on the H menu first shows a cheat list (`12CE:1B99`), selected with keys 1–5:

1. Illimited life (`[0xD8F]`)
2. All the objects (sets every object's owned flag)
3. View Collision (collision-grid viewer `1F65:038E`)
4. No Collision toggle (`[0x191]`)
5. Info Mode (`[0xE2A]`: prints every script event as `ZI%d`, `A%d %d`, …)

Alt then shows the per-NPC and per-animal AI debug lines.

---

## 3. Movement model (`07A4:000D`) [C]

- **Units:** world positions are 32-bit (`obj+7` x, `+0xB` y, `+0xF` z; y points down). The player keeps
  fixed-point accumulators ×256 (`[0x233A]`, `[0x2342]`).
- **Speed:**
  - Forward/back: `forward_vector(matrix +0x1F/+0x2B, 0x4000 = 1.0) >> 4` = 1024 accumulator units = **4 world
    units per tick** (≈57 units/s).
  - Strafe uses the right vector (`+0x1B/+0x27`) at the same speed.
  - There is no run, jump, gravity or vertical movement for the player. Y never changes.
- **Turning:** keyboard ±6°/tick. With the mouse, `(mouseX−160)/3` °/tick, clamped to ±30. Heading `obj+0x17` is
  in degrees 0..359.
- **Stun/freeze:** while `[0x2348] > 0` it decrements each tick and translation is zeroed. Turning still works.
- **Fatigue:**
  - While moving, `fatigue +1` every `params[0x12]+1` ticks (world 1: every 4 ticks).
  - While still, `fatigue −1` at the same rate (not while dead).
  - Frozen during the arrival effect.
- **Collision** (`1F65:0B0A(newX,newZ)`) returns 0 = free, 1 = wall, 2 = creature:
  - Any animal (8 slots) or NPC within **35 units** (x and z box) of the new position → 2.
  - Zones (`world+0x0C`, 19 bytes: `[0]x0 [4]z0 [8]x1 [0xC]z1` as 32-bit, `[0x10]` type, `[0x12]` inside-flag):
    - type **1** = solid box → 1;
    - type **2** = walkable override → 0;
    - **100..199** = event zones: `Z(type, player)` fires, then `ZI` on enter and `ZO` on leave (see §7.3);
    - **200..299** = disabled event zone (script `ZONE_OFF` adds 100);
    - **≥ 300** = laser turret linked to instance `type−300` (§5.5).
  - Otherwise a **512×512 bit collision grid** `[0x3212]` with 4-unit cells, centred at 0 (covers ±1024), is
    checked: bit set → 1. Out of range → free. At load the grid gets every object with 99 < id < 800
    (`1F65:0AEB`, mode 2), skipping model edges whose end points lie on the same side of the ground
    (`y1·y2 > 0`, `1F65:02D0..02F1`): objects entirely above or below y = 0 are not solid until a `SOLID_ON`.
- **Response:**
  - On 1: the step is reversed and retried (`07A4:03B9..03ED`). The code computes `d = −d × (10+random(10))/10`,
    but the factor is an integer division (10..19 / 10), so it is **always exactly 1**: the step is simply
    reversed. If the reversed step is also blocked, the player stops.
  - On 2: the player stops.
  - Either way `[0xD8E]` is set, and the next env tick does **life −1** and flashes the screen (`20C2:1539`).
    The bump sound plays only if the player actually moved (`[0x190]`, `20C2:1552`), so bumping a creature is
    silent. Because a wall hit pushes the player one step back and the next forward step is then free, pushing
    into a wall costs 1 life **every other tick**. *(Corrected 2026-09-30.)*
  - The zone test (and so the turrets, §5.5) runs inside this collision routine, at the pre-move position, and
    twice on a wall bump (`07A4:03A7`/`042D`).
  - Cheats: `[0x191]`/`[0x192]` bypass collision. `[0x192]` is also used by path "lock player" commands.

---

## 4. Player statistics [C]

All stats are 16-bit globals at `0xD90..0xD9B`. Script opcodes 9/10/11 address them by index 0..5 in this order.

| idx | global | HUD name | range (clamp `20C2:0FE0`) | notes |
|---|---|---|---|---|
| 0 | `[0xD90]` | armour level (shield) | 0..49 | Copied from/to the equipped armour item's `+0xA` when it is (un)equipped (`102F:0021`/`0001`). If it drops below 0: set 0 and life −1. |
| 1 | `[0xD92]` | heat meter (internal temperature) | 0..19 | Comfortable range 5..15. |
| 2 | `[0xD94]` | oxygen meter | 0..19 | |
| 3 | `[0xD96]` | energy meter (**life**) | 0..137 | 0 = dead |
| 4 | `[0xD98]` | fatigue (drawn inside the life bar) | 0..life | If fatigue > life: `life -= fatigue-life; fatigue = life`. If < 0: set 0 and life +1. |
| 5 | `[0xD9A]` | charge indicator (weapon/tool power) | 0..63 | Spent by weapons and some tools. No natural regeneration. |

### 4.1 Environment tick (`1B7D:0231`, every game tick)

```
every 3rd tick: if temp < 5 or temp > 15: show "Température interne trop basse/élevée" (text 64/63); life -= 1
oxy_counter++; if oxy_counter > params[0x10] (175): oxygen -= 1; counter = 0; if oxygen <= 0: "Attention! Plus d'oxygène!" (62)
clamp():  every 4th call of clamp, if oxygen == 0: life -= 1 (+ alarm sound)     // clamp runs ≥2x per tick
then: NPC AI (1585:0042), projectiles (1585:113D), bump damage (20C2:1539), animals (03A5:319C), path animations (2A8E:000D)
```

With world 1 values, oxygen falls one step every 176 ticks (≈12.3 s), so a full tank of 19 lasts ≈4 min.
Oxygen, temperature and life are also changed by scripts, mostly zone scripts and hit reactions (§5.4, §7.3).
There is no built-in temperature drift. Heat only comes from scripts, the thermal regulator and arrival.

### 4.2 Rest (`07A4:0FD4`, key Z or HUD button)

Rest loops until any mouse button is pressed or damage is taken (`[0x2346]`). Each iteration waits 2 vsyncs,
then does `life += 1; fatigue -= 1`, clamps, and runs the full environment tick (oxygen still drains).

### 4.3 Tools that affect stats (`07A4:2551`)

These act every tick while the tool is in the tool hand and activated. They key off the object subtype `+8`:

| subtype | item | effect per tick |
|---|---|---|
| 2 | Oxygène / Sphère d'oxygène (`+0xA` = 40–50 units) | if units > 0 and oxygen < 19: oxygen +1, units −1, event `O(item,3)` |
| 4 | Recharge (64 units) | if units > 0 and charge < 63: charge +1, units −1 |
| 5 | Régulateur thermique | if charge > cost `+0xA`: move temp 1 toward 10, charge −= cost |
| 6 | (field item; none in the data) | no cost: item sound, `O(item,3)`, sets `[0xE28]` (`07A4:27BC..27ED`). While set: NPCs within 80 units on x/y/z skip their AI (`1585:03AC`), animals within 80 skip theirs (`03A5:06F7`), enemy projectiles within 80 end (lifetime 0, `1585:122F`), and the mover collision test treats the 80-unit box around the player as a wall (`1F65:1301`). The frame effects draw 12 growing boxes (colour 8) and clear the flag every frame (`2243:1A7E..1BCC`), so the tick-time checks only see it on the 2nd and later ticks of a frame [C] |
| 3 | Psycho | no passive effect. Used on NPCs in dialogue (resets both moods, costs `+0xA` charge; `17E4:2AA0`) and on the Malkout (ending). |

### 4.4 Damage to the player (`1585:1D3F(amount, dtype, flag)`)

```
mult = (dtype == -1) ? 2 : DMG[armourActive && shield > 0 ? armour.subtype : 0][dtype-1]   // 8x14 byte matrix
dmg  = mult * amount
if dmg: fire D(player, dtype)                       // scripts add side effects (see 5.4)
if armourActive: shield -= dmg; overflow goes to life      else: life -= dmg
if life <= 0: fire D(player, 0x62)  (death)
stun timer [0x2348] = params[..] for dtype 1 (0x20), 2 (0x22, unless flag), 4 (0x24), 9 (0x26), 10 (0x28)
screen flash
```

### 4.5 Start values and heals

- **New game:** shield 0, temp 6, oxygen 6, life 0 (set to 1 at world load), fatigue 0, charge 0. Loading the
  .DAT adds `params[0x2A]` (64) to charge, capped at 63.
- **Arrival effect** (`2243:14DF`, per rendered frame after every world load):
  - For 19 frames: life +4, oxygen +1 once the counter is below 10, temp +1 once below 15 (capped at 10).
  - Then for 29 more frames: life +4 (cap 137), temp +1 (cap 10), oxygen +1 (cap 19).
  - Net effect: **every world arrival fully restores** life, oxygen and temperature. Stats are otherwise carried
    across worlds.
- **"Révision" station** (script, world 1 zone 110 and equivalents in worlds 2/4): asks "SOUHAITEZ-VOUS UNE
  REVISION COMPLETE? O/N". Yes gives shield +50, temp = 10, oxygen = 20, life +140, fatigue −140, charge +64.
- **World 4 zone 115 exit** (map edge) runs life −200, oxygen −20, temp −20, which is instant death.

---

## 5. Combat

### 5.1 Damage types (column of the damage matrix, also the weapon subtype) [C+D]

Projectile models of NPC and animal shots come from `1585:1CCF`. Player shots are hit-scan (§5.2): the jump
table at `102F:1438` only picks the look of the shot's on-screen animation (a beam or a flying model sprite), no
projectile is created.

| type | weapon (world items) | player visual | notes |
|---|---|---|---|
| 1 | Sphérogel | FROID ball | freeze: stun `params[0x20]` = 120 ticks |
| 2 | Lance-aiguilles | AIGUIL needle | sleep `params[0x22]` = 60. NPC needle variants: sleep / reset memory / −aggression / worse aim. |
| 3 | Lance-gaz | GAZ | gas (player script: oxygen −3) |
| 4 | Arachnopistol | ARACH web | immobilise `params[0x24]` = 45 |
| 5 | Fusil à fusion | FUSIONP | heat (player script: temp +2) |
| 6 | Lance-flamme(s) | FLAMME | fire (player script: temp +2) |
| 7 | Grenade | own model (item consumed) | explosion: kills give D-code 0x60 |
| 8 | Mine | own model | explosion; placed mines trigger by proximity (§5.2b) |
| 9 | Etourdisseur | white beam | stun `params[0x26]` = 90 |
| 10 | (sonic) | grey beam | stun `params[0x28]` = 48 (the "Ecran antison" armour blocks it) |
| 11 | (missile) | MISSIL | |
| 12 | Laser léger | red beam | also the turret laser type |
| 13 | Laser lourd | 9-line red beam | |
| 14 | Fusil Gauss | model | |

**Damage matrix** (first 0x70 bytes of MONDE*.DAT, rows = armour subtype 0..7, cols = type 1..14). World 1 [D]:

```
row0 none      1 1 6 1 10 6 200 240 2 4 20 6 10 12
row1 antichoc  1 0 2 1  3 2   3  10 1 2  0 2  3  4
row2 antigaz   1 1 0 1  3 2 200 240 1 2  7 2  3  4
row3 antison   1 1 2 1  3 2 200 240 0 0  7 2  3  4
row4 (w1 only) 0 1 0 1 10 6 200 240 0 0 20 6 10 12
row5 antifeu   1 1 2 1  0 0 200 240 1 2  7 2  3  0
row6 antilaser 1 1 2 1  3 2 200 240 1 2  7 0  0  4
row7 (w2 antichoc) 1 1 2 1 3 2 6 20 1 2 7 2 3 4
```

Base damage is small (`params[0x16]` = 5, or 10 in world 4; NPC and animal weapons have their own amount), so
the matrix provides the scaling. Explosions (7/8) are lethal without armour.

### 5.2 Player shooting (`07A4:1DD8` → `102F:1220`) [C]

- In pointer mode, with the weapon hand active (F3), LMB on the 3D view fires at the object under the cursor
  (`[0x1868]`, picked by the renderer).
- Cost: the weapon's `+0xA` charge (1–6). If charge is too low: "Plus assez de charge". Mines (subtype 8) cannot
  be fired.
- **Hit-scan:** no projectile exists. `102F:1220` first plays a 2D animation with the world frozen, then applies
  the damage to the clicked object (`102F:1C66..1EF2`):
  - beams (types 9 white, 10 grey, 12 red, 13 heavy red: five lines per gun; `102F:1498..16FB`) are lines from
    both bottom corners of the 3D view ((25,120) and (294,120)) to the cursor, drawn for one frame;
  - every other type flies a model rendered into a 32x32 sprite (`102F:18EF..1995`, 5 units farther each frame)
    from the lower left of the view (x 18..50, bottom y 121) to the cursor in n = max(4, (|dx|+|dy|+|dz|)/10)
    frames, d from the player to the target, 100 without one (`102F:1229..138D`); one frame per vertical
    retrace (70 Hz); x moves linearly, y as 1-(1-t)^3 (`102F:1A69..1AE2`). Types 1..6 and 11 fly FROID,
    AIGUIL, GAZ, ARACH, FUSIONP, FLAMME, MISSIL; 7, 8 and 14 the weapon's own model (`102F:16FD..1726`); the
    flame is not erased between frames and leaves a trail. The jump table `102F:1438` picks between these.
  - Details as ported: `remake/scripts/ai/player_shot.gd` (header).

  Then the clicked target takes the damage:
  - the player itself → `1585:1D3F(params[0x16], type)`;
  - an animal → `1585:230E(slot, params[0x16], type, …, alarm=1)` (that animal: aggression `2a+1` capped 10
    unless 11, mood −3 unless 20, wrap +20), and every other used animal slot with the same variant byte `+2`
    (corpses and eggs included, `102F:1CB9..1E2C`) gets aggression `+0xE = ((a+1)·6)/5` (cap 10, unchanged if 11)
    and mood `+0xD` −1 unless 20 (below 0 wraps +20);
  - a human NPC (model 0x58) → `1585:1EC9`;
  - any other object → `D(obj, type)` (scripts react: breakable things, generators, …).
- There is no range limit. The miss case (no object under the cursor) just animates.
- Grenades are consumed on throw (`+0xB=0`). Every click in the 3D view also costs fatigue +1.

### 5.2b Mines (`1585:249E`) [C]

- At world load, every object of class 1 whose instance has model 0x57 (87, the model the mine detector shows)
  goes into the mine list `0x2EE0` (count `[0x3132]`).
- Each tick the player, every NPC and every animal is tested against the mines. A mine counts when its instance
  is visible, its state bit 1 (`inst+0xA & 1`) is set (armed), and the target is within **50** units on x and z.
- A triggering mine:
  - stores its damage `obj+0xC` (5) in `[0x2D76]`;
  - fires `D(mine, 0x62)`, and the script plays the explosion and hides the mine;
  - makes the victim take `damage(amount, type 8)`.
- Mines cannot be fired (§5.2). They are presumably placed by ejecting them (F2) and armed through scripts. [I]

### 5.3 NPC and animal projectiles (list `0x2C36`, max 20, `1585:113D`) [C]

- Record (16 bytes): `dx, dz` (per tick), `ttl` (30 ticks; thrown items 6), `dtype` (0xFF = harmless thrown
  item), `amount`, instance, object pointer, `shooter` (NPC+1, −(animal+1), 0x7F = turret), `flag`.
- Each tick the projectile moves.
- **Hits:**
  - player within **30** units on x, y and z → `1585:1D3F(amount, dtype, flag)`;
  - an NPC within **40** (box on x, y and z) → `1585:1EC9`;
  - an animal within **40** → `1585:230E`.
  - The shooter is excluded. One shot hits **every** NPC inside its box in the same tick (no stop after the
    first). The animal test runs over every used animal slot, which includes corpses and eggs (`1585:165A`/`1676`).
- The pool holds 20 shots: when it is full, a new shot replaces the one with the lowest TTL (`1585:1B63`).
- NPC AI runs before the projectiles in the same tick (`1B7D:02E3`). Steps and shot vectors are floored
  `m·speed >> 14` (`1585:0764`, `0F70`).
- Wall collision kills the projectile.
- A thrown item flagged 0x4000 transfers that flag to the NPC or animal it meets and is used up (`1585:15AA`,
  `17CB`) [tracker tag, "Traceur"]. The radar lists a tagged instance on every detector whatever its id range
  (`2243:06CA`) and draws it as a dot in colour 6 (`2243:0AAA`, `0ADE`).

### 5.4 Hit side-effects are scripted [D]

World scripts contain `D(player_instance, type)` triggers. In world 1 the player instance appears to be 225. [I]
They set visual status properties on the player and change stats:

| type | effect |
|---|---|
| 1 freeze | temp −2 |
| 3 gas | oxygen −3 |
| 5, 6 fusion/fire | temp +2 |
| 2, 4, 7, 8 | visual only |

Visual properties are drawn by `2243:14DF`:

| bit | effect |
|---|---|
| 3 | random dots, colour 5 |
| 8 | dots, colour 8 |
| 4 | random lines (web) |
| 6, 7, 9 | border flashes |

### 5.5 Laser turrets (zones type ≥ 300) [C]

- While the player is inside the zone and the turret instance is visible, a counter on the instance (`+0xA`)
  runs down 8 ticks.
- It then fires LAZER02R (type 12, damage `params[6]` = 1–3) along the turret heading.
- These are the world 2 "green laser traps". [I]
- The turret code (`1F65:0F42..1175`) runs inside the player movement/collision routine `1F65:0B0A`, so turrets
  do not fire while the player rests or is tractor-locked, and run twice on a wall bump. The counter is not reset
  when the player leaves the zone, so the first shot on re-entry can be immediate.

### 5.6 Armour [C]

- Class 3 objects. The equipped one is `[0x185]`, activated with F10 (`[0xD9C]`).
- Its subtype (`+8`) selects the damage-matrix row. Its `+0xA` (50) is its shield charge.
- It only protects while active and while the shield is above 0.
- Swapping armour stores the old shield value back in the old item.
- Armour has no energy upkeep.

---

## 6. AI

### 6.1 Human NPCs ("formecs"; table `[0x2D78]`, 46-byte records from MONDE*.DAT; `1585:0042` every tick)

**Fields** [C for offsets, I for names]:

| offset | meaning |
|---|---|
| `+0` | instance |
| `+6` | HP |
| `+7` | max |
| `+8`, `+0xA` | saved path state |
| `+0x1C` | desired heading |
| `+0x1E` | paralysis timer |
| `+0x20` | "reacting" flag |
| `+0x21` | **A = aggression 0..10** |
| `+0x22` | weapon damage type |
| `+0x23` | fire cooldown |
| `+0x24` | shot damage |
| `+0x25` | aim tolerance |
| `+0x26` | regen chance |
| `+0x28` | times talked |
| `+0x29` | **P = fear (peur) 0..10** |
| `+0x2A` | **state** |
| `+0x2B` | carried item (dropped on death; 99 = none) |

The debug line is `A:%02d P:%02d B:%02d T:%02d` = A, P, cooldown, state.

**Behaviour:**

- NPCs are processed only within the view range `[0x1280]`.
- If paralysed (`+0x1E`): count down and freeze.
- Otherwise the NPC regenerates HP by chance (random(18) < `+0x26`).
- **State machine** (`+0x2A`):
  - 0 idle/path: the NPC follows its animation path (2A8E).
    - Player within **100** units: the path stops and the NPC takes over ("reacting").
    - Player within **45** units: every 32 ticks aggression +1 (crowding annoys people).
    - Player within `params[0xC]` (180): if P == 10, state becomes 20 (flee); else if A == 10, state becomes 1
      (hunt).
  - 1..9 hunt: turn toward the player and step forward. If blocked, turn `random(20)+90` = **+90..109°** and go
    to state 10 (`1585:0875..0887`). The heading to the player is not an exact atan2: `1585:0BD1..0DCB` tries
    headings in **5° steps** and keeps the one that minimises the L1 (|dx|+|dz|) distance on an L1 circle, which
    biases the aim up to about 15° toward the axes, then adds a jitter of `random(10)−5`.
    Stops when closer than 50.
  - 10 / 30: turning-in-place states; they return to 9 / 29 when the heading is reached.
  - 20..29 flee: move away. If the player is within 50, turn around (+180°); if that turn is more than 90° from
    the current heading, turn `random(60)+80` instead. If blocked, turn `random(60)+60` = **+60..119°** and go
    to state 30 (`1585:0A7A..0B4D`).
  - A or P reaching 10 while the NPC is near switches the state.
- **Shooting:** when hunting (state 1) or cornered (state 20), cooldown 0, a weapon type set, and the angle to
  the player within `+0x25`:
  - spawns a projectile with speed **6** (units per tick along the heading, `m × 6 >> 14`, `1585:0F70..0FBE`;
    30 is the TTL, so the range is about 180), type `+0x22`, damage `+0x24`;
  - cooldown = `params[0xE]` (30 ticks).
- **Damage to NPC** (`1585:1EC9`):
  - The multiplier comes from the damage matrix (NPC armour row).
  - Types 1/2/4/9/10 add paralysis. Type 2 (needle) variants: sleep, reset talk count, aggression −1, or double
    aim tolerance.
  - On death: `D(npc, 0x60 or 0x62)`. The carried item `+0x2B` drops at its feet (class −10, pickable).
  - Otherwise, when alarmed, A and P are doubled.
- Dialogue (other agent) and scripts (`SPECIAL 1/2`) also set A and P. Picking up certain items fires `O(item,1)`
  scripts that make guards hostile, for example "NPC0.aggression = 10" when you take world 1's radar.

### 6.2 Animals (`03A5:319C` dispatcher, `03A5:054D` per-animal AI; up to 8 at a time)

**Race and part tables:** `T21C8` in MONDE*.DAT holds 8-byte entries {part models ×3 …}. An animal is built from
three body-part models. The errors "Partie d'animal non définie" and "Race d'animal non définie" guard these
tables. World 1 races: Toriach, Pickiach, Feliach, Greniach (adults), Torion, Pickion, Felion, Grenion
(young). [D names; I for the adult/young mapping]

**Per-animal state** (22 bytes at `[0x2234]`):

| offset | meaning |
|---|---|
| `+0` | HP |
| `+1` | age (spawned animals start at 30, `03A5:26A4`; children at 0, see eggs below) |
| `+2` | **variant** = table-E index (`T21C8`); the race alarm and breeding compare this byte |
| `+3` | accuracy: the shot heading is jittered by `±(12−acc)·1000` matrix units (`03A5:000A`) |
| `+4` | shot damage |
| `+5` | third random stat (only counted in HP as far as traced) |
| `+6` | max HP = (`+3` + `+4` + `+5`)·6; HP starts at max (`03A5:29CC..29F2`). At spawn `+3`, `+4`, `+5` = `random(11)+2` each (2..12, `03A5:26A9..26E4`) |
| `+7` | armour row |
| `+9` | movement speed (table F value of the legs, part 3, `03A5:29F5..2A10`; step = `m · speed >> 14`, `03A5:09DC`). In the zig-zag gait it also serves as the phase: it ramps by ±2 between 0 and 25, turning ±80° at each end (`03A5:0A38..0B17`) |
| `+0xA` | jump direction |
| `+0xB` | attack cooldown |
| `+0xD` | **mood 0..20** (<10 fear, >10 attraction, 20 = tracking) |
| `+0xE` | **aggression 0..10** |
| `+0xF` | gait: 0 wander, 1 zig-zag, 2 hop, 3 straight line (no turning), 4 still |
| `+0x10` | shot damage type |
| `+0x11` | "Imob" timer |
| `+0x12` | heading |
| `+0x14` | "Paral" timer |

**Debug tokens** (VGA build) [C] map to these conditions:

- **Paral:** paralysed (`+0x14` > 0, counting down).
- **Imob:** immobile (`+0x11` > 0).
- **Coll:** hit a wall. Heading = object yaw (`+0x17`) + 90°, Imob = 10, and if mood < 10: mood +5 (cap 20)
  (`03A5:0E87..0EED`).
- **CollJ:** bumped the player (within 35). Heading = yaw + 90° and Imob = 10 as for Coll, but **no mood +5**:
  the mood does not change (`03A5:10C7..1102`).
- **Steaking !** / **No Steak !** / **SteakT**, the steak rules:
  - Steak (20 slots) within `params[2]` (25): the animal eats it (HP +5 up to max).
  - If the steak was **thrown by the player** (flag 0x200): "Steaking !", aggression halves and mood +10 (cap
    20). Otherwise "No Steak !".
  - Steak within `params[0]` (300) and not busy: **SteakT**, the animal heads for it. The heading is found by
    the **5° L1 search** (`03A5:158A..16E2`, see "Heading searches" below).
- **View:** sees the player within `params[0x18]` (180), or 2× that when mood == 20.
- **Turn:** with chance ∝ |mood−10|, the animal picks the heading toward the player by the **3° L1 search**
  (`03A5:1A84..1BCD`). If mood < 10 it adds 180° (flee). Otherwise Imob = 10 if `random(10) > mood−10`, else
  Imob = 0 (`03A5:1BEA..1C0F`): at mood 10 it mostly holds, at mood 20 it always approaches.
- **Attak:** if aggression > 0 and random(81) < (aggression−1)² (`03A5:1C54..1C77`), it fires a projectile (type `+0x10`,
  damage `+4`). Cooldown `params[4]` = 30 ticks.
- **Alarm** (player shot, §5.2): the hit animal gets aggression `2a+1` capped at 10 (unchanged if 11) and mood
  −3 unless it is 20, +20 if it goes negative (`1585:2446..2494`, only with alarm = 1). Then, while the weapon
  is armed (`[0x18A]`), **every other used slot with the same table-E variant byte `+2`** (`102F:1CB9..1E2C`;
  no HP test, so corpses and eggs are included) gets aggression `((a+1)·6)/5` capped at 10 (unchanged if 11)
  and mood −1 unless it is 20, +20 if it goes negative. The group is the table-E variant, not the table-G
  race.
- **In:** meets another animal (rules in audit_world N17). Same-race partners steer toward each other with
  `03A5:0041` (the 10° L1 search, below). Breeding, when both are within `params[2]` and a slot is free
  (`03A5:2266..2348`):
  - both parents' cooldown `+0xB` = `params[4]`; the free slot gets the egg timer `[0x21CE+2·slot]` = 10;
  - the child is created in that slot by `03A5:260E(slot, −1, parent1, parent2)`: each of the three parts is
    taken from parent 1 or parent 2 at random (`random(2)` per part), and the child's variant is the **table-E
    entry with exactly those three parts** (`03A5:27E6..2851`). If no entry matches, nothing happens (no egg,
    and the parents are not changed);
  - the child is placed at the parents' midpoint with a random heading, **age 0**, and gets the **per-field
    maximum** of the parents' `+3`, `+4`, `+5` (`03A5:2948..29C8`), HP = max = sum·6, the **table-F speed of
    its legs** (part 3, `03A5:29F5..2A10`; the parents' average written at `270A` is overwritten) and the gait
    from table E `+1` (`03A5:2A14..2A2A`);
  - the egg object (OEUF, `[0x2200+4·slot]`) is shown at the child's position;
  - only then are both parents' age set to 90 and both immobile for 50 ticks.
- **Eggs** are ordinary slot animals of age 0 whose egg timer is non-zero: they occupy an animal slot, count in
  the slot scans (race alarm, shot hit tests, mating "free slot") and run the normal AI, but move at
  speed·age/10 = 0. Each full AI call decrements the timer (`03A5:0D49..0E04`); while the slot is drawn it plays
  sound 15 at a pitch rising as the timer falls (3000 + 300·(10 − t)). At 0 it plays sound 16 ("bébé") if
  drawn and hides the egg object: the animal has hatched (about 10 AI calls).
- **Heading searches** (no atan2 anywhere in the animal code): each tries headings from 0° to 359° in fixed
  steps, takes a short probe step from the animal (`sin`/`cos` table × 5 `>> 14`), and keeps the heading that
  minimises the L1 distance `|dx| + |dz|` from the probe point to the target. This biases the result toward
  the axes. The step depends on the caller:
  - **10°**: `03A5:0041(a, b)`, two animals turning toward each other (mating approach `03A5:2358`, fight
    `03A5:25EE`); `a` gets the heading, `b` the heading + 180°, each only if its cooldown `+0xB` is 0;
  - **5°**: SteakT, toward a steak;
  - **3°**: Turn, toward the player.
  (The NPC hunt in §6.1 uses the same method with 5° steps.)
- **Age:** +1 every 64 ticks; above 100 wraps to 20. Young animals (age < 10) move at age/10 speed
  (`03A5:0CE1..0D3A`).

**Spawning** [C, parameters D]:

- Only slots 0..4 spawn.
- Each attempt picks a random point 37..600 units from the player on x and z. The chance (out of 100) is the
  **sum** of the `T2580` weights of the zones containing the point divided by the **number of entries** in the
  weight table (`03A5:388A`), or 50 when no zone matches.
- The point must be free of collision. The variant is `random(#table-E entries)` (a random animal variant,
  not a random race).
- Animals further than 600 units on x or z despawn.
- With more than 2 adult live animals, the farthest one is culled (`D(…,0x62)`).
- Only one animal per tick gets the full AI update (round-robin over 20), plus the ones flagged active.

**Death and steak:**

- Animal HP 0 fires `D(animal, 0x62)` (or 0x60 for explosions).
- The world script's handler sets the death visual properties (p1, p9, p11, p12, with 99-tick timers).
- When the timer of property bit 10/11 expires (`07A4:2267`), the animal slot is freed and a **STEAK** object
  appears at its position in a free steak slot. Bit 10's parameter decays in a few large steps, so the steak
  appears after about **4 FX steps** (not ~7 s; timer 99 means "no decrement"). So hunting means kill, wait a
  moment, then collect the steak.
- Steaks are pickable, stored as objects, and can be thrown (F2) to feed and calm animals. They carry over
  between worlds like other inventory. [C] The player never eats them: no code path uses a steak on the player.
  [C: no use-effect found]

### 6.3 Animated objects (doors, robots, lifts; table `[0x129E]`, 110-byte records; module `2A8E`) [C]

- These follow waypoint command lists (15-byte entries; type 8 = label with id at `+0xD`).
- Scripts control them:
  - `ANIM_START` (op 0x1C) clears the pause flag `+0x5A`;
  - `ANIM_STOP` (op 0x1D) sets `+0x5A = -1`;
  - `ANIM_GOTO label` (op 0x1E) jumps to a label;
  - `ANIM_DIR ±1` (op 0x21/0x22) writes `+0x64`; when the behaviour script next stops (3DW op 09), +1 makes the
    object solid and −1 non-solid (`2A8E:0668..06DA`).
- Path commands call `2243:1C52`:
  - lock or unlock the player (`[0x192]`);
  - make the object solid (if the player is inside its footprint, i.e. `|d| − 20 < word5/2` on x and on z, strict, word5 = model
    `+0x12`, `2243:1D43..1E1D`, and the object is visible: **life = −300**, doors crush);
  - make it non-solid.
- Doors are usually opened with `ANIM_GOTO door label1` plus `SOLID_OFF door`, and closed with `label2` plus
  `SOLID_ON`.

---

## 7. Objects, inventory, doors and scripts

### 7.1 Object table (MONDE*.DAT `T2594`, 14-byte records; `+60` spare records) [C for use, D for values]

| offset | meaning |
|---|---|
| `+0` | **class** |
| `+2` | world instance (0 = dynamic/steak template) |
| `+4` | name text index |
| `+6` | sound index (255 = none) |
| `+8` | **subtype / key code** |
| `+0xA` | count, charge or cost byte |
| `+0xB` | **owned** flag |
| `+0xC` | icon or radar mode |

Class values:

| class | meaning |
|---|---|
| 0 | object/tool, the "tool hand" |
| 1 | weapon |
| 3 | armour |
| 4 | radar/scanner |
| +10 | not placed in the world initially (held by an NPC, or hidden until released); the 10 is removed when released |

Item subtypes (`+8`):

- **Weapons:** the damage type (§5.1). `+0xA` = charge per shot.
- **Armour:** the damage-matrix row: 1 antichoc, 2 antigaz, 3 antison, 5 antifeu, 6 antilaser (world 2 antichoc
  = 7). `+0xA` = 50 shield.
- **Radars:** `+0xC` selects the radar entry (§8).
- **Tools:**

| subtype | item |
|---|---|
| 1 | Traceur |
| 2 | oxygen |
| 3 | Psycho |
| 4 | recharge |
| 5 | thermal regulator |
| 8 / 21 | Clé (key) |
| 9 | Badge (press badge) |
| 10 | Badge de sortie (exit badge) |
| 11..17 | Cartes d'accès (key cards) |
| 20 | Passe |

The key codes 8..21 are what scripts test: `A(target, keycode)`.

Starting inventory in world 1: the Etourdisseur (stun gun, owned flag already set in the data). [D]

**Inventory rules** (`102F:23E9`, `102F:1F17`, `102F:0083`) [C]:

- **Pick up** (pointer mode, empty hands, LMB on the item):
  - The item must be within **100** units (|dx|+|dz|).
  - Model-0x57 objects with state bit 1 cannot be taken.
  - Fires `O(item,1)`. The item flies to the cursor.
- **Store** it (F1 / store button, or click on the object inventory):
  - Allowed only if owned **class-0 items ≤ params[0x1A] (10)** and **weapons ≤ params[0x1C] (10)**.
    Otherwise "Plus de place dans l'inventaire" and the item is dropped back. The count skips the last 20
    item records, the engine-appended steak records (`102F:24F8`: loop to count − 20), so world steaks never
    count toward the limit.
  - **F1** stores the item without selecting it. Dropping it on the control screen (`102F:2565..25CA`) stores it
    **and** makes it the current hand (a tool the tool hand, a weapon the weapon hand), and fires `O(item,1)` a
    second time (so theft scripts on pickup run twice).
- **Eject** (F2 / eject button, `07A4:0CB7`): the hand is emptied and switched off without `A(item,85)`, `O(item,2)`
  fires, and the item flies forward as a moving object (10 units per tick for 6 ticks) and lands in the world.
  F2's Traceur test (`07A4:0F4C..0F81`, "still the armed tool") comes after the hand was cleared and never passes
  (an original bug); the inventory throw (`102F:2708`, `2948..296D`) tags with any Traceur.
- The inventory screens (F4/F5/F9) list owned items of one class as rotating models. A hard engine limit of 100
  per class exists ("Trop d'inventaire." is a fatal error, not gameplay).
- **Interact** (pointer mode, LMB on an object within reach: per axis `|d| − word5/2 < params[0xA]` (75), strict,
  where word5 is .3D header word 5, model `+0x12`, a designer value, not the object size; `07A4:1EFC..2053`):
  - with the tool hand active: sound, `O(tool,3)`, then `A(target, tool.subtype)` (card readers and similar);
  - with no active hand: `A(target, 99)` (touch or activate by hand);
  - out of reach: "Objet hors d'atteinte".
- **Walking into** any visible object: `A(target, 97)` every tick (electric fences, e.g. world 1 model 165,
  "ZONE INTERDITE", life −2).
- **Dialogue** (C): the target NPC must be within `params[8]` (75). It refuses if the NPC's A or P == 10.

### 7.2 Script (PGM) virtual machine (`0E4F:050E`) [C]

**Trigger table** (`T2568`, 6-byte records): `{int16 target, u8 event, u8 param (0 = any), u16 script offset}`.
Targets > 0 are model ids, targets < 0 are `-instance`, and −999 is the world.

| event | fired by | code |
|---|---|---|
| 0x10 **A** | act on or approach an object | `0E4F:180B` |
| 0x0F **D** | object hit by damage type, or killed (0x60/0x62) | `0E4F:1AC2` |
| 0x15 **O** | inventory item: 1 picked, 2 dropped, 3 used/fired | `0E4F:1A38` |
| 0x01 **Z** | zone touched | `0E4F:19A3` |
| 0x1A **ZI** / 0x1B **ZO** | enter / leave zone | `0E4F:164F` / `16D2` |
| 0x0D | procedure | `CALL`, `0E4F:1755` |

A-event parameter values:

| param | meaning |
|---|---|
| 97 | proximity |
| 98 | world init, low detail |
| 99 | hand, or world init |
| 0x54 / 0x55 | item activated / deactivated |
| other | tool key code |

**Bytecode:** little-endian words, positions as big-endian int32. The skip counts were taken from the table at
`0E4F:1549`.

| op | args | meaning |
|---|---|---|
| 0 | – | END (return) |
| 2 | b | MSG text[b] |
| 3 | b snd, w src, w param | play sound if source visible (src%1000 = model, 999 = any; snd 2 = 1/20 chance) |
| 4 / 5 | b zone | ZONE_OFF / ZONE_ON (zone type ±100; 0 = self) |
| 6 | b zone | fire Z on all zones of that type |
| 7 | w tgt, b p | raise A(tgt,p) (tgt 0 = self) |
| 8 | w | wait w ms (0 = wait for a key) |
| 9 / 10 / 11 | b stat, b v | ADD / SUB / SET player stat (0 shield, 1 temp, 2 oxy, 3 life, 4 fatigue, 5 charge) |
| 12 | b | CALL procedure b |
| 14 | w tgt, b p | raise D(tgt,p) |
| 17 | b prop, b val | SETPROP self (see below) |
| 18 | w tgt, b prop, b val | SETPROP tgt |
| 19 | – | redraw view |
| 20 | w sub, w a, w b | SPECIAL: 0 teleport-if-owned(item a → world b), 1 NPC a aggression = b, 2 NPC a fear = b, 3 ENDING, 4 if world-4 visits ≥ 2 show inst a, b |
| 22 | b item | GIVE: item owned, world instance hidden |
| 23 | b item | DROP: remove from inventory, unequip, place at player position (the item stays visible unless the script hides it) |
| 24 / 25 | [w tgt] 3×int32 | SETPOS self / target |
| 28 / 29 / 30 | w tgt [b label] | ANIM_START / ANIM_STOP / ANIM_GOTO label |
| 31 / 32 | w tgt | SOLID_ON / SOLID_OFF (add or remove the object's polygons in the collision grid) |
| 33 / 34 | w tgt | ANIM_DIR +1 / −1 |
| 35 | w tgt, b v | SETSTATE (instance `+0xA` byte) |
| 36 | w tgt, b v | IF_STATE == v, else skip the next instruction |
| 37 | b n | SKIP n instructions |
| 38 | b | ASK_YN (O/Y/Enter = yes, N/Esc = no): if the answer ≠ expected, skip the next instruction |

- The game's skip table assigns ops 17/18 lengths 1/3, but their handlers read 2/4 bytes. This is harmless:
  no SKIP ever crosses them. [C]
- The idiom `IF_STATE x==0; SKIP 1; END; <body>` means "run the body only if state == 0".
- `SETPROP`:
  - prop 0 = visibility (0 hides);
  - prop 5 = global flag `[0x3B8]` (border flash counter);
  - prop 99 with val 99 = clear all;
  - other props set bit `1<<prop` in the instance status word `[0x2E94]`, with timer `[0x2E90]` = val.
  - The timer decreases per frame and the bit clears when it reaches 0 (`07A4:2267`).
  - Bits 10/11 on an animal turn it into a steak when they expire.
  - The renderer (`0A2F:0007`) uses the bits for flash and dissolve effects.

### 7.3 Typical scripted mechanics [D]

- **Key-card doors:** `A(reader, card_code)` runs `ANIM_GOTO reader label1; SETPROP door p11=99;
  SOLID_OFF door; DROP card; SETPROP card-instance p0=0`. The card is consumed; world 1 has triggers 15, 19 and
  20.
- **Proximity barriers and customs:**
  - The ZI of zone 105 opens a gate (`SOLID_OFF`) and sends a guard robot along its path.
  - The ZO closes it and says "VEUILLEZ PASSER A LA DOUANE".
  - Using item 41 (a card) removes the "PASSAGE OBLIGATOIRE AU BATIMENT NORD" zone (`ZONE_OFF 109`).
- **Forbidden zones:** "ATTENTION! ZONE INTERDITE!" plus `ANIM_START guard`, or life damage.
- **Animal reserve:** releasing the animals (instance 303) runs `SOLID_OFF` on the fences and makes NPC 18 hostile.
- **Teleporters and the ending:** see §1.3.
- **Theft reactions:** `O(item,1)` triggers, e.g. taking the world-1 radar sets NPC 0 aggression = 10.

---

## 8. Radar, compass and HUD [C]

- **Radar** (`2243:02BF`):
  - `[0xE2E]` holds the selected mode: the `+0xC` param of the selected class-4 item, an index into `T258A`
    (10 bytes: `[0]` name string, `[2]..[4]` model-id range shown, `[6]` flags, `[7]` background colour, `[8]`
    blip colour). The radar "change" button cycles the owned class-4 items' params in record order, but only while
    one is selected (`[0xE2E]` > 0, `07A4:11F2`); the first owned one is selected by `07A4:27FD` after a world
    pickup, a load and at world start (not by the debug "all objects", which only sets the in-inventory bytes,
    `12CE:1CB3`). No mode: the panel is filled with colour 0.
  - The loop runs over the world's object count `+0x1C` plus 8 (`2243:0D2E`). Objects below the count, which
    includes the 60 slots appended at load (§2; projectiles id 997), are tested against the id range
    (instance id table); the 8 instances after them pass when 99 is in the range (`2243:070D`); an instance
    tagged by the Traceur (0x4000) passes on every mode (colour 6). Hidden objects (no 0x8000) never show.
    DOSBox (step 5, planet 4 hall, "Radar projectiles"): shots from the south drawn as colour-6 dots that stay
    while the player stands still (trails) and vanish when he turns.
  - The panel is 48 x 32 pixels, north-up (not rotated): offset (dx, dz) -> pixel (24 + (dx·zoom >> 9),
    16 − (dz·zoom >> 9)), i.e. `0x3000/zoom` units from the centre to the side edges and `0x2000/zoom` to the
    top/bottom; objects whose origin is farther are skipped. The player is a 2-pixel heading line (`2243:0D40`).
  - Shapes: the edges of every face of the object's model, rotated by its matrix (`2243:0A01..0C2E`, edge
    routine `2243:0003`); dots for flag 2. See remake/README.md "Radar" for the edge filters.
  - Zoom `[0xE2C]` starts at 60, steps ±4, max 100, min 12 (world 1), 20 (world 2) or 8 (world 4).
  - Radar entries [D]:

    | mode | entry | models shown | flags (p1 / p2 / p4) | picture | blip |
    |---|---|---|---|---|---|
    | 1 | Radar | 149–199 (p1) / 150–199 | 24 / 24 / 16 | model outlines | 15 |
    | 2 | Détecteur d'animaux | 99 | 19 | dots, every frame, alternate rows | 5 |
    | 3 | Détecteur de formecs (humans) | 88 | 19 / 27 | dots, every frame, alternate rows | 15 |
    | 4 | Scanner d'armes | 900–989 | 18 | dots | 7 |
    | 5 | Détecteur de mines | 87 | 18 | dots | 7 |
    | 6 | Scanner de matériel | 798–899 | 18 | dots | 7 |
    | 7 | Radar projectiles | 997 | 31 | dots, every frame, no clear (trails) | 6 |

    Background 8 for all. Where the items lie: planet 1 only the Radar (item 0, obj 34 at (720, -460)); planet 2
    modes 1..6 (items 43, 42, 37, 45, 20, 44); planet 4 all seven in the off-map store (items 0, 28..33).
  - Flags [C] (`2243:03F7..05D3`, `0E22..0E7B`, checked in DOSBox 2026-10-04): **2** dots (else shapes); **8** the
    shapes get a negative colour (`2243:0ACA`; dynamic instances too), which the VGA build draws as the plain colour
    (planet 2: fences in 15 on 8), and lets edges with both ends off the ground through; **16** the panel is filled
    with colour 0 while the player's position or heading differs from the last frame and drawn on the first frame
    he stands still (`[0xE33]` / `[0x3284]` / `[0xE3E]`, `[0xE35]` drawn); skipped when the options' "Radar"
    toggle `[0x5FB]` is on (off at start, `1E5D:0AA8`); otherwise the picture is redrawn only when the zoomed
    position (x, z x zoom >> 9: `[0xE36]` / `[0xE3A]`) or the heading changes or a redraw is forced (`[0xE30]`:
    world start, zoom, mode change), unless **1**: redrawn every frame and, in VGA, copied to the screen on
    alternate rows with the parity `[0xE31]` flipping each frame (`242D:067E`); **4** while nothing changed the
    buffer is not cleared first (`2243:054F..05A1`), so moving dots leave trails. The buffer is cleared with
    `[7]` (`2243:05A3`). Every mode has flag 16: the panel is black while moving.
- **Compass** (`20C2:1539`): the heading `obj+0x17` in degrees is printed with `"%2s%03d%2s"` at (232, 174) in the
  EMPIRE8.LET font, colour 6 (red on every planet). The two-character strings (DS:0DAD..0E0C; glyphs 0x99 W,
  0x9A S, 0x9B E, 0x9C N) bracket the heading: exactly on a cardinal its two neighbours ("N 090 S"), exactly on a
  diagonal the two cardinals ("N 045 E"), otherwise the 45° points around it ("E 108SE", "S 198SW").
- **Meters** (`20C2:10FC`) are redrawn only when their value changes. Each is a fill of the empty part, then an
  inclusive blit from a full-meter buffer filled at world load (`20C2:0BB7`): heat 1×20 at x 111 rows
  170..189 (rows `19 − t .. 19` shown, the rest colour 8), oxygen 1×20 at x 206 rows 169..188 (rows
  `19 − o .. 19`, empty part colour 0, nothing drawn at 0), charge 64×2 at (32, 133) (pixels `0..c`, rest
  colour 8), shield two 50×2 buffers meeting at x 154 / 166 on rows 22..23 (left shows columns `49 − s .. 49`
  ending at 154, right columns `0..s` from 166, colour 0 beyond; without armour [0x185] = −1 the centre
  153..166 × 17..24 is filled with colour 8 and (167, 22) / (167, 23) get colours 2 / 3), energy 138×2 at
  (90, 197) (life − fatigue columns of the life buffer, then the fatigue buffer, colour 0 from 90 + life to 227).
  Buffer colours: heat row i = `0xE0 + i·15/19`, oxygen row i = `0xD0 + i·15/19`, charge column i =
  `0xFF − i·15/63`, shield column k = `0xF0 + k·15/49` (colour 0 when k % 5 = 0; the right buffer mirrored), life
  column j = `0xB0 + [0,1,2,3,2,1][j % 6]`, fatigue the same + 4. The ramps are set at world load (`1B7D:18B6..195F`,
  `20C2:0EC3`): `0xF0 + i` = (4i, 60 − 4i, 0); `0xE0..0xEF` and `0xD0..0xDF` by the helper `1B7D:0001` (16 entries
  from c0 through c1 to c2, each channel `c0·(7−i)/7 + c1·i/7` truncated per term): heat (0,0,63) → (63,63,63) →
  (63,0,0), oxygen (0,63,0) → (63,38,0) → (63,0,0); `0xB0 + k` = (63 − 8k, 0, 0), `0xB4 + k` = (0, 63 − 8k, 0).
  Checked pixel for pixel in DOSBox (2026-10-04).
- **Control screen** (31–96 × 139–172): the current hand's item as its 3D model on colour 7 (blue), on colour 6
  (red) while the hand is armed (F3); empty hand: blue only (DOSBox 2026-10-04; the drawing routine itself is not
  traced).
- **Messages:** one line at the top (`12CE:2251`). The same message is not repeated within 30 ticks. While dead
  it always shows "VOUS ETES MORT!".

---

## 9. Save and load [C]

- **8 slots**, picked on `SAVE.CMP` (`0C0D:1E8B`).
- **`EMPIRE.SAV`** = 8 bytes: the world number of each slot. The shipped file is `01×8`. Save updates
  `EMPIRE.SAV[slot] = [0x3208]`.
- Load reads it. If the slot's world ≠ the current world, load sets `[0x31CA] = slotWorld` and
  `[0x9AF] = slot`. The world loop then exits, main loads that world and `0C0D:08EF` restores the slot after load.
- **`SAVE_%02d.INF`** (`0C0D:1B23`) is a raw stream of memory blocks written through a 512-byte buffer, in order:
  1. u16 world;
  2. instance transforms (`0C0D:13EB`) and further world tables (`17BD`, `1811`);
  3. `u32 size` + **the whole MONDE .DAT image** as modified at runtime (objects, NPCs, scripts);
  4. the collision grid block (`[0x3212]`, `[0x216]` bytes) and a byte;
  5. per-instance status arrays (`[0x2E98]`, `[0x2E90]` bytes; `[0x2E94]` words; n+20 entries);
  6. hands: `[0x181]`, `[0x183]`, `[0x185]`, `[0x17D]`, `[0x187]`, plus bytes `[0x189]`, `[0x18A]`, `[0x18C]`;
  7. radar zoom and mode;
  8. the 12 stat bytes (`0xD90..0xD9B`), armour-active, radar-ping;
  9. animation tables (`[0x3272]` count, 5 arrays);
  10. `[0x2D76]`, `[0x192]`, the instance model-id table, the stun timer, `[0x3BA]`.

  A remake should save the same logical state (§10.9), not this layout.

---

## 10. Remake spec (implementable summary)

### 10.1 Constants (per world, from MONDE*.DAT `params` after the 0x70-byte damage matrix; values for worlds 1 / 2 / 4) [D]

```
TICK_MS = 70                              # 1..6 ticks per frame in the original (min(dt/70,5)+1)
P_STEAK_SMELL      = 300                  # 0x00 animal steak attraction radius
P_STEAK_EAT        = 25                   # 0x02
P_ANIMAL_COOLDOWN  = 30 / 20 / 15         # 0x04 ticks  (w1 30, w2 20, w4 15)
P_TURRET_DAMAGE    = 1 / 3 / 1            # 0x06
P_TALK_RANGE       = 75                   # 0x08  (1A variant: 225)
P_REACH            = 75                   # 0x0A per axis, minus half object size
P_NPC_NOTICE       = 180 / 180 / 200      # 0x0C
P_NPC_COOLDOWN     = 30 / 20 / 150        # 0x0E
P_OXY_INTERVAL     = 175                  # 0x10 ticks per oxygen unit
P_FATIGUE_INTERVAL = 3                    # 0x12 (+1 per this+1 ticks)
P_PROXIMITY_MARGIN = 50                   # 0x14
P_PLAYER_DAMAGE    = 5 / 5 / 10           # 0x16
P_ANIMAL_SIGHT     = 180                  # 0x18 (x2 when mood==20)
P_MAX_OBJECTS      = 10                   # 0x1A
P_MAX_WEAPONS      = 10                   # 0x1C
P_UNKNOWN_1E       = 5                    # 0x1E (no reader found)
P_FREEZE, P_NEEDLE, P_WEB, P_STUN, P_SONIC = 120, 60, 45, 90, 48   # 0x20..0x28 ticks (1A: 60,24,24,36)
P_CHARGE_ON_LOAD   = 64                   # 0x2A
LIFE_MAX=137  SHIELD_MAX=49  TEMP_MAX=19 (ok 5..15, arrival 10)  OXY_MAX=19  CHARGE_MAX=63
MOVE_STEP=4 units/tick  TURN_KEY=6 deg/tick  TURN_MAX=30  PITCH -160..500 step 16  ZOOM 10..400 step 10
CREATURE_BLOCK_R=35  PROJ_HIT_PLAYER=30  PROJ_HIT_NPC=40  PICKUP_RANGE=100 (|dx|+|dz|)
```

### 10.2 Tick

```
def tick():
    env_tick_counter += 1
    if env_tick_counter % 3 == 0 and not (5 <= temp <= 15): life -= 1; msg(too hot/cold)
    oxy_timer += 1
    if oxy_timer > P_OXY_INTERVAL: oxygen -= 1; oxy_timer = 0
    if oxygen == 0 and every_other_tick: life -= 1          # ≈ original (clamp is called ~2x/tick)
    if bumped: life -= 1; bumped = False
    npc_ai(); projectiles(); animals(); paths(); player_move(); active_tool(); hazards(); proximity_events()
    clamp_stats()
    if life <= 0: enter_death()
```

### 10.3 Player movement

```
turn = keys(±6) or mouse((mx-160)/3) clamped ±30; heading = (heading+turn) % 360
if stun_timer>0: stun_timer-=1; move=0
v = forward*4 (KP+/LMB-steer) | -forward*4 | ±right*4 (Ctrl+arrows)
if v: fatigue += 1 every (P_FATIGUE_INTERVAL+1) ticks else fatigue -= 1 at same rate
r = collide(pos+v)                          # 0 free, 1 wall (grid/solid zone), 2 creature/NPC within 35
if r==1: v = -v; r2 = collide(pos+v); if r2: v=0     # (random(10)+10)/10 is integer division = 1
if r: bumped=True (1 life on the next env tick: in practice 1 life every other tick of wall contact); if r==2: v=0
pos += v;  fire zone Z/ZI/ZO; turrets
```

### 10.4 Damage

```
def hurt_player(amount, t, needle_flag=False):
    row = armour.subtype if armour_active and shield>0 else 0
    d = (2 if t==-1 else DMG[row][t-1]) * amount
    if d: event D(player, t)
    if armour_active: shield -= d; if shield<0: life += shield; shield = 0
    else: life -= d
    if life <= 0: event D(player, 0x62)
    stun_timer = {1:P_FREEZE, 2:(0 if needle_flag else P_NEEDLE), 4:P_WEB, 9:P_STUN, 10:P_SONIC}.get(t, stun_timer)
```

The same formula applies to NPCs and animals (their own armour row). Status timers add to the paralysis
counter. Kills fire `D(x, 0x60 if t in (7,8) else 0x62)`.

### 10.5 Player attack

- Click-to-hit on the object under the cursor. Cost = `weapon.cost` charge. Damage `P_PLAYER_DAMAGE`,
  type = `weapon.subtype`.
- Purely cosmetic projectile flight. Grenades are consumed.
- A shot animal: aggression = min(2a+1, 10) unless 11, mood −3 unless 20 (wrap +20). The other animals with the same
  variant byte `+2` (all used slots): aggression = min(((a+1)·6)/5, 10) unless 11, mood −1 unless 20 (wrap +20)
  (`1585:2446..2494`, `102F:1CB9..1E2C`).

### 10.6 NPC and animal AI

- Implement the state machines in §6.1 and §6.2 with the listed ranges.
- A useful simplification: NPC {idle-path, hunt, flee, turn}, driven by A (aggression) and P (fear) at 0..10
  with 10 as the trigger.
- Animal: mood 0..20 (flee < 10 < approach), aggression 0..10 (attack probability), steak attraction and
  feeding, breeding, and spawn/despawn around the player (600 units, at most 8 live, 5 spawnable, at most 2
  adults near).

### 10.7 Inventory and items

- Hands: tool (class 0), weapon (class 1), armour (class 3), radar selection (class 4).
- Caps: 10 objects and 10 weapons.
- Active tools tick every game tick (§4.3). Keys, badges and cards are identified by `subtype` (key code),
  which scripts test in `A(target, keycode)` events.
- Inventory carries across worlds by model id.

### 10.8 Scripts

Port the trigger table and the VM of §7.2 directly. `pgm_disasm.py` gives exact listings. Events are
A / D / O / Z / ZI / ZO / PROC, and targets are model ids or instances. This single system handles doors,
teleporters, customs, traps, reactions to theft and the ending.

### 10.9 World flow and save

- Worlds 1 → 4 → 2 → 4, then the ending (§1.3). Arrival fully restores the player.
- **Save:** world number, all object records (owned/state/position), NPC and animal tables, instance status
  bits and timers, path states, hands, radar settings, the six stats, armour-active, collision-grid changes
  (`SOLID_ON`/`OFF`), and the world-4 visit counter.

---

## 11. Open questions / not fully decoded

- **`[0x3A]`/`[0x3C]` of the world header (pitch vs camera height, zoom):** the effect is clear, the exact
  projection meaning is not decoded (renderer `2877`/`2243:12A5`).
- **Tool subtype 6 (`[0xE28]`):** no world object with class 0 and subtype 6 was found in the B data; its
  effect is traced in §4.3 (a protective field of 80 units).
- **How the player obtains the exit badges and cards** (class 10: carried by NPCs, dropped on death; or dialogue
  rewards): the dialogue module (`17E4`, other agent) may fire A events. World 4 trigger `A(806, 84)` and
  similar high param codes are probably dialogue-driven.
- **Exact animal gait modes** (`+0xF` 1..3) and the `T21C8`/`T2580` layouts are only
  partly understood (T2580 = {u16 zone, u8 probability, u8 ?}).
- **NPC armour row offset** in the 46-byte record (read by `1585:1EC9` via a register not resolved) and the NPC
  record fields `+0x0..+0x1B` beyond the ones listed.
- **Params `0x1E`** (value 5) has no reader found. The meaning of `SETPROP` bits 1, 2, 5, 6, 7, 12 in the renderer
  (`0A2F:0007`) is only known as "visual effect".
- The player instance number (225 in world 1) is inferred from the `D(-225, t)` scripts, not from `.3DW`.
- **Timing subtleties:** the arrival heal and status-bit timers run per rendered frame, not per tick. On a fast
  PC the original therefore ran them faster. Pick a fixed rate (≈ tick rate) in the remake.
- The **copy protection** (GO.EXE colour chart) is ignored by the remake; how it works is in §12.

## 12. Copy protection, running EMPIRE.EXE in DOSBox, and the DOSBox check (2026-10-04) [C]

**The protection is not a check in GO.EXE.** GO's colour-chart screen (GRILLE4 / GRILLE6, `0F69:0065`) picks a
4-byte record from the encoded strings at GO DS:0x9EE (`0F69:00BA..0157`: byte 0 bits 6..7 = the letter A..D,
bytes 1..2 the number, byte 3 the answer in bits 4..6), reads the colour digit (`[bp−0x52]` = 0..7), and then
writes four bytes of the interrupt vector table (`0F69:13F6..1460`): 0000:0004 (INT 1 offset low) = the record's
byte 3, 0000:000C (INT 3 offset low) = the typed colour, 0000:000D = 0000:000C, 0000:0005 = byte 3 (with a timing
variant that stores them the other way round and XORs 0x34), before `execl`-ing EMPIRE. EMPIRE.EXE then checks
`((byte[0:4] & 0x70) >> 4) == byte[0:C]` in six places (`03A5:2A3E`, `0C0D:1DB8` (save), `17E4:00AF` and
`17E4:0398` (dialogue), `1B7D:1B79` (every frame) and `1B7D:2133` (every 5th frame)); on a mismatch it calls
`0000:267B(0, 0, 0, −1)` and `0000:0B1A(0)`: in DOSBox the game hangs a few frames after the first view
(started without GO, the cockpit froze at the arrival). On exit EMPIRE writes 0x0C 0x22 0x38 0x4E back
(`1E5D:0FC2`). (The "anti-debug check" described earlier is this.) `EMPIRE.PSW` is a page/line/word table of
another (Finnish) manual protection that this version does not read.

**Running it directly** (the DOSBox check): a 19-byte COM that sets the INT 3 low byte from the INT 1 one,
`31 C0 8E C0 26 A0 04 00 24 70 B1 04 D2 E8 26 A2 0C 00 C3` (xor ax,ax; mov es,ax; mov al,es:[4]; and al,70h;
mov cl,4; shr al,cl; mov es:[0Ch],al; ret), then `EMPIRE EXTERN PIM VGA MOUSE SOUND L0` (GO's command line;
`L0` = French data B). Notes: the speed calibration (`33B7:0043`) divides by the timer ticks it measured and dies
with "Divide Error !!! Tout kaput !!" on a fast emulated CPU about half the time (retry; DOSBox 0.74 at fixed
20000 cycles); answer the AdLib prompt; `W<n>` starts in world n but sets `[0xAFE]` = 1 ("coming from world 1"),
so W1 shows the INTER1 briefing path and leaves the cockpit in the wrong palette (W2 works; for planet 1 start
normally). The keyboard state table assumes AZERTY scan codes (Q = sc 0x10 for the "A" of C+A+I, Ctrl+Q = sc
0x1E); digits in the debug menu need a US DOS layout (`keyboardlayout=none`, `usescancodes=true` in DOSBox on an
AZERTY Windows). Walk forward / back = keypad + / − (the arrows turn and pitch). The debug menu (C+A+I, then H)
stays open after an option until Esc (`12CE:1D17` loops back), and option 1 sets infinite life (life forced to
100, which hides any damage). At 20000 cycles the game runs several times its design pace (oxygen ran out in
~25 s): compare per tick. Save slots 0..7 are picked with the mouse on SAVE.CMP. F11 prints `X:%06ld Y:%06ld
Z:%06ld` on the message line.

**What the check found** (remake README "GE DOSBox check step 3"; screenshots `remake/art/screenshots/dosbox_ge_*`):
- Planet 1 start (no W switch): (50, 71), heading 90 ("N 090 S"); horizon on row 88 of the screen.
- Face sidedness (2701:0D28 / 112A, flag byte +10 of each 12-byte face: 1 one-sided, 2 double-sided, 3 never;
  GE models use only 1, 2 and three faces with 3): outside surfaces show their own colour (p9 / p10 houses, the
  pod), the planet 2 hall MAIMAIRE's walls from inside the half-bright 0x80 entries (0x695959 = p4 / 2,
  0x3C2C2C = p2 / 2).
- Draw limit: with the default detail ("Less View", `[0x127D]` = 0) objects beyond their .3D word 7 on x or z
  (2877:02CD..034F) or in depth (2701:04FD..0516) are not drawn: no obelisks (200) or laser posts (300) in the
  planet 1 start view; houses (MAISON 20000) far away are. The ground dots were drawn, so the Optimal view range
  was above 525.
- Pickup (pointer mode, left click on the item): straight ahead out of reach at |dx| + |dz| = 107 ("Objet hors
  d'atteinte"), taken at 99; at 45° out at 102 (Euclidean 72), taken at 86: the rule is |dx| + |dz| <= 100, no
  wall test involved here.
- Planet 2 drawbridge PONT00 (obj 354): raised, it stops the player coming from the east at x = 692; a plain
  click shows "ATTENTION! ZONE INTERDITE!"; with the key (CLE, obj 244 at (580, 570) inside the house MAISNEW;
  taken it says "Clé"), dropped on the control screen (= tool hand) and armed with F3, a click on the deck
  lowers it at once (at DOSBox pace) and the key is used up; the lowered deck is driven across (692 -> 540).
- BLIND01 obj 50 (planet 2, (0, 230)) is opened by zone 105's enter script (SOLID_OFF + ACTOR_GOTO 1) and closed
  on leaving, so it never blocks the way out of the hall. Every closed BLIND01 sits on a solid FILROUGE laser line,
  so a drive cannot tell which of the two blocks.
- Electric plate PLATEF (planet 2, (525, 775)): nothing visible while standing at |dz| = 27 (damage hidden by the
  infinite-life cheat). Settled by step 4 (below).

**DOSBox check step 4 (2026-10-04;** remake README "GE DOSBox check step 4"):
- Pace: at 20000 cycles the game runs ~9x its design pace; without the infinite-life cheat the oxygen runs out
  within a minute and the player suffocates (the step 3 "near the plate" deaths). At `cycles=fixed 4000` the
  pace is close to the design one (plate damage ~15 ticks a second), but the Optimal view range then drops (far
  objects interlaced, no ground dots): Optimal subtracts 30 whenever 50000 / frame ms < 40 (`1B7D:21BE`).
- Electric plates: planet 1 PLATER #59 at (90, -100), approached along x = 51: no damage at z = -47 (|dz| 53),
  damage at the next step (|dz| ~47): "ATTENTION! ZONE INTERDITE!" and life -2 a tick. The proximity loop
  (`1B7D:1D58..1E10`, over the drawn-objects list `[0x37DE]`) fires event A 97 while |dx| and |dz| < model +0x12
  (header word 5; PLATER 1) + params +0x14 (50), strict; objects whose position record is type 3 are skipped
  (`1B7D:1D78`; no hazard object is type 3).
- Far-object interlace: confirmed with Constant Range 225 / 300 and "Turbo Fog" 94 % (`[0x128C]` = 1): objects
  whose depth - radius exceeds range x `[0x128C]` >> 4 are filled on even screen rows only (odd view rows; e.g.
  the planet 1 VOLANT ships rows 48..64, the planet 4 house rows 64..76); lines and near objects solid. The options
  box (Ctrl+O): Turbo Fog n% = 100 - n x 100 / 16 (`12CE:07F7`; the left arrow raises n, the right lowers it),
  Optimal mode, Constant Range, Screen Size, and toggles Default / Radar (`[0x5FB]`) / View (`[0x127D]`) / Half
  (`[0x5F9]`). The flat MURINVIS diamond #338 left of the planet 1 start, solid in the step 4 shot, was seen from
  x = 61 there (depth 64 - R 50 = 14, not > 14); step 5 (below) confirmed the rule.
- Steer-mode sight (`1B7D:1E68..1F1D`): a 7x7 box at view (157..163, 42..48) = screen rows 73..79, top / bottom
  colour 7, sides colour 15, centre dot (160, 76) colour 6, drawn when pointer mode is off and no button press
  interrupted the frame (`[0xE29]` = `[0x1F3]`); pointer mode shows the pointer sprite and no sight.
- Detectors: see §8 (table and flags; all six of planet 2 cycled after "all objects" + save + load).
- Closed gates: planet 4 gate 241 (-250, -300) has a FILROUGE (#249, id 249) that no script makes solid; zone 130
  (north) opens the gate. Driven north from the south side (past the fence with the debug "No Collision", then
  collision on) the player stops at z = -405 in front of the closed shields (z -340..-260): the gate blocks by
  itself. The debug menu option 3 "View Collision" draws the collision grid around the player over the view.

**DOSBox check step 5 (2026-10-04;** remake README "GE DOSBox check step 5"):
- Far-object interlace boundary, planet 1, Constant Range 225, Turbo Fog n = 1 (threshold 14), heading 90: the
  MURINVIS diamond #338 at (125, 150) (type 3 record, R 50) is striped from (50, 71) (depth 75) and (60, 71)
  (65), solid from (61, 71) (64): depth - R > threshold, strict. The depth is the view z of the origin for every
  record type (type 3: x / z from the 24-bit fields, `2701:022A..02F5`), and every face of 3+ points, flat
  4-point ones included, is filled through `2EB6:01B5` -> `2DAF:07CC` while `[0x3E37]` is set.
- Detectors on planet 4 (`W4`, debug "all objects", save + load, F8): all seven cycle; "Radar projectiles"
  shows shots (projectile pool, id 997) as colour-6 dot trails, cleared on moving / turning (flags 31).
- AGE's crosshair box sits on its projection centre (no offset like GE's sight); its adaptive range (`[0D26]`,
  300..900) stayed at the world value in the DOSBox runs (M4_01 interlace).

## Appendix A: key functions (EMPIRE.EXE)

| addr | role |
|---|---|
| `1E5D:018D` | main / world loop |
| `1E5D:0003` | INTER briefing text |
| `1B7D:060C` | play_world (load, frame loop, exit, ending) |
| `1B7D:0231` | environment tick |
| `1B7D:030A` | death sequence |
| `07A4:113B` | key/HUD command handler |
| `07A4:000D` | player movement |
| `07A4:2551` | active tool effects |
| `07A4:0FD4` | rest |
| `07A4:1DD8` | 3D-view click (interact/fire/pick) |
| `07A4:0816` | activate hand item |
| `07A4:0CB7` | eject |
| `07A4:08EC` | start dialogue |
| `07A4:2267` | status-bit timers, animal→steak |
| `20C2:0FE0` | stat clamp and oxygen suffocation |
| `20C2:10FC` | HUD meters |
| `20C2:1539` | bump damage and compass |
| `1585:1D3F` | damage player |
| `1585:1EC9` | damage NPC |
| `1585:230E` | damage animal |
| `1585:1CB3` | damage matrix lookup |
| `1585:1CCF` | projectile model per type |
| `1585:0042` | NPC AI |
| `1585:113D` | projectiles |
| `1585:249E` | mine trigger check |
| `03A5:319C` | animal spawn/dispatch |
| `03A5:054D` | animal AI |
| `03A5:3A2A` | animal init |
| `102F:0083` | inventory screen |
| `102F:1220` | player fire |
| `102F:1F17` | pick up |
| `102F:23E9` | store/eject |
| `0E4F:0005` | MONDE.DAT parse |
| `0E4F:050E` | script VM |
| `0E4F:03CE` | SETPROP |
| `0E4F:1C5E` | SPECIAL |
| `0E4F:164F/16D2/180B/19A3/1A38/1AC2/1755` | event dispatch ZI/ZO/A/Z/O/D/PROC |
| `1F65:0B0A` | player collision and zones |
| `1F65:067C` | add/remove collision polygons |
| `2243:1C52` | path command callback |
| `2243:14DF` | frame effects |
| `2243:02BF` | radar |
| `12CE:1B99` | main and cheat menu |
| `12CE:018F` | options |
| `12CE:2251` | message line |
| `0C0D:2253/23B4/1B23/08EF` | save/load |
| `33B7:1AB1` | `random(n) = rand()*n/0x7FFF` |
| `33B7:1D60` | ms clock |

## Appendix B: key globals (EMPIRE.EXE DS)

| global | meaning |
|---|---|
| `0x31CA` | next world / command |
| `0x3208` | current world |
| `0xAFE` | previous world |
| `0x9AF` | pending load slot |
| `0x3BA` | world-4 arrivals |
| `0xD90..0xD9A` | stats |
| `0xD9C` | armour active |
| `0x2348` | player stun timer |
| `0x181/0x183/0x185` | tool/weapon/armour object index |
| `0x17D` | active hand |
| `0x189/0x18A` | tool/weapon armed |
| `0xE2C/0xE2E` | radar zoom/selection |
| `0x9AC` | pointer mode |
| `0x18B` | debug unlocked |
| `0x18C` | external camera |
| `0x191/0x192` | no-collision / lock player |
| `0xD8F` | infinite life |
| `0xE2A` | info mode |
| `0x2230` | world params |
| `0x2574` | damage matrix (DAT base) |
| `0x2594` | object table |
| `0x2570` | texts |
| `0x2568` | triggers |
| `0x2584` | script bytecode |
| `0x2D78/0x2D7C` | NPC table/count |
| `0x2234` | animal states |
| `0x2150` | animal instances |
| `0x129E/0x129C` | path-animated objects |
| `0x2C36/0x83C` | moving objects/count |
| `0x3134` | first steak slot |
| `0x30E0` | player instance |
| `0x31B2` | player object |
| `0x31BE` | world (3DW) |
| `0x2E94/0x2E90/0x2E98` | instance status bits/timer/effect |
| `0x1280` | view range |
| `0x3212` | collision grid |
| `0x40A8+sc` | key states |
