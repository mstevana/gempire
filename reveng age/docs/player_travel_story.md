# AGE: the player's FORMEC, level travel, story order, win and death

Addresses: `asm/EMPIRE.rd.asm` (DS = 3685); data from `export/` (see export_formats.md). Confidence:
**[C]** read from code, **[D]** from data, **[U]** user-confirmed, **[I]** inference.

## 1. The player body: a FORMEC, drawn with the model VEHIC01

- **[U] The player is in a FORMEC, as in GE** (user confirmation, 2026-10-03). The open question in
  comparison_ge_age.md §6 ("VEHIC01 vehicle vs FORMEC suit") is closed: there is no separate vehicle.
- **[C] VEHIC01.3D is the world model of the player's own FORMEC.**
  - Every level has an object with **id 1** (object index 1). It uses VEHIC01.3D in the 3D levels, the M6 rooms,
    the intro scene M0_00 and the transition scene M2_09. M2_01, M3_00, M5_00 and M9_00 use NULOS instead.
  - The level loader looks for the first object with id 1 (`116C:1E2C..1F5C`); if there is none it fails with
    "Moi introuvable." ("me not found"). It then:
    - stores the object pointer in `[0x2446]` and the index in `[0x2778]`
    - clears its visible flag (`flags &= 0x7FFF`)
    - puts the camera at its position (`07B9:0DD6`, which also sets the player position `[0x1AF2..]`)
    - sets up the projection with the focal length `world+0x3C` and the pitch `world+0x3A` (`2C81:0247`)
  - GE used the first object with id 99 as the player start. AGE uses id 1.
- **[C] F3 (outside view, `07B9:1337`)** sets the 0x8000 visible flag on that object and switches the camera to the
  external camera object `[0x244E]` (`1DEE:13BC`). So VEHIC01 is what the player sees of their own FORMEC from
  outside. A second F3 hides it again.
- **[D] Shape.** VEHIC01 is a small wedge: about 20 × 12 × 32 units (x × y × z), with an antenna line. The FORMEC
  pictures of the docs computer (`images/DOCS/2ORMEC.png`) show the same kind of wedge-shaped hover craft with a
  pilot.
- **[D] Docs text.** The docs computer describes the FORMEC's modules as an anti-grav generator ("fixed altitude
  120 cm"), protection (the stasis screen), life maintenance and a motor block ("speed 20 m/s").
- The AGE FORMEC is therefore the same concept as GE's FORMEC01 pod, with a new model, and is hidden in first person.

### Eye height [C/D]

- **The camera is at the id-1 object's origin.** There is no offset: the renderer uses the player object's
  transform (`1DEE:13CC..13E6`).
- In the 3D levels the object starts at **y = −15** (Y down), so the eye is **15 units** above the ground:
  - M1_00, M1_01, M4_00, M4_01: y = −15
  - M2_00: y = −88, because the start is on top of the TOUR tower
  - GE: 10 units
- At the GE remake scale (1/16 m per unit) 15 units is 0.94 m; the docs text says 120 cm.
- **Movement keeps y.** Only x and z change (`[0x1AF2]`, `[0x1AFA]`, 24.8 fixed point, so "position ×256" is
  confirmed). The height changes only through MOVE, lifts and riding (ACTOR_ATTACH).
  This matches the "fixed altitude" antigrav.

### Speed and controls (`07B9:04CB`, the per-tick player routine; one tick = 70 ms) [C]

| input | effect |
|---|---|
| mouse X | yaw += (mouseX − 160) / 3 degrees per tick, clamped to ±30; the mouse is re-centred to x = 160 every tick, so it acts as relative steering |
| mouse Y | throttle: speed = (100 − mouseY) × 30, clamped to ±3072 (1/256 units per tick). Small speeds (< 600) lose 10 per tick and are cut while turning. The cursor Y is rewritten from the speed (`0BC7:0168`) |
| keypad + / keypad − | full speed forward / back (±3072/256 = **12 units per tick ≈ 171 units/s**) |
| ← / → | yaw ∓6° per tick (about 86°/s) |
| Ctrl + ← / → | strafe 4 units per tick (the object's right axis × 1024/256) |
| ↑ / ↓ | view pitch `world+0x3A` ±16 per tick, clamped to −100..400. When the mouse is idle and no pitch key is held, the pitch returns to the level value `[0x25F6]` at 5 per tick |
| debug (C+A+I unlocked) + LShift | the maximum speed becomes 0x1000 (16 units per tick) |
| F11 with debug | prints the player coordinates |

- **Maximum speed** `[0x1B5]` = 3072 (DS initial value): 12 units per tick. At 1/16 m that is about 10.7 m/s; the
  docs text says 20 m/s.
- **Collision.** Movement is tested per axis by `0600:0720` (the scrolling grid); the result goes to `[0x202]`.
  Zone contact is `0600:0C33` (the player's zone test, below).
- **The player's zone test `0600:0C33` [C, 2026-10-05].** Called once per tick at the end of the player routine
  (`07B9:0D36`, after the step) with the player object [0x2446]; it is not reached while frozen ([0x863], the
  routine is skipped at `14D0:0778`), riding ([0x1B1], `07B9:0BA4` jumps past movement AND the test), in missile
  mode ([0x1B2], `07B9:04F3` returns early) or with the debug "No Collision" ([0x1B0], `07B9:0D15`). It runs whether
  the player moved or not. The position is the object's integer x / z (+8 / +0x10), read once; the record count
  (world +0x20) too. Per zone record (world +0xC, 20 bytes: x1, z1, x2, z2 i32, id +0x10, "inside" byte +0x12):
  * id 100..199 and id >= 300 are tested; 0..99 (1 / 2 are the movers' block / free zones, `0600:10C5`) and
    200..299 (switched off: ZONE_OFF adds 100) are skipped, their inside byte untouched;
  * inside = x1 <= x <= x2 and z1 <= z <= z2;
  * inside, id >= 300 (**turret zone**): object id - 300, if shown (node +8 bit 0x8000): its byte +0xA (= the
    SET_VAR byte) counts down, at 0 it reloads 8 and fires a projectile (table 0x3436, at most 10, `2011:0F06`
    drops the oldest at 10) from its position along its heading (+0x18): step 5 units a tick (sin / cos x 5 >>
    14), 30 ticks, item 7 (LAZLEGER: damage 2, kind 12) with power = level params byte +6, drawn with OBJ.3DW's
    -106 model (PROJECT.3D, [0x264A], `116C:05ED`); `2011:0978` moves it: it hits the player within 30 on x / z
    (|dy| <= 30) through `2011:1074`, a Being within 40, and passes walls until its first free step (+0xE = 0x7F);
  * inside, 100..199: Z(id, -player index) (`1631:30AB`: the first contact trigger on the id whose w4 filter
    matches) every tick, then if the inside byte is 0: byte = 1 and ZI(record) (`1631:2BDA`);
  * outside with the byte set: byte = 0 and ZO(record) (`1631:2C6B`).
  So a zone switched off while the player is inside fires no leave and keeps its byte; switched on again with the
  player still inside it fires no new enter, with the player gone the leave fires at once. The byte is saved in
  SAVED.GAM with the record. ZONE_FIRE (`1631:0DD2`) passes the record INDEX as the zone id (unused in the data).
  The movers (projectiles, thrown items) raise only contacts, through `0600:10C5`.
  Audit of every level's zone triggers against this: `tools/zone_audit.py --md` (§9).
- **Freezing.** `[0x863]` (EXTERN 10) freezes both this routine and the key/HUD routine during cut-scenes and death.
- `[0x809]` gates the mouse steering. The code that sets it was not found, so it is probably a pointer-mode flag
  for the cockpit buttons **[I]**.
- Missile mode (F2, `[0x1B2]`) moves the camera object `[0x1B04]` instead: it starts along the player's heading
  and banks by the steering word (gameplay_ge_age.md §7.8, confirmed in DOSBox 2026-10-04).

## 2. Travel graph [C from scripts]

- Levels change only with EXTERN 4 (cache the current level in SAVED.GAM) and EXTERN 5 (no cache).
- The engine adds three edges: death → M9_00, Esc in M3_00 → M1_00, and the start → M3_00.
- Full data, with the trigger path and the guards of every jump: `export/levels/travel_graph.json` and `.dot`.

| from | to | how (trigger path; guards) |
|---|---|---|
| start | M3_00 | default level W3 |
| M3_00 (arrival) | M1_00 | end of the arrival actor sequence (ES 6), or Esc |
| M1_00 (city Shade) | M6_00 bar | use the bar door (CLIPRIS object, action 99) — cached |
| M1_00 | M6_01 Tekno district | Tekno pass (item kind 20) on the BADGTECH door — cached |
| M1_00 | M6_02 palace | army/audience pass (kind 22) on BADGPARR doors (3 places), and an arrest path (player hit while gvar70/gvar29 = 1) |
| M1_00 | M6_04 church | Rachnou pass (kind 19) on the BADGRACH door |
| M6_00 | M1_00 | hotspot dialogue choices end (label 87) |
| M6_01 | M1_00 / M5_00 | hotspot choices; M5_00 = take the transport ship |
| M6_02 | M1_00 / M1_01 prison | the audience (gvar22 = 1, label 112 sets gvar22 = 2) goes back to the city; Lonasi's proposition (gvar22 = 4, labels 130..136: Army pass, gvar23 = 3, gvar24 = 2) and an arrest (gvar22 = 3) go to the prison (corrected 2026-10-04: the earlier row had the exits backwards) |
| M1_01 (prison) | M6_03 interrogation / M6_04 | talking to the prisoner priest (gvar24 = 2) |
| M6_03 | M1_00 | after the interrogation (3 paths) |
| M6_04 | M1_00 / M5_00 | switch on gvar23 (0..3): to the city, or to the ship |
| M5_00 (ship) | M4_00 / M6_04, M6_01 / M2_00 | the ship's route sequence: gvar23 → desert; gvar45 = 1 (DARC obtained) → back to Shade (the church, or the Tekno district); gvar21 = 3 → Massadeh's fortress (sets gvar100) |
| M4_00 (desert) | M4_01 / M5_00 | robot complex door (CLIPRIS); talking to Monh the hermit (YODA) → ship |
| M4_01 (robot complex) | M5_00 | label 15 (robot CERBER state 3 / player hit): DARC done, gvar45 = 1 |
| M2_00 (fortress) | M2_01 | **win**: see §4 |
| any 3D level | M9_00 | **death**: see §4 |

## 3. Story order [C from the scripts, 2026-10-04; DOSBox-confirmed where marked **[DOSBox]**, step 6 (§7)]

Every SET_GVAR / IF_VAR / EXTERN of the 14 listings, followed in order (`export/levels/*_script.txt`). The
original shows no objective or journal: the story is told only by the monologues and MSG lines below. The earlier
inferred order (palace before the Teknos) was wrong: the church comes twice before the palace, with a first desert
trip in between.

| # | where | what the player does | gvars | next |
|---|---|---|---|---|
| 1 **[DOSBox]** | M3_00 | the arrival (two to ten computer lines, see §5) | - | M1_00 (ES 6 or Esc) |
| 2 **[DOSBox]** | M6_00 bar (action 50) | the contact (hotspot 3): "Dale has disappeared"; the weirdo (hotspot 8): a Gravitik bomb buys her back; Tekno pass (item 29) | leaving (label 87): 20 = 1, 22 = 1 | M1_00 |
| 3 | M6_02 palace (optional, Audience badge item 27 at BADGPARR) | Lonasi chats, "Good luck, and go in peace!" | 22 = 2 | M1_00 |
| 4 **[DOSBox]** | M6_01 Teknos (gvar21 0) | Karin Gestalt, the Teknopopesse: a bomb for help with the robots; "Saar Soufi has got a DARC!"; fusion gun (item 9) | 21 = 1, 20 = 2 | M1_00 |
| 5 **[DOSBox]** | M6_00 bar (action 52) | Mother Lio: "our church has a DARC", Rachnou pass (item 28) | 20 = 3 | M1_00 |
| 6 **[DOSBox]** | M6_04 church (gvar23 0) | the priest: Saar Soufi has disappeared, only Monh the hermit controls the DARC | none (label 0 with gvar23 = 0) | M5_00 "YOU'LL BE LEFT IN THE DESERT!" -> M4_00 |
| 7 **[DOSBox]** | M4_00 desert | a priest gives the tracer; Monh (YODA, T63): "I suspect Konrad Lonasi", bring Saar Soufi back to the church | 23 = 1 | M5_00 "TAKING YOU BACK TO SHADE" -> M6_04 |
| 8 **[DOSBox]** | M6_04 church (gvar23 1, hotspot 2) | "Konrad Lonasi has Saar in prison", defeat his guards (pc 201..213) | 23 = 2, 25 = 1, 22 = 4, 20 = 4, 14 = 1 | M1_00 (guard obj#114 shown; shooting it opens gate obj#115) |
| 9 **[DOSBox]** | M6_02 palace (gvar22 4) | Lonasi's proposition: Saar freed, the DARC and the bomb, but blow up Massadeh's bunker; Army pass (item 26) | 23 = 3, 24 = 2 | M1_01 prison |
| 10 **[DOSBox]** | M1_01 prison (gvar24 2) | Saar Soufi (T10/T11): "Let's go straight to my church" | 23 = 3 | M6_04 (its entry resets gvar24 = 0) |
| 11 **[DOSBox]** | M6_04 church (gvar23 3, hotspot 2) | "You've freed our spiritual chief", Monh will give the DARC | 25 = 2 | M5_00 -> M4_00 next to Monh |
| 12 **[DOSBox]** | M4_00 desert (gvar25 2) | Monh hands over the D.A.R.C (item 5): "return to the Teknotour, keep walking east" | 21 = 2 | CLIPRIS door (T66) -> M4_01 |
| 13 **[DOSBox]** | M4_01 robot complex | the D.A.R.C used on the robot CERBER (U.B. 42) three times (action 1 = the DARC's use code, T5 / label 15): "D.A.R.C Operation successfull!" | 45 = 1 | M5_00 (T6 clears 45) -> M6_01 |
| 14 **[DOSBox]** | M6_01 Teknos (gvar21 2) | Karin takes the DARC, gives the Gravitik bomb (item 22) | 21 = 3 | M5_00 "DROPPING YOU NEAR THE FORTRESS" (100 = 1) -> the M2_09 interlude (consumes gvar100) -> M2_00 |
| 15 **[DOSBox]** | M2_00 fortress | zone 117 (18 = 1), bomb switched on (18 = 2), put down (label 11) | 18 | M2_01 the ending (step 7, §8) |

Side branches: the arrest (a Stunner hit while gvar70 != 1, M1_00 label 15: "You're under arrest!", gvar22 = 6 or
3, gvar40 = 1 -> palace; gvar22 = 3: "A stay in prison will do you good" -> M1_01 -> "Go to the interrogation
room!" -> M6_03, whose answers end with gvar24 = 1, gvar40 = 0 -> M1_00). Revisiting the Teknos with gvar21 = 1
runs label 120 again (gvar20 = 2: the bar's Mother Lio dialogue returns). gvar45 means "the robots are beaten",
not "the DARC obtained"; gvar21 = 2 is set at the SECOND Monh meeting.

**DOSBox (2026-10-04).** The start switch works: `EMPIRE VGA MOUSE BLASTER LG_GB NOBREAK W<p><nn>` (the intro's
command line without EXTERN / PIM, scratchpad `S.BAT`) starts any level with fresh variables; the 2D rooms then
run normally (used for the room checks), 3D levels started this way take no keyboard input (tutorial freeze or the
missing resident driver; not investigated). A save of slot 1 (A.G.E 1 = `EMPIRE_0.SAV`, 22000 bytes, version 9 at
offset 2114, gvar n at offset 2187 + n) loads, but one edited to a 2D level (6/4, the church) hangs at "Loading...":
the mid-story stages were therefore not replayed in step 1. **Step 6 replayed them** (saves edited only in 3D
levels, as teleports; §7): rows 1..14 are confirmed in the original, row 15 up to the arrival at M2_00; step 7
(§8) replayed row 15, the ending.

## 4. Win and death conditions

**Win [C].** In M2_00:
1. Enter zone 117. This sets gvar18 = 1 and the message asks the player to connect the bomb.
2. Activate the Gravitik bomb (item 22, object id 839, action 84 "switched on"). This sets gvar18 = 2.
3. Put the bomb down (item event 2). This runs label 11: a farewell line, then EXTERN 5 → M2_01.

**[DOSBox, step 7, §8]** Zone 117 lies inside the bunker (BUNKER obj#141) and fires on entry only with collision
on (the debug "No Collision" skips the zone tests); the item event 2 comes from the dashboard's Throw button
(Empty puts the item back in the inventory).

M2_01 queues DAG 900 (the computer's congratulations, radius 10000) and plays the ship's sequence (the ship is
drawn over the backdrop, `2CAA:000D`; AGE step 8). DAG 900 ends with an empty line, so "Congratulations, Major!"
stays on the box (dialogue_age.md §3.3). A mouse click opens the game menu (`0357:0E90`); keys are flushed; the
game never quits by itself (traced 2026-10-04, AGE step 8). The 2D
scene then opens the game menu (`0357:0E72..0EB5`). EXTERN 3 (end of game) is never used.

**Death [C].** Survival (stat `[0x20A]`) at 0 triggers the death sequence:
- **Causes:** weapon damage (`2011:105A`); temperature outside 5..15 (−1 every 2nd tick); oxygen at 0 (−1 every
  4th clamp); the radar drain.
- **Sequence:** "YOU'RE DEAD!" for 15 frames, controls frozen (`[0x863]` = 1), then level M9_00
  (`14D0:044C..04D3`).
- **M9_00:** a 2D room with random epitaph pairs from its string table (`0357:0BFA..0CC4`), then the menu.
- There is no respawn and no lives counter. "Illimited life" (debug) keeps survival at 215.

## 5. The 2D levels in DOSBox [U, 2026-10-04]

Captures: `remake/art/screenshots/dosbox_age_*` (side-by-sides `dosbox_age_arrival_M3_00_sbs.png`,
`dosbox_age_rooms_sbs.png`, `dosbox_age_M1_00_classic_sbs.png`). DOSBox 0.74-3, SB16, `cycles=fixed 20000` (and
8000 for the arrival's pace).

- **Screen:** a 2D level draws nothing outside its band but the message box: no HUD strips. Band rows
  `100 - h/2 ..` (M6_00 rows 30..169, M3_00 25..174). The box is rows 0..15 at the top: one row at y 0..7, a second
  at y 8..15, centred, in the font's colour 1 (red). The bar's entry MSG stays about 6 s (3 s + 3 s in 2D).
- **M3_00, the arrival:** the band is the 3D world in the room CLT 2S3_00 (= JOUR_1: Shade's daylight blue sky ramp
  from the band's top, two rows per entry, the green-to-blue ground ramp from the horizon, then sea blue 0xFF), the
  road polygons in colour 10 and the models; no backdrop. The first keyframe looks up 15 degrees (horizon on band
  row 109). The lines are DAG 500 then 499, ten computer lines (the first after AFTER 3: 3 s; then 4 s each, 6 s for
  the long two-row ones), each face mark one glyph.
- **The arrival's length depends on the PC:** in a 2D level the actors and sequences step once per pass of the room
  loop (`0357:0EFD` calls `2ED1:093F` with no 70 ms gate; three passes at entry, `0357:0DFE..0E10`), so the 560
  wait steps plus the keyframe steps of the arrival last ~7.5 s at 20000 cycles (two lines shown before M1_00) and
  ~17 s at 8000 cycles (four lines). The ten lines last 3 + 50 s by the message timer, which matches the sequence
  at the 3D levels' 70 ms tick (54 s): the designers' pace; the remake keeps it (all ten lines readable).
- **M5_00, the ship (gvars 0):** "CAREFUL! / YOU'LL BE LEFT IN THE DESERT!" in two rows; the crossing is also per
  pass (about 2 s at 20000 cycles), then M4_00.
- **Sound:** a wave capture of the arrival (Ctrl+F6) holds no audible signal, only DC steps every 4 s (one per
  monologue line; no sample is played by M3_00's scripts: SOUND_LOAD 1 only preloads 1REAC2). The room scripts
  M6_00..M6_04 and M5_00 have no SOUND op at all.

## 6. DOSBox check step 2: combat, oxygen, night, start view [U, 2026-10-04]

Captures: `remake/art/screenshots/dosbox_age_{M1_00_start_step2_sbs,M1_00_h126_sbs,M1_00_night_sbs,M4_01_sbs,
bar_msg_sbs,hit_flash,shot_lines,oxygen_out}.png`. DOSBox 0.74-3, cycles fixed 20000; edited slot saves (clock,
stats, object 1's position; format_level_dat.md §8); DOSBox's own ZMBV capture (Ctrl+Alt+F5) decoded frame by frame
(70 fps, palette per frame).

- **Pace:** at this setting the game runs ~130 ticks a second, ~9x the 70 ms design tick (gameplay_ge_age.md §9b);
  the step-1 arrival (7.5 s for the designers' 54 s) is the same effect, not only the 2D per-pass stepping.
- **Start (M1_00):** the original at (-3744, 3206), heading 180, projection centre row 33, the Laser E item 46
  units ahead (left of centre), three GROPOTO trees from the segment repeaters (format_level_dat.md §4.3). The
  remake's different view was its own camera bug (the scripts' cut-scene camera current); fixed.
- **Night** (save clock 270): the sky / ground ramps as the NUIT blend; the road (colour 10) and the laser's flat
  colours at half brightness (entries 4..14 x (64 - w) / 64 of the planet's built-in base colours,
  format_3d.md); the dashboard violet (ramp 0x70). By day the base colours are the built-in table's, slightly
  brighter than JOUR_1.CLT's first 16.
- **Combat** (a save next to the robot guard TOUREL02 obj#64): no screen effect during the wind-up; each hit
  flashes the palette 0x10..0xDF for three frames (gameplay_ge_age.md §4.4b) with "ATTACKED! n"; the shots are
  invisible. A Laser E shot (picked at the start, put in the selector, F1): two red lines for one frame.
- **Oxygen 0** (edited save): survival 215 -> 0 in 3.0 s (72.6 / s = 0.52 a tick at DOSBox's pace), then death
  (M9_00). Oxygen use: -1 every 2.3..2.65 s (350 ticks), moving or not.
- **Sub-levels:** `S W401` (M4_01) shows a black sky and ground and the road in planet 4's colour 9 (56, 24, 0);
  `S W101` (M1_01) starts in a garbled video layout (the direct start), but its colours are planet 1's base ones.
- **2D (M6_00 bar):** a hotspot click's MSG (Manuelle, hotspot 1: "My name is Manuelle...", then "Mmmh!... See
  you in another game.") shows in the top box for 6.0 s (421 frames at 70 Hz).
- **Not replayed here:** the mid-story order (§3); replayed in step 6 (§7).
- **Step 3 (asm only, from these captures; remake README "AGE DOSBox check step 3"):** the radar's three dots at the
  M1_00 start are MEDUSE2 (green, creature 12), the merchant (blue, Being 32) and the centre; MOTO2 (Being 33) falls
  on column 0 and is not drawn (gameplay_ge_age.md §7.5). The info line under the selector screen shows the
  selector item only (empty at the start, "Laser E" once selected; §7.4). Gradient faces band one ramp entry per
  screen row (format_3d.md §1). M4_01's striped tower is COLONE (flat colours) drawn on every other row: not a
  gradient; cause open (FX bits or the garbled direct start).

## 7. DOSBox check step 6: the story replayed, bar to fortress [U, 2026-10-04]

The original in DOSBox 0.74-3 (SB16; cycles 20000 to boot, then 4000 to react in time; `usescancodes=true`,
`keyboardlayout=none`), from a new game. Screenshots `remake/art/screenshots/dosbox_age_story_*.png` (00..21); the
global variables read from the slot saves (offset 2187 + n) and from the debug page "Display Vars".

**Debug menu (C+A+I, then Ctrl+O):** hold C + Q (AZERTY A, scan code 0x10) + I: "Menu Unlocked!". Ctrl+O shows the
cheat list (0FA4:0109): 1 Illimited life (heat 10, survival 215, oxygen 39, dose 39 once: the prison's heat came
back, option 1 again resets it), 2 Collision Map, 3 Display Vars (gvars 1..45, Down: 50..94; Esc), 4 No Collision
(toggle), 5 Info Mode. An option keeps the list open until Esc (after a 3 s wait); Esc then opens the game menu.
No "all objects" (GE's option 2 is gone). F11 prints the position (hidden while an alarm message holds the line).

**Controls that mattered:** the right button toggles pointer mode ([0x809], 14D0:064E); in steering mode the mouse
turns and throttles. Ctrl+S / Ctrl+L open the SAVING / LOADING dialogs directly (slots A.G.E 1..9 at x 120, y 48 +
12 (n - 1), OK at 184, 101). A pass is used by dragging it from the inventory grid (F5; cells left to right in the
order the items were taken) onto the selector screen, F1 (switched on, the screen red), then a click on the door
reader; with nothing switched on a click is a touch. A Being is talked to by clicking it (the contact), then F6
twice ("<name>: COMMUNICATION ACCEPTED!").

**Teleports:** a slot save of a 3D level, edited (object 1's record: x, y, z s32 at the copy of the header position;
then s32 12800, s32 heading in degrees, and the frame as words cos, sin, 16384, -sin, cos; heading 0 = +z, 90 = +x)
and loaded, puts the player anywhere (the heading word alone changes only the compass). The desert's district
variable was set the same way (gvar27 = 1 Monh's district, 2 the Teknotour's; in play the edge zones 101..104
switch it from gvar28).

**What happened, in order** (lines paraphrased; every step as the scripts, rows of §3):
1. M1_00, the bar door (CLIPRIS, touch): "Welcome to the Centaurians bar!"; M6_00: a new guy in the bar. The
   contact (hotspot 3): his greeting, Dale has disappeared, ask the weird one beside him, he knows the story; the
   weird one (hotspot 8): he knows who took Dale, a Gravitik bomb buys her back, go and find one; the contact
   again: go to the factory, then the pass (item 29) and "See you around!" -> M1_00 with **gvar20 = 1, gvar22 = 1**.
2. The Tekno reader (BADGTECH, the Tekno pass switched on): "Tekno factory: helmet required!" -> M6_01. The worker
   (hotspot 0, four lines: you can't be here, the robots took over three months ago, they make us work) brings up
   the monitor; Karin Gestalt (hotspot 2): a bomb for help with the robots, Saar Soufi has a DARC, the bargain
   (Yes: the Y key), the fusion gun -> M1_00 with **gvar20 = 2, gvar21 = 1**.
3. The bar (action 52): Mother Lio (hotspot 9, six lines): the church has a DARC, a pass to return to the church
   -> M1_00 with **gvar20 = 3** (the Rachnou pass in the inventory).
4. The church reader (BADGRACH, the pass on): "Reflect before meeting Rachnou!" -> M6_04 (gvar23 0): the priest
   (hotspot 0, seven lines): Mother Lio's telepathic message, Saar Soufi has disappeared, only Monh the hermit
   controls the DARC, on an island in the desert -> M5_00 "CAREFUL! YOU'LL BE LEFT IN THE DESERT!" -> M4_00,
   **no story variable changed** (gvar41 = 1 is the M1_00 reader's own).
5. M4_00: the Priest (PRETRE2, a many-eyed Being; contact + F6 F6): the man you're after is a holy hermit on
   Octopus Island, he'll increase your laser's power (Laser E taken, Laser C and the tracer given), "OVER AND
   OUT!" (**gvar43 = 1**). Monh (YODA, district gvar27 = 1, among octopuses whose gas attacks keep "ATTACKED!" on
   the line, so his lines were not readable) -> M5_00 "WE'RE TAKING YOU BACK TO SHADE!" -> M6_04 (**gvar23 = 1**).
6. M6_04 (gvar23 1, hotspot 2, six lines): Monh told them you'd returned, face the palace guards, Konrad Lonasi has
   Saar in prison, defeat his guards and he'll make a proposition -> M1_00 with **gvar23 = 2, gvar25 = 1, gvar22 =
   4, gvar20 = 4, gvar14 = 1**.
7. The palace reader (obj#232; a touch: "Governor's palace: Enter!", no pass needed; the guards shoot meanwhile)
   -> M6_02 (gvar22 4, seven clicks): Lonasi admits Saar is in his prison, accuses you of plotting with Massadeh,
   the proposition: Saar freed, the DARC and the bomb, blow up Massadeh's bunker, his police traced your friend ->
   M1_01 with **gvar23 = 3, gvar24 = 2** (the Army pass given).
8. M1_01 (the save is refused here: Ctrl+S and the menu's SAVE do nothing): Saar Soufi (BONZE2, contact + F6 F6):
   my dear son, you got me out, let's go straight to my church, a spoonful of oil at dinner, "OVER AND OUT!" ->
   M6_04 (its entry resets **gvar24 = 0**). A first talk, while "INTERNAL TEMPERATURE TOO HIGH" held the line,
   showed no line and its AFTER 20 3 never fired; after the debug option 1 (heat 10) a second talk played dlg105
   and the level changed (cause not traced).
9. M6_04 (gvar23 3, Saar on the altar; hotspot 2, four lines): we salute you, you freed our spiritual chief,
   Rachnou loves you, find Monh and the DARC is yours -> M5_00 "LEFT IN THE DESERT" -> M4_00 next to Monh (label
   15: **gvar30 = 1, gvar28 = 1**) with **gvar25 = 2**.
10. Monh (F6 F6): the D.A.R.C (item 5) -> **gvar21 = 2, gvar28 = 2**. The Teknotour (district gvar27 = 2), its
   CLIPRIS door (touch) -> M4_01.
11. M4_01: the D.A.R.C switched on and clicked on U.B. 42 (CERBER, hostile) three times: "D.A.R.C Operation
   successfull! Greets!", the robot recoloured -> M5_00 "WE'RE TAKING YOU BACK TO SHADE!" -> M6_01 (the ship's T6
   cleared **gvar45**: 0 in every later save).
12. M6_01 (gvar21 2, the monitor already up): the worker (we've won, many thanks), Karin (what a victory, she took
   the DARC, the Gravitik is in your inventory, good luck with Dale) -> M5_00 "WE'RE DROPPING YOU NEAR THE FORTRESS
   OF MASSADEH!" -> **the M2_09 interlude** (1BIT01's red clouds over the fortress, "Loading...") -> M2_00 with
   **gvar21 = 3** and **gvar100 = 0**.

**Findings.** The order, the gvar effects and the ship's routes are the scripts' (§3) at every step; the remake's
objective stages (AgeJournal.stage) give bar, factory, bar_again, church, hermit, back_church, palace, prison,
freed, monh, robots, darc_back, to_fortress, fortress on these variables. New:
- gvar100 ([0x254F]) is not a story flag: the level loader (0357:1506 -> 1591..15A3) plays the M2_09 "BIT01"
  sequence (0357:000D, the SQ switch's flag) before the next level whenever it is set, then clears it (a save's
  load clears it too, 0357:1552). The sequence's events (1DEE:1A21 while [0x966]): cmd 0 value 1 (behaviour op 0x17 d = 1) -> [0x18EC] = 2 (the
  1OMPTEUR cockpit slides in: 0357:02E8..036D), cmd 7 value 4 (sequence 4 ends) -> 1 (the end; §8).
- The robot complex's "3 hits" are three uses of the DARC (A(obj, 1): its use code), not weapon hits.

**Not replayed:** the optional audience (row 3) and the side branches (arrest, interrogation). The ending, not
reached here (a teleport into zone 117 with "No Collision" on did not fire it), was replayed in step 7 (§8): the
cheat does skip the zone tests.

## 8. DOSBox step 7: the M2_09 interlude timed, the ending replayed [U, 2026-10-04]

**The interlude** (`S W2 SQ`: the start switch `SQ` sets gvar100, so the first level load plays it; cycles 20000;
frames every 100 ms): first frame 0.45 s after the start; FLYMEC01 drives up to the camera, the cockpit slide
begins at ~2.75 s (320 behaviour passes: ~7 ms each, no 70 ms gate), the strips move 35.3 rows a second (each
step waits two whole retraces, 276C:0213 called before each of the two blits; 180 steps = 5.1 s), during the slide
the band shows rows 25..158 only (black below until the panel covers it; cause not traced), the panel's last blit
is at row 121; the 90-row view until the ship's sequence 4 ends (~0.9 s), the 50-frame tilt, "Loading..." at
~8.7 s, M2_00 at ~9.3 s. Esc pressed during it changed nothing (the loop reads no key). Frames compared with the
remake: `remake/art/screenshots/dosbox_age_interlude_M2_09_classic_sbs.png`, `..._remake_sbs.png`. The asm:
gameplay_ge_age.md "0357:000D".

**The ending.** From step 6's arrival save (`st6/cp10_M2_00.SAV`), edited: player stats reset (the save held heat
20, oxygen 0, which kill within seconds), every NPC's hp 0 (the bunker's defences shoot "ATTACKED! 48" a hit and
killed the player in about a second at the bunker), the player at (-4000, 4180) heading 0, i.e. inside the
bunker 13 units short of zone 117. With "No Collision" off, the keypad + drove it in: "Connect the Gravitik
bomb!" (gvar18 = 1, Display Vars). The bomb (item 22, inventory slot 255 in the save: not shown in the F5 grid)
was put on the selector by editing the hand words, then F1 (switched on, the selector red): "Put down the
Gravitik bomb!" (gvar18 = 2); the dashboard's Throw button: "Have a good trip!", "Loading...", M2_01: the space
backdrop, the transport ship flying into the big ship's bay (a 3D object over the 2D backdrop), then seven
computer lines about 3 s apart at 4000 cycles (mission accomplished; the Empire rid of a pest; good terms with
Lonasi; Dale waiting in the vessel; the job first; a promotion; congratulations, Major), the last one staying on
screen. Esc, Enter and a click within a few seconds opened no menu (the debug option list was redrawn instead).
Frames: `remake/art/screenshots/dosbox_age_ending_00_zone117.png` .. `04_M2_01_last_line.png`,
`dosbox_age_ending_M2_01_sbs.png` (DOSBox | remake F2 | remake look).

## 9. Zone triggers audit [C, 2026-10-05]

`tools/zone_audit.py --md`: every zone record, whether the road grid reaches it, its state after the fresh entry,
the scripts switching it, and its triggers. Zones exist in M1_00 (52 records), M2_00 (31) and M4_00 (14); M1_01,
M4_01 and the 2D levels have none. With the player zone test in the remake (`AgeLevelRuntime.player_zone_tick`)
every player trigger (ZI / ZO, Z with w4 = -1 or 0) fires when its zone is reached and switched on:
* **M1_00:** the start teleport pad 100 (ZI / ZO), the Tekno gates 117 / 124, the guide checkpoints 115 / 116 /
  126 / 127 / 128..133 / 136, the bridge lifts 119 / 120, 121 / 122, 134 / 135 with their deck zones 109 / 111 /
  112 (ZO = the fall: survival -200, ACTOR_GOTO obj 1) and the acid under them 108 / 110 / 113 (-10 a tick), the
  acid lake 103 (-2 a tick), the factory 106, the tutorial monologue zones 185..199 (off when gvar20 != 0, label
  30), zone 118's gate (ZI; its contacts are Beings / creatures only), and six turret zones (348, 387, 417..420,
  425). Zone 2 is a movers' free zone. The arrest / prison path is hit-based (label 15), not a zone.
* **M2_00:** the start-tower lifts 100 / 101 with the fall zone 103 and the acid 124, the quicksand 118 (-1 a
  tick), the acid 121 (-10), the gates 104 / 105 / 108 / 109 / 110 / 111 / 114 / 115 / 116 / 119 / 125..128 / 130 /
  140, **the bunker's 117 (the ending: gvar18 = 1, "Connect the Gravitik bomb!")**, four turret zones (399, 402,
  404, 405); 112 / 113's contacts are for the thrown obj#167 only (their ZI are the player's); 120 and 122 have no
  trigger.
* **M4_00:** the island's four edges 101..104 (ZI: wrap-around MOVE to the far side, ZONE_ON 108), 108 (ZI / ZO),
  the bridge lifts 105 / 106 with the deck zone 107 (ZO = the fall) and the acid ring 109..112 (-20, 111 under the
  bridge -40). 107 is on from the start (no entry ZONE_OFF, unlike M1_00 / M2_00): leaving its rectangle at ground
  level (x 927..1123, z -50..50, over the acid) also costs 200, as in the original.
