# Galactic Empire — Godot 4 remake (personal project)

A modern remake of Coktel Vision's *Galactic Empire* (1990) that keeps the original storyline and reuses the
original data at runtime. Engine: **Godot 4.7** (this folder). Art direction: **remodelled realistic**.
Reverse engineering lives in `../reveng ge/`; the original game files are in `../original ge/` (untouched); Advanced Galactic Empire's are in `../original age/`.
Open tasks are in `../TODO.md`; everything decided or known is recorded here.
**One app, two games** (2026-10-03): the project is a shared core plus one folder per game (`games/ge/`, `games/age/`
for *Advanced Galactic Empire*, 1991: its data, loaders, state and a free-walk 3D host exist, see "AGE foundation");
a game selector opens at start. GE plays exactly as before.
Layout, game definitions, per-game user files and what is left for AGE: "Structure" below; the plan and the GE/AGE
comparison: `../reveng age/docs/comparison_ge_age.md`.

## Read first
- `../reveng ge/README.md`: file formats, program structure, **storyline**, links to all docs.
- `../reveng ge/docs/`: `game_rules.md` (rules and the remake spec, §10), `format_3dw.md`, `format_monde_dat.md`
  (world geometry and logic), `dialogue_system.md`, `format_2d.md`, `audit_player.md`, `audit_world.md`.
- `art/README.md`: the art replacement contract, door-art mode, animals, FORMEC pods, talking heads, FX tint.

## Run
- Open in Godot 4.7 (Project Manager → Import → `project.godot`). **F5** runs the game selector
  (`scenes/game_select.tscn`: one card per game, the last game played is focused; Enter / click / 1..9 choose, Esc quits);
  GE then runs `scenes/main.tscn` (F6 on that scene starts GE directly). The Esc menu's "Switch game" goes back to the selector.
- `-- --game=ge|age` skips the selector. A GE direct start (`--world=`, `--talk=`) and every `res://tests/` scene
  imply `--game=ge`, so all the commands below work as before; with `--game=age` they are AGE's.
- **AGE:** `godot --path . -- --game=age --world=M1_00 --sandbox` drives the FORMEC in a 3D level (M1_00 city, M1_01
  prison, M2_00 fortress, M4_00 desert, M4_01 robot complex, M2_09 stand-alone scene); without `--world` the start
  level M3_00 (2D) hands over to the city until the 2D rooms are wired in. Options: `--hud=classic|modern`,
  `--at=x,z` (original units) `--look=yaw,pitch` (degrees), `--clock=0..359`, `--external`, `--noclip`,
  `--scripts` (run the event / behaviour scripts; inert by default), `--screenshot=`, `--shot-frames=`. F2 = the
  original look, B = outside view, Esc = a small menu (Resume / Switch game / Quit). See "AGE foundation".
- From a terminal: `godot --path . -- --world=1|2|4`. Options:
  - `--god`, `--trace` (print script events), `--talk=<npc object>`, `--overhead`, `--all-items`, `--skip-intro`
  - `--hud=modern|classic|remade` for one run, `--no-warmup` (skip the shader warm-up), `--intro-seek=<ms>` (start the intro animation there)
  - `--screenshot=path` (such a run does not open the Esc menu on focus loss), `--at=x,z` / `--look=yaw,pitch` to pose the player for screenshots, `--hotspot=N` (cockpit pointer mode, the cursor on button N) / `--pointer=x,y` (classic cockpit: pointer mode, the cursor at x,y of the 320x200 frame); both wait for the player and a cockpit mode (`--hud=classic`)
  - `--sandbox`: settings, controls and saves in a private, emptied-at-exit user folder (as the tests do), so a
    check run neither reads the player's settings nor autosaves over the player's autosaves
  - **Background windows (tools and agents) — STANDING USER DIRECTIVE (2026-10-03, repeated):** when an agent
    opens Godot it must run in the background and never capture the mouse, so it doesn't disturb the user's work.
    Any windowed run of a `res://tests/` scene, a `--sandbox` or `--background` run, and **any run launched from a
    Claude Code shell (the `CLAUDECODE` environment variable is set, so this is automatic)** opens its window
    on screen at its normal size, BEHIND the other windows (user decision 2026-10-03: off-screen windows at -20000
    were the prime suspect for three hard freezes that day), without taking focus, stays windowed (never full
    screen), never captures, hides or moves the mouse
    (every mouse-mode change and warp goes through `Display.mouse()` / an `is_background()` check), and never opens
    the Esc menu on focus loss (`UserPaths.is_background()`, `Display._to_background()`). The 20 fps cap on these
    windows (added after the 2026-10-03 hard freezes, AMD RX 6800 XT) was removed by the user on 2026-10-04 after a
    driver update; frame rate follows the player's settings. It still renders, so
    `--screenshot` and the `*_shot` tools work. `--foreground` opts out (only when the user asks to see a window).
    **Agents: launch Godot only through `./godot_bg.sh` (or `run_tests.sh`), never the `_console` exe directly:**
    the console build pops up a console ("loading") window in the foreground when started from an agent's shell, and
    a normal launch puts the window in front. `godot_bg.sh` uses the GUI build (output still reaches pipes) and runs
    `tools/send_to_back.ps1`, which keeps pushing the new window to the bottom of the Z order without activating it
    (user complaint 2026-10-03). Never use `--position` off-screen. At most 2 Godot processes per agent at a time,
    at most 8 agents at once (user rules). Also pass `-- --sandbox` (or `--background`) to windowed runs, never set `Input.mouse_mode` or warp
    the mouse directly in new code, and use `--headless` whenever no picture is needed.
  - **Usage-limit standby (user directive 2026-10-04):** when the Claude 5-hour limit nears 95%, the agents are
    stopped and the PC is suspended with NO automatic wake (the user removed the wake timer on 2026-10-04).
    `tools/sleep_until.ps1` (wake-timer variant, unused for now): `-WakeAt <time>` registers the per-user task
    "GE remake wake" (WakeToRun) and suspends the PC. The task holds the system and display awake for 20 minutes, so a timer wake
    doesn't drop back to sleep. A one-shot job in the Claude session then resumes the agents. The power plan's wake
    timers must stay enabled. `-NoSleep` only registers the task.
  - `--shot-frames=N`: the screenshot waits N frames (default 60), e.g. to let a transition finish
- A new game (no `--world`) plays the original animated intro, then the story crawl, then the planet 1 teleport
  briefing. Any key skips each one.
- `scenes/model_browser.tscn`: every original model on a grid.

## Tests (headless, all passing)
```
godot --headless --path . res://tests/test_logic.tscn        # lasers, doors, patrol, teleporters, FX decay, rooms, sound sources, art coverage
godot --headless --path . res://tests/test_ai.tscn           # hunt/shoot, flee, stun, drop, animals, steaks, breeding, fences, zig-zag, radar, Traceur
godot --headless --path . res://tests/test_dialogue.tscn     # customs search + fuzz of every NPC
godot --headless --path . res://tests/test_save.tscn         # save/load round trip (incl. stun, zoom, tractor lock, current hand), version-1 actor remap, steak/animal slots
godot --headless --path . res://tests/test_walkthrough.tscn  # the whole route to the ending, fence pylons close their corners
godot --headless --path . res://tests/test_menu.tscn         # Esc menu, slot picker, death menu, debug menu, Keys screen, view range, cockpit buttons, remade cockpit set, classic look (incl. GE DOSBox check step 3: sidedness, draw limit, meters, compass, control screen; step 4: far-object interlace, sight, detector refresh; step 5: interlace boundary, aim axis, F2 range pair, projectile radar)
godot --headless --path . res://tests/test_i18n.tscn         # translation layer, engine texts
godot --headless --path . res://tests/test_controls.tscn     # rebinding, options, HUD type, display rows, anti-aliasing (modes, SubViewports, F2 off)
godot --headless --path . res://tests/test_music.tscn
godot --headless --path . res://tests/test_rules.tscn        # pickup hand, dialogue exits, message line, rest, arrival (incl. loads), zones, ITEM_TAKE, dispatch, death orbit, subtype-6 field, animal "In", player-side fixes (hands, armour, bumps, steaks, stats), event VM fixes, dispensers
godot --headless --path . res://tests/test_game.tscn         # core game layer: definitions, --game pick, selector, Switch game, per-game settings/saves, save game/version check, migration of old user files
godot --headless --path . res://tests/test_age_rooms.tscn -- --game=age   # AGE 2D rooms: data vs export, hotspot clicks -> trigger ids, hit order, ANI sequencer, F2, focus, layout
godot --headless --path . res://tests/test_age_room_mouse.tscn -- --game=age   # AGE 2D rooms and the mouse: pointer on entry (every room, look, route), real clicks on every bar hotspot at 6 window sizes / aspects / UI scales, button rules, VIEW_MODE, still F2 sprite, keyboard / pad
godot --headless --path . res://tests/test_age_load.tscn -- --game=age    # AGE foundation: 220 models (v5, sprites, LOD), 17 worlds, 14 levels (10-byte triggers), AgeState, palettes / day-night, the 3D host on 6 levels (start, eye 15, collision, driving, F2), PONT00 driven under along the channel at 13 offsets and the deck road (no art below 1.3 m), PONT01 lifts (driven through at rest, raised / lowered per the scripts)
godot --headless --path . res://tests/test_age_rules.tscn -- --game=age   # AGE gameplay: stats / clamp / environment tick, selector, damage formula and hits, Beings, creatures, mines, thrown items, host buttons, death -> M9_00
godot --headless --path . res://tests/test_age_shell.tscn -- --game=age   # AGE shell: HUD in 3 looks, F2, classic dashboard pixels, remade set, pointer, sounds, save / load with the level cache, menus, docs computer (5 languages), intro
godot --headless --path . res://tests/test_age_play.tscn -- --game=age    # AGE leftovers: missile camera, objective / journal / hints (5 languages), sprite animation frames, shot looks + warm-up, classic hit picture, aim ray in the 3 looks, pointer-mode click on the view (fires at the pointer), inventory screen (key, pad, INVENT. button, moves, save)
godot --headless --path . res://tests/test_age_interlude.tscn -- --game=age # AGE step 7: the M2_09 fortress interlude (timeline, travel with gvar100, both looks, skip)
godot --headless --path . res://tests/test_age_city.tscn -- --game=age    # AGE rust-glow city (M1_00): no collision, nothing standing on drivable cells / object footprints (kits too), craft high, cache miss -> hit, toggle live + saved, F3, F2 never, M3_00 far-only
godot --headless --path . res://tests/test_age_lamps.tscn -- --game=age   # AGE street lamps (M1_00, city on): one per GROPOTO repeater, repeaters kept, no collision, arms over the road, city toggle swaps trees <-> lamps live, F2 none, on at night / off by day, light field, M2_00 pods kept
godot --headless --path . res://tests/test_age_zones.tscn -- --game=age   # AGE player zones in real play (lifts, fall, acid, zone 117, leave, turret and its F2 shot) and the acid / quicksand looks
godot --headless --path . res://tests/test_age_bump.tscn -- --game=age      # AGE bump events (A(obj, 97)): audit of every param-97 trigger, the M1_00 inflatable barriers in play (Decompressor, T163 reset), both looks
godot --headless --path . res://tests/test_age_tick_lerp.tscn -- --game=age # AGE drawing between ticks: lifts + riding player (per-frame smooth, in sync with the lift), halfway moves / turns / morphs, no smear on jumps / appearances, F2 on ticks, cost on 5 levels, the M3_00 arrival flight's band camera + the intro's preload
godot --headless --path . res://tests/test_age_step8.tscn -- --game=age   # AGE step 8: classic sidedness (face flags), 3D objects over the 2D backdrops (M2_01 / M5_00 / M9_00, M3_00 culling), the ending's last line and menu
godot --headless --path . res://tests/test_age_dosbox2.tscn -- --game=age # AGE DOSBox check step 2: player camera current, classic repeater pool / view range, planet base colours, night 4..14, sub-level flat sky, hit flash, armed selector; step 3: classic radar, info line, gradient row bands; step 4: dashboard 3D object views, M3_00 band rows; step 5: far objects interlaced; step 6: the views' nudged frame, one-pixel lines
godot --headless --path . res://tests/test_age_walkthrough.tscn -- --game=age # AGE can be finished: new game -> the ending M2_01 and its menu through the real scenes, scripts, zone test, clicks, selector and travel (route in "AGE can be finished")
godot --headless --path . res://tests/test_age_gates.tscn -- --game=age    # AGE pass gates (GRILLE): open gates drawn open (pass on the reader), smooth, F2, cached re-entry, save / load
godot --headless --path . res://tests/test_age_return.tscn -- --game=age   # AGE: the player's place after every level change (bar exit, Tekno, audience, palace / church doors, 3D -> 3D, save / load in the bar)
```
`./run_tests.sh` (Git Bash) imports once and runs every suite (`test_age_*` with `-- --game=age`), one line per suite (`-j` in parallel, or name suites:
`./run_tests.sh test_ai test_save`); it fails on a missing `RESULT: PASS`, any `SCRIPT ERROR` or a hang
(`TIMEOUT`, default 300 s per suite) and keeps the full logs (`LOGDIR`, default a temp folder).
**Test groups (user decision 2026-10-03):** suites are split per game so a change to one game doesn't run the
other's tests. `./run_tests.sh -j ge` = shared + GE suites, `age` = shared + AGE suites, `core` = shared only, no
argument (or `all`) = everything. Shared (`CORE_SUITES`): test_game, test_controls, test_menu. GE (`GE_SUITES`):
test_logic, test_ai, test_save, test_walkthrough, test_dialogue, test_i18n, test_music, test_rules. AGE: every
`tests/test_age_*.tscn`, found automatically. Rule: change only under `games/ge/` → `ge`; only under `games/age/`
→ `age`; shared code (`scripts/`, `shaders/`, `scenes/`, `run_tests.sh`) → all. A new GE suite goes in `GE_SUITES`,
a new shared one in `CORE_SUITES`; a new AGE suite only needs the `test_age_` prefix.
**User files:** every run started on a `res://tests/` scene (suites and `*_shot` tools) keeps settings.cfg,
controls.cfg and the saves in its own folder `user://test_runs/<scene>_<pid>/` (`scripts/user_paths.gd`; all user
file paths go through `UserPaths.file`), which starts empty (default settings) and is deleted at exit
(`GameState._exit_tree`; a killed run's folder is swept by a later run after 6 h). So suites never read or change
the player's files and can run in parallel. A new user file must use `UserPaths.file(name)` (shared by all games) or
`UserPaths.game_file(name)` (per game, `<root><game>/name`), never `user://name`.
A suite only passes if it prints `RESULT: PASS`: a script that fails to compile can still let the scene run, so check
for `SCRIPT ERROR` too. Each suite also fails if fewer than its `MIN_CHECKS` checks ran (a script error aborts
part of a suite without failing a check); raise `MIN_CHECKS` when adding checks. Physics queries need one
`physics_frame` before the first check. Run `godot --headless --path . --import` after adding a `class_name`.
**Hangs (test_logic, 2026-10-01/02):** two `-j` runs had `test_logic` killed at the timeout, both right after
`_sound_channel` (log ends at "suffocation: 20 ticks -> 10 tones"), each time after every other suite had already
finished (no CPU contention). Cause not found: ~400 further test_logic runs (plain `-j` loops, 4-18 parallel
copies, 14 CPU burners, a windowed render alongside, concurrent `--import` loops, short-lived Godot processes
exiting meanwhile, the `_sound_channel` -> `_danger_cordons` sequence looped 25x per process) never hung; nor
did hammering AudioServer start/stop/free or loading files another process rewrites (torn reads give parse
errors, not hangs). Ruled out: the exit lines in a hung log ("A Thread object is being destroyed without its
completion", NavMeshGeometryParser2D/3D RID leaks, "Unreferenced static string") come from the kill itself
(MSYS `timeout` makes Godot `ExitProcess` with the dummy audio driver's thread still running): any suite killed
mid-run prints them; memory (~170 MB); a tick spiral (~2 ms per 70 ms tick under load); no script threads or
threaded loads run in tests. What changed: `test_logic._spawn` frees a world left in the tree before loading the
next (so two worlds never tick on the same GameState), and the suite runs `StallWatch` (`tests/stall_watch.gd`):
if a step makes no progress for 60 s it prints `STALL: ... in "<step>: planet N <stage>"; main loop FROZEN | running`
(frozen = the main thread is blocked inside one frame: a native deadlock or endless loop; running = a coroutine
is never resumed), which `run_tests.sh` shows next to HANG. Copy it into another suite the same way if one hangs.
Note that another agent rebuilding `res://art` while suites run gives "Parse Error ... art/*.tscn" script errors.

## Tooling
- **Godot:** `Godot_v4.7.2-stable_win64_console.exe` is on the User PATH (in PowerShell first run
  `$env:Path += ';' + [Environment]::GetEnvironmentVariable('Path','User')`).
  Run `godot --headless --path . --import` after adding a new `class_name`.
- **Python:** `C:\Users\yirtne\AppData\Local\Programs\Python\Python314\python.exe` (pillow, numpy, capstone). It is not on
  the Git Bash PATH, so call it by full path.
- **C# tools** (`../reveng ge/tools/*.cs`): compiled with the in-box `C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe`.
- **Screenshots:** always pass `--quit-after N`, or a script error leaves a hung window:
  `godot --path . --quit-after 900 -- --world=1 --sandbox --screenshot=C:/tmp/x.png`
- Autoloads don't work with `--script`, so tests run as scenes.
- **Ground detail tools:** `tests/ground_shot.tscn -- --out=prefix --world=N [--at=x,z --look=yaw,pitch --classic
  --plain --outside --walk=N --step=m --frozen]` (screenshots; `--walk` saves a walk frame by frame for stability
  checks, `--frozen` keeps the camera still while the ground follows the walk), `tests/ground_perf.tscn` (frame cost A/B), `tests/ground_traffic_bake.tscn`
  (re-bake the movers' lanes after changing a world or the actor system).
- **Data re-export:** after changing a decoder, re-run it and copy the output into `data/`. Example:
  `python ../reveng ge/tools/monde_dat.py` writes `../reveng ge/assets/worlds/MONDE*_entities.json`; copy the B and E files to
  `data/worlds/`. Only data versions B (French) and E (German) are loadable. The per-trigger `script` listings stop at
  the first END and hide branches; scan `script_code_hex` instead.
  `world3dw.py` names behaviour ops 0x0D `hide_self` / 0x0E `show_self` (swapped until 2026-10-03; no GE world script
  uses either op, so `data/worlds/MONDE*.json` did not change; the remake reads only the op numbers).

## Game structure
- **Planet order:** 1 → 4 → 2 → 4 → ending. Planet 1 = the arrival compound, 2 = the city of Tiph-Ether, 4 = the Ether
  surface where the Malkout is. Teleporters need the exit badge.
- **Route** (as `test_walkthrough` plays it): planet 1 badge by dialogue → planet 4 guard killed by a needle animal's shot
  (the guard only takes needle damage) → planet 2 the Psycho (fight) and the badge (dialogue) → planet 4 second visit
  → the Psycho releases the Malkout → ending. On the second planet 4 visit the start scripts' `SPECIAL 4 141 124` and
  `SPECIAL 4 228 0` clear the present flag of objects 141, 124, 228 and 0 by index once the visit counter `[0x3BA]`
  (incremented by the teleport to planet 4, 0E4F:1D01) is ≥ 2 (0E4F:1DBB..1DED).
- **Planet 4 exit badge: the needle animal is the original's only way** (re-checked against the asm 2026-10-03).
  The terminal's `SPECIAL 0` tests item **10** itself (+0xB, 0E4F:1C78..1C8A), and item 10 is held by the guard
  Logimec 155 (class 10): the only path to the inventory is his death drop (1585:2114..2269). Carried items never
  satisfy it: the planet-1 badge is cleared by its own teleport (0E4F:1CF1), and the planet change copies carried
  items into new records after the world's own (1B7D:0E2A..0FFB, template = first item with the same object id),
  never into the template. Planet 4 has no dialogue (`DLG4?.DAT` doesn't exist and A = 10 refuses anyway), no
  ITEM ops releasing store items (its only item op is the terminal's DROP of item 10), no dispensers, and NPCs drop
  only on death (stuns drop nothing). His damage is DMG[NPC byte +5][type − 1] × amount (1585:1CB3, 1F3C) with row 4 =
  `0 180 0 …`: every type but 2 is ×0 (and ×0 also blocks the stun, 1585:1F88), so lasers, stunners, gas, fire,
  grenades and mines (type 8 via 1585:03A4) do nothing; one needle (×180, any amount ≥ 1 > his 114 hp) kills him.
  No needle gun exists before planet 2 (planet 1 has none; the planet-4 one is a store template; planet 2's
  merchant 277 holds one, useful only on the second visit), and of every NPC and turret on planet 4 none shoots
  type 2. What does: animals with head TETE03 (race 3, attack type 2; variants 12..23), whose shots hit every NPC
  in their 40-unit box (1585:143B..1652). He stands (speed 0) in the laser pen
  x −475..−25, z −650..−300 (spawn zone 50, weight 0, so no animal spawns inside); entering zone 130 just north of
  it opens the gate BLIND01 241 (T4), and zone 130 (z ≥ −284) is outside his 200-unit sight box (params +0xC,
  strict, 1585:0439..047B: he sits at z −500). He fires one missile (type 11, amount 5: 50 life unarmoured) per
  150 ticks (params +0xE, 1585:103C; no aggression term), aim tolerance 12, and an active shock shield (row 1,
  column 11 = 0) makes the player immune to it. The remake's damage, AI and projectile code match all of this
  (checked 2026-10-03; `test_walkthrough` checks the matrix facts and plays the animal kill); the journal's
  optional p4a hints describe it.
- **The hint mural** (2026-10-03): the original's only hint for that guard is the drawing on GROTTE.3D (id 750, used
  once: MONDE4 object 228 at (−250, 0, 154), in front of the start in the MAIMAIRE 79 hall; hidden on the second
  visit by `SPECIAL 4 228 0`): a stick-figure robot (left) and the TETE03 wedge head (right) firing a dashed line
  of needles at it. The remake look turns it into a weathered painted bas-relief on the stone slab made from the
  remake models themselves (the Logimec ROBOT art and the animal rig's TETE03 head on a neck, needles in flight on
  the original dashes and stuck in the robot), so the player can match it to the real animal and guard
  (`models_decor.gd` `mural`, see `art/README.md`). Same origin, footprint, collision (not solid) and hiding; the
  classic look draws the original drawing. Check: `test_logic` (W1 GROTTE 228). Screenshots
  `art/screenshots/p4_hint_mural_start_{modern,remade,classic}.png`, `p4_hint_mural_close_{remade,classic}.png`.
- **Planet 1 walk to the exit teleporter** (re-checked 2026-10-02 after closing the fence corners: breadth-first
  search of the player's capsule with shape casts after the start scripts, 12.5-unit grid, then the found path walked
  with move_and_slide; house doors opened by touch). Without items the player reaches the compound, the customs strip
  east of laser 344 and, after touching the trap PIEGE 303 (lasers 168 off), the animal reserve and the south pen;
  the house area (east corridor, robot area, house 82) is not reachable. The intended route, in order:
  (x, z) start (50, 71) → east into zone 105 at (520, 100) (customs gate: 344 and BLIND01 46 open while inside) →
  door of house 83 at (650, −200), customs officer 299 inside gives card 40 (dialogue) → card 40 on table 346 at
  (700, 312) (191 / 189 off) → north through 191 / 189, west along z ≈ 560 to house 87, door (50, 737), officer 300
  gives badge 7 → back into the compound (badge on reader 23 opens 345, or the same way) → into the reserve (touch
  PIEGE 303 from (175, −312), or badge on reader 190 (−420, 100) and 361 (−415, −555)) → badge 7 on reader 141 from
  (37, −862): red laser 192 off → south through 192 to z ≈ −900, east to (437, −912), (612, −737), (750, −737),
  (862, −625) → north along the east corridor x ≈ 862 to (862, 850) → (852, 858) in front of PORTE3 101 (E on house
  82: "SORTIE DE L'ASTROPORT") → BORNE 348 at (832, 945). Before the fix every fence corner leaked (the pylons'
  diamonds were flat on the ground) and the whole map was reachable with no item, e.g. via the corners at posts 104
  (575, 525) and 130 (825, 775) (`art/screenshots/route_p1_*.png` show that old walk). The house area has one way in,
  192; `test_walkthrough` still teleports between the route's stops.
- **Story screens:** new-game animated intro (GO.EXE, `games/ge/scripts/story/intro_anim.gd`: burning city, the ship, logo and
  credits, rebuilt from the original files by `data/images/intro/make_intro.py`; no music under it, as in GO.EXE;
  sequence traced in `../reveng ge/docs/format_2d.md` § Intro flow), then the story crawl; an INTER briefing for the planet just left on each arrival (none on a new
  game), then the arrival effect (sound 1 + teleport bands, `games/ge/scripts/story/arrival_fx.gd`); the ending shows FINAL over
  DIA2.CMP, then a menu with only New game / Load / Options / Quit.
- **Carry-over:** inventory carries between planets; charge gets +64 on each world load; life, oxygen and temperature
  are restored by the arrival effect after the briefing (below). The INTER briefing is drawn over J16.CMP (after
  planets 1/2) or PERFD256 (after planet 4) with the original text colour, and the world waits meanwhile.
- **Death:** no respawn. The pod is shown and the outside camera orbits it (4° per tick, view range ×3), "VOUS ETES
  MORT!" replaces every message and is shown again, with the beep, each time the line frees (1B7D:0399..03AE);
  after 3 s the menu opens with New game / Load (Save greyed out; the remake adds "Load last autosave" first); closing it with Esc
  brings it back. `tests/rules_shot.tscn` screenshots the death orbit and the INTER screens.
  Death events: a hit raises D(player, dtype) BEFORE its damage is applied (when the damage isn't 0), then
  D(player, 98) if it leaves life ≤ 0 (1585:1D92..1DE1, `CombatSystem.hurt_player`); only the damage routine
  raises 98, so a death by crush, suffocation, a hazard plate or a STAT op shows no dead-body FX.
- **The player** is a FORMEC01 pod (object id 99 at y=−10), confirmed against original screenshots. Eye height 10/16 m
  (`Player.EYE_HEIGHT`).

## Original engine facts the port relies on
- **Units and time:** 1 unit = 1/16 m; one tick = 70 ms. Original coordinates are Y-down; the world is loaded with the
  transform (x, −y, −z). Original rotation matrices apply as M·v (`WorldObj.m`); confirmed by simulated patrols crossing
  walls 0× (vs 10× mirrored). `Model3D.vertices` are stored in Godot axes, so code applying an original matrix must flip
  y and z back first (as `rooms.gd` does).
- **Collision:** world trimesh shapes must be double-sided (`WorldLoader.wall_shape`, `backface_collision`); otherwise
  rays from behind (NPCs, animals, projectiles) pass through. `CombatSystem.blocked()` casts at 5 heights (fence beams
  hang at 0.94 m) and stands in for the original's flat collision grid. Layers: 1 world, 2 creatures, 4 walls, 8 pick, 16 ground. Walking into walls or creatures costs 1
  life every other tick of contact (the original's bounce rate; see remake choices). The load-time grid (1F65:0A91, objects with 99 < id < 800) is built in mode 2
  (1F65:0AEB → 067C, same in EMP2/EMP3), which skips every edge whose ends are both above or both below the ground
  (world y1·y2 > 0, 1F65:02D0..02F1): only objects with an edge touching or crossing y = 0 are solid at load, with
  the faces holding such edges (`WorldObj.ground_model`: walls and houses without their roofs, trees and plants
  without their canopies). Not solid at load: planet 2 FILVERT green fences (the generators only hide them), GROTTE,
  LOSANGE, DECO, TAB*, the id 750 decorations, VOLANT, FLECHE, RADHUMAN, PLATER/PLATEF, BETON, PLANCA02, and the
  laser fences until the start script's SOLID_ON. SOLID_ON/OFF (0E4F:127A/12AE) and op 0x17 (2243:1CBC/1E6C/1E8C)
  are the only other grid writers and use the full shape (mode 1), also on an object already solid with its
  load-time ground-edge shape, which then gets the full one (`WorldObj.turn_solid`; e.g. the BLIND01 doors'
  SOLID_ON -46 / -50); hiding (FX_OBJ … 0 0, SPECIAL 4) never touches the grid,
  so a hidden solid object still blocks, as in the original. Not reproduced: the grid rasteriser (1F65:0066) only
  draws edges with x1/4 = x2/4 or y1 = y2 (1F65:0354..0372), each as an axis-aligned strip ±5 cells (±20 units)
  thick, along z at x1 or along x at z1, so diagonal and sloped edges are dropped or squared off; the trimesh
  follows the true shape (kept by user decision, 2026-10-01). Lines (2-vertex polygons) are rasterised like
  any polygon edge (1F65:0936..0A55), so the LIEN chain fences of planet 1 (a ground line, y1·y2 = 0) are grid
  walls that stop NPCs, animals and the player; their drawn ribbon lies flat on the ground under every
  `blocked()` ray, so the shape adds a 0.25 m curtain under each ground line (`WorldObj.ground_line_curtains`,
  2026-10-02: the hunting guard robot, NPC 22, used to walk out of its pen through the LIEN line at z = 900).
  The laser-fence pylons MURINVIS (id 161, planets 1 and 4) and MURM2 (id 185, planet 2) are a flat ground
  diamond (tips 25 units out on the axes) plus two raised triangles: solid at load (the diamond's edges have
  y1·y2 = 0), and each diamond edge, horizontal (y1 = y2), is rasterised as an x strip ±20 units thick, a block of
  about 50 × 90 units around the pylon (the triangles, entirely above the ground, are skipped in mode 2). Every
  FILASER / FILASER1 / FILROUGE beam stops 24 units short of its pylon (inside the diamond, L1 ≤ 25), and the beams'
  own strips leave the corner cells free, so **the pylons are what closes the fence corners in the original**
  (checked 2026-10-02 by rasterising both grids for all three planets: without the pylon blocks nearly every pylon
  leaks diagonally, with them none does; an earlier note here said the diamond was dropped, which was wrong). The
  remake's flat diamond lies under the capsule and every `blocked()` ray, so the shape adds the diamond as a solid
  prism 2 m tall (`WorldObj.footprint_prism`, for an object whose only ground geometry is flat ground polygons; see
  remake choices). Planet 4 also has a straight 23-unit gap with no pylon between FILASER 247 and FILASER1 257
  (x −299..−276 at z = −650, open in the original grid too, 16 units of free cells); left as it is.
  The planet 4 flora solid at load (HERBE 252, PLANTE 505, GRASS 501, VERDUR 500, PLANT 502) touches the ground
  only with a few leaning blades / leaves (GRASS: one triangle 2 units tall), which the true-shape trimesh barely
  closes: every `blocked()` ray through a HERBE or GRASS passed between them, so animals and the player walked
  through the plants and hopping animals seemed to stand on them (user report 2026-10-03). In the original each
  blade base (an edge at one height) is an x strip ±20 units thick, which closes the whole plant. The shape adds a
  solid prism 2 m tall over the plant's own footprint (convex hull of the model on the ground plane,
  `WorldObj.flora_prism`), which lies inside the original's blocked area (`test_ai` drives a hopping animal into
  each kind: it stops outside, never above the plant). Animals never had a ground probe: their height is the
  original's (y = 0, the hop gait 0..−20). Screenshots `art/screenshots/animals_plants_p4_{before,after}.png`.
  **AGE v5 n-gons (2026-10-08, audit):** `_parse_v5` kept 4 vertex bytes per face; it now reads all `count` (<= 8)
  like v3. 25 faces of 5..8 vertices were cut: CENTRIF (its octagon ceiling, the two floor pentagons), COIN (the
  whole red octagon), EGLISE, GARNIS, USINE, MAIPAR, BAR, TENTE, LUNET, LAZLEGER, TRACEUR, CERBER, TOUREL02 and the
  .3DB fallbacks GROPOT4C / GROPOTO. All are convex with their corners in order (the fan triangulation matches the
  original's fill); the sidedness flags are per face and unchanged. GE's 188 models are all v3 (unaffected).
  Collision hulls come from the same faces (more complete roofs / plates; the drivable outlines of the affected
  models are unchanged: their n-gons are roofs, lids or flat plates). `test_age_load` checks every face against
  the export (idx + scratch bytes).
  **Ramps (2026-10-03, user report: the planet 2 drawbridge PONT00, obj 354, id 209, was driven over without the
  key).** Two causes. (1) `.3D` faces are 12 bytes: a u16 count, up to 8 vertex bytes, a flag, the colour; the grid
  builder walks all `count` indices (1F65:0964..0A55, k → k+1 then last → first), but `Model3D` kept only 4, so
  the 5-vertex faces lost their last corner (PONT00/01, BLIND01/02, PLATER/PLATEF and some figures / items, mostly
  written `a b c c d`): the raised bridge was half a deck. Now up to 8 are read (v3; the AGE v5 parser followed
  on 2026-10-08, below), which also fixes those faces in the classic look. (2) The raised bridge is a 39° ramp (hinge on
  the ground along z 848..952 at x = 665, tip 4 m up at x = 586): in the original its three ground edges (hinge
  and both sides) are grid strips, a U that blocks; the remake's true-shape trimesh was a slope the capsule drives
  up and over (and the BLIND01 badge-gate shields, lying at 9° and 0.44 m high while closed, were driven over the
  same way). Each face that reaches the ground and is flat enough to drive onto (|n.y| ≥ 0.6) now adds a vertical
  curtain 2 m tall under each of its ground-touching edges (`WorldObj.ramp_curtains`, also for a SOLID_ON /
  op 09 shape taken from the morph blend), the true-shape counterpart of the strips; the pocket under the raised
  deck stays open from the tip, as in the original. The key (trigger 20) lowers the bridge (ACTOR_GOTO label 1)
  and SOLID_OFFs it, so the lowered deck is driven across; a plain use (trigger 19) only shows its message.
  Scan of planets 1, 2 and 4 (a player-like body driven at the middle of every axis-aligned ground edge of every
  solid object, both sides): before, the drawbridge and all 8 closed BLIND01 gates (planet 1: 23, 46, 141, 190,
  361; planet 2: 50, 425; planet 4: 241) leaked; after, none. `test_logic` `_drawbridge` (blocked both ways,
  still after a plain use, open both ways after the key) and `_ramp_edges` (the scan over every object with a ramp).
  Screenshots `art/screenshots/p2_bridge_{blocked,open}.png` (`tests/bridge_shot.tscn`).
- **Model radius:** .3D header word 5 (`Model3D.radius()`, model+0x12, loader 2CB1:0150), a designer value, not the
  geometry (PLATER/PLATEF/OBELISQU/NULOS 1, BETON 55, PORTE 30, FILVERT 80). Used for the "player near" box R + 50
  (params 0x14, 1B7D:1DB7), touch reach, the crush test |d| − 20 < R/2 (2243:1D6B) and the drawn test |d| < R + view
  range (2877:02DB). The per-model draw limit (header word 7, 2877:02D4) applies in the classic look only (see
  "GE DOSBox check step 3"); the remake looks keep full detail.
- **FX** (per object: timer and param bytes, 0E4F:047C / 07A4:2267): param starts at 0x80 −0x20/tick for bit 10, −8 for
  bits 8/4, otherwise −2. Timer 99 never counts down. At expiry all FX flags clear; bits 10/11 hide the object. Looks:
  outline (1/12), blink (2/4), colour cycling (3/8), flat EGA colour (6/7/9), dissolve (10), shrink to param/32 (11),
  border flash (5); player-body overlays (dots, web) in `games/ge/scripts/hud/status_overlay.gd`. The exact 1990 look is a likely
  reading. `FX 0 n` (0E4F:0432) sets no flag and keeps the param byte: it only sets the shared timer and the
  "present" flag. `FX n 0` zeroes the shared timer, so the decay stops and any other bits' looks stay on, as in the
  original (kept faithful by user decision, 2026-09-29). Observations: an object has one timer shared by all its FX
  bits, and a timer of 0 means "not counting" (07A4:2287 skips the object), not "expired". So if a script starts
  colour cycling for 50 ticks and then switches another bit off with `FX n 0` before that ends, the colour cycling
  never ends until a later script changes it. No such sequence has been found in the shipped scripts yet; if an
  object is ever seen flashing or blinking forever, this is the likely cause (`test_logic` N4 checks the behaviour).
- **Detector auto-select** (07A4:27FD): with no detector selected, the first owned one is picked after a world pickup,
  a load and at world start; ITEM_PUT and trades don't.
- **World-load item hiding** (1B7D:132E..137B, after the grid build at 1B7D:12F2): for every 14-byte item record,
  if its class word ≥ 10 (held by an NPC) or its in-inventory byte (+0xB) ≠ 0, the present flag of its object
  (word +2) is cleared (`main.gd`, after `actors.bind`). This is why planet 4 object 141 (SORTIE.3D, id 200, the
  exit badge, item 10 with class 10) is already hidden on the first visit: the data has no flag for it and no
  start script touches it then (`SPECIAL 4 141 124` only acts from the second visit, 0E4F:1DBB). Same as the
  original (checked 2026-10-01); it shows again when its holder drops it.
- **Rooms** (`scripts/world/rooms.gd`): list A (`collision_box_ids`) gives bounding boxes in quarter units; an object's room
  byte = first box containing it + 1; list B (`background_ids`) objects get 0xFF ("everywhere"). NPCs only fire if
  `room == 0xFF or room == player_room + 1`. The 97 proximity events and SOUND sources only act when the object is
  "drawn" (room filter + view range; 999 = anywhere; sound 2 plays at 1/20). SOUND source 0 is the script's self,
  which must be drawn too (0E4F:05CC..05F0 / 0610..0625): a hidden object never is, so the player's body (hidden
  while alive; shown at death, 1B7D:033C, and in the outside view, 07A4:1561) plays its hit sounds only in the
  outside view; zone and item scripts have no self object, so their source 0 is silent.
- **View range** `[0x1280]` (`scripts/view_range.gd`, `ViewRange.current`, original units): set from the .3DW
  header (+0x28: 225/190/300) at world load (1B7D:0762..07CA); read by NPC processing (box, 1585:0283), `main.is_drawn`
  (SOUND, proximity 97, NPC hit sounds) and the animal view gate/culling (range + 100, 03A5:0558). Ctrl+O options
  (12CE:018F): "Optimal mode" `[0x600]` (on at start, 1E5D:0A93) adapts it every frame: s = 50000/frame ms, s < 40
  → −30 (not below 150 moving / 225 standing), else +30 while < 500 and +30 more when s > 80, up to 2000
  (1B7D:21BE..22D3), so on any fast machine it sits at 2000; "Constant Range" `[0x5FE]` arrows ±2 in 30..999
  (12CE:0F10), "Default" = header value. The renderer also used it as far clip (model radius + range, 2877:02DF)
  and range x `[0x128C]` >> 4 (`[0x128C]` = 12, the options' "Turbo Fog: 25%") as the far-object interlace
  threshold (not a fog: objects beyond it are filled on every other row, 2701:058B..05A0 -> 2DAF:07CC; ported to
  the GE classic look, see "GE DOSBox check step 4"; AGE has the same, "AGE DOSBox check step 5"). Not in the savegame (a load reloads the world and its header value).
  Death multiplies it by 3 during the orbit (1B7D:038A; the adaptive mode is not run in the death loop).
- **Reach:** touch/use per axis |d| − R/2 < 75, strict (params 0xA, 07A4:1F00..2053); pickup |dx|+|dz| ≤ 100, no
  radius (102F:2075..2091); talk per axis |d| < 75, strict, no radius (params +8, 07A4:09BD). Armed mines can't be taken;
  class 0/1 carry caps, counted over the data's records only (the 20 steak records never count, 102F:24F8);
  `O(item,1)` runs before the cap; fatigue +1 per click in the view, on nothing and refused shots too (07A4:1DFA).
- **Stats:** shield overflow goes to life; a shield below 0 clamps to 0 and costs 1 life. Resting heals below 0 fatigue
  (not at life 0: the stat update clamps life first, 20C2:10E2) and stops on any hit, zero damage too (1585:1D4F), until
  R is released. The unlimited-life cheat sets life 100 at every stat update (20C2:0FE7). The armour's shield belongs
  to the selected armour: loaded when one is selected (102F:0021), stored back when switching away (102F:0001); G (F10)
  only toggles it on/off, fires 84/85 and shows its name when it goes on (07A4:1374..13D4). F4/F5-style selection and
  the "other hand" disarm are silent (no 85; 07A4:12ED..12F6, 131D..1326, 24BA). Each rest step waits 2 vsyncs and runs one environment tick (07A4:0FD4):
  EMPIRE.EXE runs VGA mode 13h (`[0x4128]` = 0x13, 70.086 Hz; 35DC:0218 waits for a retrace start and end), so a
  step is 28.54 ms and the world runs at x2.45 while resting (`main.REST_SPEED`, `Engine.time_scale`), and zones, proximity 97, armed tools and movement fatigue
  do not tick (so resting on a hazard plate is safe, as in the original).
- **Arrival effect** (2243:174C..1832, counter `[0x3286]` = 19 at world load): one step per ~50 ms frame, 19 frames
  of life +4 (oxygen +1 once below 10, temperature +1 once below 15, capped at 10), then 29 frames of life +4,
  temperature +1, oxygen +1 up to the maxima; fatigue is frozen meanwhile (07A4:028C). A new game starts at
  temperature 6, oxygen 6, life 1 and the effect fills them (`SurvivalStats.arrival_step`). A load from another
  planet's slot reloads the world, which sets the counter (1B7D:19C5) before the slot is restored (1B7D:1A34), so
  the loaded stats are healed too (sound 1, bands, no INTER briefing: `main._arrive_loaded`); a same-planet load
  restores in place with no arrival.
- **Message line** (12CE:2251): every message lasts 30 ticks (2.1 s); a repeat while shown only refreshes it; a new one
  beeps with sound 2 (DRING) unless a sample is playing; the temperature warnings only show on a free line, the
  oxygen one always; while dead every message becomes "VOUS ETES MORT!" (12CE:2259, `Hud.dead_message`), which
  times out and is re-shown by the death loop. No beep when the line buffer `[0x2BDE]` has 'P' at offset 0 and
  " W" at 6..7 (12CE:2376): no message of any planet or data version (A..E) nor any engine text has that shape
  (something like "Please Wait" was probably meant); it could only fire through bytes left past the NUL by an
  older, longer message, which the shipped texts never line up. Ported as is (`Hud.beep_skipped`).
- **Hands on pickup**: in the original a picked-up item first hangs at the cursor (`O(item,1)`, 102F:20FB); only
  storing it by the control-screen path (102F:2565..25CA) puts a tool or weapon into its hand, makes that the current
  hand (2585..2597), disarms the other hand without an event (07A4:24BA) and fires `O(item,1)` a second time (25CA),
  so theft scripts count it twice; other store paths don't touch the hands. The remake's E pickup always does all of
  that at once (`main._take_into_hand`). World steaks take one of the 20 blank records the engine appends at load
  (1B7D:101F..10B8, 07A4:2201..2231; `GameState.free_steak_item`), never the data's kind-21 items. ITEM_TAKE on a hand item disarms it; on armour it stores
  the shield in the item, shield 0, armour off (0E4F:0AD5..0B30); the item's object reappears at the player's x/z
  at y = −1 (0E4F:0B7D).
- **Zones** (1F65:0E2D..123C): each record has its own inside flag; only ids 100..199 raise contact (every tick) /
  enter / leave, per record (duplicate ids fire twice); disabled records (200..299) are skipped and keep their flag,
  so ZONE_OFF inside fires no leave and a later ZONE_ON outside fires it then; no zone events while the tractor
  lock is set (07A4:0350). The player's zones are tested at the position BEFORE the tick's step (1F65:0B0A reads
  the object's current position; 07A4:03A7), and a second time on a wall bump (07A4:042D), so zone events lag
  one step (`main._zone_p`). A zone with id 1 (wall) or 2 (pass) holding that position (1F65:0F26..0F35) or the
  step's new point (122A..1239) ends the loop, so later records raise no events and fire no turrets in that call;
  no shipped zone has id 1 or 2.
- **Event dispatch** (0E4F:17B0..1C5D): a trigger key matches an object key if it is 0, equal, or the id of the
  indexed object (−index vs id either way). Action (180B), item, zone and contact events run every matching
  trigger; HIT (1AC2) and label run only the first, so the generic "any object" hit handlers (key 0) only run when
  no specific one matched (e.g. a freeze hit on the player's body keeps T53's 12-tick overlay; a grenade gets one
  explosion sound). Item events need the exact param (no wildcard, 0E4F:1A81); CALL runs only the first matching
  label (0E4F:17A4) and keeps self; ZONE_FIRE raises zone_contact keyed on the zone record's index with object 0 (an
  original bug, kept); WAIT pauses the world for its time (the original busy-waits). None is used by the data.
  A script's self is −index for object events; zone enter/leave scripts get the record index, contact the zone id,
  item scripts the item index, the world start −999. "Key 0" in an op means self, so in zone/item scripts it names
  the objects with that id; ZONE_OFF/ON 0 acts on record [self]; SET_VAR with a positive id stores each object's
  index instead of the value (0E4F:13ED..141E); IF_VAR reads object −key; FX_OBJ −12345 is the player, +12345
  nothing (0E4F:0983 → 03CE), FX_OBJ 0 the id-0 objects; an action trigger with key 0 would match the world start.
  None of these quirks occurs in the shipped data; they are ported as found (`EventVM`).
- **Actor table** (2A8E:132C..1535): built object-major (each object, then every script for it), and actors tick
  in table order, which decides op 0A/0B cross-starts within a tick.
- **Touch** (07A4:21A1..2251): a click with no active hand on a non-item object in touch reach raises A(obj, 99),
  NPCs included; E on an NPC does it before opening the dialogue (planet 1 T14: touching the customs officer runs
  ZONE_OFF 105). Shooting a corpse (NPC id cleared to 0) raises the generic D(obj, kind) (102F:1E89..1EEB).
- **Dialogue exits:** every exit, Esc / right-click included, sets A 0 -> 1 (17E4:3610); a player line that ends the
  talk closes it at once; an NPC-to-NPC `$` goto waits for a click with a 3000 Hz beep before and after (17E4:085C).
  Neither of the last two occurs in the shipped dialogue data.
- **Tool subtype 6** (07A4:27BC, `[0xE28]`, no item in the data): while armed, NPCs and animals within 80 units skip
  their AI and enemy projectiles within 80 end (`main.in_field`); the mover wall test (1F65:12E0, used by NPC and
  animal steps and projectiles) first reports a wall for any point within 80 on x and z (1F65:1301,
  `main.field_wall`, in `CombatSystem.blocked` and the projectile wall test). Screen effect (2243:1A7E..1BD3,
  `games/ge/scripts/hud/field_fx.gd`): 4x3 boxes over the 320x90 view, centred on (col·80+38, row·30+13), growing 4 px wide per
  frame from 0 to 76 wide × min(w/2, 26) high, drawn with colour 8, which in VGA remaps the pixels under it to another
  palette band (24B4:000C, like the arrival bands); the remake draws a translucent tint. The original cleared the
  flag every frame, so the field only acted on the second and later ticks of a frame.
- **NPC turn rate:** at most 10° per AI tick, smaller differences snap (1585:0E1D..0E7F). Take-over within 100 units.
- **NPC aim** (1585:0BD1..0DDE, `NpcAI.aim_heading`): no atan2. With dx, dz = NPC − player and R = |dx| + |dz|, every
  5° step di scores the point (−R·cos di, R·sin di) (2.14 tables, `>> 14`) by L1 distance to (dx, dz); the first
  strictly best di + 90 is the heading, then random(10) − 5, +180 when fleeing. The circle of radius R (≥ the true
  distance) biases the pick up to ~15° toward the nearest axis (player at (100, 100): 30° instead of 45°). The fire
  gate tests that jittered target: |yaw − target| < aim tolerance, no wrap, the tolerance read as a signed byte
  (`cbw`, 1585:0EE8), so a needle "aim ×2" (a byte `shl`, 1585:1FD7) past 127 goes negative and the NPC stops firing.
- **Step and shot vectors** are floored: forward (matrix +0x1F / +0x2B, or the sin/cos tables) × speed >> 14
  (`CombatSystem.fixed_step`): NPC steps (1585:0764), NPC shots at speed 6 (1585:0F70; game_rules §6.1's "30" is a doc
  error), turret shots at 5 (1F65:1000). A speed-6 shot flies 4.2..7.1 units per tick and up to ~12° off the heading
  (−10°: (−2, 5); +10°: (1, 5); 180°: (−1, −6)).
- **Tick order** (1B7D:02DE..0309, 1B7D:1CE8..1D4D): the environment tick runs the NPC AI, then the projectiles
  (so an NPC shot already flies in its first tick), stats, animals, actors; then the player's movement routine
  (1F65:0B0A: zone events and laser turrets in one zone loop; skipped while tractor-locked `[0x192]` or with the
  no-collision cheat `[0x191]`, 07A4:0350; run a second time with the reversed step on a wall bump, 07A4:042D), then
  the player's mine test. The rest loop and the death loop run only the environment tick. The remake: `main._env_tick`
  (NPC AI, projectiles) then `main._game_tick`; animals, actors and stats keep their own 70 ms clocks.
- **Mines** (1585:249E): armed (var & 1) and present, |dx| < 50 and |dz| < 50; the first mine that goes off raises
  its HIT 98 event, sets the damage [0x2D76] = its item's +0xC, and ends the test (type 8, no alarm). Tested for the
  player in the main loop (1B7D:1D31: not while resting, also while locked), for each NPC inside its AI pass after the
  view-range and stun checks (1585:0386), for each animal after a successful step (03A5:11B7). A mine that kills
  the NPC doesn't end its pass: the field test, the regen (guarded by hp ≠ 0, 1585:0406) and the state machine
  still run on the fresh corpse (hp 0, id 0) that tick (`NpcAI.tick`).
- **NPC room bytes** follow every living NPC each tick, processed or not (1585:10F3..1135). A killed NPC's dropped item
  gets its +0xB (in_inventory) flag cleared (1585:2132).
- **Player hit** (1585:1E4A..1EBC): every hit, zero damage included, shakes the picture (random 0..7 rows) for 6
  retraces inside the damage routine, stopping the game 6 / 70.086 s (`main.hit_freeze`; the remake stops the world
  tick and shakes the camera).
- **Radar** (2243:02BF, edges 2243:0003): a 48 x 32 pixel panel, **north-up** (never rotated with the heading): an
  offset (dx, dz) from the player is pixel (24 + (dx·zoom >> 9), 16 − (dz·zoom >> 9)), so 0x3000/zoom and 0x2000/zoom
  are the *half* width and depth; the player is a 2-pixel colour-14 heading line with a colour-6 tip (2243:0D40).
  An object is drawn only when its origin is on the panel (|dx| ≤ 0x3000/zoom, |dz| ≤ 0x2000/zoom) and, for
  shapes, when radius·zoom >> 7 > 1. Shapes (flag 2 clear) are the edges of every face of the object's own .3D
  model (closing edge included), rotated by its matrix and moved to its position; an edge is skipped when its
  ends share x and z, land on one pixel, or are neither vertical on the panel nor at one height, and, unless
  XOR-drawn, when both ends are off the ground (y ≠ 0); ends are clamped to ±25 pixels (the near top end to −24).
  Flag-8 detectors and dynamic objects draw shapes with a negative ("XOR") colour (2243:0ACA), which the VGA build
  draws as the plain colour (DOSBox step 4: planet 2 fences in colour 15 on 8; the remake drew 15 ^ 8 = 7 before);
  dots always take the plain colour (2243:0D04); edges drawn twice stay drawn, so laser fences stay on the panel.
  When the panel is redrawn depends on the mode's other flags (16 black while moving, 1 every frame on alternate
  rows, 4 no clear: "GE DOSBox check step 4", detector table there); the classic cockpit models that, the remake
  looks draw the live picture. An NPC or animal tagged by the Traceur (instance flag 0x4000) is
  a colour-6 dot on every detector, whatever its id range (2243:06CA, 0AAA). NPC and animal tags are both saved
  (animals since save format 2).
  Remake bug fixed 2026-10-02: the panel was heading-up at twice the original scale and drew every object as an
  axis-aligned square of its bounding box around its origin (ignoring its shape and yaw), so outlines did not
  match the buildings and fences; it now draws the original's model edges (`Radar.frame()`; the classic cockpit
  shows its exact 48 x 32 raster).
- **Player shots** (07A4:1DD8 -> 102F:1220) are hit-scan: the object under the cursor takes the damage, with no range
  limit; the shot is only drawn, with the world frozen meanwhile. Beams (9 white, 10 grey, 12 red, 13 heavy red: five
  lines per gun) go from both bottom corners of the view to the cursor for one frame; other types fly a model
  (FROID/AIGUIL/GAZ/ARACH/FUSIONP/FLAMME/MISSIL for 1..6 and 11, the weapon's own model for 7/8/14) from the lower left
  to the cursor in max(4, (|dx|+|dy|+|dz|)/10) frames at 70 Hz, x linear and y easing as 1-(1-t)^3, shrinking as
  32 px * d0/(d0 + 5 frame); the flame leaves a trail. After a paid shot O(weapon, 3) fires; a mine returns silently.
  The remake applies the damage at the click and draws the model close in front of the camera (`PlayerShot`).
- **Projectiles** (1585:113D, list of 20): move, count down, then (only while time is left) the player box 30 (never
  for thrown items), NPC boxes 40 (|dx|, |dz| < 40, |dy| ≤ 40), and only if no NPC stopped it the animal slots
  (≤ 40 on all three axes, every occupied slot: corpses and eggs stop shots too); neither loop breaks, so one shot hits
  (or tags) every creature in its box (1585:143B..1879). The 20th shot fills the pool: the lowest-TTL shot (first of
  equals) is dropped at once and the last moves into its slot (1585:1B63), so at most 19 fly. Then the wall test at the
  new point (1F65:12E0: zones in order, id 1 blocks, id 2 passes and ends the test, 100..199 raise zone_contact; then
  the grid). NPC and animal shots start at y = -10; models by type from 1585:1CCF (9 ETOUR, 8/10/12/13 AIGUIL,
  14 FUSIONP), turrets LAZER02R.
- **Throwing** (X = F2 eject, 07A4:0CB7): the hand is emptied and switched off without A(item, 85) (an armed mine
  stays armed), O(item, 2) fires, the item stops being owned and loses its room, and flies as a harmless projectile
  (dtype 0xFF, flag 0x200) along the heading at 10 units per tick for 6 ticks from one step ahead at y = -1. It stops
  on a creature or a wall and lands there, pickable (1585:18CA); meat lands as a steak that feeds animals. A Traceur
  (flag 0x4000) tags the NPC or animal it meets instead and is used up (1585:15AA, 17CB).
- **NPC hit event and cry** (1585:1F53..1F80) only when the NPC is drawn and the damage multiplier is not 0.
- **Behaviour-script op 0x17** (2243:1C52): planet 2 tractor beams lock and carry the player; pushing walls turn
  solid/non-solid and crush. Op 0x18 is unused in the shipped data.
- **Animal "In"** (03A5:1E96..25FE) scans every other occupied slot of `[0x21E2]` in slot order with no life test,
  so a dead animal (its slot frees only when its FX runs out and the steak appears, 07A4:23C8) and an egg (a slot
  animal of age 0, 03A5:2943) are partners: an adult may steer toward, mate with or fight a corpse, steers toward an
  egg of its race (which turns to face it), and makes an egg of another race "flee" (which ends its scan)
  (`AnimalSystem._in_partners`).
- **Eggs:** mating sets the free slot's egg counter `[0x21CE]` to 10 (03A5:2295), makes the child that slot's
  animal at once (age 0, drawn at 1/10 size; 260E, 2943) and shows the slot's egg object (OEUF, `[0x2200]`) at its
  x/z (22B9..2307). The counter runs inside the slot animal's AI call after the gait (an age-0 step is 0) and before
  the wall test (0D49..0E04), so the call's gates apply (view range + 100, the subtype-6 field, hp 0, paralysis) and
  the rest of the call runs for the egg too: CollJ, mines, steaks (it eats), View (it turns and "Attak"s), "In".
  While it runs, the egg object ticks with sound 15 at (10−n)·300+3000 when drawn (0D71); at 0 the egg hatches
  (sound 16, egg object hidden, 0DBD..0DE9). Being a slot animal, an egg is hurt, paralysed and alarmed like any
  other, blocks with its creature box and ages; a despawn or death leaves the counter and the egg object (only
  hatching hides it, 368D), so a later animal in that slot finishes the count; a failed mix (no table-E entry)
  leaves the counter set with no egg object (22AE). `AnimalSystem.eggs` holds the per-slot counters and egg
  objects. Eggs hatch after 10 AI calls (every tick on screen, 1 in 20 off screen). `MAX_ADULTS = 2` per race, as
  in the original (kept at 2 by user decision, 2026-09-29).
- **Animal rules traced in the asm** (`AnimalSystem`): a player shot on an animal first alarms every other occupied
  slot of the same table-E variant (slot byte +2, not the race), corpses and eggs included: aggression
  ((a+1)·6)/5 capped 10 unless 11, mood −1 unless 20, +20 below 0 (102F:1CB9..1E2C); then the target, if alive,
  takes the damage and 2a+1 / mood −3 (1585:2446). Children take the per-field maximum of the parents' stats
  (03A5:2948..29C8) and the table-F speed of their legs (29F5..2A10); new animals keep their spawn yaw as heading
  (2AFD). Headings come from the original's search on its trig table (DS:0x12A6/0x1576): the angle whose point at
  radius r is nearest the target in L1 — partner steering 10° steps, r = 5, guarded by each one's cooldown, the
  partner facing back (+180°, 03A5:0041); "SteakT" 5° and "Turn" 3° with r = the L1 distance. The CollJ, steak and
  View boxes include y (player body y = −10). Shots: floored −(c·5 >> 14), (s·5 >> 14), starting 2 steps ahead of
  the post-move position; the fight aim test |heading − yaw| < 10 has no wrap; "Attak" in View tests only
  aggression ≠ 0 (03A5:1C4A), the fight in "In" also the attack type (23E4). Steaks take the first free of 20
  slots (slot 0 reused when full) at y −1 (07A4:23CD..2432) and appear when the death FX (bit 10: 4 decay steps)
  runs out. Hatchlings are drawn scaled (age + 1)/10 (0A2F:1838).
- **Save load order:** run the 99 init script, then apply the save (never 98); room bytes are recomputed and every FX
  visual refreshed afterwards.
- **Save contents** (0C0D:1B23, game_rules §9): besides the .DAT image (objects, NPCs), hands, stats, stun, radar and
  `[0x3BA]`, the original writes the whole .3DW zone records (0C0D:13EB, so each record's inside flag +0x12), the
  actor table (0C0D:1811), the animal slot table `[0x2234]` with the slot bytes `[0x21E2]` and egg counters
  `[0x21CE]` (0C0D:17BD), the 20 extra instance records (steaks) and the room tables `[0x3272]` (static, recomputed by
  the remake). The remake saves all of it except `[0x2D76]` (the last mine blast value, transient). An animal is
  an instance record (`[0x2150]`), saved with its FX fields, so a corpse keeps its death FX (bit 10) and turns into
  its steak only when that runs out: the remake saves each animal's proxy FX (`"proxy_fx"`: fx, timer, param;
  2026-10-01, no version bump); older saves without it give the steak on the next tick, as before.
- **Save format** (`SaveGame.VERSION` 2): objects by index, actors keyed `"object index:script index"`
  (`ActorSystem.key_of`), zones by record index with their inside flag, steaks by slot (`drop_steak(.., slot)`),
  animals by slot. Version 1 (saves before 2026-10-01) stored the actor states by table position, when the table
  was built script-major; `SaveGame.remap_v1_actors` rebuilds that order (level-file ids, with or without the
  dynamic objects, whichever matches the count) and maps the states to keys. Dynamic objects re-created by a
  load get their actors (`ActorSystem.bind_object`), as at arrival.
- **Debug menu** (C+A+I): five beeps and a credit line, then "Debug" in the Esc menu.
- **Sounds** (all through 20C2:0008 = `main.play_sound(index, obj, rate, count)`, rate in Hz, 0 = the file's rate):
  the table's `*NN` prefix (planets 1/2) is the PC-speaker effect number; planet 4's table has none
  (`main.sound_file`). Index 0 is silent. Indexes above 0x80 (items' sound 255 → effect 1) play PC-speaker effect
  0x100−n from EMPIRE.MUS (2FCC:007B; `SpeakerFx`, data `data/sounds/speaker_fx.json` from
  `reveng ge/tools/speaker_fx_json.py`, the ISR 395C:00C6 run tick by tick as a square wave). The original only loads and
  plays that bank without an AdLib card ([0x1958] == 0, 2FCC:0092), so with AdLib the items are silent; the remake
  always plays them, music on or off (user decision, 2026-09-30). `count` = how many times the
  sample plays (driver repeat cs:[7F0], 395C:021D/0577; 0 → 0x7FFF = loops until cut, 3909:00B3): engine sounds
  pass 1, the egg tick 2, and the SOUND op's thousands digit is this count, not a volume (0E4F:05B2; the alarm
  whistles use 2..4). The driver has no volume. One channel: a new sample or speaker effect stops the one playing
  (20C2:0062, 2FCC:009C → 3909:01E1(0)), so does a dialogue voice (17E4:06FC); `sound_playing()` = [0x1968], busy
  from a sample's start to its last repeat or during a speaker effect. Music (AdLib) is separate. Engine sounds: tool used on a target
  and armed tools per acting tick play the item's sound (07A4:20B2, 25D5/2680/26FC/2776); bump sound 1 at the file's
  rate only when the player moved ([0x190], 20C2:1552: walls bounce, so they sound; the 3500 Hz creature call is
  unreachable, creature bumps are silent) and a vertical view jolt on every bump (20C2:1539); suffocation: every 4th call of the stat update
  20C2:0FE0 (counter [0xD9D], 1029) with no oxygen costs 1 life and a 7000 Hz speaker tone for 50 ms (300E:0036,
  `SurvivalStats.stat_update`, `DebugTools.speaker_tone`); 0FE0 runs twice a tick (movement or rest, environment)
  plus once per click, temperature loss, oxygen step, tool effect, STAT op and hit, so about every 2nd tick; NPC shot 11@3000, hit 3@4500, death 3@3500 (not explosions), each only when
  drawn (1585:0F68/1F80/206D); animals when drawn: eating 9@5500 (03A5:13C5), mood cry 1 in 20 in the "Turn" branch
  when no sound plays (9@2680 if aggression > 7, 16@5425 if < 3; 19C8), attack cry 15 on random(10) > 3 (1CAD/2431),
  hatching 16@6700 (0DD6); dialogue: each line first plays HAHA (cells 0/6: 3500/5000) or BLABLA (2/4/8:
  4500/7000/5500) (17E4:06BC).

## Remake choices (decided, keep)
**Standing approach for every game and model (user decisions 2026-10-03, apply to GE and AGE alike):**
- **Every remake decision already taken for GE carries over to AGE.** Where AGE's mechanics differ (the list in
  `../reveng age/docs/comparison_ge_age.md` §7: hands vs selector, radar, cockpit art, death room, music...), apply
  the same intent to the AGE mechanic rather than re-deciding it; ask only when no GE decision covers the case.
- **Art: every model gets a detailed remake; none is left as a blockout.** Models are worn and gritty (the world
  is gritty and dirty), with a level of detail at least that of the GE models, never less. Same pipeline for
  every game: `<art_dir>/<model>.tscn` replaces `<MODEL>.3D` everywhere (`GameDefinition.art_scene`), built
  with the shared kits; the classic look keeps the originals; a coverage test per game fails on a blockout.
- **Weapon shots: modernised with shaders as in GE** (`scripts/fx/shot_fx.gd`: shader effects, interpolated
  projectile positions, shaders pre-compiled in `scripts/shader_warmup.gd`). AGE's shots (lasers A–E, flight
  laser, stun, gas, fusion, spherogel, grenade, mine; GE weapon type numbers kept) reuse `ShotFX`, with looks
  mapped by type.
- **F2's classic look is the original game, in every game.** F2 "Classic cockpit" keeps the original cockpit and
  the original graphics: for AGE its own original cockpit / HUD (`2OM`, `2OMPTEUR`, `2OMODO`), the original models
  in their original VGA palettes (CLT, day/night blend), the original sky and ground, the original sprites and 2D
  screens, and no remake overlays, exactly as F2 does for GE. So the classic-look path is per game: each
  `GameDefinition.classic` supplies its pieces (cockpit, model renderer, palettes, ground dots, sky, pointer,
  dialogue screen); the shared `Cockpit` framework builds the game's classic cockpit from it; nothing GE-specific
  is reused for another game's classic look.
- **AGE: the original's palace dead end is guarded (user decision 2026-10-11; game logic, so every look, F2
  too):** an arrest between the church's second visit and Lonasi's proposition leaves gvar22 = 2 with gvar23 = 2,
  a state the original can't leave (README "AGE can be finished"). `AgeState.guard_palace_dead_end` puts gvar22 = 4
  back when a level loads (`load_level`: the travel after the arrest chain, so the chain itself, gvar22 6 / 3 in
  the palace, the prison and the interrogation, runs unchanged) and when a save loads (`from_dict`: saves made in
  the dead end are repaired). The pair (gvar23 2, gvar22 2) occurs nowhere else, so arrests at any other time give
  the original's values (`tests/test_age_dead_end.tscn`).
- **AGE's player is in a FORMEC like GE's** (user-confirmed 2026-10-03; settles the comparison doc's open point
  "the player's body" (§6) in favour of the FORMEC): VEHIC01, object 1 of every AGE world, is the player's own pod,
  hidden in first person (shown in the outside view).
- **AGE carry-overs from GE's decisions (2026-10-03, AGE foundation):** controls on the shared scheme (WASD at
  the original's full speed per direction instead of the mouse throttle; mouse look), sliding along walls,
  everything drawn (all segment-repeater copies, no 64-object view list), detail at maximum in the remake look
  (the LOD switch and sprite distance frames only in the classic look), sprites as billboards of the original
  frames until their remake art.

- Everything is drawn; the original draws only the player's room.
- Grid "ghosting" when a solid object is moved is kept.
- Zig-zag gait scaled by `ZIGZAG_SCALE` 0.3 (the original surges to ~22 m/s).
- Radar start zoom is 48 (32 m across) instead of 60 (26 m); V cycles owned detectors with no "off"; the first detector is selected
  on pickup.
- Tractor-beam "captured" state afterwards is a remake addition.
- **Removing objects from the remake looks** (`main.REMAKE_REMOVED`, `WorldObj.look_hidden`: drawing only, F2 keeps
  them): currently empty. Planet 2's green FILVERT fences 168 / 228 (decorative, never solid) were removed and then
  restored by the user on 2026-10-04; they stay as in the original.
- Throwing a Traceur (X) tags the first NPC or animal it meets whether or not it is armed, as the original's inventory
  throw does (102F:2708); the original's F2 eject has an "armed" test that can never pass (07A4:0F4C, the hand is
  cleared first), so a Traceur ejected with F2 there never tags.
- Outside view (B) shows the player's own pod, on the ground at the same level as the NPC pods (user request
  2026-10-01), and is refused (and forced off) inside a house.
- The hover label under the crosshair replaces the original's click label; fatigue is a strip at the end of the life bar.
- Damage-direction arcs on the HUD (`scripts/damage_indicator.gd`) in every HUD type; size approved by the user after
  enlarging them (2026-09-30).
- Door art moves more cleanly than the original's vertex blend, so mid-motion art and collision can differ slightly.
- Laser-fence pylons (MURINVIS, MURM2) block with their true diamond footprint as a 2 m prism, not the original's
  squared-off 50 × 90 block (user decision 2026-10-02: the open fence corners were a bug, closed in both looks). The
  prism covers every beam end (24 units out, the diamond's tips at 25) and stays out of the beams' spans, so a red
  laser switched off (SOLID_OFF) opens its whole passage (e.g. 192 between pylons 187 / 188: 100 units). Collision is
  shared by the remake and classic looks (the art's hidden root mesh is the original model); the classic look draws
  the diamond on the ground and the triangles' tips meet the beams, the remake's pylon art has its emitters at the
  beam ends (`art/screenshots/corner_closed_104_*.png`). `test_walkthrough` casts the capsule along both diagonals
  of every pylon on planets 1, 2 and 4.
- Fixed buttons instead of the original's single "active hand" (user decision, 2026-09-30): left click always fires
  the selected weapon and F always uses the selected tool; nothing needs switching on first. In the original a left
  click in the 3D view acted with whichever hand was active (F4/F5 select, F3 activates; one hand active at a time).
  Arming still matters where the original needs it (per-tick tools, the Psycho, mines).
- Detail is always at maximum (user decision, 2026-09-30): the original's low-detail init (A(-999,98)) and detail
  options are not offered. The view distance is adjustable as in the original (Options → View distance: Optimal
  or a constant 30..999; PgUp/PgDn ±2), saved in `user://settings.cfg` (`[display] view_optimal`, `view_range`,
  0 = the planet's value; the original resets the constant to the planet's value on each world load, the remake
  keeps the user's). Default = constant at the planet's own value (user decision 2026-09-30; the original starts in Optimal, which on a modern PC means 2000 = 125 m).
  **Per look (user decision 2026-10-04, "GE DOSBox check step 5"):** the classic look (F2) has its own pair
  (`view_optimal_classic`, `view_range_classic`) and starts in Optimal mode, so F2 looks like the DOSBox shots
  (2000: mostly solid, ground dots); the remake looks keep the planet's value. The Options rows, PgUp / PgDn and
  "Default" edit the pair of the look in force (a constant picked while in F2 stays F2's, "Default" in F2 =
  Optimal); switching F2 on or off swaps the pair at once (`ViewRange.set_look`; Optimal then climbs +60 a frame
  below 500 and +30 above, 2000 within about 55 frames). The range in force drives the original's [0x1280]
  tests, so in F2 the NPC box, animals and "drawn" gates follow Optimal too, as in the original. It drives the gameplay tests only: the picture keeps
  its full draw distance (a 14–19 m far clip, the header values, would ruin the realistic scene).
  The per-model draw limit (.3D header word 7, 2877:02D4, applied while `[0x127D]` is 0) applies in the classic
  look only ("GE DOSBox check step 3"; the range part of that test is left out there too), and so does the
  far-object interlace from range x 12 >> 4 ("GE DOSBox check step 4"; with F2's Optimal pair, step 5, only
  objects beyond ~94 m are striped once the range has climbed to 2000).
- Left out on purpose (user decision, 2026-09-30): PRESENT.EXE (a standalone tech demo, not part of the game flow);
  the GO.EXE launcher (language/video/sound choice) and its copy-protection colour chart (GRILLE4/GRILLE6,
  `EMPIRE.PSW`); the original's far backdrop and flat sky/ground palette gradient (replaced by the realistic
  environment) in the modern HUD and the remade cockpit; the classic cockpit shows them (below).
- **Classic cockpit = the original look** (user request / decision 2026-10-02): with the HUD type on the classic
  cockpit (F2 / Options), the world is drawn as EMPIRE.EXE (VGA) drew it; switching to modern or remade brings the
  remake's look back. Live both ways, also at planet load and game load (`main.set_classic_look` on
  `Cockpit.mode_changed`; `scripts/art/classic_models.gd`). What changes:
  - **Original models** instead of the art replacements: every art root already holds the original blockout as
    its (normally undrawn) collision hull, so the switch only puts the root on layer 1 with the classic material
    and hides its children (Detail, lights, hover glows); no mesh is rebuilt. Static objects, door / morph rigs
    (`morph_art.gd classic_changed`), NPC pods, the own pod (outside view), robots, items, eggs, steaks, animals
    (the merged original part models), thrown items and shot models; roots created while it is on (spawns,
    drops) follow through `SceneTree.node_added`. Collision is unchanged. The talking head shows the original
    FIGUR morph head (`TalkingHead`, also when F2 is pressed during a talk).
  - **Original colours, unlit**: a face colour byte indexes DAC entries 0..15, the planet's 16-colour palette
    (`cockpit/palettes.json`, the cockpit's own), not the standard EGA colours; no lighting; back faces of
    double-sided polygons use entries 0x80..0x8F, the same palette halved per 6-bit channel (renderer 2701:00D5,
    pass 1 2701:0D28..110D; 1B7D:14A9..1593) (`shaders/classic_model.gdshader`, also on models without art).
    FX flat colours and outlines use the planet palette too.
  - **Original talking head colours**: the conversation has its own palette, EMPIRE DS:08A8, applied at the talk
    start on every planet (17E4:292B..2951; 0..6 olive, 7 white, 8 black, 9 purple, 10 cyan, 11..15 skin). The
    head has its own renderer (1B4D:000F): each polygon filled with its colour byte, flat, unlit, both sides
    alike (no 0x80 back faces), on a buffer filled with colour 8 = black (17E4:261F). The classic head
    (`TalkingHead._apply_look`, `ClassicModels.dialogue_material`) does the same: conversation palette, unlit,
    black backdrop, linear tone mapping (the head viewport's filmic tone map would shift the colours), and the
    4th target's face colours (the original draws FIGUR4's faces with the blended vertices). The eye and mouth
    are faces of the head mesh (7 whites, 8 pupils / brows / mouth), so they take the same colours. (In the
    classic cockpit this 3D head now sits behind the original screen below, which replaces the whole dialogue
    screen.)
  - **Original conversation screen** (user request / decision 2026-10-02; `games/ge/scripts/dialogue/classic_dialogue.gd`,
    `classic_head.gd`, raw EMPSPK.CMP / HEAD.CMP / HEAD.RXY / EMPIREB.LET in `data/classic/`): with the classic
    cockpit the whole conversation screen is EMPIRE.EXE's, emulated on a 320×200 colour-index buffer in the
    conversation palette and scaled up to fill the window, centred, each original pixel a solid block with only the meeting screen pixel blended ("sharp bilinear", `shaders/classic_indexed.gdshader`; user request 2026-10-02 — it used whole-number steps, and a layout bug left it at 1× on the window's top-left corner).
    The remake's widgets (transcript, mood numbers, item notices, hint) are hidden; the message log still records
    everything. One tick = one pass of the conversation loop (17E4:2E03..3513), run at 18 per second (the loop
    has no pacing of its own: it runs as fast as the head renders; a "fast machine", [1934] = 1). The fixed
    18 fps is a user decision (2026-10-02).
    - Left window: the player's painted portrait (HEAD.RXY 0 at (16, 61)); its expression follows the 3×3 box
      under the pointer (17E4:236D: eye / brow / mouth pieces 1..4 put over it, or the whole portrait again).
    - Right window: the NPC's head software-rendered into its own 70×79 buffer and put at (232, 70) every frame,
      ported from the asm and pixel-checked against a Python port: buffer cleared to colour 8, shoulders sprite
      HEAD.RXY 5..8 by NPC type, FIGUR{s}1..4 blended bilinearly in integers by (P·64/10, A·64/10) (17E4:0F39),
      the shown face easing 1 unit per frame toward the target, which jitters by rand(8) − 4 one frame in five
      (17E4:26EA); mouth / eye polygons blended toward BOUCHE.3D / OEI.3D: blink 0→64→0 in steps of 16 with a
      2-frame hold, then rand(50) + 20 frames; mouth swinging 64→0→64 while the 12-frame NPC line timer [85C]
      runs; the head matrix (1.14 fixed point) turned 3° per frame by the `&` codes (A/a vertical axis = shake,
      B/b forward axis = tilt, C/c lateral axis = nod; player lines' codes animate the NPC's head too; the
      remake head and the dialogue JSON export use the same mapping since 2026-10-02, `reveng ge/tools/dialogue.py`); camera
      at (0, 55, −960), focal 0xBE, centre (35, 48), coordinates truncated; polygons in file order, flat, no
      culling, filled by the original's edge-table scan (including its horizontal-edge quirk, 2DAF:0E9C).
    - Text: EMPIREB.LET (8×8), two lines split at `\`, centred at x = 160 − 4·length; the player's line in the
      top bar (colour 10, previewed under the pointer), the NPC's in the bottom bar (colour 9), "FIN DE
      COMMUNICATION" at (80, 11). Lines longer than 40 characters run off the screen as in the original.
      The font is the right file (checked 2026-10-02): the talk loads "EMPIREB.LET" (17E4:29C5, 33B7:13C3 ->
      359B:000F) from the one open archive, which during play is EMPIRE.STK (1E5D:05D1; FIXE.STK is open only
      at start-up for the insert-disk prompt, MORE.STK for the models and at the ending; a loose file on disk
      would win). EMPIRE.STK's copy = MORE.STK's = `data/classic/EMPIREB.LET`; FIXE.STK's differs only in glyph
      0xE0 (blank there, a second ß here).
    - Pointer: the original's own sprite (the game draws it; the mouse driver only reports positions),
      `games/ge/scripts/cockpit/classic_pointer.gd`: EMPFACC.RXY pieces 16..22, 12 (a turning diamond), 13, 14, 15, 23
      (the click flash), 11 in 8×8 buffers, hot spot (4, 4); crosshair (piece 34, hot (8, 5)) / tool pointer
      (piece 35, hot (8, 8)) over the 3D view when a weapon / tool is armed. The conversation does not animate
      it (31C0:0591 only moves it): it keeps the cockpit's frame of the talk start (frame 8 after a click on
      the Dialogue button). Drawn over the screen at the pointer, colour 0 transparent, clipped to the limits
      (31C0:01A9; the panel, or the OK / NO strip); a pointer parked at (160, 40) shows at (160, 66), where the
      driver reads it back. The system cursor is hidden over the screen and warped back onto the pointer when
      the mouse leaves the limits (the driver's confinement). The classic cockpit draws the same pointer in
      pointer mode (planet palette, animated every > 100 ms, 0A2F:083D; `ClassicPointer.pixels()`); not in look
      mode (the original showed it there too, its x steering). Check `test_menu` (classic cockpit pointer: frame
      0 / crosshair / tool sprite with its hot spot on the cursor, none in look mode); screenshots
      `art/screenshots/classic_cockpit_pointer_{plain,weapon,tool,click,zoom}.png` (`classic_shot --pointer=120,62`:
      over the 3D view, a weapon armed, a tool armed, the click flash frame 8; zoom = the four cropped, 6x).
    - Transitions (fast machine; one step per 70 Hz retrace): in = the cockpit fades to black (30AF:03C6, each
      6-bit channel −1 per step, DAC 0..15; `ClassicFade`), the conversation palette fades in from black on a
      screen of colour 0 (63 retraces), then a rolling wipe brings the screen down 2 rows per retrace (17E4:1DBE,
      110 retraces, a 19-row band of lower rows under its edge); out = head window blanked, pointer hidden, five
      beeps, colour 0 to black (−1 every 2 retraces, 24), the screen rolls up off the bottom (17E4:2128, 170
      retraces), then the cockpit fades in from black. About 3.4 s in and 3.9 s out, as the original.
    - The cockpit fades act on palette entries as the original's (2026-10-03; `ClassicFade`): in mode 13h the
      fade loop steps only DAC entries 0..15 (30AF:0246..02BA, si 0..15), so the remake fades what takes its
      colours from them through the classic palette uniforms, each 6-bit channel −k (out) or min(channel, k)
      (in) per retrace: the models' face colours (`ClassicModels.material` `front`) and FX flat colours, and the
      whole cockpit screen (EMPFD frame, meters, text, radar, hands, pointer; `shaders/cockpit_pixel.gdshader`
      `fade_*`). Lit meanwhile, as in the original: the sky / ground ramps (entries 0x30..0x3F / 0x40..0x4F,
      2243:1453 / 144B -> 3341:064C), the ground dots (0x10..0x2F, 2D3F:02AA / 06BF) and the models' back
      faces (0x80..0x8F, 1B7D:14A9). The closing fade-in shows the bare frame: the screen was rolled up to
      colour 0, EMPFD.CMP redrawn (its 3D window is colour 0) and the blocking fade runs before the game loop
      draws the view, meters or pointer again (17E4:3622..3687; `ClassicCockpit.bare_frame`), so there the
      window is entry 0 fading in with the frame. The remake's hover label is hidden during the fades. Not
      faded: the FX outline shell colours (set per object, rare during a talk start). Check `test_menu`;
      screenshots `art/screenshots/classic_fade_palette_out_{16,32,48}.png` (retraces into the opening fade:
      frame and front faces darkening, sky / ground lit) and `classic_fade_palette_in_{16,40}.png` (closing).
    - Behaviour: masks hit boxes 17E4:31A1, the pointer confined to the centre panel; the NPC answers in the
      frame its turn comes; clicks and the preview wait for its 12-frame timer; after a click the pointer is
      parked off the masks until it moves; window outlines show who talks; yes / no on the OK / NO strip
      (17E4:094E); NPC-to-NPC gotos freeze the screen until a click (beeps); the end blanks the head window and
      waits for a click; leaving beeps five times. Keyboard / pad: tone keys put the pointer on a mask and click,
      arrows / D-pad move it, Enter / A click, Esc / B = right button. F2 during a talk swaps the screens.
    - Still different: the frame rate is fixed (18 fps, user decision 2026-10-02); the slow machine's plain
      fades are not emulated.
    Check: `test_menu` (classic talk section), `tests/classic_talk_shot.tscn`. Screenshots
    `art/screenshots/classic_head_full_{calm,angry,fearful,blink,mouth,shake}.png` (remake head | original head
    window), `classic_dialogue_{start,hover,npc_line,yes_no,end,portraits}.png`, the pointer
    `classic_dialogue_pointer{,_clipped,_frames}.png` (frames: conversation palette | planet 1), transitions half
    way `classic_dialogue_{fade_out_cockpit,fade_in,wipe_in,wipe_out}.png`, the cockpit's palette fade
    `classic_fade_palette_{out_16,out_32,out_48,in_16,in_40}.png`.
  - **Original backdrop** (2243:12A5, filler 3341:064C): two vertical ramps instead of the sky and the ground
    plane: sky rows 0..H-1 take entry 0x30 + min(row >> 1, 15) counted from the top of the 90-row view, ground
    rows entry 0x40 + min((row - H) >> 1, 15) from the horizon row H; the ramps are built at world load
    (1B7D:159D / 1700) from the palette entry named by the .3DW header (+0x36 sky 3 / 12 / 7, +0x38 ground 1):
    entry i = base * i / 32 + base / 2 per 6-bit channel (`EnvironmentArt.classic_environment`,
    `shaders/classic_sky.gdshader`; the rows follow the windscreen and H is found as the original finds it: a
    ground point 10000 units ahead projected, a fraction of a row below the projection centre, below).
    No fog, glow, SSAO or colour grading; the ground plane is not drawn (its collision stays).
  - **Projection centre below the middle** (2026-10-02; `Cockpit.classic_centre_row`, `aim_point`): the
    original's horizon sits at row 57 of the 90-row view on planet 1 and 59 on planets 2 / 4, not 45. Why: every
    projection (models 2701:00D5 / 0979, backdrop 2243:12AD, ground dots 2D3F:0091) puts its centre at row
    45 + (pitch * 45 >> 7), the pitch being .3DW header word +0x3A (36 / 42 / 42, so +12 / +14 rows). It is the
    original's look up / down, done as a screen-space shear rather than a rotation (the cockpit camera matrix is
    yaw only, 2243:1506): the Up / Down keys change it by 16 per tick (clamped -160..500, 07A4:0157 / 030A),
    Space or mouse look eases it back by 20 per tick to its load value [0x313E] (07A4:04E3..0542). At rest it
    leans "up": more sky, the horizon 12 / 14 rows low. The eye height (10 units) does not cause it (the far
    ground point is 0.13 row below the centre), nor does the windscreen (90 rows from screen row 31, its middle is row 45). Models and
    the backdrop shift together, so far ground objects stand on the sky / ground split. The remake's classic
    look now puts its off-axis frustum's centre (the camera axis) there: column 160, row 57 / 59 (`main` sets
    `Cockpit.classic_pitch` from the loaded header), with the original's focal of 128 pixels (+0x3C, set to 128
    after the .DAT loads, 1B7D:07A1) for the rows at the default 75° FOV setting (the setting scales it). The
    original has no crosshair (shots go to the pointer): since step 4 the classic cockpit draws the original's
    steer-mode sight at the view's middle (row 45) instead of the remake crosshair ("GE DOSBox check step 4"),
    and since step 5 the interaction ray, shots and hover label go through that sight in every look
    (`Cockpit.aim_point` / `aim_dir`, below; `projection_point` is the camera axis). The remake's own mouse look still rotates the camera (the horizon
    follows it). Not matched: the columns. The original uses the same focal for x and y on 1.2:1 pixels, so
    on its 4:3 screen everything was 1.2x taller than wide; a Camera3D can't project anamorphically, so the
    classic look keeps true proportions (128 columns of focal would be 156 here; user decision 2026-10-03: keep
    true proportions, don't reproduce the stretch). The modern HUD and the remade
    cockpit keep the true centre: there the view is the realistic scene with a free mouse pitch, and an
    off-centre axis would only move the crosshair low on the screen. **Aim axis (user decision 2026-10-04, "GE
    DOSBox check step 5"):** the aim axis (interaction ray, shots, hover label, crosshair) points through the
    original's sight in every look: up from the camera's forward axis by atan((centre row - 45) / classic focal),
    5.4 degrees on planet 1 and 6.2 on planets 2 / 4 at rest (the FOV setting scales the focal); in the classic
    cockpit it lands on the sight's dot (column 160, row 45), in the remade cockpit and the modern HUD the
    crosshair moves up to where that direction lands (about 55 px above the view's centre at 900 px, 75 degrees).
    The camera, the picture and the horizon are unchanged; targets level with the eye far away are now passed
    over (the ray rises ~0.6 m per 6 m). Check `test_menu` (classic horizon, step 5);
    screenshots `art/screenshots/classic_horizon_p{1,2,4}_{before,after}_classic.png` (rows 45 -> 57 / 59).
    Not reproduced: the EGA / CGA builds' flat fills.
  - **Ground dots** (2D3F:0091, `scripts/art/classic_ground_dots.gd`): drawn after the ramps and before the
    models, only while the view range exceeds MONDE.DAT [0x2558] = 525 (2243:15DA, strictly 525 < range). A grid
    fixed to the world (it scrolls as you move) on the ground plane, around the camera's cell, set from the .3DW
    header at world load (2D3F:06D6 / 0009): spacing 1 << +0x2C = 32 units (2 m), cells -9..9 ((+0x2A 600 >> 5)
    >> 1) without the inner -1..1 square (9 / +0x30 4), then a 16-unit (1 m) grid over cells -4..4; so up to
    about 300 units (18.75 m) out on each axis. Camera-yaw frame (the cockpit forces the matrix to the yaw,
    2243:1506); nodes behind (z <= 0) skipped; colour entry 0x10 + min(dist >> 4, 63) / 2, dist = |x| + |y| +
    |z|; a plus of 5 pixels below entry 0x11 (dist < 32), the pixel and (x+1, y+1) below 0x14 (dist < 128),
    else 1 pixel; clipped to the 320x90 view. Ramp 0x10..0x2F (2D3F:064E) from palette entry 7 (planets 1 / 2;
    5 on planet 4, 1B7D:1965) near to the header's +0x38 entry far: ((far * k) >> 5) + (((63 - k) * near) >> 5)
    per 6-bit channel, sent to the DAC as a byte so only the low 6 bits count (the near end overflows and wraps:
    planet 1's dots are blue, planet 4's green-yellow). The remake projects the nodes through its camera, snaps
    them to the windscreen's 320x90 original pixels and shows them in the sky shader's overlay (the models cover
    them). Note the remake's default view range is the planet's own value (.3DW +0x28: 225 / 190 / 300), so the
    dots only appear after raising it above 525 (PgUp, or Options → View distance; the original's Optimal mode
    climbed to 2000 on a fast machine, so it showed them). Check `test_menu`; shots
    `art/screenshots/classic_ground_dots_p{1,2,4}_{still,moved}_classic.png` (`classic_shot --view-range=600`).
  - **No remake overlays**: the horizon ranges (HorizonArt; the alien sky goes with the remake Environment), danger cordons, hazard looks, the ground detail (relief, rocks, junk,
    grass; `GroundDetail`) and the damage-direction arcs hide. The
    hover label / interaction prompt stays (it stands in for the original's click label), and so do the
    original's own overlays (arrival bands, status overlay, field boxes).
  Check: `tests/classic_shot.tscn` (same frame in the remade and the classic cockpit), `test_menu` (classic look
  on / off). Screenshots `art/screenshots/classic_models_*` (`_remade` / `_classic` pairs: planet 1 start with a
  pod, the own pod in the outside view, a house interior with the merchant, planet 2 and planet 4 arrival halls,
  an animal; `classic_models_dialogue_head_classic.png`); `classic_head_original_colours_{figur,figurd,figurb}_*`
  (`--talk=302 / 37 / 299`) with `classic_head_original_colours_reference.png` (EMPSPK.CMP and HEAD.CMP decoded
  in the conversation palette, `reveng ge/tools/cmp2png.py`).
- **GE DOSBox check step 3 (2026-10-04;** `../reveng ge/docs/game_rules.md` §8 / §12, side-by-sides
  `art/screenshots/dosbox_ge_*_sbs.png`, the DOSBox shots `dosbox_ge_*.png`): EMPIRE.EXE (VGA, French data B,
  20000 cycles) against F2. What changed in the classic look:
  - **Sidedness was inverted.** The original's facing test >= 0 side (pass 2, own colour) is Godot's back face
    with `Model3D.build_mesh` meshes, so every surface facing the camera was drawn half-bright (house fronts,
    pods) and the insides of halls full-bright. Now `shaders/classic_model.gdshader` draws FRONT_FACING = pass 1
    (flag 0 / 2, colour + 0x80, half-bright) and back faces = pass 2 (flag 1 / 2, own colour); one-sided faces
    (flag 1, e.g. FORMEC01, MAIRH) are culled from behind as in the original, flag 3 never drawn. The face flag
    byte (+10) is now read for v3 models (`Model3D.face_flags`) and carried in UV2.x (`face_side_code`).
    DOSBox: planet 1 start colours p9 / p10 (houses), p4 / p2 (pod) full; the planet 2 hall's north and east
    walls 0x695959 / 0x3C2C2C = half of p4 / p2 from inside (`dosbox_ge_p2_hall_h084_sbs.png`).
  - **Per-model draw limit** (`main._classic_lod`, `WorldObj.lod_culled`): drawn only while |dx| and |dz| from
    the camera are below the .3D word 7 (unsigned, -1 = none) and the depth in front of the camera is not above it
    (2877:02CD..034F, 2701:04FD..0516; the default "Less View", `[0x127D]` = 0). The planet 1 start showed no
    obelisks (OBELISQU 200) or laser posts (FILASER 300) beyond their limits; the remake drew them. The view-range
    part of the test is left out (the remake's range is the planet's own value by user decision; DOSBox's Optimal
    mode was above 525, it drew the ground dots). Drawing only: collision, picking and the crosshair are unchanged.
  - **Cockpit frame colours:** `shaders/cockpit_pixel.gdshader` multiplied its sharp sample into a COLOR that
    already held the default texture read, so every textured colour was squared (0x7175CF drawn as 0x3236A8): the
    EMPFD frame, icons and pointer were far too dark. Now modulate x sample.
  - **Meters** (`ClassicCockpit._draw_meters`, 20C2:10FC / 0BB7): the original's fixed ramps: heat 1 px at x 111
    in E0..EF (blue, white, red), oxygen 1 px at x 206 in D0..DF (green, orange, red), charge F0..FF red -> green,
    shield F0..FF with a tick every 5 px (and the centre boxed in colour 8 without armour), energy a 0 1 2 3 2 1
    red triangle per column (fatigue green); each an inclusive blit after a fill, pixel-checked against DOSBox.
    They were flat planet colours.
  - **Compass:** the original's strings (20C2:1539, DS:0DAD..0E0C) in colour 6 at (232, 174): "N 090 S" at 90
    (it showed "N 089 E" in green; the heading now rounds). **Message line:** centred, colour 6 on colour 8,
    no "incoming" animation and no ticker (12CE:2251).
  - **Control screen:** the current hand's item model on blue (colour 7), red (6) while armed; empty hand = blue
    only (it listed the four hands as text with remake keys). The model's pose is approximate.
  Checked as the original and left alone: the planet 1 start position (50, 71) and heading 90, the sky / ground
  ramps and horizon row, the planet 2 drawbridge (blocks raised from the east, the key armed with F3 and used on
  it lowers it, drivable; a plain use shows "ATTENTION! ZONE INTERDITE!"), the pickup reach |dx| + |dz| <= 100
  (straight: 107 out / 99 in; at 45 degrees: 102 out (Euclid 72) / 86 in), BLIND01 50 opened by zone 105 on the way
  in. The step left the electric plates, the radar, the closed gates and the crosshair open; settled by step 4 (next).
  Check: `test_menu` (`_classic_dosbox_ge`), `tests/classic_shot.tscn` (`--hand=tool|weapon --armed` added).
- **GE DOSBox check step 4 (2026-10-04;** `../reveng ge/docs/game_rules.md` §8 / §12; side-by-sides
  `art/screenshots/dosbox_ge_{far_interlace,sight,radar_p2,plate_p1}_sbs.png`, DOSBox shots
  `dosbox_ge_{far_interlace_p1,far_interlace_p4,radar_p2_*,plate_p1_*,p4_gate241_blocked_south,debug_view_collision,pointer_mode_no_sight}.png`):
  - **Far objects interlaced** (classic look only; `main.update_far_interlace`, `shaders/classic_model.gdshader`
    `far_interlace`, row grid `ClassicModels.set_rows`). The asm as found for AGE: per object `[0x3E37]` = depth
    (view z of its origin) - radius (.3D word 5) > `[0x127E]` = `[0x1280]` x `[0x128C]` >> 4 (2701:058B..05A0,
    2877:025C..0277), cleared after the object (2701:093B); the polygon fill (2EB6:0309, every face of 3+ points)
    then calls 2DAF:07CC, which writes only the rows of one parity (cs:[4] = 0 at start: odd view rows = even
    screen rows, view row 0 = screen row 31); never for lines (2-point faces, 370A:000C) or points, nor while
    `[0x186C]` is set (the control screen's and inventory's own 3D views). Same colours as the normal fill. The
    options' "Half" toggle `[0x5F9]` (off) would flip the parity each frame (1B7D:01A3 -> 2DAF:0007) and copy the
    view on alternate rows; not offered. Mapping (decision): `[0x1280]` = `ViewRange.current` (the range in force
    for every other test: the planet's own value by default, the player's constant, or Optimal's adaptive value),
    `[0x128C]` = 12 always (`main.FAR_FOG`; the options' "Turbo Fog" step 1..16 is not offered; `classic_shot
    --turbo-fog=n` sets it for comparisons). So at the default range F2 stripes everything whose depth - R is
    beyond 168 / 142 / 225 units (planets 1 / 2 / 4, about 10.5 / 9 / 14 m), and since the remake also draws what
    the original's far clip (range + R) would drop, distant houses stay striped instead of vanishing; with
    Optimal (2000, threshold 1500) F2 looks like the DOSBox shots of step 3. Checked in DOSBox with Constant Range
    225 / 300 and Turbo Fog 94 % (n = 1, threshold 14 / 18): ships, pods, houses and plants striped on even screen
    rows, lines and near objects solid; the remake matches row for row (planet 4 house rows 64..76, even in both).
    The flat MURINVIS diamond left of the planet 1 start (#338), solid in that DOSBox shot but striped in the
    remake's: the shot was taken at x = 61, not at the start (50, 71); the rule holds (settled in step 5, next). Frame-rate adaptation: the original's Optimal mode
    (on at start) climbs to 2000 unless a frame takes over 1.25 s (s = 50000 / ms < 40 drops 30), so DOSBox at
    20000 cycles ran at 2000 (ground dots, no stripes) and at 4000 cycles dropped low (far houses striped, no
    dots). The remake adapts only when the player picks Optimal (`ViewRange.frame`; at any modern frame rate that
    is 2000); its default stays the constant planet value (user decision 2026-09-30, not changed here).
  - **Sight instead of the crosshair** (`ClassicCockpit.sight_pixels`): in steer (look) mode the original draws
    into the view, after the frame effects, a 7x7 box at view (157..163, 42..48) = screen rows 73..79, top and
    bottom edges colour 7, sides colour 15 (drawn last, so the corners are 15), and a dot (160, 76) in colour 6
    (1B7D:1E68..1F1D); not in pointer mode, where the pointer sprite is shown (diamond, crosshair piece 34 with a
    weapon armed, piece 35 with a tool; already `ClassicPointer`), and not on a frame a mouse button interrupted
    (`[0xE29]`). DOSBox: pixel-exact. It sits at the view's middle (row 45), not at the projection centre (row
    57 / 59); the original's steer mode has no aiming at all (left button walks, 07A4:160F ignores view clicks),
    so the remake's interaction / shot axis stayed at the projection centre, 12 / 14 rows below the sight; since
    step 5 it goes through the sight (user decision, "Projection centre below the middle" under "Remake choices").
  - **Detectors (radar)**: planet 1 has one, the Radar (item 0, RADHUMAN obj 34 at (720, -460), mode 1); planet
    2 has all but the projectile radar (items 20 mines, 37 FORMECs, 42 animals, 43 Radar, 44 material, 45
    weapons); planet 4's seven (items 0, 28..33) lie in the off-map store. The debug "all objects" gives them but
    selects none: only a world pickup, a load or a world start runs the auto-select (07A4:27FD), and the change
    button cycles only while one is selected (`[0xE2E]` > 0, 07A4:11F2); a save + load then cycles all six. Each
    item's param picks a mode of the planet's table H (10 bytes: name, id range, flags, background, blip colour):

    | mode | name | ids | flags (p1 / p2 / p4) | picture | colour |
    |---|---|---|---|---|---|
    | 1 | Radar | 149 (p1) / 150..199 | 24 / 24 / 16 | model outlines; flag 8 lets edges off the ground through (not on p4) | 15 |
    | 2 | Détecteur d'animaux | 99 (animals, every dynamic instance) | 19 | dots, redrawn every frame on alternate rows | 5 |
    | 3 | Détecteur de formecs | 88 | 19 / 27 | dots, every frame on alternate rows | 15 |
    | 4 | Scanner d'armes | 900..989 | 18 | dots | 7 |
    | 5 | Détecteur de mines | 87 | 18 | dots | 7 |
    | 6 | Scanner de matériel | 798..899 | 18 | dots | 7 |
    | 7 | Radar projectiles | 997 | 31 | dots, every frame, not cleared (trails) | 6 |

    All north-up on background 8, the heading line colour 14 with a colour-6 tip, a Traceur-tagged creature a
    colour-6 dot on any mode. Flags: 1 = redrawn every frame and copied to the screen on alternate rows, the
    parity flipping each frame (242D:067E; not a blink as the remake had it); 2 = dots; 4 = not cleared while
    nothing changed; 8 = the negative colour (plain in VGA); 16 = the panel is filled with colour 0 while the
    player's position or heading changes and drawn on the first frame he stands still, then only redrawn when
    the zoomed position (x, z x zoom >> 9) or the heading changes, unless flag 1 (every mode has 16; the
    options' "Radar" toggle `[0x5FB]`, off, would skip it). The remake already modelled every mode's ids, shapes /
    dots, colours and the Traceur tag; changed: the "XOR" colour (plain), flag 1 (no blink in any look), and the
    classic cockpit now follows flags 16 / 1 / 4 (`ClassicCockpit.radar_tick`, the panel in the planet palette,
    no remake label on it); the remake looks keep a live picture. DOSBox planet 2 at (0, 344) and (0, 236): Radar,
    weapons and material scanners identical to the remake F2 (fences, pylons, the Sphérogel PISTOFRO at (-32,
    428), LAZFIX at (0, 428)); only the clipped bottom pylons differ by a few pixels (the original's diagonal line
    routine). Moving / turning: panel colour 0 (#281818 on planet 2), as now in F2. The projectile radar was
    checked in step 5 (it does show projectiles: the pool slots carry id 997).
  - **Electric plates**: the step 3 "near the plate" deaths were suffocation (at 20000 cycles the game runs ~9x
    its pace and the oxygen ran out within a minute), not the plate. At 4000 cycles (about the design pace),
    planet 1 PLATER #59 at (90, -100): no damage at (51, -47) (|dx| 39, |dz| 53), at the next step (|dz| ~47)
    "ATTENTION! ZONE INTERDITE!" and life -2 per tick (~31 a second); so the box is |dx|, |dz| < R 1 + 50 = 51
    around the plate's origin (1B7D:1D58..1E10, over the drawn-objects list, i.e. within range + R), as the
    remake has it.
  - **Closed BLIND01 gates**: planet 4 gate 241 (-250, -300) has a FILROUGE (249) that is never made solid (only
    ids 162 / 163 are SOLID_ON), and zone 130 (north side) opens it. Reached from the south (debug no-collision
    past the fence, then collision on), the player stops at z = -405 facing the closed shields, which lie from
    z -340 to -260: the gate itself blocks (its grid strips, the original's squared-off band plus the player's
    box, stop the player ~65 units short; the remake's true-shape trimesh stops nearer, kept by user decision).
    The debug menu's "View Collision" draws the grid around the player in the view
    (`dosbox_ge_debug_view_collision.png`).
  - **Ground dots / view range**: DOSBox ran Optimal mode, 2000 at 20000 cycles (dots drawn), much lower at 4000
    cycles. The remake's default (constant planet value) shows no dots and, with the interlace now ported, stripes
    far objects in F2; to see F2 as in the step 3 shots, pick Optimal or raise the range above 525 (PgUp).
    Whether the F2 default should differ is the user's call (not changed).
  Check: `test_menu` (`_classic_dosbox_ge4`: interlace flags and row grid, sight pixels, detector colours and
  refresh flags), `test_ai` (radar raster in the plain colour), `tests/classic_shot.tscn` (`--radar=mode`,
  `--zoom=n`, `--turbo-fog=n`, `--far-list`).
- **GE DOSBox check step 5 (2026-10-04;** `../reveng ge/docs/game_rules.md` §8 / §12; side-by-side
  `art/screenshots/dosbox_ge_diamond_interlace_sbs.png`, DOSBox shots `dosbox_ge_diamond_x{50,61}.png`,
  `dosbox_ge_projectile_radar_p4.png`):
  - **The MURINVIS diamond is not a mismatch.** Constant Range 225, Turbo Fog 94 % (n = 1, threshold 14), heading
    90: from (50, 71) DOSBox stripes the diamond (#338 at (125, 150), R 50: depth 75 - 50 = 25 > 14) exactly as
    F2 does; from (60, 71) still striped (15 > 14); from (61, 71) solid (14, not > 14). The step 4 DOSBox shot
    matches the x = 61 frame pixel for pixel (diamond rows 102..111, tip column 49), so it was taken after a
    step forward, while the remake shot was at the start. The asm agrees: the depth is the view z of the
    instance's origin for every record type (type 3 "static_yaw" included, 2701:022A..02F5 builds it from the
    24-bit x / z and y), the radius the model's +0x12 (.3D word 5 = 50), and every face of 3+ points goes through
    2EB6:01B5 -> 2DAF:07CC (the 4-point flat face too; 2-point faces are lines, 1-point ones points; 0A2F:0007's
    per-object flags only change colours or skip). Nothing changed in the remake; `test_menu` checks the
    boundary (depth - R = 25 / 15 striped, 14 solid).
  - **Projectile radar** (detector mode 7, ids 997..997, flags 31, colour 6): reached with W4 + debug "all
    objects" + save + load, then F8 (the change button) through the planet 4 detectors ("Radar projectiles" on
    the message line). It shows projectiles: the 20 projectile pool slots get id 997 at load (1B7D:0AD6..0C5D,
    after the 40 animal slots; both inside the world's object count `+0x1C`, which the radar's id test covers),
    so NPC, animal and turret shots and thrown items appear, as colour-6 dots never cleared while the player
    stands still (trails), the panel cleared when he moves or turns. In the planet 4 arrival hall shots coming
    from the south left such trails. The remake already lists `combat.projectiles` (shots and thrown items) for
    mode 7 and follows flags 1 / 4 / 16 in F2 (`ClassicCockpit.radar_tick`): no change; `test_menu` now checks a
    shot's dot, its trail while standing and the clear on moving. (Step 4's guess that dynamic instances count as
    id 99 holds only for the 8 instances after the counted ones, 2243:070D.) A thrown item was not tried (the
    inventory clicks did not land on an item).
  - **F2 view range = Optimal** (user decision): see "View range" under "Original engine facts" / "Remake choices" (per-look pairs,
    `ViewRange.set_look`). AGE: its original adapts too (`[0D26]`, every 6th frame, -30 down to 300 when slow,
    +30 up to 900 when fast, 14D0:0BD3), but the DOSBox runs stayed at the world's value (M4_01's COLONE 600
    ahead is striped, which needs a range <= 666; at 900 it would be solid), so AGE F2 keeps the world value:
    unchanged.
  - **Aim axis through the sight** (user decision): see "Projection centre below the middle" under "Remake choices"
    (`Cockpit.aim_point`, `aim_dir`, the InteractRay's target, PlayerShot's miss point, the remade cockpit's and
    the modern HUD's crosshair). AGE: its classic crosshair box (screen rows 63..69, view 32..38) sits on its
    projection centre (view row 33), so AGE has no such offset: unchanged.
  - Seen again: the classic look's columns are 1.2x wider than the original's (true proportions, user decision
    2026-10-03, "Projection centre below the middle"): the planet 1 start's green-roof house spans columns 206..228 in DOSBox and
    217..241 in F2, so near flat objects (the diamond) differ in shape, not in rows.
  - Nothing else GE was left open from steps 3 / 4 (plates, gates, drawbridge, radar flags settled there).
  Check: `test_menu` (`_classic_dosbox_ge5`: the interlace boundary and the aim axis in the three looks; the
  projectile radar in `_classic_dosbox_ge4`; the per-look range in `_classic_look`), `test_controls` (per-look
  pairs).
- Talking heads ease to a new mood in ~0.3 s (the original moves 1/64 per frame, ~3.5 s for the full range) and
  have no 1-in-5 random jitter of ±4 on the morph target (17E4:26EA); both kept by user decision (2026-09-30)
  in the modern HUD and the remade cockpit (the classic cockpit's original screen has both).
- Walls and creatures (user decision, 2026-09-30): the player slides along them instead of the original's bounce (the
  step is reversed on a hit, 07A4:03B9..03ED), but contact costs 1 life every other tick, the bounce's rate
  (`SurvivalStats._contact_ticks`); each paid bump jolts the view; only wall bumps play sound 1 (a creature bump never
  moves the player, so the original's creature sound is unreachable).
- No sprint (user decision, 2026-09-30): the original has one speed (Shift suppresses movement there); the remake's
  former Shift sprint is removed.
- Dialogue `*10` (DLG2 scene 14) applies the intended fear change ±5 (user decision, 2026-09-30;
  `Conversation.replicate_exe_bugs` = false). The original reads the fear value one character too far (sign from the
  `,`, digits from `±P`, 17E4:0CA8..0CFE): `+05` gives −50 and `-05` gives −30, so P always ends at 0.
- The model-less meat item slots (kind 21, no world object) are always named "Steak" (user decision, 2026-09-30).
  The data names them from a wrong message: planet 1 items 15 and 21–24 use message 35 "KENAVO" (Breton for
  "goodbye", an unused sign text), planet 2 items 38–39 a blank (French) or "Gegengewicht" (German), so a picked-up
  steak showed under that name. Planet 4's kind-21 item 34 is a real placed object ("Key") and keeps its name.
  Planet 1's animal-pen trap (trigger 52, PIEGE obj 303) runs `ITEM_TAKE 15`; world steaks use the engine's appended
  records, never item 15, so it takes nothing the player picked up (as in the original).
- Debug "all objects" also hides the world copies of the items it gives (the original leaves them standing).
- Starting directly on planet 2 or 4 (`--world=`, developer shortcut) has no carried inventory.
- The dialogue screen keeps its opaque dark backdrop behind the talking head (approved 2026-09-29).
- Shader warm-up at planet load (`scripts/shader_warmup.gd`, ~0.2 s) so the first dialogue, FX, projectiles, animals,
  explosions and weapon shot looks don't hitch; the remade cockpit's 3D set is prebuilt. Its `_exit_tree` collects background loads still pending,
  which would otherwise leak at exit. Headless (tests) it loads those scenes on the main thread: the dummy
  renderer's mesh / material / texture RID owners are not thread-safe, and a worker-thread load racing the main
  thread's own resource creation (remade cockpit prebuild, pixel-font textures) gave "Attempting to initialize the
  wrong RID" and "RID allocations ... leaked at exit" in ~1 of 8 test_menu runs (`ShaderWarmup._threaded`).
- Sky / horizon pass (user request 2026-10-03): in the remake looks a per-planet alien sky (clouds, haze, moons,
  rings, stars, sun glare from the scene light; also the ambient / reflection source) and layered distant ranges,
  mesas, badlands and structures replace the old sky and hill ring (`scripts/art/sky_art.gd`, `horizon_art.gd`;
  draw only, far outside the play area, no collision / radar). Classic look: hidden (original ramps). In the shader
  warm-up. Cost GPU +0.02..0.07 ms at 1600x900 (`tests/sky_perf.tscn`). Details: `art/README.md` "Sky / horizon pass".
- Mine explosions (user request 2026-10-03; `scripts/fx/explosion.gd` ExplosionFX, `explosion_pool.gd`,
  `shaders/explosion_*.gdshader`): in the remake looks every mine blast gets a big explosion on top of the
  original's own reaction (the mine's HIT 98 script: FX 9/8 colour, FX 11 shrink, FX 5 border flash, sound 13
  EXPLO; damage, timing and sound unchanged): a white flash (short omni light, then the fire's flicker), a
  noise-displaced fireball sphere plus billowing flame puffs coloured by temperature (white-yellow -> orange -> red
  -> soot), a dust / heat shockwave ring racing over the ground, velocity-stretched sparks and debris chunks
  bouncing on the ground, a lit soot column fed for ~3.6 s that rises, billows and drifts with a steady wind and is
  gone by ~9 s, a scorch decal (embers glowing for 4 s, fading out by 30 s; ground only: `normal_fade`), and a
  camera shake near the player (h_offset + roll only: the vertical picture shift stays the original's hit freeze /
  bump jolt). Size from the blast reach: a mine's |dx|, |dz| < 50 units = 3.1 m (fireball ~8 m across, smoke
  column ~10 m). The blown-up mine's model is hidden for 1.6 s (its FX look ends hidden anyway: bit 11).
  Hooked: `CombatSystem.mine_test` (every mine: player, NPC AI pass, animal step), a shot world grenade (id 950,
  whose HIT script is the mine's) at mine size, and grenades (weapon 7) at 1.5 m: the player's grenade where it
  lands (after its PlayerShot flight) and NPC grenade projectiles that hit a creature (before: only the target's
  short FX colour flash). Other EXPLO scripts (NPC / animal / object deaths by type 7/8, LAZFIX, BETON) already
  coincide with one of these blasts and are left as they were. Classic look: nothing (the original's FX only).
  Pooled: 4 instances + 6 decals built during the shader warm-up, which also renders one playing copy (every
  part's shader, particle process material and the decal textures), so a blast only moves / restarts an
  instance (0.2 ms). Measured (`tests/explosion_shot.tscn`, planet 2, 1600x900, vsync off, RX 6800 XT): with the
  warm-up the first blast's call (mine test + event script + effect) 2.9-3.1 ms and its first frames 6.5-9.4 ms
  vs 6.2-6.5 ms median before and the same for later blasts; with `--no-warmup` the first blast stalls 167-178 ms
  (pool + scorch texture build). Sequence: `art/screenshots/mine_explosion_<n>_<t>s.png` (0.05..7.5 s; the 14 s
  scorch from a raised camera) and `mine_explosion_classic_0.15s.png`. `test_ai` checks warm-up, pooling, the
  hook and the classic look.
- Weapon shot looks (user request 2026-10-03; `scripts/fx/shot_fx.gd` ShotFX, `shaders/shot_*.gdshader`): in the
  remake looks every shot keeps its original model, path and timing (projectiles on the 70 ms tick, player shots'
  beams for one 70 ms frame and flying models over max(4, d/10) frames) and gets, drawn around it:
  - **lasers** (player 9 white, 10 grey, 12 red, 13 heavy = five lines per gun): 3D beams from both guns at the
    bottom corners of the view (`ShotFX.screen_point`, the same corners as the 2D lines) to the point hit, white-hot
    core in a coloured HDR glow that blooms, flicker and pulses racing along (`shot_beam`, depth test off like the
    original's overlay lines), heat shimmer along the beam (the hazard looks' `hazard_shimmer`), muzzle glows and
    flash lights at the guns; impact: sparks, a glow + shock ring, smoke wisps, heat haze, flash light, a glowing
    scorch decal;
  - **plasma / fusion** (5, 14): pulsing energy ball (white core, churning halo), a shrinking glow trail with
    sparks; **frost** (1): pale glow, twinkling ice sparkles and a cold mist trail, impact mist burst + ice shards +
    a frost splat; **needles** (2, 8, 10, 12, 13 NPC): a thin tracer streak, sparks / dust / a small pock mark;
    **gas** (3): a billowing yellow-green cloud trail with faintly glowing pockets, a cloud burst; **web** (4):
    silk strands trailing to points behind the glob plus drifting threads, a strand burst + white splat;
    **flame** (6): a jet of the explosion's flame puffs (`explosion_fire`) with embers and heat haze, flickering
    light, fire splash + scorch (the player's flame shot no longer leaves its stacked model images in the remake
    look: the jet replaces the original's unerased sprite); **stunner** (9 NPC, ETOUR): crackling lightning arcs
    re-forming 20x/s around and behind the charge, flickering blue light, arc burst; **missiles** (11): exhaust
    flame + glow, long grey smoke trail, light, and a small ExplosionFX blast on impact; **grenades** (7): they
    tumble, thin smoke trail, blinking light (a hit still bursts through ExplosionFX); **turret bolts** (LAZER02R):
    red glow heads and tracers, sparks + scorch.
  - Muzzle flash (glow + light) where an NPC / turret shot leaves its gun (the FORMEC turret muzzle when drawn).
  - Impacts: on walls / ground decals (scorch or splat, fading over 12 s; effects start 22 cm off the collision
    plane because the art walls stand in front of it), on NPCs / animals effects without decals, a shot that runs
    out fades with a puff. Projectile impacts: wall face from a ray along the last step (WALL_LAYER).
  Pooled, no node per puff: six MultiMesh layers (glow / smoke / streak / strand / flame / haze, 320 / 128 / 224 /
  64 / 512 / 384 puffs max) simulated on the CPU, 8 lights shared by flashes and the 4 brightest flying shots, 16
  decals that keep their textures (11 scorch, 5 splat: changing a decal's texture re-packs the decal atlas, a
  ~6 ms hitch). The shader warm-up builds the pool and renders `ShotFX.warm_instance()` (every layer and mode, a
  beam, both decal textures, a light); the live pool also draws one faint instance of everything in front of the
  camera for its first 4 frames (behind the briefing) so the main view's screen / depth copies exist.
  **Drawing between ticks** (`CombatSystem.interpolate`): every frame each projectile model (NPC, animal, turret,
  thrown items, the muzzle-start blend) is drawn between its last two tick placements; `tick_alpha()` = time since
  the tick's physics step over the real tick period (the tick runs inside 60 Hz physics steps, so a period lasts
  66.7 or 83.3 ms; the nominal 70 ms made shots stall), never going back within a tick, held during a hit freeze.
  The drawing is one tick behind the game; a finished shot is drawn on to where it ended for that tick, then its
  impact shows. Positions, hits and walls stay on the tick (unchanged); player shots already animate per frame.
  **Classic look:** nothing of this: tick positions (one picture per tick as the original), the original 2D beam
  lines, the flame's left-behind images. Checks (`test_ai` "shot looks" / "drawn between ticks" / "muzzle start" /
  "finished shot" / "classic look keeps" / "same game in both looks"): monotonic, continuous across ticks,
  quarter-tick steps <= 1/4 tick, game positions on the tick; the muzzle blend never rises; every used material is
  warmed; lights / decals within their pools; classic: tick positions, 2D lines, no effects; identical projectile
  positions / TTLs in both looks. Measured (`tests/shots_fx_shot.tscn`, planet 2 hall, 1600x900, vsync off, RX
  6800 XT; baseline median 2.74 ms): first shot of each family vs later, max frame over fire+flight / impact,
  3.0-4.3 / 2.9-3.6 ms vs 2.9-4.2 / 2.9-4.6 ms (the session's very first projectile 7.4 ms once; without the
  warm-up the first fire call alone takes ~100 ms: pool and textures built); player beams / flying shots 3.4-5.7 ms
  first vs 3.5-5.2 later; heavy load (18 mixed projectiles in flight + a beam every 0.2 s, ~1,200 puffs, 8
  lights) median 5.8 ms, p95 7.6, max 8.9. Interpolation (one needle sampled at `frame_pre_draw` every frame):
  monotonic, 0.014-0.071 m per frame (tick jump 0.375 m; 66.7 / 83.3 ms periods give +-11 % speed). Screenshots
  `art/screenshots/shots_<family>_{flight,impact}.png` (NPC / turret), `shots_player_<family>_{flight,impact}.png`,
  `shots_classic_*.png` (the original drawing). Run: `godot --path . --quit-after 40000 res://tests/shots_fx_shot.tscn
  -- --world=2 [--shots=<dir>] [--no-warmup] [--interp-only]`.
- Quitting goes through `Music.quit()` (menu Quit, window close, every test): it stops all audio players and waits
  100 ms of real time before quitting, because Godot leaks a WAV playback if it quits while a sound is just stopping.
- Shadows: PCSS off (sun angular distance 0), soft-shadow filter High, 8192 atlas, blend splits, full-res high SSAO.
- Intro animation: DIA2 with the story text after it is replaced by the remake's story crawl (with music); a skip
  stops the intro sound at once (the original fades it); only the VGA version is reproduced, without the hidden-keys
  credits variant; the logo cross-fade timing and the city fade-in speed are approximations.
- Music: one pass of EMPIRE.MDY (218.64 s) looping, converted in `music/`, approved by the user.
- Danger cordons (user request, 2026-09-30): a worn red-and-transparent hazard band (red diagonal stripes and edge
  lines, the ground showing between the stripes; alpha blended, drawn first among the transparent things) is painted
  on the ground around every zone that harms the player (`scripts/art/danger_cordon.gd`), derived from the zone triggers (forbidden-zone warning, a
  soldier starts hunting, tractor beam, mines armed, stat drain): planet 1 zones 106/111, planet 2 112/115/117,
  planet 4 113/115 (leave triggers: the band lies outside, marking the world edge). ZONE_OFF hides a band, ZONE_ON shows it.
  Planet 2 zones 118/119/123/124 (they move concrete blocks / pushing walls that can crush) stay unmarked, as in the
  original (user decision, 2026-09-30).
- Ground detail (user request 2026-10-03, art direction "gritty and dirty"; `scripts/art/ground_detail.gd`
  `GroundDetail`, `shaders/ground.gdshader`, `ground_height.gdshaderinc`, `ground_rock.gdshader`,
  `ground_grass.gdshader`) on planets 1, 2 and 4: a finely tessellated ground patch (0.2 m grid, 48 m square) follows
  the camera (snapped to its grid) with a **visual** relief of 0..~0.2 m (swells, mounds, lumps; fades out by 22 m),
  detail normals and a one-step parallax on the fine layers, dried-mud crack plates (voronoi), grime at the base of
  every object, oil / chemical stains, hover-scorch and skid marks along the scripted movers' lanes and a burnt ring
  at the player start, muted colours and a low specular; plus instanced scatter (MultiMesh per 24 m chunk and kind):
  pebbles, rocks, slabs, scrap / junk heaps (faded paint, rust) and two alien grass / plant tufts per planet swaying
  with the foliage include. Planet looks: 1 dusty tan with slate-blue rocks (the original's navy ground), 2 maroon
  clay, heavily cracked, paving debris and the most junk (the original #553838), 4 dark humid soil, rust-red iron
  mud (the original's #751C0C) and lush grass. **Gameplay is unchanged**: collision stays the flat original ground
  (y = 0), nothing has a physics body (interaction rays, radar, movers never see it); the relief is 0 within ~0.5 m of
  every object footprint (ramping up by 1.9 m), on the movers' lanes (`data/worlds/ground_traffic_<n>.json`, baked
  by `tests/ground_traffic_bake.tscn` from 4000 ticks of the behaviour scripts), along the danger cordons, at the
  player start and under up to 16 creatures / moved objects near the view (player, NPC pods, animals, steaks; updated
  each frame, grass there is trampled), so nothing floats or sinks. Scatter is placed deterministically (seeded per
  planet and chunk, worker threads; the start's chunks at load, ~0.2 s, the rest streamed in as the view comes
  within 80 m) never within 1 m of a footprint, on a lane, a cordon band or the start; each instance fades out by
  its own distance (density thins out), chunks are culled by visibility range. The classic look hides it all; the
  shader warm-up compiles every kind. Cost (A/B in one run, `tests/ground_perf.tscn`, 1600x900, 12 views per
  planet, RX 6800 XT): frame +0.41 / +0.37 / +0.59 ms, GPU +0.33 / +0.50 / +0.54 ms (planets 1 / 2 / 4; mean
  frame 4.1 / 5.9 / 4.2 ms with it; a busier earlier run gave +0.09 / +0.80 / +0.40). Check: `test_menu` (no bodies, rays hit y = 0, relief flat on every footprint, no scatter near a footprint /
  lane / band / start over the whole planet, classic look hides it). Screenshots `art/screenshots/ground_detail_*`
  (`_before` / `_after`, `_classic`; `tests/ground_shot.tscn`).
  *Shimmer fix (user report 2026-10-03, "uneven ground looks like vibrating as I get closer")*: the patch's quads
  alternate their diagonal in a checkerboard, and the patch followed the camera in one-cell (0.2 m) steps, so every
  step flipped the triangulation of every quad: on uneven ground the surface between the vertices (and the
  interpolated normals) changed shape every few frames while walking, a flickering 0.2 m checkerboard, most visible
  close up. The patch now snaps to two cells (`PATCH_SNAP` = 0.4 m), so the lattice and its diagonals stay fixed in
  the world; the relief / scatter fades follow the unsnapped camera (`gd_view`; the patch origin is `gd_patch`), so
  they no longer step either. Look, cost and collision unchanged. Check: `tests/ground_shot.tscn -- --walk=N
  [--step=m] [--frozen]` saves a walk frame by frame; `--frozen` keeps the camera still while the ground detail follows a
  walking viewer, so any frame-to-frame change is the ground itself: before, up to 8.9 % of the ground pixels
  changed at a snap (99th percentile 9 levels), after under 1 % (grass sway, clouds) at every frame
  (`art/screenshots/ground_shimmer_frame_diff_{before,after}.png`, frame diff x16, planet 4 jungle;
  `ground_shimmer_view.png` the view). `test_menu` checks the patch stays on whole cell pairs.
- Hazard looks (user request, 2026-09-30): objects whose "player near" trigger (ACTION 97, every tick inside the box
  |dx|, |dz| < model radius + 50) harms the player get a look on the object itself instead of a cordon
  (`scripts/art/hazard_fx.gd`), derived from the trigger's script (French and German data give the same set): life
  drain = electric (lightning on and arcing up from the plate, stray arcs out to the box edge, flickering light):
  planet 1 PLATER id 165 (objects 59/92/93, box half 51 = radius 1 + 50, about the plate's own edge,
  life −2/tick), planet 2 PLATEF id 160 (14 objects, box half 51, twice the plate, life −5/tick); oxygen drain = gas (yellow-green haze): planet 2 NULOS 447; temperature up = heat (orange glow and
  heat shimmer): NULOS 448/450; temperature down = cold (pale blue frost mist): NULOS 449 (the NULOS markers sit inside
  HOME2 houses, box half 51: the haze fills the house, seeps out around it and rises from its spire). A warning with no
  stat change (planet 1 OBELISQU id 153, "ZONE INTERDITE") gets nothing; planet 4 has none. A look hides while its object
  is hidden or in the store, or when an id-keyed trigger's object no longer carries that id.
- Dispensers deliver again (user request, 2026-10-02; divergence). The DISTRIBU.3D dispensers (planet 1: 7,
  objects 2/20/68..71/295, triggers T33..T39; planet 2: 10, objects 229..238, T69..T78; planet 4: none) each run
  `IF_VAR self 1 → SKIP 5; SOUND 1; MOVE <item object> to the dispenser; MSG "Oxygène livré" (51) / "Recharge
  livrée" (70); SET_VAR 0 1`, else MSG 54 "Distributeur vide": one delivery each of one store item (planet 1 oxygen
  items 12/13/14 and 11, recharge 3/16/17; planet 2 oxygen 10..14, recharge 15..19; 40 / 64 units). In the original a
  used dispenser stays empty. The remake (`EventVM._dispenser_refill`, recognising the script shape, so both data
  versions) delivers again when its var is set, the player carries no oxygen or recharge item with units > 0, and its
  item is not waiting in the world with units (nor held by an NPC, nor in flight): the item is refilled to its data
  units, taken out of the inventory if the player holds it empty (it leaves its hand, disarmed), shown, and the var is
  reset so the original script delivers it as before. Nothing new is saved (object vars, item charge and inventory
  flags already are).
- No animal appears in sight (user request 2026-10-03; divergence, remake look only). The original's spawn
  (03A5:36C5..392D, one attempt per free slot 0..4 per tick: a random point 37..600 units from the player on each
  axis, zone-weight chance, mover wall test with zone contact, a random table-E variant) has no view test, so new
  animals popped up anywhere, right in front of the player too. That is the only way an animal appears from nothing:
  eggs show an egg object first (the hatchling is drawn at 1/10 size beside it), the remake draws animals at every
  distance (the view range gates only their AI, 03A5:0558, and the "drawn" tests; the Detail mesh fades out at
  220 m, beyond the 600-unit despawn), and nothing else shows or hides a live animal (proxy `hidden` / `in_store`
  stay clear). The remake keeps every roll and test and only delays the creation: a spawn whose point is in sight
  (`AnimalSystem.in_sight`: a 1.6 m sphere 0.8 m up inside the camera frustum, within 220 m, and a wall-layer ray from
  the camera reaching its middle, top, feet or either side; buildings, walls and solid plants hide it) is kept in
  `AnimalSystem.pending` with its point and variant, holding its slot (no new attempt, counts as occupied for
  mating and the slot count), and is created exactly as rolled (yaw and stats rolled then) on the first manager
  tick its point is out of sight. Meanwhile it has no AI, cannot be hit and is not saved (a save drops it; the slot
  spawns anew). The original's despawn test applies to it (beyond 600 on x or z it is dropped, and the slot tries a
  new spawn the same tick, as after a despawn). The classic look keeps the original's spawn in view (`in_sight`
  is false there). Despawns are unchanged: an animal more than 600 units out on x or z (37.5 m) vanishes even if
  it is on screen, as in the original. `test_ai` checks it.
- No teleporter-like prop in the arrival hall (2026-10-02): the MAIMAIRE art's glowing ring pad was removed because
  players mistook it for the exit teleporter; the original model has nothing there (see "Art pipeline").

## Quality-of-life additions (user request 2026-09-30, from `../IDEAS.md` top 10)
Additions the original doesn't have. Each entry says whether it **diverges from the original's gameplay** (rules,
balance, difficulty, information the player gets) or only adds convenience; options that diverge are listed with
their default.
- **Display settings and UI scale** (B2, H2; `scripts/display_settings.gd`, autoload `Display`): Options → Display
  offers window mode (windowed / borderless fullscreen / exclusive fullscreen; Alt+Enter toggles windowed ↔
  borderless), vsync, an FPS cap (none/30/60/120/144/240), 3D resolution (50–100 %, FSR 1 below 100 %) and an
  interface size (75–175 %). The project now stretches canvas items from a 1600x900 base (aspect "expand"), so
  every HUD, menu, dialogue and story screen keeps its proportions at any window size; the interface size
  multiplies that (`Window.content_scale_factor`). The classic and remade cockpits always fill the screen (they lay
  out from the visible rect), so the interface size only changes the modern HUD, hover label, menus, dialogue and
  message log. The remade cockpit's 3D set and the talking head render in screen pixels (`Display.pixel_scale()`),
  mouse look uses `screen_relative` so its sensitivity is unchanged. Saved in `user://settings.cfg [display]`
  (`window_mode`, `vsync`, `max_fps`, `render_scale`, `ui_scale`, `anti_aliasing`), applied at start. Anti-aliasing
  (2026-10-13): see "Anti-aliasing". Convenience only, no gameplay
  divergence.
- **Meter numbers, comfort band, early warnings** (C1, C2; `hud.gd`): the modern HUD shows value/max (original
  units) next to each bar and marks the 5..15 comfort band on the temperature bar. HUD-only early warnings: the
  oxygen bar pulses at 4 or less with the seconds left ("~49 s", 176 ticks per step), the temperature bar within 1
  of a band edge (slow, amber) or outside it (fast, red), the life bar below 20. They never use the message line or
  the DRING beep, so the original's own warnings (oxygen 0, temperature out of range) stay exactly as they were.
  **Diverges** (more information than the original's HUD, which had no numbers on its bars and no early warning;
  its cockpit gauges only blink once oxygen is ≤ 3 / the temperature is out of range): Options → Display "Numbers
  on the meters" and "Early survival warnings", both **on by default**, saved in `[hud] meter_numbers`,
  `early_warnings`. The classic cockpit stays as the original; the remade cockpit already printed its values.
- **Low-health vignette** (user request 2026-10-04; `scripts/fx/low_health_vignette.gd` `LowHealthVignette` +
  `shaders/low_health_vignette.gdshader`, shared): while health is below 30 % of its maximum the 3D view's borders
  fade to red (edges and corners, the centre stays clear). **Health** = GE's life (`SurvivalStats.life`, max 137:
  on below 42) and AGE's survival (stat 3, `AgeStats.SURVIVAL_MAX` 215: on below 65); oxygen, temperature / heat,
  fatigue, charge and AGE's combat dose never trigger it (their own warnings stay). Strength 0.15 just under 30 %
  rising linearly to 1 at 0 (band width and opacity grow with it); it moves toward its target at 1.2/s in and 1.6/s
  out, so a hit or a heal never pops it; a slow pulse dims it by 15 % at 0.45 Hz near 30 % up to 35 % at 1.3 Hz
  near 0. A full-view ColorRect (canvas shader) on a CanvasLayer just under the HUD (GE layer 0 under the Hud's 1,
  AGE layer 1 under the shell HUD's 2), sized every frame to the 3D view (`cockpit.view_rect()` / `AgeShell.view_rect()`:
  the whole screen in the modern HUD, the windscreen in the remade cockpits), so it works at any window size and
  UI scale and never covers meters or text. Each game gives it a probe (`main.low_health_state()`,
  `AgeShell.low_health_state()`). **Where:** the remake looks only (modern HUD and remade cockpit of both games);
  **F2 (classic) never draws it** (hidden at once). Hidden while a screen covers the view, its strength kept (Esc
  menu / Options / any paused screen, GE conversations, story / briefing text, the intro crawl, AGE's docs
  computer); fades out during GE's arrival heal and the ending; off at once on death; a load starts with it off (a
  new scene / AgeShell reset), and it fades in again if health is still low. AGE 2D rooms and interludes have no
  shell HUD, so no vignette. **AGE missile flight:** hidden (the view is the missile's camera feed, not the FORMEC's;
  `low_health_state` reports `covered`), back at the same strength when the view returns. **Hit flash:** both
  flashes draw above it (GE's red veil is in the Hud layer, AGE's warm-white veil on layer 5), so a hit still
  reads. Options → Display "Low-health alert", **on by default**, saved in `settings.cfg [hud] low_health_vignette`.
  **Diverges** (an alert the original doesn't have; the information is the life / survival meter the player
  already sees; AGE's classic survival counter only blinks below 30). Checks: `test_rules` (`tests/qol_checks.gd`
  `_low_health`), `test_age_shell` (`_low_health`). Screenshots
  `art/screenshots/low_health_vignette_{ge,age}_{modern,remade}_{25,05}.png` (`tests/low_health_shot.tscn`, add
  `-- --game=age` for AGE).
- **Message history and conversation transcripts** (C4, E1; `scripts/message_log.gd`): every new message-line
  message (repeats counted, e.g. the death message), every yes/no prompt with its answer and every conversation
  (NPC and player lines, yes/no answers) is kept for the session with the time and planet (not saved; last 300
  entries). L (`message_log`, rebindable) or Esc → Messages opens the log (All / Messages / Conversations), which
  pauses the game. The dialogue screen shows a scrollable transcript of the current talk under the tone buttons,
  with earlier talks with the same NPC dimmed above it. When an item changes hands in a talk (trade, gift, customs),
  the dialogue screen names it in gold under the NPC's line ("Received: …", "Given: …", "Confiscated: …"), and the
  same lines go into the transcript (user request, 2026-10-02; the original moved items silently).
  The message line keeps the original timing and beep.
  **Diverges** slightly (the original's line was gone after 2.1 s): always on.
  Visual check of these three: `godot --path . --quit-after 1500 res://tests/qol_shot.tscn -- --shot=C:/tmp/x.png
  --what=hud|options|log|dialogue [--cockpit=0|1|2] [--ui=1.25]` (saves nothing).
- **Autosave and "Load last autosave"** (A1; `SaveGame.write_autosave`, `main.autosave`): a rotating autosave in
  3 slots of its own (`user://ge/autosave_1..3.json`, the oldest is replaced; never one of the 8 slots or the quick
  slot) is written when the arrival heal ends on each planet (new game, teleport, load from another planet) and just
  before a teleport leaves the planet; not while dead, in dialogue or after the ending. The death / ending menu's
  first button is "Load last autosave (Planet n, hh:mm)"; Esc → Load lists the autosaves after the 8 slots
  (newest first, load only). Options "Autosave on arrival and before teleporting", **on by default**
  (`settings.cfg [game] autosave`). Convenience only, no gameplay divergence: the original already allowed
  loading at any time (death included), this only removes the need to have saved.
- **Confirmations** (A2; `PauseMenu._ask`): a Yes / No question (focus on No; Y / N, Esc = No) before
  overwriting a used slot, New game, Quit and loading a slot while in play; F9 in play shows "Press F9 again to
  load the quick save" and loads only on a second press within 2 s. Nothing asks while dead or after the ending
  (nothing to lose). Convenience only.
- **Pause on focus loss** (B1; `main.pause_on_focus_loss`): when the window loses focus (Alt+Tab) the Esc menu
  opens and the world stops, unless the game is already paused (menu, dialogue, prompt, briefing, intro) or the
  ending is running. Options "Pause when the window loses focus", **on by default**
  (`settings.cfg [game] pause_on_focus_loss`). Convenience only (the original ran full-screen under DOS).
- **Full gamepad and keyboard menus, tone hotkeys** (H1, E2; `scripts/menu_focus.gd`, `Controls`): every menu
  and panel takes the focus when it opens (Esc menu, slot picker, debug list, death menu, Options, Keys, message
  log, journal, inventory, dialogue masks), so D-pad / left stick / arrows move between its controls, A / Enter /
  Space press, and pad B goes back like Esc. Nothing to call for a new panel: `MenuFocus` (a child of the Controls
  autoload) watches the visible CanvasLayers that run while the game is paused (or are in the group `pad_menu`),
  focuses the topmost one's first enabled control, gives the focus back to the button that opened a sub-panel when
  it closes, turns pad B into `toggle_mouse` (every panel already closes on it) and drops a hidden menu's focus so
  play keys can't press it. The dialogue masks follow the 3x3 grid (`DialogueUI.FOCUS_LINKS`), the focused mask
  previews its line like hovering, and `tone_1`..`tone_5` (keys 1–5 and numpad 7/9/5/1/3 where the masks sit; pad
  LB / RB / Y / LT / RT) pick the masks in reading order; any pad button (not B / Start) continues after an
  NPC-to-NPC line. Every gameplay action has a pad default: the ones without a spare button use a second layer,
  "LT + button" while the left trigger is held (swap armour, quick save / load, outside view, show position,
  help, message log, journal, view range, music; `Controls.set_pad_layer` swaps the InputMap, only while playing).
  Options → Controls has a Gamepad column: pick it, press a button (LT held = second layer) or a trigger; Start or
  a key cancels; stored as pad codes in `user://controls.cfg [pad]` (only changed ones; a saved key equal to the
  default keeps its alternates, e.g. Up arrow and numpad). The Keys screen shows the pad column from the same
  bindings. Cockpit pointer mode stays mouse-only (every cockpit button repeats an action that has a pad button);
  a pad button while the cursor is free returns to look mode. Convenience only, no gameplay divergence.
- **Objective reminder, clue journal, optional hints** (D1, D2, D3; `games/ge/scripts/journal.gd`): the Esc menu shows
  "Objective: …" under the title, and J (`journal`, rebindable) or Esc → Journal opens the journal (the game waits).
  The objective comes from state the game already has: planet, `GameState.planet4_visits`, owning the press badge
  (tool kind 9), the exit badge (kind 10), the Psycho (kind 3), the Malkout (planet 4 object 173) being out of the
  store; 11 stages, texts written for the remake (`obj_*` ui keys), kept vague. The journal keeps, once each and by
  planet, the NPC lines of the clue and lore scenes (2.5 clue, 3 war, 4 empire, 14 faction, 15 Malkout) with the
  speaker's title, every script message (MSG), and the story screens read (intro crawl, INTER briefings), which can
  be re-read there; it is saved with the game (`"journal"` in the save; older saves keep the current one) and
  cleared by New game. Hints: 2–3 levels per objective stage (nudge, direction, solution; `hint_*` keys, own words),
  revealed one at a time, only while "Show hints (spoilers)" is ticked in the journal (`settings.cfg [assist]
  hints`, **off by default**). **Diverges**: the original has no objective line, no journal and no hints; the
  objective and the journal only repeat what the briefings, NPCs and messages already told (always on), the
  hints give information the original never gives (off by default). Visual check:
  `godot --path . --quit-after 1500 res://tests/journal_inv_shot.tscn -- --shot=C:/tmp/x.png
  --what=journal|menu|inventory|prompt|prompt_far|prompt_use [--lang=fr|de|en]` (runs on its own user folder, see
  Tests).
- **Inventory panel** (F1, F2, F3; `games/ge/scripts/hud/inventory_panel.gd`): I opens a panel instead of the text list. The
  world keeps running while it is open, as behind the original's inventory screens (F4/F5/F9 and the F1 store,
  102F:0083): their loop 102F:0A5E..10B1 calls the environment tick 1B7D:0231 on every pass (102F:0A6F; a second call at
  0C3B on passes with [0x2BCE] set), so NPC AI, projectiles, oxygen / temperature, bumps, animals and path animations go on, while the player's
  movement, zones, mines, "player near" and tools (the main loop's other steps) do not; the loop has no pacing (only
  nosound 359A:0004), so its speed depended on the machine: the remake keeps the normal 70 ms tick. The player is
  held (`main._game_tick` returns early, controls off), the panel takes every key, and it closes on death, on a
  dialogue and on focus loss (the Esc menu then stops the world). Pockets: objects with "n / 10" and weapons with "n / 10" (the carry
  caps, counted as the pickup test counts them: carried steaks not included), armour, detectors. Identical items stack ("Grenade ×4"); oxygen and
  recharge list their units, weapons their charge per shot and the shots the current charge allows (mines none),
  the Psycho its charge per use, armour its shield (the active one's live value); access cards and the pass are
  named by the gate they open (see "Access cards named by gate" below); every item has a one-line description written for the
  remake (by weapon damage type, armour matrix row, detector mode, tool kind). Clicking an item puts it in its hand
  (`main.equip_item`: tool / weapon as cycling to it would, disarming an armed item in that hand with its 85 event;
  armour with H's shield swap; detector as V); for a stack, the one already in hand, else the one with the most
  units. Convenience only; the per-shot cost was not shown by the original, but is item data the player meets
  anyway (charge drop).
- **Interaction prompt** (C3; `main.target_prompt`, `Hud.set_target_label`): the hover label under the crosshair
  says what E / F would do, with the bound key: "[E] Talk: <title>", "[E] Take <item>" (oxygen / recharge with their
  units), "[E] Use" on objects with a touch trigger A(obj, 99) (doors, teleporters, terminals),
  "[F] Use <tool>" on objects with a trigger for some tool kind (card readers) when a tool is selected; greyed with
  "(out of reach)" when the action would not reach from here (the same tests as E / F / talk: pickup |dx|+|dz| ≤ 100,
  talk 75 per axis, touch 75 + model radius / 2), shown as before up to twice the reach. Dead NPCs and animals keep
  their plain label. **Diverges** slightly: it tells which objects react to a touch or to some tool (not which
  tool), which the original's click label did not; always on.
- **Access cards named by gate** (user request 2026-10-03; `games/ge/scripts/card_gates.gd` `CardGates`): every
  access card and the pass carry the gate they open: "Access card — Gate 3" / "Carte d'accès — porte 3" /
  "Zugangskarte — Tor 3", the pass "Master key — Gates 8, 9", an item that no reader on this planet takes "… — no
  gate" ("aucune porte", "kein Tor"). Shown wherever a remake readout names an item: inventory panel (I) and its
  description ("Opens gate 3: use it on the card reader stencilled with that number"), the modern HUD's hands line
  and text inventory, the remade cockpit's hand panel, the hover label and "[E] Take …" / "[F] Use …" prompts, the
  pickup / drop / switch-on messages (and so the message log), the dialogue's item given / received lines. NPC
  speech that quotes an item name keeps the original text; the journal names no items. The **classic look (F2)
  keeps the original names** everywhere (`CardGates.display` checks `ClassicModels.active`); the classic cockpit
  reads the plain names. The original shows no gate number anywhere (no sign, message or reader marking; the
  leftover detail pass's per-face 1..4 slot numbers were the remake's own and read as gates, so they are gone):
  the remake defines the numbering and stencils it on each card reader (`models_doors.gd table_gate_meshes`, built
  at load under the rig's Detail/Base above each slot and large on each Detail/Hood face, so it retracts with the
  reader and the classic look hides it). Mapping, from the `action` triggers on the TABLE readers (id 807; param =
  item kind used on it, 07A4:20D7; each script drops the reader's FILROUGE laser fence): card kind k (11..17) =
  gate k − 10 (each kind fits exactly one reader per planet); pass readers (kind 20) follow as 8, 9 in object order.
  The triggers match the kind, not the item, so a card carried to another planet is named by that planet's readers.

  | planet | gate | reader (obj, pos) | fence(s) dropped | card item(s) that fit |
  |---|---|---|---|---|
  | 1 | 1 | 89 (0, −325) | 352 (also the reserve warning) | 4 (kind 11, soldier NPC 18) |
  | 1 | 2 | 366 (−700, −325) | 367 | 39 (kind 12, on the ground) |
  | 1 | 3 | 346 (700, 325) | 191, 189 | 40 (kind 13, customs officer 299) |
  | 1 | 4 | 353 (−225, 600) | 60 | 41 (kind 14, on the ground) |
  | 2 | 1 | 417 (225, 300) | 155 | 0 (kind 11, merchant NPC 24) |
  | 2 | 2 | 247 (75, 900) | 158 | 2 (kind 12) |
  | 2 | 3 | 418 (−75, 600) | 157 | 1 (kind 13) |
  | 2 | 4 | 245 (−375, 300) | 156 | 30 (kind 14, merchant NPC 15) |
  | 2 | 5 | 246 (−375, −150) | 159 | 31 (kind 15) |
  | 2 | 6 | 426 (−850, −225) | 381 | 32 (kind 16) |
  | 2 | 7 | 424 (−300, −375) | 160 | 33 (kind 17, merchant NPC 16) |
  | 2 | 8 | 423 (300, −375) | 161 | pass 35 (kind 20; not consumed) |
  | 2 | 9 | 430 (825, −300) | 163 | pass 35 (kind 20; not consumed) |
  | 4 | — | no card reader | — | item 4 (named "Access card", kind 1 = radar beacon) and pass 14: "no gate" |

  Badges (kind 9, BLIND01 readers) and the key (kind 8, planet 2 bridge) are not cards and keep their names.
  **Diverges** (information the original didn't give: which reader a card fits); always on in the remake looks.
  Pickup reach and every rule unchanged. Checks: `test_i18n` (reader → gate table against the triggers, names in
  en / fr / de, classic look = original), `test_rules` / `tests/qol_checks.gd` (inventory name, readers stencilled).
  Screenshot `art/screenshots/card_names_inventory.png`.

## Controls
All actions are rebindable in Esc → Options, keys and gamepad buttons (saved in `user://controls.cfg`); Esc → Keys
lists every action with its key, gamepad button and an explanation. "LT + x" = hold the left trigger, press x (the
pad's second layer, `Controls.PAD_COMBO`; only while playing, so LT is a plain trigger in menus and dialogue).

| Key | Gamepad | Action |
|---|---|---|
| WASD / mouse | left stick / right stick | move / look (one speed: no sprint, as in the original) |
| E | A | talk to an NPC · pick up an item · use/touch an object (doors, teleporters, terminals) |
| F | X | use the selected tool on the target; aimed at nothing near, switch the tool on/off (oxygen, recharge, thermal regulator act while on). F always means the tool hand, never the weapon (user decision, 2026-10-02; the original's F3 arms whichever hand was used last) |
| Left click | RT | fire the selected weapon at the target (costs charge); with a mine selected, arm / disarm it (mines can't be fired), then drop it with X. AGE: fires only a weapon switched on (F1, the selector screen red), as the original; otherwise the click does nothing (steering) or acts on what is under the cursor (pointer mode) |
| Tab / Q / G | D-pad ↑ / → / ↓ | cycle tool / cycle weapon / equip-toggle armour |
| H · X | LT + D-pad ↓ · Back | swap armour · drop / throw the selected item |
| V · - / = | D-pad ← · LB / RB | cycle detector (radar) · zoom out / in |
| I | Y · B · A / B | inventory panel (click an item to put it in hand; the world keeps running) · R hold to rest · Y/O/Enter or N answer prompts (gamepad A / B) |
| J | LT + RB | journal: current objective, clues and notes, story screens read, optional hints (also Esc → Journal) |
| Esc | Start | menu: resume, save / load (8 slots + quick slot; autosaves load only), options, keys, language, new game, quit (overwrite, new game, quit and load ask first while in play) |
| F5 / F9 | LT + X / LT + Y | quick-save / quick-load (in play press F9 twice within 2 s) |
| B · Space · F11 · F1 | LT + D-pad ↑ · R3 · LT + R3 · LT + Back | outside view · level the view · show X/Y/Z · key help |
| L | LT + LB | message log: past messages, prompts and conversation transcripts (also Esc → Messages) |
| Alt+Enter | - | windowed ↔ borderless fullscreen (window mode, vsync, FPS cap, 3D resolution, UI size in Esc → Options) |
| F12 | - (Options) | frame-rate counter on / off: fps and frame time in the top-right corner, both games, every look (Esc → Options → Display; saved; off by default; FpsCounter, 2026-10-11). F12 because F1..F11 are taken (GE / AGE / the remake: F3 = the AGE rust-glow city, F4 AGE docs, F6 AGE comm., F7 / F8 AGE screens, F10 the AGE throw of the original) |
| F2 | - (Options) | HUD type: modern / classic cockpit / remade cockpit (also in Esc → Options; remembered). The classic cockpit also shows the original look: original models and colours, the original sky / ground ramps, no remake overlays (user request 2026-10-02) |
| PgDn / PgUp | LT + D-pad ← / → | view range −2 / +2 (30..999, faster while held; switches Optimal off) |
| Right click | - (any pad button leaves pointer mode) | cockpit views: free the cursor to click the cockpit buttons (again, or click the windscreen, for mouse look). AGE: a click on the windscreen acts at the cursor instead, as the original (fires the armed weapon at it, uses the switched-on tool on / picks up / talks to what is under it); only the right button goes back to mouse look |
| C + A + I (held) | - | unlocks the debug menu (Esc → Debug: unlimited life, all objects, view collision, no collision, info mode); then hold Alt for each NPC's `A P B T` AI line |
| M | LT + L3 | music on/off |
| T | LT + A | AGE only: missile camera (the original's F2, which stays the look toggle); T again or the right button returns (Controls.GAME_ACTIONS: listed / rebindable only in AGE) |
| 1–5 (numpad 7 / 9 / 5 / 1 / 3) | LB / RB / Y / LT / RT | dialogue: answer with the top-left / top-right / centre / bottom-left / bottom-right tone mask |
| Arrows · Enter · Esc | D-pad or left stick · A · B | every menu, panel and the dialogue masks: move the focus, press, go back |

## What's ported
- **Decoded** (`../reveng ge/`): archives (STK/STL + LZSS), executables (LZEXE, disassembled in `../reveng ge/asm/`), models (.3D),
  worlds (.3DW + behaviour scripts), world logic (MONDE .DAT: NPCs, items, animals, triggers, bytecode), dialogue, 2D
  graphics (CMP/RXY/LET/ANI/DEC), sounds, text, game rules.
- **Worlds:** all three planets from `.3DW`, with player start positions and the off-map item store.
- **Behaviour scripts** (`scripts/world/actor_system.gd`): doors (model morphs), patrols, moving barriers, tractor beams,
  pushing walls; motion is interpolated between ticks.
- **Event scripts** (`scripts/world/event_vm.gd`): the trigger table and all 32 bytecode ops (doors, laser fences,
  customs, traps, reactions to theft and kills, teleporters, the ending), FX decay, SOUND volume/source.
- **Dialogue** (`games/ge/scripts/dialogue/`): tone and mood, commands, trades and threats, morphing 3D heads (eight alien
  species). The world pauses during dialogue and yes/no prompts; the Psycho calms NPCs in dialogue.
- **Stats** (`survival_stats.gd`): shield, temperature, oxygen, life, fatigue, charge in original units and rates.
- **Items:** pickup, carry limits, the three hands, use keyed by `kind`, arm/disarm (84/85), armed tools act per tick,
  armour swap, drop/eject.
- **Combat** (`games/ge/scripts/ai/combat.gd`): player shots are hit-scan as in the original (damage matrix, no range limit)
  with its per-weapon animation (`scripts/ai/player_shot.gd`); enemy projectiles with the original models, hit boxes
  and lifetimes; thrown items fly for 6 ticks and land (the Traceur tags what it hits); freeze/needle/web/stun paralyse; mines, laser turrets, fence shocks; a killed NPC drops its item.
- **NPC AI** (`games/ge/scripts/ai/npc_ai.gd`): patrol → take over → crowding raises aggression; at 10 it hunts and shoots, at fear
  10 it flees or fights when cornered; walks around walls, regenerates; dialogue or the Psycho calms it.
- **Animals** (`games/ge/scripts/ai/animals.gd`): head/body/legs parts, zone-weighted spawns, gaits (wander, zig-zag, hop, straight line,
  still), mood/aggression, variant-wide alarm, steaks (when the death FX runs out; thrown with X to feed), breeding with mixed parts,
  ageing.
- **Save/load** (framework `scripts/save_game.gd`, GE payload `games/ge/scripts/ge_save.gd`): 8 slots + quick slot
  (`user://ge/save_NN.json`), F5/F9 for the quick slot; remake autosaves in `user://ge/autosave_N.json` (see
  "Quality-of-life additions"). Every save carries `"game"` and `"version"` (see "Structure").
  Saves dynamic objects, FX timers, stun, radar zoom, tractor lock, armed hand, Traceur tags, items still in flight after a
  throw, zone inside flags, steak slots, animals and eggs; format version 2, version-1 saves remapped (see engine facts).
- **Radar** (`games/ge/scripts/hud/radar.gd`, `games/ge/scripts/cockpit/cockpit_radar.gd`): detector modes from the planet's table, north-up model-edge shapes,
  original zoom formula and limits.
- **Localisation:** French / German / English (`scripts/i18n.gd`, `data/lang/`, glossary in `data/lang/en/glossary.md`);
  engine texts come from the world table (`GameState.engine_text`). Language saved per game in `user://ge/settings.cfg`;
  English is the default when nothing is saved (user decision, 2026-10-01; English runs on the French data B).
- **Music:** `Music` autoload (`scripts/music.gd`).
- **Sounds:** the sound table (every planet) and the engine's own sounds: tools, bumps, suffocation tone, NPC
  shots/hits/deaths, animal cries, dialogue voices (see engine facts above).
- **Controls:** `Controls` autoload (keyboard, mouse, gamepad; invert Y, FOV, sensitivity); options screen
  `scripts/options_menu.gd`; keys screen `scripts/keys_screen.gd`; pause menu `scripts/pause_menu.gd`.
- **View range** (`scripts/view_range.gd`): runtime range, Optimal/constant modes, keys and options (see engine facts).


## Cockpit
F2 cycles three presentations; the choice is saved per game in `user://ge/settings.cfg` (`[display] cockpit`). Code:
`scripts/cockpit/` (framework, pixel font) and `games/ge/scripts/cockpit/` (GE's classic and remade cockpits; the HUD owns a `Cockpit` node; hooks are marked in `games/ge/scripts/hud/hud.gd`).
- **Modern HUD:** the floating meters, compass, hands line and radar panel.
- **Classic cockpit** (`classic_cockpit.gd`): the original look (original models, colours and backdrop, no remake
  overlays; see "Remake choices"). The original `EMPFD.CMP` frame in the current planet's palette,
  shown at the original 4:3 monitor aspect with crisp "sharp bilinear" scaling (`shaders/cockpit_pixel.gdshader`)
  and dark hull plating in the side bars. The 3D view shows through the windscreen (`HELP.RXY` region 21, parsed at
  runtime). Each readout is drawn in its original region in the original 6x6 font (`EMPIRE8.LET`): messages in
  the comm window, the four hands on the control screen, the detector on the radar screen, compass
  `<dir> ddd <dir>`, heat/oxygen gauges, energy (life, with fatigue at its end), charge, and the armour level as two
  mirrored bars. Assets in `cockpit/` are built from `../reveng ge/` by `cockpit/make_assets.py`.
- **Remade cockpit** (`remade_cockpit.gd`, `remade_scene.gd`): the same layout redesigned at full resolution:
  a procedural 3D set (bevelled hull, display housings, centre pedestal with the rest/talk/menu knobs, a yoke and
  armoured gloves) in its own world, lit and tinted per planet, rendered once into a transparent SubViewport,
  with the readouts drawn in 2D exactly over the housings and a faint glass layer on the windscreen.
  **Detail pass (2026-10-02):** the set is one MeshKit mesh (one surface per material, built unindexed) with the
  shared material library (`Materials`: paint_panel / paint / steel / plastic / rubber / cloth / glow, copied with
  cockpit-scale parameters: tex_scale 5, a 34 cm panel grid with rivets, edge wear on the bevels, almost no grime
  because the shader's grime rises from object y = 0 = the eye). Added, in the original's places (EMPFD as the
  reference): canopy frame ribs, the T struts carrying the gauge row, header insets (vent grille, canopy-lock
  lamps), a clamped cable run along the header bow, screws on bezels / housings / pillars, a lens and tally lamp on
  the camera pod, a glare-shield fascia (toggle row with lamps, guarded red MASTER switch, annunciator strip),
  switch guards beside the side buttons, hazard stripes, Label3D stencils, side consoles outboard of the side
  modules (vent, fuse lamps, grab handle, conduit), cable looms beside the pedestal, knurled knobs with pointer
  and printed scale, hydraulic struts, ridged grips with fire button / hat switch, hub and rubber gaiter on the
  yoke, armour scales, screws, a cuff readout on the gloves; cabin-light shadows and a finer SSAO. The 2D glass
  over the control / radar / compass screens has two faint diagonal reflections, a lit top edge and a lip shadow.
  **Rules:** nothing new reaches into `VIEW` (header details stay above the rim, console details below the glare
  shield, pillar details inside the pillars' outline); `test_menu` checks that no vertex of the set lies in the
  windscreen except the pillars and the pod, and that every surface has a material. Hotspots and readouts are
  unchanged. `tests/remade_cockpit_perf.tscn` (windowed) prints the build time, the set's GPU time while it
  renders, the steady frame time (remade vs modern) and the clear share of the windscreen. Measured on planet 1
  (RX 6800 XT, 1600x900, vsync off): build 60 -> 150 ms (in the warm-up prebuild), set render 0.87 -> 1.17 ms
  GPU for its first ~45 frames, then frozen; steady frame 2.1-2.2 ms before vs 2.1-2.5 ms after (noise level),
  windscreen clear 94.0 % before and after. Before/after: `art/screenshots/remade_cockpit_detail_{before,after}_*`.
- In both cockpits the player camera uses an off-axis frustum (same focal length as the 75° view) centred on
  the windscreen. The classic cockpit centres it on the original's projection centre instead (row 57 / 59 of
  the 90-row view, focal 128 rows; see "Projection centre below the middle"). The crosshair, the interaction
  ray and shots share the aim axis through the original's sight, a little above the camera axis in every look
  (step 5; `--hud-check` prints the camera axis, the aim axis and the crosshair).
- **Cockpit buttons** (both cockpits, `Cockpit.HOTSPOT_ACTIONS`): the original's HUD is clickable in pointer mode
  (RMB, `[0x9AC]`) on the 22 `HELP.RXY` regions, hit-tested in 07A4:113B and labelled by `EMPIRE%c.HLP` (shown by the
  Ctrl+H help mode, 12CE:2899). Here the `pointer_mode` action (right click) frees the cursor in the classic and
  remade cockpits (mouse look stays the default); hovering outlines the region and shows its label with the key
  (`data/text/HELP{B,E}.txt` from the .HLP files, English `data/lang/en/HELP.txt`); a click does what the key does:
  control screen = arm/disarm the current hand (F3), armour inventory/activation = H/G, store = inventory, eject = X,
  weapons/objects = Q/Tab, radar +/−/change = zoom in/out/V, HELP = the Esc menu, rest (held), dialogue = E,
  the windscreen = back to mouse look. The remade cockpit uses its matching housings and knobs; its store/eject
  buttons are labelled E "take" / F "use" there, so they do that.
- Screenshots of each mode on planets 1/2/4 in bright and dark scenes: `cockpit/screenshots/`.

## Structure
**One app, two games** (steps 1 and 2 of `../reveng age/docs/comparison_ge_age.md` §5.7, done 2026-10-03): a shared
core plus one folder per game, a game definition per game, a game selector at start and per-game user files. GE's
behaviour is unchanged (all GE suites green after every move). Backup of the tree before the split (without
`.godot/`): `../backup_remake_pre_split/` (deleted by the user on 2026-12-13).

### Layout
```
remake/
  project.godot        autoloads Game (first: the others ask it), Palette, GameState, Controls, Music, Display;
                       main scene = scenes/game_select.tscn
  scripts/             SHARED CORE (engine, loaders, VMs, player, UI, settings, i18n, audio, save framework, art kits)
    game/              game layer: game_definition.gd (GameDefinition), game.gd (autoload Game),
                       game_select.gd (selector), user_migration.gd (UserMigration)
    model_3d.gd, world_loader.gd, world/{world_object, actor_system, event_vm, rooms}.gd   loaders and both VMs
    player.gd, view_range.gd, ai/player_shot.gd, damage_indicator.gd, fx/ (explosions, ShotFX)
    save_game.gd (framework), user_paths.gd, controls.gd, display_settings.gd, options_menu.gd, pause_menu.gd,
    keys_screen.gd, menu_focus.gd, message_log.gd, i18n.gd, game_state.gd, music.gd, speaker_fx.gd,
    screenshot.gd, shader_warmup.gd, palette.gd, model_browser.gd, cockpit/{cockpit, pixel_font}.gd
    art/               art kits, materials, FX, ground detail AND GE's per-model builders (models_*.gd, heads, animals)
  shaders/, textures/  shared
  scenes/              game_select.tscn (main scene), main.tscn (GE's game scene), model_browser, art_preview*
  tests/               harness (stall_watch, qol_checks), suites, *_shot / *_perf tools
  games/
    ge/                game.tres (GameDefinition)
      scripts/         main.gd (GE host), ge_save.gd (save payload, class GeSave), survival_stats.gd, journal.gd,
                       debug_tools.gd, ai/{combat, npc_ai, animals}.gd, dialogue/*.gd (7), hud/{hud, radar,
                       inventory_panel, field_fx, status_overlay}.gd, cockpit/{classic_cockpit, classic_pointer,
                       remade_cockpit, remade_scene, cockpit_radar}.gd, story/{intro_anim, arrival_fx}.gd
    age/               game.tres (playable), data/ (the AGE export, ../reveng age/tools/install_age_data.py),
                       scenes/age_main.tscn (3D host), scripts/{age_main, age_state, age_palette, age_player,
                       age_collision}.gd, scripts/logic/ (AGE event VM, travel), rooms/ (2D rooms), age_stub (old)
  data/, cockpit/, art/  GE content, still at its old paths (GE's data_dir / art_dir point here; see "Pinned paths")
```

### Why this layout (and not `core/` + `games/ge/data/` yet)
- **`scripts/` is the core.** `scripts/art/` (kits) and `shaders/` must stay where they are (another agent was
  editing them during the split, and ~260 `preload`/`ext_resource` references in the scripts and the 131
  generated `art/*.tscn` point at `res://scripts/art/`), so a `core/` folder would have split the core in two.
  GE-only code moved out instead.
- **GE-only code moved to `games/ge/scripts/`** (26 scripts with their `.uid` files; `ge_save.gd` split from `save_game.gd`): everything the comparison doc rates
  "GE only" or "per-game" (dialogue and talking heads, animals, combat and NPC AI, stats, HUD, radar, inventory,
  cockpits, intro/arrival, journal, debug menu, the GE host `main.gd`, the save payload). Scripts are found by
  `class_name`, so no caller changed; `res://` paths were rewritten and the `.uid` files moved with their scripts.
- **GE's data and art stay at `res://data/`, `res://cockpit/`, `res://art/`:** files that could not be edited
  during the split load them by literal path (list below). The core never names them any more: it asks the
  definition (`Game.data()`, `GameDefinition.level_world/level_logic/level_dialogue/art_scene`). Moving GE's data
  later = move the folder, change `data_dir` in `games/ge/game.tres`, fix the pinned list.
- **`main.gd` moved whole** as GE's host. The comparison doc suggests splitting a generic host out of it; that is
  left to the first AGE consumer (step 3), which will show which parts it really shares (see "Seams").
- **No abstraction without a demonstrated AGE difference:** the definition carries what AGE is known to change
  (levels, formats, opcode extension, languages, data versions, art folder, music, systems, per-game settings);
  stats, HUD, radar, combat, AI, items stay GE implementations to be written anew for AGE (the doc's risk §6:
  keep the two games' rules as separate systems, not one parameterised one).

### Core vs GE
| Shared as-is | Shared with a per-game switch (via the definition) | GE only (`games/ge/`, `data/`, `art/`) |
|---|---|---|
| UserPaths, Controls, Display, options / pause / keys menus, MenuFocus, MessageLog, Music player, Screenshot, Palette, view range, player controller, ShotFX / explosions, art kits, shaders, test harness, game layer | Model3D (model folder, art scene), WorldLoader / WorldObj, ActorSystem, EventVM (`oplen` = shared table + `event_ops_extra`), I18n (languages, data versions, folder), GameState language settings, SaveGame (paths, game / version check, payload script), music track, levels | host flow (teleport, briefing, ending, death orbit), dialogue / heads, animals / eggs / steaks, combat damage matrix, NPC AI, survival stats, HUD / radar / inventory, cockpits (classic PERFD / remade), intro, journal, debug menu, save payload, all data, per-model art |

### How a game is defined: `GameDefinition` (`scripts/game/game_definition.gd`, one `games/<id>/game.tres`)
- Identity: `id` (also the user folder and `--game=` value), `title`, `year`, `subtitle`, `order` (selector),
  `playable` / `status` (a game that isn't playable opens its stub).
- `main_scene` (GE `res://scenes/main.tscn`, AGE `games/age/scenes/age_main.tscn`), `data_dir`, `art_dir`, `music` ("" = none).
- `languages`, `default_language`, `data_versions` (language → original data letter; GE fr/en→B, de→E; AGE
  en A, fr B, it C, es D, de E). `I18n.langs()` / `data_version_for()` read them; the Esc menu lists `langs()`.
- `levels` (id → `name`, `kind` 3d/2d, `world`, `logic` with `%s` = data version (none for AGE: one file holds
  every language), optional `dialogue`); AGE's ids are the level names "M1_00".., its `start_level` the original's
  level code 300 (= M3_00, `AgeState.level_name_of`),
  `start_level`, `level_order`. GE: 1, 2, 4; order 1→4→2→4. `GameState.load_planet`, `main.gd`, `DialogueDB` use them.
- `formats` (`model_version`, `world_version`, `event_ops`, `trigger_size`, `actor_ops`, `events`) and
  `event_ops_extra` (opcode → operand bytes added to the shared table `EventVM.OPLEN`; empty for GE).
- `systems` (role → script/scene path: `host`, `save`, `hud`, `stats`, `radar`, `dialogue`, `combat`, `npc_ai`,
  `creatures`, `cockpit_remade`, `intro`, `arrival`, `journal`, `debug`); the core uses
  `system("save")` (the save payload); `test_game` checks every role loads. Role `state`: the game's state
  object, reached with `Game.state()` (created once per game, kept across scenes; GE has none, so `Game.state()`
  is the GameState autoload there; AGE: AgeState). AGE also has `host` (age_main.gd); a `rooms` role (2D level
  scene) is what `AgeMain.enter_level` hands 2D levels to.
- `classic` (F2's original look, role → path; user decision above): GE `cockpit` (classic_cockpit.gd, built by
  `Cockpit._ready` through `classic_part("cockpit")`), `models` (`scripts/art/classic_models.gd`, original models in
  the EGA palettes), `palettes` (`cockpit/palettes.json`), `ground_dots`, `sky_shader`, `pointer`, `dialogue`.
  `games/ge/scripts/main.gd` still calls `ClassicModels` / `ClassicGroundDots` directly (it is GE's host); an AGE
  host takes its own pieces from its definition. AGE's `classic`: `cockpit` (shell/age_classic_hud.gd) and `pointer` (the rooms' pointer.json); see "AGE shell".
- `game_settings` (section → keys kept per game, see below), `art_map` (`models`: name → scene overrides;
  `coverage`; `sprites`: AGE's sprite policy "billboard"), `rules` (constants; GE `tick_s` 0.07, `pickup_reach`
  100, `view_range_default` 225, checked against the host's constants).
- `art_scene(model)`: `art_map.models` override else `<art_dir><model>.tscn`. Same pipeline for every game; AGE
  gets its own `art_dir` (`games/age/art/`) because 20 AGE models reuse GE names with new geometry.

### How a game is selected (`scripts/game/game.gd`, autoload `Game`)
At start (`Game._init`) the definitions under `res://games/*/game.tres` are loaded and the game is picked:
`--game=<id>` (unknown ids warn and fall back) → `picked_by` "cli"; a `res://tests/` scene or a GE direct start
(`--world=`, `--talk=`) → "ge" ("direct"); else the last playable game chosen (`user://settings.cfg [app]
last_game`, "last"), else the first playable one ("default"). The main scene `scenes/game_select.tscn` shows the
cards for "last" / "default" (or with `--selector`) and otherwise opens `Game.def.main_scene` at once.
`Game.select(id)` switches the definition, remembers playable games as the last one, clears the model / i18n
caches, reloads GameState's per-game settings and the music track, and emits `game_changed`; `Game.start()`
opens the main scene; `Game.to_selector()` (Esc menu "Switch game", AGE stub Esc) goes back.
Screenshot: `art/screenshots/game_select.png` (`godot --path . --quit-after 900 -- --sandbox --screenshot=...`).

### User files: shared and per game
- `user://settings.cfg` (shared): display, HUD numbers / warnings, view range, audio, autosave toggle, pause on
  focus loss, `[app] last_game`, `[app] user_files` (layout version, 2). `user://controls.cfg` (shared).
- `user://<game>/settings.cfg` (`Game.settings_path()`): the definition's `game_settings`; GE: `[game] language,
  data_version`, `[display] cockpit`, `[assist] hints`.
- `user://<game>/save_NN.json`, `autosave_N.json` (`SaveGame.path` → `UserPaths.game_file`). Every save carries
  `"game"` and `"version"` (the payload's format version; GE `GeSave.VERSION` 2, oldest readable 1).
  `SaveGame.read` accepts only the current game's saves in a readable version; a save without `"game"` is a GE save.
- **Migration** (`UserMigration.run`, at start, once): `save_NN.json` / `autosave_N.json` found directly in
  `user://` move (rename, bytes unchanged) into `user://ge/`; a file whose target exists is left in place (never
  overwritten, warned); GE's per-game keys are copied from the shared `settings.cfg` into `user://ge/settings.cfg`
  (the shared file keeps them, so the pre-split backup still runs on the same files); `[app] user_files = 2`
  marks it done. A root with nothing written yet (new install, test runs) is left untouched.
  `test_game` checks all of it on a fake old-layout folder and on the run's own root.
- Test runs and `--sandbox` keep the same layout inside their private root (`user://test_runs/<scene>_<pid>/ge/...`).

### Pinned paths (literal references that must be updated if GE content moves)
- `res://scenes/main.tscn`: `scripts/art/art_preview_door.gd`, `tests/*` (test_logic, test_menu, *_shot, ground tools).
- `res://data/models/`, `res://data/worlds/`: `scripts/art/art_coverage.gd`, `art_preview_animals.gd`,
  `art_preview_world.gd`, `ground_detail.gd` (`ground_traffic_<n>.json`), `tests/ground_traffic_bake.gd`.
- `res://data/...` constants in GE scripts: `classic_pointer.gd` / `classic_dialogue.gd` (`data/classic/`),
  `intro_anim.gd` (`data/images/intro/`), `scripts/speaker_fx.gd` (GE's PC-speaker bank), `Music.TRACK`; literal
  paths in the GE suites (`test_logic`, `test_i18n`, `test_dialogue`, `test_menu`).
- `res://cockpit/`: `scripts/art/classic_models.gd` (`palettes.json`), `classic_cockpit.gd`, `pixel_font.gd`.
- `res://art/`: the art builders (`art_builder.gd` saves `res://art/<model>.tscn`), heads, animals, materials.
- Writers into `data/`: `../reveng ge/tools/*` (outputs copied by hand into `data/`, see Tooling),
  `data/images/intro/make_intro.py`, `cockpit/make_assets.py`.
- Stale comments in files that couldn't be edited: `shaders/classic_indexed.gdshader`, `shaders/intro_palette.gdshader`
  name the old script paths (now `games/ge/scripts/dialogue/classic_dialogue.gd`, `games/ge/scripts/story/intro_anim.gd`).

### Seams: core files that still name GE classes (to cut when AGE needs an alternative)
- `scripts/shader_warmup.gd`: warms GE's looks (CombatSystem models, DialogueUI, TalkingHead, animal combos).
  AGE has its own (`AgeArtWarmup`, started by `AgeGameplay._warm_up`; README "AGE leftovers"), so this stays GE's.
- `scripts/game_state.gd` (autoload): beside the language it holds GE's state (items with holders and hands,
  NPC table, carry-over, `planet4_visits`, damage matrix); `EventVM`, `WorldLoader` and `Player` use it. AGE's
  state is its own object, `AgeState` (`Game.state()`, see "AGE foundation"); `WorldLoader` skips GE's item binding
  for AGE worlds. The shared `EventVM`'s ops still call GameState (items, NPCs): the AGE VM (`games/age/scripts/
  logic/`) routes them to AgeState.
- `pause_menu.gd` (Journal, DebugTools), `options_menu.gd` / `menu_focus.gd` / `damage_indicator.gd` (Hud),
  `player.gd` (SurvivalStats), `cockpit/cockpit.gd` (its `classic` / `remade` vars are typed ClassicCockpit /
  RemadeCockpit and it builds RemadeCockpit itself; the classic one already comes from `GameDefinition.classic`:
  give AGE's classic cockpit a shared base class, or loosen those types, when it is written).
- The classic look (F2) in the GE host: `ClassicModels` (EGA palettes from `cockpit/palettes.json`, keyed by GE
  planet), `ClassicGroundDots`, `EnvironmentArt.classic_environment`, the classic sky; all GE pieces listed in
  `games/ge/game.tres` `classic`. AGE needs its own (VGA CLT palettes with the day/night blend, sprites, 2D screens).
- `i18n.gd`: the English overlay over data B, keyed by planet, is GE's; AGE has five native data languages (no
  overlay). The remake's own UI strings (`data/lang/en/strings.json` "ui", `data/lang/ui.json`) are shared UI
  text living in GE's data folder; move them to a core folder (and add it / es) when AGE needs them.
- `Model3D`: one cache by model name, cleared on a game switch; `.3D` v5 (VGA colours, gradient faces, LOD,
  sprite models) has its own branches (version >= 5); `Model3D.vga_palette` / `vga_material` are statics the AGE
  host sets per level.
- `Player` (GE controller with SurvivalStats) is not used by AGE: `AgePlayer` (hover, AGE speeds, road grid).
  `PauseMenu` shows GE's objective and title, so the AGE host has its own small Esc menu for now.

### What step 3 (AGE) starts from
Status 2026-10-03: items 1, 2 (models, worlds, triggers, sprites, palettes), 3 (the 3D host, free walk) and 4
(`test_age_load`, `test_age_rooms`) are done; see "AGE foundation" for what is left.
1. Data: `../reveng age/tools/*` export into `games/age/data/` (same JSON schema as GE where the concept is shared,
   with `format` / `game` fields); fill `levels`, `start_level`, `level_order`, `event_ops_extra` (0x27..0x4A
   operand sizes) and `systems` in `games/age/game.tres`; set `playable = true` and `main_scene` when a scene runs.
2. Loaders: switch on `Game.def.formats` (`.3D` v5, `.3DW` v15, 10-byte triggers, sprite billboards, CLT palettes).
3. A host scene for AGE (`games/age/scenes/`), reusing WorldLoader, ActorSystem, EventVM, Player, ShotFX, the
   menus and SaveGame (an AGE payload script with VERSION / OLDEST_VERSION / level_of / capture / apply).
4. Tests: `test_age_*` suites started with `-- --game=age` (or calling `Game.select("age")`), an art coverage
   check per game, the `*_shot` tools taking `--game`.

| Path | What |
|---|---|
| `data/models/*.3D` | GE original models (`_data_stl_order.txt` = STL order) |
| `data/worlds/MONDE{n}.json`, `MONDE{n}{B,E}_entities.json` | GE exported level geometry and logic |
| `data/dialogue/`, `data/text/`, `data/sounds/`, `data/images/` | GE dialogue tables, story texts, sound effects, screens |
| `data/lang/` | translations (`ui.json`, `en/`) |
| `games/ge/scripts/main.gd` | GE host: wires world, VMs, player, HUD; interaction, combat, teleport, FX looks, ending |
| `games/ge/scripts/ge_save.gd`, `scripts/save_game.gd` | GE save payload, shared save framework |
| `scripts/game/` | game layer: definitions, `Game` autoload, selector, user file migration |
| `scripts/world_loader.gd`, `scripts/world/world_object.gd` | world build, object state in original space |
| `scripts/world/actor_system.gd`, `event_vm.gd`, `rooms.gd` | .3DW actor VM, .DAT event VM, rooms |
| `games/ge/scripts/ai/combat.gd`, `npc_ai.gd`, `animals.gd` | combat, NPC AI, animals |
| `scripts/game_state.gd` (autoload) | language; GE items, NPCs, hands, carry-over, engine texts |
| `games/ge/scripts/survival_stats.gd`, `scripts/player.gd`, `games/ge/scripts/hud/hud.gd` | stats, player, HUD |
| `games/ge/scripts/dialogue/*.gd` | dialogue |
| `games/ge/scripts/debug_tools.gd` | the original's debug menu |
| `scripts/fx/` | remake-look effects: mine / grenade explosions (ExplosionFX, ExplosionPool), weapon shot looks (ShotFX) |
| `shaders/` | surface, creature, foliage, FX outline/tint, cockpit shaders |
| `art/` | GE realistic replacements: `art/<model>.tscn` replaces the blockout for `<MODEL>.3D` everywhere |
| `../reveng ge/tools/` | exporters: `world3dw.py`, `monde_dat.py`, `dialogue.py`, `cmp2png.py`, C# tools |

### AGE foundation: data, loaders, state, 3D host (2026-10-03)
- **Data** (`games/age/data/`): the export of `../reveng age/export/` (models, worlds, levels, palettes, sprites,
  dialogue, rooms, images, fonts, docs_computer, sounds, text; not video / music / previews), copied by
  `python "../reveng age/tools/install_age_data.py"` (also `export_age.py install`; never part of the default
  export run). It overwrites, never deletes (other tools write derived data next to it, e.g. `data/rooms/scene/`).
  Then `godot --headless --path . --import`.
- **Loader switches (shared core, GE unchanged):**
  - `Model3D` (`version >= 5`): VGA colour index or vertical gradient (ramp `colour & 0xF0`, mode = flag high
    nibble: row/2 or row/4 top-down, reversed, ping-pong), 8-byte groups with distance cut-offs, LOD (`lod()` =
    [w6 switch depth, w8 low group]; `build_mesh_v5("near" | "low" | "all")`), sprite models (`is_sprite()`,
    `sprite` = 8 slots {max depth, frame}, radius, draw limit, sheet). The v5 mesh carries the colour index in UV.x,
    the gradient position in UV.y and the mode in UV2.x, so the palette shaders (`shaders/age_palette*.gdshader`)
    read the live palette: a day / night change only rewrites a 256 x 1 texture. Gradient faces: every vertex
    also carries its face's (up to 4) corners in CUSTOM0..2, so the classic shader (`age_palette_flat.gdshader`)
    bands the ramp per original screen row from the face's first drawn row as the original (see "AGE DOSBox
    check step 3"); the remake look's lit shader spreads it over the face's own height. An AGE art scene's baked
    root hull without the corners is swapped for the current build in `instantiate` (`_gradient_hull`, one mesh
    per model, so all v5 meshes share one vertex format for AgeArtWarmup). `instantiate` returns a
    `SpriteBillboard` for a sprite model.
  - `SpriteBillboard` (`scripts/world/sprite_billboard.gd`): the export's per-slot frames (`sprites/<MODEL>/`,
    colour 0 transparent). Classic look: the first slot whose max depth is beyond the view depth, at a fixed screen
    size (world size = pixels x depth / focal, .3DW w3C), nearest filtering, nothing past the last slot or the draw
    limit (2B22:06E1). Remake look: the sharpest frame at one world size (median of the slots' pixels x depth /
    focal), filtered, always drawn: a placeholder until the sprite's remake art.
  - `WorldLoader` (`age` = .3DW version >= 15): player start = first object with id 1 (VEHIC01, hidden;
    `AGE_PLAYER_ID`); solid at load 99 < id < `rules.solid_id_max` (600 for AGE, 0600:1B1B; GE keeps 800), mode 2
    as GE; item placeholders (id >= 800, NULOS) draw their catalogue model (`item_model`); GE's item binding /
    carry-over skipped. `GameDefinition.level_logic` accepts a path without `%s`.
  - 10-byte triggers: the level JSON keeps GE's field names (`key`, `event_code`, `param`, `script_offset`) plus
    `w2` / `w4`; `AgeState.read_level` returns the data with `messages` as the current language's list, so the
    shared `EventVM.setup` reads it as GE's (checked).
- **State: `AgeState`** (`games/age/scripts/age_state.gd`, `systems.state`, `Game.state()`): one object per run,
  kept across level scenes. Current level (`level`, `level_code()`, `level_data`, `load_level(name)`,
  `read_level`), strings (`message(i)`, `global_message(i)`, `relocalize()`), the global item table from ALL.json
  (96 items: `items`, `item(i)`, `item_name`, `player_items()`, `items_in_level(code)`, `item_for_object(obj)`,
  `put_item` / `take_item` (ITEM_PUT / TAKE), `npc_holds`, `stash_items` / `unstash`), global variables 1..100
  (`get_var`, `set_var` (bytes), `inc_var`), the clock (`clock`, `night_weight()` / `night_weight_of(t)`,
  `set_clock`, `tick_clock(delta)`: 1.44 s per step, new game 90), re-entry code, sky / ground flash, view mode,
  global timers, the per-level cache (`cache_level(name, snapshot)`, `cached`, `has_cache`: one snapshot per
  level visited; the original keeps one level in SAVED.GAM; the snapshot's content belongs to its writer),
  `goto_level(name, cache_current)` (signal `travel_requested`), `new_game()`, `to_dict()` / `from_dict()`.
  Signals `var_changed`, `item_changed`, `level_loaded`, `travel_requested`, `clock_changed`.
- **Palettes: `AgePalette`** (`games/age/scripts/age_palette.gd`): entries 0..15 from EMPIRE.EXE's planet table
  (`PLANET_BASE16`, 4..14 dimmed at night; see "AGE DOSBox check step 2"), the rest the level's JOUR_<p> CLT with 0xE0..0xFF blended
  toward NUIT_<p> by the night weight and the 0x70 ramp (daynight.json), script overrides (`set_entry`), the sky
  (0xE0..0xEF) and ground (0xF0..0xFF) ramps, the lit / flat palette materials.
- **3D host: `AgeMain`** (`games/age/scripts/age_main.gd`, `games/age/scenes/age_main.tscn`, the definition's
  main scene): `build(level)` loads the logic (AgeState), the palette, the world (WorldLoader), binds the
  behaviour actors (ActorSystem) and sets up the event VM with the level data, both **inert** unless `--scripts`
  (the AGE VM / actor ops come from `games/age/scripts/logic/`), builds the road grid and the segment repeaters,
  and puts the player at the id-1 object. Host interface for the VM: `world` / `loader`, `actors`, `vm`, `state`,
  `palette`, `player`, `collision`, `player_obj()` (the id-1 object, kept on the eye point every frame),
  `show_message`, `ask_yes_no`, `play_sound`, `is_drawn`, `apply_fx`, `goto_level(name, cache)`. Level routing:
  `AgeMain.enter_level(name)` (static) opens 3D levels in this host (`AgeMain.pending_level`) and 2D ones in
  `systems.rooms` when that role exists, else the city (the arrival M3_00 leads there). `manual = true` lets tests
  call `build` themselves. Placeholders for now: a level title, a message line, a three-button Esc menu.
- **The player: `AgePlayer`** (`games/age/scripts/age_player.gd`; README "AGE's player is in a FORMEC"): camera at
  the id-1 object's origin, 15 units above the ground (`rules.eye_units`; M2_00 starts on the tower at 88, M2_09
  at 80), height fixed (hover; no gravity), forward / back 12 units per tick, sideways 4, arrow-key turn 6 degrees
  per tick (`rules.max_speed_units` / `strafe_units` / `turn_deg`), on the shared controls (WASD / sticks / mouse
  look as GE; B = outside view, the original's F3); the capsule slides along solid objects as in GE.
- **Collision (`AgeCollision`):** objects as GE (trimesh, mode 2 ground edges at load). The road grid
  (0600:1406..17F4): when the level's params word +0x2C is set (M1_00, M1_01, M2_00, M4_01) everything is solid
  except the **bounding rectangles** of the .3DW ground polygons grown by params +0x2E (a signed margin): the
  original clears each polygon's whole bbox, it does not scan-convert the polygon. It clears whole 8-unit cells,
  min / 8 .. max / 8 inclusive (truncated toward zero, 0000:27C5), and the player's cell is its position >> 11 of
  the x256 fixed point (0600:0B12..0BCA): `AgeCollision.cells` / `cell()` (fixed 2026-10-04: the unit rectangles
  left a 6-unit wall where two roads meet in adjacent cells, e.g. at every PONT00 deck end, tag-10 road to 3123,
  tag-3 road from 3129, cells 390 / 391). M4_00 (+0x2C = 0) has no grid
  walls. Tested per axis like the original (0600:0720), so the FORMEC slides along road edges.
- **Segments are not walls:** 1DEE:1E43 places the pooled copies of the level's segment-repeater objects (section
  3 of the level DAT: M1_00 the GROPOTO plants, M2_00 GROPOTO2, every 100 / 150 units) along the .3DW segments near
  the player (format_level_dat.md §4.3; format_3d.md's "probably wall collision" was a guess). The host draws every
  copy at once (`build_repeaters`, everything is drawn as in GE): 788 in M1_00, 431 in M2_00.
- **Looks (F2, saved per game in `[display] cockpit`):** classic = the original graphics: models flat and unlit in
  the level palette (`age_palette_flat.gdshader`), the LOD switch (near mesh to depth w6, the low group beyond;
  Godot visibility ranges, camera distance for view depth), sprites at their distance frames, the sky / ground ramps
  (`shaders/age_classic_sky.gdshader`, 0xE0.. from the top of the view and 0xF0.. from the horizon, one entry per two
  of 90 rows: assumed to be GE's band filler), no ground plane, no fog. Remake = lit palette models and the AGE
  art pass's ground / roads / sky / horizon / day-night light (`AgeEnvArt`, `games/age/scripts/art/age_env_art.gd`,
  art/README.md "AGE rooms, ground and sky": GE's GroundDetail, alien sky and horizon with per-level presets, the sky
  colours from the live palette ramps, sun by day / moon by night; hooks: `AgeMain.env_art`, attached at the end of
  `build`, `set_classic` from `set_classic_look`, `update` from `_update_sky`). Morphs (op 28 / 0x1D: EXPLOS01 ->
  02, FLYMEC01 -> 02, GRILLE, PASSVERT, PONT00...) draw the same way: `WorldObj.set_morph_frame` gives the blend
  of a v5 source its version, header, face flags and groups, so it is built as a v5 mesh (palette index in UV)
  under the host's palette material; a GE (v3) blend is untouched (fix 2026-10-04: the blend was built as a v3
  mesh, no UV, so the palette shader drew it in index 0, black; `art/screenshots/age_classic_morph_{before,
  after}_{explos01,flymec01}_mid.png`, check in `test_age_load`). The classic LOD child "LowDetail"
  (`_apply_lod`, built once from the static model) does not follow a morph, and needs not: no morph has an LOD
  switch. Every op-28 pair of every world (GRILLE01/02, EXPLOS01/02, PORTAIL1/2, PASSVERT/PASSVE01, PORCEL01/02,
  TUNNEL/TUNNEL1, FLYMEC01/02, DERRIK/DERRIK2) and every object running one has header w6 = 0 (w8 = 0), so
  `lod()` = [0, -1] and no LowDetail is made (checked 2026-10-04; revisit if a morph model with w6 != 0 appears).
  Classic look since the DOSBox check step 2: the original's 20-copy repeater pool and view-range culling (see that
  section). Not yet: the group distance cut-offs, the per-model draw limit (header word 7, detail toggle off).
- **Check:** `tests/test_age_load.tscn -- --game=age` (in `run_tests.sh`). Screenshots
  `art/screenshots/age_level_<level>_{remake,classic}.png` for M1_00, M1_01, M2_00, M4_00, M4_01, M2_09
  (`godot --path . res://games/age/scenes/age_main.tscn --quit-after 900 -- --game=age --world=<level> --sandbox
  --hud=modern|classic --at=x,z --look=yaw,pitch --screenshot=<png>`).
- **Next AGE steps:** wire the AGE event VM / actor ops / travel (`games/age/scripts/logic/`) into `AgeMain`
  (world start 99 / 98, re-entry codes, EXTERN 4/5 through `enter_level` and `AgeState.cache_level`); the M3_00 3D
  band and `systems.rooms`; stats, selector inventory, combat (stasis screen, hit-scan + ShotFX), Beings /
  creatures (sprites), the SAY queue and HUD; AGE's cockpit for F2 (2OM) and its classic pointer; sounds (the
  host's `play_sound` is silent); an AGE save payload on `AgeState.to_dict()`; sequences / keyframes (op 0x2B);
  the docs computer; the remake art of every model and sprite (`games/age/art/`).

### AGE 2D rooms (`games/age/rooms/`, 2026-10-03)
The 2D levels of AGE (EMPIRE.EXE segment 0357): M3_00 (arrival, no backdrop: the level's 3D world fills the
band), M6_00 bar, M6_01 Tekno district, M6_02 palace, M6_03 interrogation, M6_04 church, M5_00 ship, M2_01
ending, M9_00 death / epitaph. One scene, `games/age/rooms/age_room.tscn` (class `AgeRoom`, a full-window
Control), for both looks.
- **Data:** `games/age/rooms/make_room_data.py` (reproducible; run after re-exporting `reveng age`) writes
  `games/age/data/rooms/scene/` (a subfolder: `games/age/data/rooms/` itself is the foundation's plain copy of
  `export/rooms/`): `room_scenes.json` (per level: view height, the CLT as 6-bit entries, viewport, hotspots,
  ANI sheets / layers with their frame rate, the action / label triggers and the level script as
  `[pc, op, mnemonic, args]` without text), `<NAME>.idx` (raw 320x200 colour indices of backdrops and ANI sheets)
  and `pointer.json` (the original pointer). It asserts that every hotspot's trigger list is the level's action
  triggers with key −(1000 + i) and that the export's piece positions are the ANI's posX/Y + dx/dy.
  Loader: `AgeRoomData` (`room_data.gd`).
- **Screen layout (0357:08C4..0F9A):** the room is a 320 × view_height surface ([0x28CC], the level header's first
  byte: 140..142 for the M6 rooms and M5_00, 150 M3_00, 175 M2_01, 200 M9_00) holding the backdrop's rows
  0..view_height−1 with the layers drawn over it; on screen it sits at row 100 − view_height / 2 (the mouse limits
  set at 0357:0D67 and the click test's `y − (100 − h/2)`, 0357:1091). No HUD is drawn in a 2D level as far as
  traced; the rows outside the band are black (the 2D message box at the top belongs to the message system).
- **Animation (`room_anims.gd`, sequencer 0357:06D4):** a 16-byte record per ANI layer; nothing runs until the
  script starts it (ANIM_START seq flags link: flag 1 loop, 2 start layer `link` at the end, 4 draw while stopped,
  8 CALL label `link` at the end; ANIM_SET / STOP / RESUME). Period = 1000 / fps ms, fps = ANI layer word +0x1A
  (traced this session at 0357:0B1E; 10 for nearly every layer, 9 / 11 for two; the export leaves it out, the
  data script reads it from the extracted ANI). Pieces at (posX + dx, posY + dy) (04B4:0007; posY is stored +31
  at load and the draw subtracts 31), colour 0 transparent on transparent layers. Remake choice: steps exactly
  every period; the original steps at the first room-loop pass after it and restarts its timer there, so its
  real rate depended on the PC.
- **Clicks:** the first enabled hotspot in index order whose inclusive rect holds the pointer (0357:10A7), event
  action(−(1000 + i), click action); the click action is [0x254A], 99 at load, set by SET_CLICK_ACTION to
  var + 50 (M6_00's triggers answer 50 + the story variable). Right button: action(−999, 0x46). Entry:
  action(−999, 0x63) (high detail; 0x62 is not offered). HOTSPOT i 0/1 disables / enables (the original negates
  the right edge). 3D objects in the band (picked after the hotspots, 0357:111B) are the host's.
- **VM interface:** `vm` = the AGE event VM; a click calls `vm.fire_action(key, action)` when it has it, else
  `vm.run_trigger(level, trigger_index)` for each trigger `AgeRoomData.click_triggers(i, action)` selects (key
  match, param = code or 0). The VM drives the room with `anim_start / anim_set / anim_stop / anim_resume`,
  `set_hotspot(i, on)`, `set_click_action(code)` and gets `anim_label_called(link)` (flag 8). Signals:
  `hotspot_activated(index, key, action, triggers)`, `world_action(action, triggers)`, `room_loaded(level)`,
  `look_changed(classic)`. Host helpers: `load_room(level)`, `enter()`, `set_classic(on)` / `set_look(name)`
  with `handle_f2 = false` when a host cockpit owns F2, `needs_3d_band()` / `band_rect()` (where to draw the 3D
  world for M3_00; `show_band_placeholder = false` then). Until the VM exists the room runs a stand-in,
  `AgeRoomPreviewVM` (`room_preview_vm.gd`): it follows a trigger's instructions (IF_VAR / SKIP / CALL /
  CALL_VAR / END) and acts only on the animation, hotspot and click-action ops, with a local copy of the globals
  (seeded from `Game.state()`), so the room can be viewed and tested alone. Not used when `vm` is set.
- **Original look (F2, `[display] cockpit` = classic, shared with the cockpit setting):** EMPIRE.EXE's 320x200
  screen on a colour-index buffer in the room's CLT (`room_classic.gdshader`, 256 colours, sharp bilinear as GE's
  classic screens), filling the window with square pixels, centred. The original pointer is drawn into the buffer:
  13 8x8 frames cut from `2OM` with the 2OM.RXY rects listed at DS:048E (10C3:06A2); in a 2D room only frame 0
  ([0x246e], set at 0357:0901) as ONE still sprite (no cycle, no held-button frame: see "Mouse" below), hot spot
  (4, 4), confined to the band and clipped to it (the OS pointer is hidden over the screen and warped back, as
  GE's classic dialogue).
- **Remake look:** the room surface alone, letterboxed, upscaled with Scale4x decided on the colour indices
  (EPX twice; no new colours) and sharp-bilinear blended (`room_remake.gdshader`), a light vignette; the hotspot
  under the system pointer (pointing-hand cursor) or with the keyboard / pad focus is outlined. **Remade-art
  hook:** `games/age/art/rooms/<level>.png` (or .webp / .jpg / .tres), when present, replaces the backdrop pixels
  (`AgeRoom.remade_backdrop_path`), and `games/age/art/rooms/sheets/<SHEET>.png` (RGBA at the same scale) draws
  the animation layers: each composition hands the visible pieces (draw order, up to 48, two sheets) to
  `room_remake.gdshader` as rects, which samples them over the remade backdrop (no CPU image work; `mask` still
  marks every animation pixel, the shader's own mask only pieces without a remade sheet, which stay original).
  All 8 rooms have them (AGE art pass, `games/age/rooms/make_room_art.py`; art/README.md "AGE rooms, ground and sky").
- **Mouse (user request / bug 2026-10-13: "mouse should work in the bar like the original", "there was no
  pointer"; asm 0357:08C4..14EA, 0AD9:0AD7, 0BC7; check `tests/test_age_room_mouse.tscn`).** Differences found
  and how they were fixed:
  1. *No pointer at all:* the 3D levels' mouse look captures the mouse (AgePlayer, PauseMenu.close, the docs
     computer's close) and nothing released it in a 2D room, so the remake looks had no cursor and F2 a pointer
     stuck in the middle. Now the shown room owns the mouse mode every frame while the tree runs
     (`AgeRoom.wanted_mouse_mode`: hidden over the classic screen, where the original sprite is drawn, visible
     elsewhere and in the remake looks); paused menus, the message log and the yes / no question keep theirs.
     Every route in (a door from 3D, the arrival after the intro, a load, a prebuilt host, F2) goes through it.
     `Display.wanted_mouse` records the last mode asked for (tests; headless keeps the real mode visible).
  2. *VIEW_MODE ([0x2832]) gates the pointer and the click test:* the room loader clears it (0357:0CCC) before the
     entry action, and while it is 0 the loop draws no pointer and tests no click or right button (0357:0FD0,
     12D9). The rooms' scripts set 1 in their entry triggers and 0 during scripted sequences (M6_01, M6_02, M6_04's
     ~12 s opening, M2_01; M5_00 and M9_00 never set it: no pointer there). The remake ignored it. Now
     `AgeRoom.pointer_on` follows the runtime's `view_mode_changed` (AgeRoomHost; the state's view mode is cleared
     at the room's load); off = no sprite, no click, right button or keyboard / pad click; the remake looks keep
     the OS cursor (arrow, no hover) as a remake aid. A room run on its own keeps it on.
  3. *The F2 pointer animated:* 0AD9:0AD7 runs the pointer's 12-frame cycle and the button frame (0AD9:075A)
     only outside 2D mode ([0x18E2]); a room shows frame 0 still. Fixed (no cycle, no frame 8).
  4. *The F2 pointer was drawn over the whole screen:* the room draws it into the 320 x view_height surface
     (0357:12E3..139A), so it is clipped to the band. Fixed.
  5. *Buttons:* the loop tests the button word exactly (0357:1081..11F2): left = 1 with the latch clear clicks once
     per press; right = 2 fires A(-999, 0x46); both down = nothing, and releasing the right while the left is
     held clicks then (the latch clears whenever the buttons are not exactly "left"). The remake clicked on every
     press of either button. Fixed (`_buttons_changed`). Kept: the original repeats the right button's action
     every pass while held; the only room with a right-button trigger (M6_02) leaves the room on it.
  Already as the original (checked): the hit test (first enabled hotspot in index order, inclusive rect, the
  pointer's hot spot, y − (100 − h/2)); the pointer starts at (160, 100) confined to the band (0357:0D8E /
  0D9E); a click on empty space does nothing visible (0FA4:0CC0 names nothing in 2D without the debug info mode);
  no pointer change over hotspots (the remake looks' outline / pointing hand stay as a remake aid); the message
  line after a click is the script's (MSG); clicks are not blocked by messages, animations or AFTER timers, only
  by VIEW_MODE 0; keys do nothing in the original's rooms (the remake's keyboard / pad focus stays an addition).
  Screenshots `art/screenshots/age_bar_mouse_{classic,remade}.png` (the pointer / focus on Manuelle, hotspot 1;
  the OS cursor itself is not in a capture).
- **Controls (GE conventions):** mouse as the original; arrows / D-pad / left stick move the focus to the nearest
  hotspot that way, Tab / Shift+Tab cycle, Enter / E / pad A click it (original look: the pointer moves onto a
  pixel of it that no earlier hotspot covers, then clicks there), pad B = right button, F2 look, Esc left to the
  host. Run alone: `godot --path . res://games/age/rooms/age_room.tscn -- --game=age --room=M6_00 [--hud=classic]
  [--focus=N|first]`; PgUp / PgDn change room, Esc goes to the game selector.
- **Check:** `tests/test_age_rooms.tscn -- --game=age` and `tests/test_age_room_mouse.tscn` (in `run_tests.sh`, which passes `-- --game=age` to every
  `test_age_*` suite). Screenshots: `games/age/rooms/make_room_shots.py` writes
  `art/screenshots/age_room_<level>_{remake,classic}.png` (entry script run by the stand-in with all globals 0;
  the remake shot focuses the first hotspot) and the contact sheet `art/screenshots/age_rooms_sheet.png`.
- **DOSBox check (2026-10-04; `../reveng age/docs/player_travel_story.md` §5, side-by-sides
  `art/screenshots/dosbox_age_rooms_sbs.png`, `dosbox_age_arrival_M3_00_sbs.png`):** nothing but the message box is
  drawn outside the band (no HUD strips); the box is rows 0..15, one row at y 0..7 and a second at y 8..15,
  centred, in the font's colour 1 (red), for 3 s + 3 s in 2D (the bar's entry MSG ~6 s). Fixed then: the box was
  white at y 4 / 14; each speaker mark is ONE face glyph (the remake drew two), wrapped around each row of a
  two-row line; the monologue keeps its row break (`AgeMonologue._line_text` joins DAG rows with the backslash; the
  long-line +2 s rule counts the raw text, `raw_length`); M5_00's MSG "Ã" is the 0xC7 face. The room scripts
  M6_00..M6_04 / M5_00 play no sound (no SOUND op); a wave capture of the arrival is silent. Bar, ship, palace and
  church entries match the original pixel for pixel apart from the animation phase.
- **Open:** the frame timing above (only the period is known); the room
  sequences (M5_00's ship, M3_00's flight) step once per room-loop pass in the original, so their real length
  depended on the PC (the remake keeps the 70 ms tick: see "AGE scripts and travel").

### AGE scripts and travel (`games/age/scripts/logic/`, 2026-10-03)
The level scripts of AGE on the shared VMs, the monologue queue, the day / night clock and level travel. Sources:
`../reveng age/docs/opcodes_age.md`, `format_level_dat.md` §5..8, `player_travel_story.md`, `dialogue_age.md`,
and the asm read for this work (addresses below).
- **Event VM: `AgeEventVM`** (extends the shared `EventVM`). The only change to the shared VM is a per-game opcode
  table: `EventVM.game_ops` (opcode -> Callable, tried before the shared `match`; empty for GE, whose ops run
  exactly as before). AGE registers the 41 ops it handles itself: the new 0x27..0x4A and the shared ops whose
  meaning changed (02 MSG 0 clears, 03 SOUND 4 bytes with the source from op 0x38, 06, 07 / 0E through the AGE
  dispatchers, 14 EXTERN, 16 / 17 global items, 18 / 19 MOVE (object 1 moves the player), 23 SET_VAR keeps bit 7,
  24 IF_VAR x > 0 = global variable). The rest (04 05 08..0C 11 12 13 1C..22 25 26) run on the shared table.
  Operand lengths: `AgeEventVM.AGE_OPLEN` (= the exe's skip table cs:2AAE for every implemented op; the definition's
  `event_ops_extra` holds 0x27..0x4A).
  - **Dispatch (1631:2BDA..390C):** 10-byte triggers {key, w2, w4, event, param, offset}; key matching 2D57 (0 any,
    sign mix converts the index to its id, folding 31..99 -> 88, 800..809 -> 800, 2..30 -> 999; keys <= -1000 = 2D
    hotspots never convert). **Action and hit run only the FIRST matching trigger** (per object for a positive key),
    unlike GE; param is s8 (255 = -1 never matches a code). Zone contact filters the mover with w4. ES (sequence end,
    key = sequence id) / EP (behaviour op 0x17 d >= 100) run the first trigger with that key.
  - **Timers:** the RTC clock [0x268E] is in ms; 1631:32B2 (AFTER, EV, AT) runs once per 1000 ms (14D0:0946), so
    AFTER n = n seconds, EV / AT w2 = seconds; AFTER2 t = t x 100 ms (26CC). A label already pending is not queued
    again; > 10 = the original's fatal error (dropped with a warning). EV: while its object (index) is present and
    within the view range of the player on x and z (key 0: always), w4 counts up and at w2 the script runs once
    (event byte -> 0x2A); AT counts down and reloads (key 0 only with SET_GLOBAL_TIMERS != 0). FX bit 0 showing an
    object restarts its EV (0) / AT (w2) counters (313F).
  - **Now fully read (were partial):** PALETTE's 5th operand byte is never read (1EF4 skips it); ACTOR_ATTACH obj, v:
    obj is an object INDEX (compared with the actor's +0x10), v = the index of the object the actor carries (+0x5E,
    0 -> -1); v = 1 is the player's FORMEC ([0x1B1] riding); detaching a carried player ends the ride (07B9:269B);
    the carrier's motion moves AND turns the rider's matrix (2ED1:1A81 spin, ops 05 / 06): the player's heading
    follows its object while riding (`AgeMainScripts._ride_follow`; drawn between the tick headings in the remake
    looks with AgeTickLerp's alpha, per tick in F2) and is kept at the release (deferred after the tick, before the
    host reads the player back into the object). The player may still turn while carried (07B9:0B88 turns the id-1
    matrix before the riding test at 0BA4, which skips only the movement): the turn is folded into the object at
    each tick start (`AgeLevelRuntime.tick_started`), so a later absolute set (op 06) overrides it as in the
    original. Centrifuges (CENTRIF, 2026-10-08): M1_00 obj#71 (zone 106, 3 degrees per tick, release rotate_rel +90),
    M2_00 obj#62 (zone 104) and obj#50 (zone 108; its own hit trigger T114 only toggles its var, the ramps' hits
    CALL label 2), 6 degrees per tick, release absolute 90 (exactly: the rider ends at +90 / 90 plus TWO ticks
    of spin, +6 / +12 degrees, as the original: 2ED1:093F runs one op a tick (0D54 clears the continue flag
    [bp-0x4D], nothing sets it), the motion 1A81.. runs after the op in the same tick and turns the carried object
    while +0x5E is set (1E81, not gated by [0x1B1]), so rotate + spin, event 5 + spin, clear +0x5E, stop; the
    remake's actor emulation already did this, `test_age_zones` now checks the exact heading, 2026-10-11); the four
    CLIPONT ramps sweep past the crosshair
    (`test_age_zones` rides all three);
    AFTER2 units (above); EXTERN 8 changes the mode at once when the NPC's CURRENT mode is 0, else when the dialogue
    queue runs empty (an older pending change is applied first); EXTERN 4 AND 5 are both ignored while dead.
    VIEW_MODE: 0 switches the view off (0BE3:057C), a change to 1 switches it on (05CD) except 2 -> 1; 2 only records
    the mode. Still open: what 0BE3:057C / 05CD redraw (07B9:269B: the compass heading, below).
  - FX: AGE keeps FX flags for 4 objects (slots LRU, 09DB..0B25): a 5th evicts the oldest (its flags drop; with bit
    10 / 11 it is hidden); bit 0 (presence) uses no slot; 12345 = the player. The decay rule is GE's.
  - EXTERN table (cs:3D15): 1 NPC fire period, 2 sway, 3 end of game, 4 / 5 travel (stops the script), 6 gvar[a+1],
    7 NPC mode, 8 deferred mode, 9 clock, 10 freeze, 11 reload the sprite sheet (signal), 12 hide dead NPCs.
- **Behaviour VM: `AgeActorSystem`** (extends `ActorSystem`; table cs:2090, 38 ops, read at 2ED1:093F..208F):
  no acceleration and no box tests; an actor's moved object is synced to its node every tick (fix 2026-10-04: it
  never was, so behaviour-script motion such as the PONT01 bridge lifts was not drawn); 0x08 / 0x12 no-ops; an actor runs only while its object is within the level's
  view range of the camera on x and z (unless op 0x2C a, d made the actors of object index d always active; the
  model radius the original adds is not used); ops 0x25 / 0x26 and ACTOR_ATTACH make an actor CARRY an object (moves,
  rotations, velocity and spin applied to it too); 0x17 d: d >= 100 -> EP trigger, 1 / 4 / 5 ride on / off, 2 / 3
  solid on (a player inside is crushed: survival -300) / off, 6 / 7 camera flags (host); 0x18 d skips the next op
  unless sequence d plays; **0x2B a,b,-,d = sprite frame animation** (frame a, one step per tick toward b; d = 1 stops
  there, else ping-pong; the frame belongs to the model); **0x2D a,b,c,d = keyframe sequence a** (.3DW
  `sequences` / `keyframes`) on object b (0 self, > 0 index, < 0 the camera, -2 a cut-scene camera starting at the
  player's view, the FORMEC shown meanwhile), relative to object c (base; -1 self) plus object d (offset; -1 = base
  re-read from self each step): the first key snaps, each next key is reached in its w1E steps (linear position and
  matrix, 2ED1:0406); at the end the ES trigger with the sequence id runs and a cut-scene camera returns to the
  player. 0x28 = "Bad Seq" (warning). Everything else is GE's op.
- **`AgeLevelRuntime`** (one level's script layer, headless-capable): `setup(level, state, world = null)` (null =
  an `AgeScriptWorld`, the .3DW objects / zones without nodes), `start(snapshot = {})`, `step()` (one 70 ms tick:
  actors and sequences, FX decay, timers, message line, clock, death), and the entry points the hosts and rooms
  use: `run_trigger(level, index)`, `hotspot_click(i)`, `object_action(obj, code)` (use, item kind, talk 0x4D),
  `world_action(code)`, `zone_enter / zone_leave / zone_contact`, `hit`, `item_event`, `anim_finished(seq)`
  (headless 2D only), `talk()` (Communication key: next monologue line). Presentation by signals:
  `message_line(text, speaker)`, `sound_requested(snd, count, rate, music_fx)` (`sound_entry(n)` resolves the
  file), `sound_bank`, `anim_requested(op, seq, flags, link)`, `hotspot_changed`, `click_action_changed`,
  `picture_requested(name, y, h)` (PICTURE: sprite-sheet band swaps), `sheet_reload`, `view_mode_changed`,
  `palette_changed(idx, r, g, b)` (6-bit values), `daylight_changed(blend)` (`night_blend()` = clock night weight /
  32: 17..163 day, 164..196 dusk, 197..343 night, 344..16 dawn; new game 90), `level_requested(level, cache)`,
  `frozen_changed`, `riding_changed`, `object_moved`, `fx_changed`, `sprite_frame_changed`, `camera_changed`,
  `player_died`, `game_ended`. NPC table: `npcs` (the level's 38-byte records as dicts). Player stats: the
  seven stat words through `AgeScriptStats.of(state)` (the gameplay system's `AgeStats` installs itself there;
  new-game values 10/39/215/-/39/10); survival <= 0 = death (frozen, ALL string 15 for 15 frames, then M9_00).
  A new game's first level adds params +0x2A to stat 5 (max 79).
- **Monologues: `AgeMonologue`** (SAY / SAY_CLEAR, 0FA4:081B / 09B5 / 1021): the message line and a queue of 10
  DIALOG records; one line at a time for 3 s (+2 s over 48 characters, +3 s in a 2D level, -2 s on planet 3),
  records dropped when the player is farther than their radius (|dx| + |dz|) from where they were queued, a full
  queue restarts, "~" lines dropped while monologues wait. **Presenter: `AgeMonologueStrip`** (placeholder look
  for the HUD work: connect to `message_line`): one line near the bottom in 3D, the two-row box at the top in a
  2D level ('\' = row break), frame glyphs dropped, speaker tinted (Being amber, computer cyan, warning red).
- **Travel: `AgeTravel`** — only script jumps (EXTERN 4 caches the level left, 5 does not) plus the engine edges:
  new game -> M3_00, Esc in M3_00 -> M1_00 (uncached), death -> M9_00. **Per-level cache:** the snapshot is what
  SAVED.GAM keeps (objects' presence / position / matrix / var / solid incl. the player's object, zones, NPCs,
  actors and sequences), stored in `AgeState.cache` (one per level, the foundation's choice) and **consumed when
  read back** (116C:11F3), so after leaving with EXTERN 5 a later visit is fresh. A restored entry fires A(WORLD,
  re-entry code) then A(WORLD, 89) (else A(WORLD, 99)). **Where the player stands on return (FIXED 2026-10-13,
  user bug "after I exited the bar, I was teleported to the starting point"):** the original's cache holds the
  player's position (header [0x1AF2..], 116C:0B69) and the camera object's transform, so a restored level puts the
  FORMEC back where it left, with its heading; the scene host built it at the level start and never followed the
  restored id-1 object. Now `AgeLevelRuntime.restored` (end of `restore`, before the re-entry actions) makes
  `AgeMainScripts._on_restored` place the player on it (position + yaw), so a script MOVE in the re-entry code
  still wins. Only M1_00 is ever left with EXTERN 4 (bar door T75, Tekno door T109, the audience label 13, the
  arrest label 15), so the rule per route is: bar / Tekno factory -> back where the player left (at the door);
  audience -> label 40 MOVEs to (0, 0); arrest -> prison -> interrogation -> M1_00 restored with gvar24 1 ->
  ACTOR_GOTO obj#1 12 (outside the prison); palace door T112 / church door T110 (EXTERN 5) and every 3D -> 3D
  change (M5_00 -> M4_00 / M6_04 / M6_01 / M2_00, M4_00 <-> M4_01, all EXTERN 5) -> fresh: the level start, then
  the 99 code. M1_00's 99 code has no END and runs on into the 89 code (0000..0072 then 0076..0137), so a fresh
  M1_00 too runs labels 40 / 41: back from the church (gvar41 1) the player is MOVEd outside it (-3590, -2960).
  `tests/test_age_return.tscn` checks each of these through the real scene hosts, with a save / load in the bar.
  Not cached, as in the original: trigger counters, AFTER
  timers, FX slots, picture swaps, palette changes, items, global variables. **Faithful (user decision
  2026-10-03):** the snapshot also holds what SAVED.GAM keeps outside the level and 116C:0991 puts back: the
  player's seven stat words (raw, no clamp), the clock, the stash count / list, the sky / ground flashes, the
  re-entry code, the view mode and the global-timer switch, so re-entering rewinds them. Only 3D levels are
  restored (116C:1A26), and the level-entry energy bonus (params +0x2A) is a new game's only (116C:19D1,
  mode -2: the run's first level), not every entry. In-process
  travel (tests, tools): `AgeTravel.new_game() / enter(level) / change / escape / run(n)`; scene hosts use
  `AgeTravel.leave(runtime, target, cache)` (-> `AgeMain.enter_level`) and `AgeTravel.take_snapshot(state, level)`.
  Every level start consumes gvar100 (the loader's "M2_09 interlude first" flag, set by M5_00's drop at the
  fortress; 0357:1591..15A3); a level change with it set plays the M2_09 interlude first (`AgeTravel.leave` ->
  the AgeInterlude scene; `AgeTravel.enter` runs AgeInterludePlay headless; "AGE step 7").
- **Hosts:** `AgeMain` now runs the scripts by default (`--no-scripts` = free walk; `manual` test builds stay
  inert) through `AgeMainScripts` (runtime on the host's WorldLoader; strip, sounds, PALETTE -> AgePalette, MOVE /
  riding / cut-scene camera / freeze -> the player, travel). The definition's `systems.rooms` is
  `games/age/scenes/age_room_host.tscn` (`AgeRoomHost`): AgeRoom + runtime (`fire_action` adapter, the runtime's
  signals drive the room's animations / hotspots / click action, the room's flag-8 ends CALL their label), the top
  message box, script sounds (`AgeScriptSound`: one channel, priority digit, rate; music-driver effects silent; a
  stand-in for the AGE sound system), travel, Esc (M3_00 -> M1_00; M2_01 / M9_00 -> selector until the AGE menu),
  and **M3_00's 3D band** (the level's world in a SubViewport at `band_rect()`, camera = the object the arrival's
  sequences fly). **As DOSBox shows it (2026-10-04, `art/screenshots/dosbox_age_arrival_M3_00_sbs.png`):** the
  palette is the room's own CLT 2S3_00 (= JOUR_1: Shade's daylight; `AgePalette.from_clt`, no day / night blend; it
  was planet 3's violet before), the classic look (F2, `AgeRoomHost.set_classic_look` from the shell) draws the
  original sky / ground ramps (`age_classic_sky.gdshader`, rows counted in the band), the ground polygons
  (`AgeGroundPolys`, see "AGE shell") and the original models without art or the ground plane; the off-axis
  frustum puts the view axis on band row 56 (`centre_row(w3A = -32, 150)`; the first keyframe's horizon then lands
  on row 109 as in DOSBox, it was on 147); focal w3C. Remake looks: the art, lit models and, since 2026-10-08, the 3D
  levels' remade environment (see "AGE arrival band art and servicing palette"). **The arrival's length:** the original steps its sequences once per room-loop pass (0357:0EFD, no
  70 ms gate), so it lasted 7.5 s at 20000 DOSBox cycles (two of its ten lines shown) and 17 s at 8000 (four);
  the ten lines take 3 + 50 s by the message timer, which matches the 70 ms tick's 54 s, so the remake keeps 54 s
  (remake choice: the designers' pace, every line readable). Run: `godot --path . res://games/age/scenes/
  age_room_host.tscn -- --game=age --level=M3_00 --sandbox` (`--room=` is AgeRoom's own viewer mode); timed shots:
  `./godot_bg.sh --path . res://tests/age_room_host_shot.tscn -- --game=age --sandbox --level=M3_00 --hud=classic
  --times=0.3,8.5 --out=C:/dir/prefix` (also `--click=i@t`).
- **Check:** `tests/test_age_scripts.tscn -- --game=age` (103 checks): every opcode / event / EXTERN sub / behaviour
  op used by the data has a handler and the operand table decodes every listing; golden entry scripts of all 14
  levels (expectations read from the listings, branch by branch, incl. gvar variants); VM semantics on synthetic
  bytecode; AFTER / AFTER2 / EV / AT timing; monologue timing, radius, EXTERN 8; FX slots; sprite animation,
  sequences (snap, w1E interpolation, ES), carrying, the distance gate, the cut-scene camera; the clock; every
  travel-graph edge reachable statically AND taken by running its trigger (guard values and yes / no tried); new
  game -> M3_00 -> (arrival sequences, ES 6, 54 s) -> M1_00, Esc, death -> M9_00; the bar round trip with the cache;
  AgeMain and AgeRoomHost wiring; the 2D box's rows and colour, the M3_00 band (palette, classic sky and roads, the
  projection centre).
- **Open:** the actor gate's model radius; FX decay timing in AGE (GE's rule used); 0x17 events 6 / 7 (camera
  flags); (read 2026-10-11: the ride's player update 07B9:269B only re-derives the compass heading +0x18 as the
  whole degree whose sin / cos best match the matrix row, 324A:000C keeps +0x18 in step on every relative turn, so
  the remake's matrix-derived heading is the same); night dimming of the saved colours 4..14 (AgePalette); who owns
  stats / death once the gameplay system lands
  (the runtime then only reads `get_stat`).

### AGE code fidelity pass (2026-10-08; one line per system, asm re-read against the code)
- **Event VM ops:** SET_VAR / IF_VAR / INC_VAR / SET_GVAR / CALL_VAR / SET_CLICK_ACTION / ACTION / AFTER /
  ACTOR_ATTACH re-read (1631:0ECA, 19F4, 1AB7, 2483, 24FD, 25D2, 265E, 2990): no mismatch. Small known gaps kept:
  CALL_VAR does not pass the caller's arg on (no script reads it); detaching a carried player also calls
  0BC7:0168 (100) and clears [0x35A2] / [0x359E] (not traced).
- **Behaviour scripts:** the tick 2ED1:093F re-read: its prelude walks the .3DW boxes section (always empty in
  AGE: nothing to port); one instruction per tick (the continue flag [bp-0x4D] is never set); stopped (-1) actors
  skip everything, -2 waits but moves: as ported. Gate = view range [0x4330] + the model radius (+0x12): the
  radius is still not added (known).
- **Stats:** FIXED: the environment tick's counters test their value before the increment (14D0:0115 / 01C0 /
  0233), so heat hurts every 3rd tick (was 2nd), oxygen drops every params[0x10] + 1 ticks and the screen drains
  every params[0x16] x (20 - screen) + 1 ticks (were n); the radar's drain (1DEE:008E) counts after the
  increment (every n, unchanged). Clamp 0A2D:0008 matches. test_age_rules.
- **Items and tools:** the active tool 07B9:235B matches (kinds 4 / 2 / 12 / 5, limits, O(item, 3), dose
  without a clamp); FIXED: each unit used now plays the item's own sound (record +4, `AgeCombat.tool_sound` ->
  `host.play_sound`), it was never played. test_age_rules.
- **NPC / creature AI:** Beings 2011:0000 (search > 500 ms, fire range < params 0x0E on both axes, +0x18 counts
  to +0x1B, 10-tick wind-up, hit-scan 2011:1074) and creatures 055F:0960..0A0A (attack period race +6, aggressive
  +0x0A gates only the wind-up): match. Note: the original walks the drawn-object list (draw order), the remake
  the NPC table (order only).
- **Movement and collision:** constants match (12 / 4 units, 6 degrees a tick, eye 15); the throttle / mouse
  steering and the per-axis stop are remake choices already documented (capsule slides). Not re-read further.
- **Radar:** 1DEE:0000 maths (range 1728, >> 14 rotation, >> 6 pixels, 51 x 50 box, max 20, rebuild every 21st
  call, drain every n calls): match.
- **Travel:** level entry 116C:2551: A(WORLD, re-entry) + 89 / 88 unless the cache restore 116C:0991 returned
  -2 (then 99 / 98): matches. EV / AT (1631:336E..): shown object, |dx| / |dz| <= [0xD26] (inclusive), run with
  self = -index, then 0x2A: match; AFTER counts a byte down (AFTER 0 would wait 256 s; unused).
- **Saves:** 116C:0991 re-read: SAVED.GAM (the level cache, slot -1) and EMPIRE_n.SAV share the reader; the
  global variables (0x24EC, 100 bytes) are read only from a save slot, never from the cache; the player's 24.8
  position, the clock, the stash, the flashes, the solid bytes and the NPC records follow: as ported.
- **2D rooms:** the sequencer 0357:06D4 (step after the period, wrap with flag 1 else stop on the last frame, then
  flag 2 starts `link` and flag 8 CALLs `link` at every end, flag 4 draws stopped layers) and the hotspot click
  (0357:06BC = A(-key, [0x254A])): RoomAnims matches. Only the runtime's headless stand-in (no room: fixed
  duration, looping layers never end) differs; it is test-only.
- **Zones:** the player's zone test (0600:0C33) as now ported in `player_zone_tick`, incl. the turret zones (object
  INDEX id - 300, shown, byte +0xA counts down, at 0 fires): match. FIXED: the position is the floor of the
  object's x / z (24.8 >> 8), it was truncated toward 0 (differs below 0). The test_age_zones acid flake was the
  test reading the body at x 3628.x (printed 3629) as outside: it now compares the integer x.
- **Combat and shots:** the player hit 2011:1074 (dose -1 first, protection = screen while dose > 0, D(player,
  kind) only for damage > 0, the death event 0x60 / 0x62, stun params), Being / creature hits: match. The aim:
  the original picks the object of the last-drawn (frontmost) polygon under the pointer (1DEE:1694..1776; pointer
  mode at (x, y - 31), else the view centre 160, 45): the remake's ray pick is the same rule. FIXED: a shot now
  plays the weapon's own sound (1A7E:263B; `AgeCombat.tool_sound`). FIXED: the player's step is refused within
  params 0x0C of a living, shown Being on both axes (0600:07F9..08EA, result 2; `AgeCombat.being_blocks` ->
  `AgePlayer.being_blocked`), and blocked by a Being while still moving on the other axis ([0x202] = 2 with
  [0x1AF]) costs 1 survival a tick and plays CHOC1 (102) at most every 2 s (0A2D:0791..0805;
  `AgeGameplay._being_bump`); the player used to pass through Beings. 29D7:000F x 3 there is the bump jolt (the
  CRTC display start moved down a random 0..7 rows for two frames, as GE's 32E0:0004; its only callers):
  `AgePlayer.jolt`. A tool used on an object (07B9:1F2B..1F7E) plays the item's sound before O(item, 3) and
  A(obj, kind): FIXED in `use_on`. test_age_rules.
- **Gameplay sounds:** the original's whole list of 031F:0004 calls: the SOUND op, CLIK1 on dashboard clicks
  (07B9:1D96), the alarm LERT (14D0, x 3), the item's own sound for a tool unit (07B9:23EA..2641) and for a
  shot (1A7E:263B), the selected item's sound when a switched-on tool is used on the clicked object (07B9:1F7E, now ported) and CHOC1 on a Being bump (0A2D:07F8). There are NO sounds for NPC / creature attacks, hits on the
  player, deaths or explosions in AGE (2011 / 055F call none): the remake must not add them in F2.
- **HUD / cockpits:** 0A2D:00E8..05AD re-read: the alarm thresholds (oxygen < 5, dose < 20, survival < 30, heat
  outside 5..15) match; FIXED: the stat counters' alarm blink flips on every per-tick HUD call (70 ms on / off,
  `AgeClassicHud.STAT_BLINK_S`; it was 0.5 s), redrawn only while an alarm holds. The rest (meters, compass,
  radar, message strip) was checked against DOSBox in steps 2..8 and not re-read. test_age_shell.

### AGE player zones and the acid channels (2026-10-05)
- **The player's zone test** (`AgeLevelRuntime.player_zone_tick`, the original's `0600:0C33`; `../reveng age/docs/
  player_travel_story.md` §1 and §9): every runtime tick starts with it, on the id-1 object (kept on the player by
  AgeMain), so zone triggers now fire in play (they never did before: nothing called the runtime's zone entry
  points). Rules as the original: ids 100..199 and >= 300 tested, 200..299 (ZONE_OFF) skipped with their "inside"
  byte kept; inclusive rectangle on the integer x / z; inside: Z(id, -player index) every tick, then ZI(record) on
  the first tick inside; outside with the byte set: ZO(record). A zone switched off while inside fires no leave;
  switched on later with the player gone, the leave fires then. Not tested while frozen (EXTERN 10, death), riding
  (the lifts), in missile mode or with `--noclip` (the debug "No Collision"; `AgeMainScripts` sets the
  `player_zone_gate`). The bytes are in the level cache (`snapshot()["zone_inside"]`). Effects now live: the bridge
  lifts (M1_00 119 / 120, 121 / 122, 134 / 135; M2_00 100 / 101; M4_00 105 / 106), the fall off a deck (leave of
  M1_00 109 / 111 / 112, M2_00 103, M4_00 107: survival -200), acid (M1_00 108 / 110 / 113 -10 a tick, 103 -2;
  M2_00 121 / 124 -10; M4_00 109..112 -20 / -40), the quicksand (M2_00 118), the ending's zone 117 (M2_00), the
  guide checkpoints, gates, tutorial monologues and M4_00's wrap-around edges. `tools/zone_audit.py` in
  `../reveng age` lists every zone and trigger.
- **Turret zones** (id 300 + n): object n (LAZFIX, LOSANGE; shown) counts its SET_VAR byte down and fires every 8
  ticks while the player is inside (`AgeLevelRuntime.turret_zone` -> `AgeCombat.turret`): a shot of item 7
  (damage 2, kind 12, power = params byte +6), 5 units a tick for 30 ticks along the object's heading, hitting the
  player within 30 or a Being within 40, through walls until its first free step. Drawn by AgeGameplay: PROJECT.3D
  in the classic look (OBJ.3DW's -106 model), a red bolt (ShotFX "turret") in the remake looks. **F2 compared with
  the asm (2026-10-08):** the original draws one of its 10 pool objects (116C:1A86..1C14: id 9997, set up
  unrotated by 31D2:0402(0, 0, 0)) with the model, at the turret's position (0600:0F5A..1015), and only moves it
  (2C81:01CB in 2011:0978); it is never turned. PROJECT.3D is one line, (-3, 5, 0)..(3, 5, 0) in colour 1, so the
  original's shot is a short line along world x whatever the turret's heading; the remake turned it across the
  flight. Fixed: the classic model is drawn unrotated (the remake bolt still flies along the heading). Not
  checked in DOSBox.
- **Acid channels (remake look):** the tag-3 ground polygons (the colour index of their fill; 3 = acid, 6 =
  quicksand, 10 = roads: `../reveng age/docs/format_3d.md`) are out of the road mask; `bake_ground_roads.py` bakes
  their signed distance (`games/age/data/worlds/ground_acid_<LEVEL>.json`, M1_00 / M2_00 / M4_00) and
  `age_ground.gdshader` draws, from it alone (no geometry, no collision change): a sunken channel 0.7 m deep
  (interior-mapped concrete walls with board marks, wet streaks, a corroded tide line, lit from below), the liquid
  (two flowing noise layers, oily streaks, scum, foam at the walls, bubbles rising and popping, a pulsing glow that
  shows at night, a dull sky reflection at grazing angles), a chipped acid-pitted coping, worn yellow / black
  warning stripes and corrosion stains on the banks (`AgeEnvArt.ACID` per level). Their inside joins
  GroundDetail's lanes (flat, no scatter). F2 keeps the original fill (index 3, blue). Screenshots
  `art/screenshots/age_acid_{before,after}_*` (user view (3050, 3200) heading 089 day / night / F2, the bridge
  from the south road day / night, the M1_00 lake, M2_00, M4_00). **M4_00's walls** (2026-10-08, "too dark against
  the blue ambient"): the vertical wall faces got almost no sun and a blue sky ambient that the tan concrete
  absorbs; per level `acid_wall_tilt` (the wall normal tilted up: battered, sloped walls lit by the sky) and
  `acid_wall_fill` (daylight bounced in from the banks, emission, off at night), M4_00 0.6 / 0.25, others 0
  (unchanged). `art/screenshots/age_acid_walls_{before,after}_m4_00_day.png`, `..._after_m4_00_night.png`.
- **Quicksand (remake look, 2026-10-08):** the tag-6 polygon (M2_00's one, (3677..5021, -93..648), zone 118) was
  drawn as slab road. `bake_ground_roads.py` now leaves tags 3 and 6 out of the road mask and bakes tag 6 like
  the acid (`ground_quicksand_M2_00.json`, signed distance, range 4 m); AgeEnvArt loads it (`_load_field`,
  `sand_distance`), adds its inside to GroundDetail's lanes (flat, no scatter) and `age_ground.gdshader` draws
  (`sand_*`, from the field alone): wet sand (the soil darkened and warmed, wetter further in), a slowly shifting
  water film in the hollows mirroring the sky at grazing angles, slow swells, slurry welling up in rings from a
  few vents, gas blisters near the player, a dried crust breaking into plates along the edge, a damp halo and a
  pale silt line on the bank, and vehicle tracks running in from the bank that fill with water and sink out of
  sight 1.6..3.5 m in. F2 unchanged (orange fill). Screenshots `art/screenshots/age_quicksand_{before,after}_*`
  (near (4300, -150) look 0, -28 day / night; far (4350, -450) look 0, -12 day / F2; after: side (4000, -60) look
  -60, -20, top (4300, -130) look 0, -55).
- **Check:** `tests/test_age_zones.tscn -- --game=age`: the FORMEC driven by the move action (no runtime call):
  both lifts, the fall-off, acid rate and message, zone 100's enter / leave, ZONE_OFF while inside, `--noclip`,
  a turret hit and its F2 shot unrotated, M2_00's zone 117, the acid and quicksand looks' masks. `test_age_load`'s lift check now relies on the zone test.

### AGE bump events and the inflatable barriers (2026-10-13, user bug "the barrier does not inflate when I bump")
- **Original (14D0:0802..08FF, read 2026-10-13):** in every main-loop tick, after the zone / collision test
  (0600:1322), the active tool and the mines, the loop that sorts the drawn list [0x4186] into the creature /
  Being lists also tests every drawn object whose position node is not kind 3 (the .3DW "static_yaw" objects):
  |x - [0x2602]| < R + params 0x14 and |z - [0x2604..]| < R + params 0x14 (R = model +0x12 = .3D header word 5 or
  the sprite's radius; params 0x14 = 15 in M1_00 / M2_00 / M4_01, 50 in M1_01, 10 in M4_00; integer units,
  strict) -> A(-index, 0x61). 1631:2DFF looks code 0x61 up in the "near" list [0x280E] only (the action triggers
  with param 97, 1631:05DD..0670) with 2D57 key matching (an id key matches every object of that id). So the
  "bump" is a **proximity** event, not a contact: no solidity test, raised **every tick** while near (the scripts
  guard themselves with their var byte), for any drawn object, measured from the view ([0x2602] = the id-1 object,
  the missile camera while it flies); not gated by freeze / riding / death. The drawn list (2CAA:003E..0386): shown
  objects (instance flag 0x8000) in index order with |dx|, |dz| from the camera < R + view range [0xD26], cut at
  64 (2CAA:036A).
- **Remake:** it was never ported: nothing raised A(obj, 97), so no bump trigger ever ran (the barriers, the two
  MAGNET stashes, the CUBE, the MERDOS / PANADMI / ROBOT1 messages, the M2_00 tunnel, the NULOS of M2_00 T131).
  Now `AgeLevelRuntime.bump_tick` (after `player_zone_tick` in every runtime tick; `drawn_list()` as above; origin
  `bump_origin`, set by AgeMainScripts to the missile camera while it flies). Not modelled: the per-model draw limit
  (header word 7, only with the detail toggle off; every bump object's is >= 200 or none), the list's cache and the
  frame-rate adaptation of [0xD26]. Audit (`test_age_bump`): 17 objects keyed by the 14 param-97 triggers of M1_00,
  M1_01, M2_00 (none in M4_00 / M4_01): each fires next to the view, none from R + margin away, kind-3 never.
- **The barriers (M1_00 PASSVERT id 430, obj#128 at (-2590, 576) and #129 at (628, -2890); #126 id 925 by the
  lake is only the morph source model and has no trigger):** PASSVERT is flat (all faces at y 0; the "7 units" is a
  stray vertex outside the faces), solid at load (99 < id, ground edges). Coming within 115 units (R 100 + 15) on
  both axes, i.e. before contact, T159 runs ACTOR_GOTO 1 (behaviour label 1: morph PASSVERT -> PASSVE01 by 2 frames
  a tick to 31, 30 units tall) and var 1; no SOLID_ON, so it keeps blocking with its load-time footprint. The
  Decompressor (item 25, kind 6; the Tekno obj#185 gives it on communication, T201) used on it: var 1 -> label 2
  (deflate), SOLID_OFF, var 2 (passable; the bump ignores var 2); otherwise label 1, SOLID_ON, var 1. T163
  (near_repeat on obj#128, w2 10: 1631:34F2..3663 decrements w4 every second while #128 is shown and the player
  within the view range on x and z (inclusive), runs at <= 0 and reloads w2): if var != 0, label 2 (flat), SOLID_ON,
  var 0, so #128 falls flat (solid) 0..10 s after any change and re-inflates at the next approach; #129 has no reset.
  The morph is drawn in both looks (F2: the blended original mesh; remake: the PASSVERT art rig's door-art pose).
  Check: `tests/test_age_bump.tscn` (both barriers, both looks, driven).

### AGE rust-glow city (user request 2026-10-08; `games/age/scripts/art/age_city_art.gd`)
- **Decision (user, 2026-10-08):** make the AGE capital (M1_00) look like the setting bible
  `art/reference/rust_glow_setting.md` as much as possible **without any gameplay change**: only the scenery
  around the roads (buildings and detail, less flat), and an option to show / hide it. Remake look only.
- **Toggle:** Options -> Display "Rust-glow city" (`Display.rust_glow_city`, `[display] rust_glow_city` in
  settings.cfg, default on), and **F3** in play (free in both games; no pad binding: every pad button / combo is
  taken, the option is reachable from the pad menu). Switches live, no reload. Off = the earlier remake look exactly
  (scenery hidden, no colour correction, the ground's `city_wet` 0). **F2 (classic) never shows it**, whatever the
  setting. Levels: M1_00 (everything) and M3_00, the arrival flight with M1_00's look (far layers + grade only).
- **Rules kept:** level data, objects, NPCs, zones, triggers, road grid, collision, movement, fog density and the
  clock untouched; the city has no collision (MeshInstances only); standing pieces only off the road grid's free
  cells by 2.5 m, 3.5 m clear of every object's drawn footprint, clear of event zones and of the segment-repeater
  lines, or beyond the map; over drivable cells only pieces above 6 m (cables, pipes, lantern strings, sky-bridges,
  rail loop, which also keeps 8 m over any object it passes) and the ground shader's wet film. Aerial perspective
  is in the city material, not in denser fog (what the player can see on the roads is unchanged). Known
  consequence: the new blocks hide what lies across a block (other roads, flying creatures above blocks), as walls
  would; nothing on or over the roads is hidden.
- **Second pass (user-approved polish, 2026-10-11):** close-up geometry on the front row's road faces (window
  surrounds, bars, AC units, roller shutters, balconies, fire escapes, pipe clamps, repair plates as instanced
  kits within 130 m; profiled cornices, ledges, parapets, sagging awnings, sign frames in the chunk meshes); distant
  craft high in the sky (darting craft, airships, haulers, a galleon, a carrier, specks; vertex-shader motion,
  never below 160 m over the map, no gameplay, not on the radar); the night wet film toned down (damp dark film
  with sparse light streaks instead of red blobs); and a **cache** of the built city in `user://cache/age_city/`
  (keyed by the level's placement data + the generator; rebuilt when stale, 4 keys per level): M1_00 load 4.6 s
  -> 3.0..3.5 s (city 1.17 s -> 0.11 s on a hit). Same layout, same rules (test_age_city checks the kits too).
- **Street lamps (user request + decision 2026-10-11):** "at night the road is hardly visible": M1_00's roadside
  trees (the GROPOTO segment repeaters, 634 of its 788 copies; the POTO3 tripod beacons stay) are drawn as tall
  worn sodium lamp posts with an arm over the road, lighting the road and lower facades from dusk (off by day).
  **Decision:** only while the rust-glow city is on (F3 / the option swap trees <-> lamps live, no reload); city
  off = the remade trees as before; F2 = the original pool of sprites, unchanged. Visuals only: the repeater
  objects, their count and positions are kept (they never collided). M2_00's seed pods (no city) stay. Also, in
  every remake look (city on or off, every AGE level with a remade ground), the paved roads keep a faint warm glow
  at night (`road_night_lift`, 0 by day) so their edges and markings read. Details: art/README.md "AGE street
  lamps"; check `tests/test_age_lamps.tscn`.
- Details, perf and screenshots: art/README.md "AGE rust-glow city"; check `tests/test_age_city.tscn`.

### AGE drawing between ticks (`games/age/scripts/age_tick_lerp.gd`, 2026-10-08)
The level scripts change the world objects once per 70 ms tick, so in the remake looks lifts (PONT01), doors /
morphs, servicing, transit cars, moving actors and sprite beings stepped at ~14 pictures a second while the
player view moved every frame. `AgeTickLerp` (made by `AgeMainScripts.start`, `process_priority` 60) draws them
between ticks; **drawing only**: `WorldObj.pos` / `m` / `morph_frame` (the game state, saves, collision tests in
original units) stay on the ticks, only `WorldObj.root`'s transform and the art's morph pose change in between.
- After each runtime tick (`AgeLevelRuntime.ticks` changed, not `_busy`) every object with a node is compared with
  its last tick state; a changed one is drawn every frame at `lerp(previous tick, last tick, alpha)` (position
  linear, rotation slerped; alpha = the runtime's `_acc` / 70 ms): one tick (70 ms) of lag, as GE's projectiles.
- **No smear across jumps**: drawn at once when it appears (hidden / stored -> drawn) or hides, moves more than
  160 units or turns more than 100 degrees in a tick (the fastest script motion measured on the 5 levels is 25
  units a tick), changes its morph pair or jumps more than 0.3 in morph t (op 0x1D), and after a frame that ran
  more than one tick (tests, a stall).
- Objects moved outside the runtime's ticks are left to their own code: the player's object (the host keeps it
  on the player every frame) and the gameplay's Beings / creatures / thrown items (`AgeGameplay._interpolate`,
  its own 70 ms clock; it now slerps their 12-degree turns as well as their positions). An object whose state
  changes between ticks is dropped until the next tick.
- Riding a carrier (the bridge lifts): the player follows its object's drawn pose; when the ride ends the player
  is put back on the object's tick pose (the host reads the player back into the object every frame, so no drawn
  pose leaks into the state). The cut-scene camera (sequence b = -2) is drawn between its tick poses too.
  **Fixed 2026-10-11** (user report "while the lift platforms are carrying me the lift is stuttering"): the
  player's own object is hidden in the cockpit view, and the "hidden = drawn at once" rule placed it on every
  tick, so the camera (which follows it) stepped 1 unit (6 cm) once a tick, repeating its height for ~3 frames
  while the lift art rose every frame (camera vs platform off by up to 6 cm). Now the id-1 object carried by the
  scripts (`drives_player()`) and staying hidden is interpolated like the lift. Measured in a windowed 60 fps
  ride (`tests/age_lift_ride_probe.tscn`, M1_00 #91 up / #92 down): before, per frame camera steps median 0 /
  max 0.0625 m, 119 repeated heights of 154 riding frames, camera-platform offset 0.89..0.98 m; after, median =
  max 0.0149 m, 0 repeated, 0 backward, offset constant 0.9375 m, no step over the whole ride incl. start / end
  above 0.0154 m. F2 unchanged (per tick). Driving over the deck between the lifts is the player's own physics
  step (60 Hz), unchanged.
- Morphs: an art replacement with a morph rig (`set_morph`, door-art mode) is posed at the interpolated t
  (`WorldObj.morph_frame_shown` = the frame `set_morph_frame` last applied, since `morph_frame` already holds the
  next step); the plain original mesh keeps the tick frames (a mesh rebuild per frame is not worth it). Sprite
  frames (op 0x2B) are pictures and stay on the ticks. The PONT01 lift art (`age_g4_art.gd`) takes its rise from
  the drawn root and runs after AgeTickLerp (priority 70), so the abutment / counterweights / cables follow smoothly.
- **F2 (classic look): no interpolation**, the tick poses: the original computes and draws one picture per tick, so
  stepped motion is the original's look (decision 2026-10-08). Switching to F2 puts every object on its tick pose;
  switching back starts from a fresh baseline.
- Cost (headless, `test_age_tick_lerp`, 3 s real time from each start): the per-tick record ~1 us per object
  (M4_00, 377 objects: 0.45 ms avg, 1.1 ms max per tick; M1_00 257: 0.29 ms), the per-frame drawing 6..40 us
  (up to 6 objects moving at a time at the starts).
- **Check:** `tests/test_age_tick_lerp.tscn -- --game=age`.

### AGE pass gates (GRILLE01 -> GRILLE02, 2026-10-13)
User bug: "the 'access forbidden without pass' gates look closed even when open". The checkpoints (BARRAGE, M1_00
x4 with T102's message, M2_00 x4) hold pairs of GRILLE01 gates (id 415; behaviour script: op 28 913 -> 914, frame 0,
stop; label 1 = morph +4 to frame 31 = open, label 2 = -4 to frame 0 = closed). A pass on a reader (M1_00 T103..T108:
kinds 18 / 19 / 20; M2_00 T92 / T93 the army pass kind 17, other pairs by their own triggers) does SOLID_OFF + label 1
on one gate and label 2 on the other. Three causes, all fixed:
- **The art** (art/README group 3): GRILLE02 is the OPEN gate (its bars at x +-25 = the ends, both rails at the
  top) but was drawn as the closed bars plus an energised field, so every open gate looked closed. Now the bars slide
  into the end posts and the rails rise into a lintel (door-art rig, smooth between ticks via AgeTickLerp).
- **Cache / save restore lost the morph pair**: the original's SAVED.GAM / slot keeps each actor's 0x56 bytes
  (frame +0x58 inside) followed by two object indexes, the morph's source / destination, and puts their models back
  on +0x08 / +0x0C (116C:0D07..0DD8). The remake kept neither, so after any cached re-entry (the bar, the Tekno
  factory...) or a load, morph_src was null and later openings never moved the art (passable, drawn closed). Now
  `AgeActorSystem.snapshot` stores `"morph": [src obj, dst obj, frame]` per actor and `restore` puts them back
  without redrawing (the original draws the level's own model until the next morph op: F2 unchanged).
  `AgeLevelRuntime.show_restored_gates` (after the re-entry actions) poses the ART of a restored gate
  (GRILLE01, PORTAIL1, PORCEL01, TUNNEL) at its frame when it is not solid: M2_00's re-entry code leaves its gates
  as they were, so an open one is passable and now drawn open in the remake looks; M1_00's re-entry code closes all
  (SOLID_ON id415, var 0), so they stay drawn closed. F2 keeps the original's own model (closed lines) until the
  next morph, as the original.
- **Saves in a 3D level had no actors**: `AgeSave.level_snapshot` asked the host for `runtime`, which AgeMain does
  not have (it is `scripts.runtime`), so a 3D save kept only objects / zones and a load restarted every actor (the
  gate's script reset it to frame 0 while it stayed passable). `AgeSave._runtime` finds it now: the save holds the
  full runtime snapshot (actors, sequences, NPCs, stats words, run-wide fields), as the original's slot.
- Original quirk kept: T104 / T106 / T108 close the outer gate (label 2) without SOLID_ON, so it can be driven
  through while drawn closed until the next re-entry.
- **Check:** `tests/test_age_gates.tscn -- --game=age` (real AgeMain: the pass used on the reader through
  AgeCombat.use_on; open pose, collision off, smooth opening, F2 blend = GRILLE02; the inner reader swaps the pair;
  cached re-entry and save / load in M1_00 and M2_00). Screenshots `art/screenshots/age_gate_open_m1_*`.

### AGE gameplay (`games/age/scripts/gameplay/`, 2026-10-03)
Stats, the item selector, combat, Beings and creatures, ported from EMPIRE.EXE (segments 2011, 055F, 0A2D, 07B9,
1A7E, 14D0; `../reveng age/docs/gameplay_ge_age.md` §3-5, §7). Logic in original units on the level's WorldObj
records; AgeMain attaches it (`AgeStats.install(state)` before the level runtime, `gameplay =
AgeGameplay.attach(self)` after the HUD). Check: `tests/test_age_rules.tscn -- --game=age`.
- **`AgeStats`** (extends the scripts' `AgeScriptStats`; the state's one stats object, meta `age_stats`:
  `AgeScriptStats.of(state)` now creates an AgeStats, so the VM's STAT ops, the runtime's death test, the HUD and
  the save all use it). Words 1 heat 0..20, 2 oxygen 0..39, 3 survival 0..215, 5 combat dose 0..79, 6 screen
  0..19. `clamp_stats()` = 0A2D:0008 (screen 0..19, dose < 0 -> 0 and screen 0, no oxygen: -1 survival every 4th
  call, alarm every 8th step, "Illimited life"); `env_tick(o2_period, screen_factor)` = 14D0:0109: heat outside
  5..15 every 2nd tick ALL string 16 / 17 + alarm + -1 survival; oxygen -1 every params 0x10 ticks (not in missile
  mode), string 18 at 0; screen > 0: -1 dose every params 0x16 x (20 - screen) ticks; the radar's drain (-1 every
  1110 ticks while `radar_on`). Approximation: the original also clamps from its frame-rate callers (keys,
  radar), so the oxygen-out drain depends on the frame rate; the remake counts `CLAMPS_PER_TICK` = 4 calls a tick
  (one frame per tick: 2 per-tick callers + 2 per-frame). Measured in DOSBox (cycles fixed 20000, 2026-10-04, see
  "AGE DOSBox check step 2"): 215 -> 0 in 3.0 s (72.6 / s), but DOSBox runs ~130 game ticks a second there (6 per
  frame: the RTC-based 70 ms gate always gives its maximum), so that is 0.52 a tick (2.1 calls: the two per-tick
  callers + the per-frame ones every 6th tick); kept at 4 a tick (15 s at the 70 ms design pace).
  F7 / F8 (and H / G, GE's armour keys) move the screen. `AgeState.new_game()` resets it.
- **`AgeSelector`** (meta `age_selector`): selector [0x80D] + preselected [0x80F] / [0x811] (item indexes of the
  global table), `armed` [0x813] 0 / 1 tool / 2 weapon (classes 1 / 2). Toggle = A(item object, 0x54 / 0x55);
  a new selector item switches the old one off first; F9 empties; preselect swaps; capacity params 0x1A (15) over
  every carried item ("INVENTORY FULL"); an item that leaves the inventory leaves its slot; the runtime's
  `item_in_hand` (ITEM_TAKE's switch-off) asks it. Remake choice: a picked-up item goes to the selector when it is
  empty (the original lets the player drag it to a slot or the grid).
- **`AgeCombat`**: damage = max(0, amount x (power - protection)) (2011:105A), type -1 a flat 2. Player hit
  (2011:1074): 1 combat dose first, protection = screen while dose is left after it, "ATTACKED! n", D(player, type),
  D(player, 0x60 grenade / mine | 0x62) at 0, stun of params 0x20..0x28 by type (the FORMEC can't move, 07B9:0B15).
  Player shots (1A7E:2305): cost item +7 from the dose ("NO MORE COMBAT ENERGY!"), power 19 - screen; a Being
  (2011:1426, protection +0x1E; turns hostile, freeze added, at 0 its path actors stop, D(obj, 0x60/0x62), its held
  item drops at the body with class -10) or creature (2011:1261, protection species +9) or else D(obj, kind); a
  grenade is used up; a mine / the bomb (kind 8) never fires. NPC / creature amounts: the table [0x34DE] built from
  the items (116C:0562). No line-of-sight test anywhere (hit-scan, as the original).
- **Beings** (2011:0000, every tick for those drawn: in the view range box, as GE's "drawn"): dormant until within
  params 0x18 (then their actors stop), hover height (y = d / 10 - 14 within 100 units, else -5), heading search
  every 500 ms (0..355 step 5, the probe nearest the player), turn <= 12 degrees a tick; unless mode 2: side sway
  +-0.5 unit (20..39 ticks each way) and forward speed x 64 / 256 a tick (a positive period +0x16 backs off 2 x
  period ticks, then 4..14 ticks forward), two passes each stopped within params 0x0C of the player or by the mover
  test; mode 0 within params 0x0E: count to fire_period, a 10-tick wind-up (counted from the same tick), then the
  hit-scan shot. **Creatures** (055F:0007): one record per object with id 2..30 (species table by id), within half
  the view range: the same with 400 ms searches, the species' speed / period / hop (+0x0C) / second wiggle (+3),
  stop distance params 0x02, attack every species +6 ticks if +0x0A (aggressive) with type +8 and power +7.
  Mover test (0600:10C5): zone id 1 blocks, id 2 frees, event zones get Z(zone, -mover), then the road grid and the
  solid objects (a wall-layer ray). Mines (2011:1859): class-1 items whose placeholder has id 800..809, armed when
  the object var is 1..3, within 50 on x and z: D(mine, 0x62) and 1000 x (19 - protection); against the player, the
  Beings and the creatures. Thrown items (07B9:1089, F10 / X): O(item, 2), 10 units a tick for 6 ticks, stopped by
  a Being within 40 or a wall, then shown there (no damage, as the original).
  Remake detail: a mover blocked within the stop distance is not drawn one step into it (the original draws the
  refused position for a frame).
- **`AgeGameplay`** (node on AgeMain): 70 ms ticks in the original order (tool, mines, stats, Beings, thrown items,
  creatures); buttons (GE's conventions): fire = left click / RT, only with the weapon armed ([0x813] = 2, F1; see
  "AGE: a click fires only an armed weapon"), F = use the tool on the aimed object in reach (a weapon is not a
  tool: F with a weapon selected switches it on / off) (O(item, 3) + A(obj, kind); aimed at nothing: F1), E = pick up / talk (A(being, 0x4D), refused by
  a hostile one) / touch (A(obj, 0x63)), X = throw, Tab / Q = next item / weapon, H / G or F7 / F8 = screen, 1 / 2 =
  preselected objects; the shell's dashboard buttons through AgeMain (`communicate`, `adjust_screen`,
  `toggle_selector`, `empty_selector`, `throw_selector`, `swap_preselected`). Aiming: the window centre (or the
  host's `aim_point()` / `view_rect()`), meshes by ray (`AgeGameplay.view_ray_dir`: through the camera's projection
  matrix; **fixed 2026-10-08**, "the laser shoots far above the pointer": `Camera3D.project_ray_normal` ignores
  `frustum_offset`, so with the classic / remade cockpits' off-axis frustum the ray left 178 / 124 px above the aim
  point at 900 px; the beams and the hit picture were drawn at the aim point, the hit was taken above it; the
  modern look was right. The original fires from (25, 120) / (294, 120) to the cursor, which is the aim point
  here; `test_age_play` checks it in the 3 looks), sprites and items by their sphere; `target_label()` is the
  info line, `hud_state()` the HUD contract. Pick-up has no reach limit (the original's click on an item has none);
  use / talk / touch need params 0x0A / 0x08.
- **Looks:** player shots: the classic look draws the original's two lines from (25, 120) and (294, 120) of the
  view to the aim in palette colour 1 for one tick, plus the original's hit picture (2OM.RXY rect 0x39, 32 x 28, in
  the live palette) at the target when it fits the view rows (1A7E:28A8..2A3C); the remake look: see "AGE
  leftovers" Shot looks (one distinct look per damage type, flying shots interpolated). NPC / creature shots
  (hit-scan, nothing drawn in the original): remake muzzle flash and a shot of the type's family flying to the
  player over two ticks; the wind-up shows a charging glow (remake look; the original shows nothing, see below).
  Mines and grenade / mine kills: ExplosionFX. **Hit flash** (2011:11A9..1259, DOSBox 2026-10-04): not red; the
  palette entries 0x10..0xDF (gradient ramps and the dashboard's 0x70 ramp) x 36/20, 52/20, 68/20 for one VGA
  retrace each, then back: the dashboard flashes gold-white for ~43 ms (`AgePalette.set_flash`, classic look); the
  remake looks show a short warm-white veil instead (`flash_on_hit` false: none, for screenshots);
  `player_hurt` feeds damage arcs. Beings and creatures are drawn between ticks in the remake look. The shot and
  explosion pools and shaders are warmed at attach. **No creature appears in sight** (GE's animal decision): a
  creature a script shows (M4_00's districts) while its place is in view stays hidden, without AI and unhittable,
  until it is out of sight (remake look only).
- **Death:** survival 0 -> nothing more hits, controls frozen; with the scripts the level runtime does the 15
  frames and M9_00 through AgeTravel (one owner); without them (free walk) AgeGameplay does the same through
  `AgeMain.goto_level`.
- **Save / cache:** `AgeGameplay.save_dict(state)` / `load_dict` (stats with counters, selector); NPC records are
  the runtime's (its cache snapshot); creature records go to `state` meta `age_gameplay_cache` when the level is
  left with EXTERN 4 and come back on re-entry.
- Screenshots `art/screenshots/age_gameplay_*` (`tests/age_gameplay_shot.tscn -- --game=age --sandbox`): creatures
  (Krab, Bouyonkub), the heavy laser, an NPC's shot, both looks; a grenade burst.
- **Shot range (found 2026-10-03, 1A7E:23C7..2419):** outside missile mode a player shot reaches its target only
  within 180 units of the view on EVERY axis; beyond, nothing is hit and no hit picture is drawn (the dose and
  O(item, 3) are still spent). `AgeCombat.in_shot_range`, `view_pos` (the missile camera in missile mode).
- **Wind-up (resolved 2026-10-04):** 0000:18CD is Borland's `_fmemset`; at the wind-up's start (2011:08D3..091D)
  the original compares the INT 1 / INT 3 vector bytes and, if they disagree (a debugger), zeroes 0000:0000..FFFE
  and exits: an anti-debugger trap, no screen effect (DOSBox: nothing on screen before the robot guard's hits).
- **Open:** NPCs shoot through walls as in the original (kept).

### AGE shell: cockpit / HUD, sounds, saves, menus, docs computer, intro (`games/age/scripts/shell/`, 2026-10-03)
Everything around an AGE level that GE's main.gd / Hud / Cockpit do for GE, as AGE's own pieces. `AgeShell.attach(host)`
(AgeMain.build after the scripts start; AgeRoomHost.build before the runtime starts) adds one `AgeShell` node.
- **Data:** `games/age/scripts/shell/make_shell_data.py` (reproducible, reads `../reveng age/export/`, `extracted/`,
  `../original age/*.IMD`) writes `games/age/data/shell/` (`shell.json`: 6-bit palettes, sheet RXY tables, HUD
  layout, docs DEC / ANI scenes with fps, intro ANIs, the intro menu lines; `<NAME>.idx` raw 320x200 indices;
  `video/*.IMD` the five logo videos unchanged), `games/age/data/music/{AGE,EMPIRE2}.wav`, `sounds/intro/*.wav`.
  Loader `AgeShellData` (also the font EMPIRE8.LET 6x8 with the full code page 437 and the speaker marks
  `{robot}` / `{alert}` -> ONE glyph each: 0xC8 / 0xCB at the start of a row, 0xC7 / 0xCC elsewhere, as the raw
  DAG bytes; DOSBox 2026-10-04, the remake drew a pair before). `AgeScreen` = a 320x200 index buffer + opacity
  mask (two R8 textures, `age_indexed.gdshader`: palette lookup, sharp bilinear, window = see-through), placed
  like the rooms (square pixels, centred, black around); helpers fill / blit / rows / text / pointer.
- **F2 = modern -> classic -> remade** (GE's three modes; `[display] cockpit` per game, the same setting as the
  rooms; `--hud=` for one run; Options' HUD type is picked up when the Esc menu closes). The host's classic look
  follows (`set_classic_look`), the room's look too (`set_look`). Camera: off-axis frustum centred on the
  dashboard's 3D view (classic: focal = .3DW header w3C pixels of the 90-row view, so ~77° across as the
  original, and the axis on the original's projection centre row 45 + (pitch w3A * 45 >> 7) = view row 33 for
  pitch -32: DOSBox 2026-10-04 shows M1_00's horizon on screen row 64 standing still, it was on the view's middle;
  remade: the 75° focal, centred), perspective in modern. AgeMain.view_rect() / aim_point() return the shell's
  (`AgeShell.aim_point`; AgeGameplay aims there). The classic sky's ramps now count from the view's top, two
  original rows per entry (they counted from the window's top, ~4.4 rows each). **Ground polygons** (classic look,
  `games/age/scripts/age_ground_polys.gd` `AgeGroundPolys`): the .3DW polygons filled flat on the ground in palette
  colour = their tag (DOSBox: Shade's roads in colour 10 under the models; the remake look has AgeEnvArt's roads).
- **Classic = the original dashboard** (`AgeClassicHud`): the 1OMPTEUR strips of 2OMPTEUR (top strip sheet rows
  0..30 at row 0, panel 32..111 at row 120) around the 3D view rows 31..119 (HELP.RXY 13), drawn in the level's
  LIVE palette: the art is painted in 0x70..0x7F, the day / night ramp, so the dashboard is warm brass by day and
  violet at night as in the original (`age_hud_classic_M1_00_night.png`). Readouts in the original's places
  (gameplay_ge_age.md §3.1 / §7). **All text is in the font's colour 1 (red)**: EMPIRE8.LET is loaded once with
  foreground 1 (`AgeClassicHud.C_FONT`; DOSBox 2026-10-04, it was white). Compass `%2s %03d %2s` at (5, 4),
  left-aligned, with the original's side-string table (`AgeHudState.compass_text_original`: "E  180  W", "S  216 SW",
  even its "ES" for 136..179; the modern / remade HUDs keep the octant letters); thermometer 84..123 x 3..7 (red share = heat / 20, blue
  the rest, a white cursor; 10 = centre); oxygen 168..207 colour 3, survival 96..311 colour 2, combat dose
  232..311 colour 1 (full bar = the maximum); counters (HELP 1 / 3 / 4 / 6 / 8): their lamp / icon (every
  non-ramp pixel) blinks off below the thresholds (heat outside 5..15, oxygen < 5, dose < 20, survival < 30);
  message counters (HELP 10 / 11) blink while monologue lines wait; the message strip (16..303 x 21..29, colour 1,
  centred, clipped); stasis double gauge (blue screen 0..19 at x 196..203, red weapon power 19 - screen at
  208..213); radar (1DEE:0000: a black box 17..68 x 137..187, objects single dots in their class colour at 64
  units a pixel, heading-up, the player a red dot at the centre (27, 25); off = the black box only); the selector
  screen (red while switched on, the item's name in dark as a stand-in for the 3D view), the preselected boxes,
  the info line (1DEE:0AA4: the selector item's name, red, centred on x 269, row 188; the hovered region's label
  in pointer mode; see "AGE DOSBox check step 3"). Not traced, so approximate:
  which exact colours / glyph rows the original uses for the bar fills and counters, the 2OM button-press sprites (the
  selector / preselected 3D object views: "AGE DOSBox check step 4"). Redrawn when something changes (at most 4 Hz else).
- **Remade cockpit** (`AgeRemadeHud` + `AgeRemadeScene extends RemadeScene`, GE's kit helpers and material
  library): the same layout redesigned in the gritty style of GE's remade cockpit: worn brass / gunmetal set per
  area (riveted header with the comm strip, gauge wells, compass and clock wells, frame ribs, vents, cable runs,
  soot; slanted pillars with hazard bands; console with the radar and selector housings, preselected wells over
  the 2 x 3 button bank, the stasis gauge with four rockers, empty / throw buttons, side consoles, fuses, grab
  handle, cable looms), rendered once into a transparent SubViewport; readouts in 2D over the housings (segment
  gauges with value tags, counter lamps, compass tape, the comm line with the speaker tag, radar with range rings,
  stasis bars, selector state, button labels, crosshair). **Clock dial** (remake addition, remade and modern
  HUDs): the time of day from AgeState.clock (noon at 90, 4 min per step) with a sun / moon.
- **Modern HUD** (`AgeModernHud`): floating compass tape, message line, clock, meters (Options "Numbers on the
  meters" / "Early survival warnings" apply), selector card, radar.
- **HUD state contract** (`AgeHudState`, for the gameplay agent): the shell reads it every frame from
  `AgeScriptStats.of(state)` (the gameplay's AgeStats: heat 1, oxygen 2, survival 3, dose 5, screen 6, radar_on),
  `AgeSelector.of(state)` (selector / pre1 / pre2 / armed), `host.gameplay.target_label()` (the remake HUDs'
  info line; the classic one shows the selector item), and
  optionally `host.hud_state()` / `host.gameplay.hud_state()` -> Dictionary overriding any key (heat, oxygen,
  survival, combat, screen, selector, pre1, pre2, active, info, radar [{x right, z ahead, colour}], radar_on,
  radar_fill, message, speaker, messages_waiting, clock, night, dead, missile). Radar fallback
  (`AgeShell.radar_dots`, 1DEE:0000): the level's drawn objects in ALL.DAT's radar id ranges (k = colour), within
  1728 units (27 << 6) on both axes, at most 20 in object order, turned heading-up with the original's integer
  sin / cos maths, once a second; the remake HUDs scale from the same range (`RADAR_UNITS_PER_PX` 64).
- **Inventory screen** (2026-10-08; `AgeInventory`, `games/age/scripts/shell/age_inventory.gd`; until then nothing
  listened to the `inventory` action in AGE, so I / pad Y and the INVENT. button did nothing): the original's F5
  screen (1A7E:0293). Opened by I / pad Y (the remake's F5 stays quick save) or the INVENT. button (HELP.RXY 21) in
  pointer mode; not in 2D, missile mode, dead or after the end. Closed by I, Esc / pad B, the right button or (as
  the original, 1A7E:11D3) a click on INVENT.; pointer mode is restored (1A7E:22C2). 20 grid cells + the three
  slots; the grid keeps each item's cell (the record's +6 byte: `AgeSelector.grid`, saved; new items take the first
  free cell, 1A7E:039E..056B). Drag (or click, then click) to move; a drop on an occupied cell swaps; keyboard /
  pad: arrows + Enter / A (remake addition). The world stops while it is open; only the environment tick runs
  (heat / oxygen / screen, 14D0:0109 every 21st pass of the original's unpaced loop; the remake: every 70 ms). On
  closing the slots take what was put in them and the selector item is switched off (A(item, 0x55)) whenever it
  was on, changed or not (1A7E:20B2..21CD). F2 (`AgeClassicHud.inventory`): the frame 5..314 x 3..86 bevelled
  with colours 7 / 6 / 5 / 4, two rows of ten 27 x 36 cells (x = 10 + 30 i, rows 7..42 / 47..82) filled with 4,
  each with the item's model turning in the live palette (centred on its vertex mean, 1A7E:0A94..0C2B), the
  dashboard slots as drop targets, the original pointer. Remake estimates in F2: the grid views' distance factor
  (28) and turn speed (0.7 rad/s, the original's is unpaced), the focus ring (colour 15) and the held item's red
  cell (colour 1; the original drags the model under the pointer). Remade / modern: a panel with the remade art
  turning, names, the slots labelled (5 languages). Not ported: dropping a dragged item on the F10 throw button
  (1A7E:11E2). Screenshot option `--inventory`.
- **Pointer mode** (right button in classic / remade, as GE): the 34 HELP.RXY regions, labelled with the
  documentation computer's TABLEAU titles in the current language (the original's own help); clicks:
  `AgeShell.HOTSPOT_ACTIONS` (next line, look, radar on/off, preselect swap, selector, empty, throw, missile,
  inventory, menu, outside view, docs, communication, screen +/-), through host methods when they exist
  (`toggle_selector`, `empty_selector`, `throw_selector`, `swap_preselected(k)`, `missile_mode`, `communicate`,
  `adjust_screen(d)`), else the Controls actions / the stat word. A click plays CLIK1. Classic draws the original
  pointer (2OM frames) into the screen; remade outlines the housing with a tooltip. **A click on the 3D view**
  (region 13; 2026-10-08, before it left pointer mode) acts at the pointer as the original (1DEE:17D8..180B ->
  07B9:1D37 with [0x809] set, once per press, pointer on view rows 31..120): the object under the pointer is
  picked (CLIK1 when there is one, 07B9:1D8B) and, by [0x813]: weapon armed -> fired at the pointer (the beams
  run from the guns to the pointer), tool on -> used on it (out of reach: the message), nothing active -> picked
  up / talked to / touched (`AgeShell.click_view` -> `AgeMain.click_view` -> `AgeGameplay.click_view`, which
  aims through the pointer with `aim_override` for that click only). Pointer mode stays on; the right button
  returns to steering (14D0:064E toggles [0x809]). In steering mode the original's 07B9:1D37 only names the object at
  the view centre (07B9:1F1F skips the actions), but the per-tick player routine fires there (07B9:0733..081D, see
  "AGE: a click fires only an armed weapon"). Check: `test_age_play` (classic and remade).
- **AGE: a click fires only an armed weapon** (user bug 2026-10-13, "I have no weapon armed but I still shoot on
  click"). The original has two fire sites, both behind [0x813] = 2 (the selector's weapon switched on with F1 /
  the selector button): steering mode, 07B9:04CB (the player tick, from 14D0:0781) at 0733..081D: the left button
  down ([0x2354] = 1), [0x809] = 0, [0x813] = 2, a selector item, not a mine (kind 8), the cost <= the dose: the
  cursor is put at the view centre (160, 66), 1A7E:2305 fires, O(item, 3) (this is also the missile's fire, its
  view runs the same tick); pointer mode, 07B9:1D37 at 1FBF (the same tests, at the pointer). With [0x813] = 1 a
  pointer click uses the tool (1F2B), with 0 it picks up / talks / touches (2092); in steering mode the click
  then only names the object at the centre (1F0F..1F28). Nothing arms a weapon on a click. The remake used to
  auto-arm in `AgeCombat.fire` (GE's convention), so a click / RT with a weapon merely selected switched it on and
  fired. Now `AgeCombat.fire` and `AgeGameplay.fire` refuse unless armed = 2: no arming, no cost, no beams, no
  sound, no O(item, 3); `use_on` refuses a weapon (only [0x813] = 1 uses, and an armed weapon is 2), so F with a
  weapon selected switches it on / off instead. Every path goes through these: the steering / modern-look left
  click and RT (the `fire` action), the pointer-mode view click (`click_view`), the missile's fire. Remake
  choices kept: one shot per press (the original's routine tests the button each 70 ms tick); the steering
  click's "naming" is the info line, always shown. Check: `test_age_play` (`_click_arming`: classic / remade /
  modern looks, steering and pointer modes, the selector empty / weapon not armed / tool on / weapon armed, plus
  the `fire` action), `test_age_rules` (fire not armed refused, a mine armed never fires).
- **Message line:** the runtime's `message_line(text, speaker)` (monologues, MSG) or `host.show_message` (3 s, 6 s
  in 2D); the scripts' AgeMonologueStrip and the host's placeholder labels are hidden. Every line goes to the
  message log (L). 2D rooms: the original's box at the top, two rows split at `\`, in EMPIRE8.LET with the
  speaker marks (« » for a Being, the robot / alert glyphs) in classic, a plate in the remake looks.
- **Sounds** (`AgeSound`, replaces the scripts' stand-in AgeScriptSound on the runtime's `sound_requested`):
  SOUND numbering 1..99 level table, >= 100 ALL.DAT table (100 CLIK1, 101 EXPLO, 102 CHOC1, 103 CHOCMOU, 104 CHOC,
  105 LERT), 0 stop, > 0x7F silent (music-driver effects; no in-game driver); the name's digit is the priority (a
  lower one does not interrupt, 031F:0004); one channel; rate -> pitch, count = repeats (0 = until cut); at the
  object in 3D (`host.play_sound`), flat otherwise. Host events: dashboard clicks CLIK1, the stat alarm LERT
  (heat out of 5..15 or oxygen 0, once as it starts). Room sounds: the room host's runtime goes through the same
  hook.
- **Music (remake choice):** GE's decision is "the original's own music, as the original plays it"; AGE's game
  has none (EMPIRE.EXE has no MDY player), so the game stays silent (`music = ""`, test_game checks it), and
  the intro plays the AdLib songs as the original did with an AdLib card (EMPIRE2 under the logo, AGE under the
  title and the cockpit menu), following the music on / off setting (M) and volume.
- **Save payload** `AgeSave` (`systems.save`; files `user://age/save_NN.json`, `autosave_N.json`, version 1):
  `level`, `state` (AgeState.to_dict: items, gvars, stash, clock, re-entry code, flashes, view mode, timers and
  the per-level cache), `stats` (+ `stats_full` = AgeStats.to_dict), `selector`, `current` (the live level in
  AgeLevelRuntime.snapshot()'s format, or the world objects / zones when there is no runtime), `player` (position,
  yaw, pitch), `extra` (host.save_extra()), `time`. Loading = the original's (116C:3543 -> EMPIRE.TRS): `prepare`
  restores the state and stores `current` as the level's cache entry, `AgeMain.enter_level` builds the level whose
  runtime restores it like a cached level (re-entry code + 89), then `apply` places the player (and restores the
  objects itself when there is no runtime). The slot picker names the level (`label_of`, "M1_00 Shade, ...").
  Save is greyed while dead, after the end, in 2D scenes and in missile mode (the original's menu rule).
- **GE QoL carried over:** autosave (rotation of 3) 1.5 s after entering a 3D level and just before every level
  change (runtime `level_requested`, AgeState `travel_requested`); quick save / load F5 / F9 (F9 twice in play);
  focus pause; confirmations (PauseMenu); the death / ending menu: in the epitaph room M9_00 the menu opens after
  3 s with "Load last autosave" first (and comes back when closed); in the ending M2_01 on a click (step 8); a 3D death without
  the room opens it after 4 s. Esc in 2D rooms opens the menu (the arrival M3_00 keeps its skip to M1_00).
- **Shared PauseMenu made game-aware (GE identical):** the title is the game's (GE keeps "GALACTIC EMPIRE"),
  the objective comes from the parent's `objective_line()` when it has one (AgeShell: none), the Journal button
  only for GE (or a parent with `open_journal`), the slot / autosave label uses the payload's `label_of` when it
  has one, a language change also relocalizes the game's own state. `I18n.ui` falls back to GE's
  `res://data/lang/` when the game has no UI strings of its own (AGE showed raw keys before).
- **Documentation computer** (`AgeDocsComputer`, F4 or the dashboard button; the game waits): pages
  `docs_computer/pages_<L>.json` by the game language (5). Classic = EMPIRE 0C52 as traced: 2OMPTEUR.CLT, the
  dashboard strips stay, ECRANDOC at row 31, pointer confined to rows 31..119 (whole screen in Initiation);
  menu button 132..153 x 105..117 pops the current menu at x 160 centred on row 110 (box colour 4, bevel 7 / 6,
  8-px lines, text 15; width / height as 0C52:0004); red arrow 156..180 x 105..117 quits; section text title at
  (24, 51) colour 15, lines colour 1; welcome / planet texts centred from row 40. Scenes: FORMEC (suit + the
  module's ANI), ARMES (weapon + firing loop), 2CARTES (continents + the city's ANI), 2SYSTEME (system + the
  planet's ANI), ANI at their own fps. Initiation / Controls: hovering a dashboard region shows its TABLEAU help.
  Keys: Tab / Enter menu, arrows, Enter pick, Esc / right button back; pad D-pad / A / B. Remake look: the same
  pictures upscaled (Scale4x, room_remake.gdshader) beside modern text and menu buttons (focusable).
  Approximate: the welcome lines' typewriter timing (1.5 s per line), the pop-up's zoom, which DEC planes go with
  which page. `--docs=section[:item[:menu]]` opens it for screenshots.
- **Intro** (`AgeIntro`, `games/age/scenes/age_intro.tscn`, `systems.intro`; a new game: AgeMain with no level or
  the menu's New game; `--skip-intro`, `--intro-stage=videos|logo|scroll|vaisso|title|menu`): the logo videos
  (the IMD files decoded here: frame 0 raw, then pure deltas, 30 fps), white flash + EXPLO, 2OGTOM + COME ~5 s
  (skipped in German), JSCROLL (parallax over 2FOND2, FUSEE looped), JVAISSO (over 2FOND1), 2TITRE (over
  2PLANET, 14 fps), the cockpit menu (2OMODO, the strips slide in, the line under the pointer's column in the comm
  window: < 120 guided tour = the docs computer then the game, > 200 start, between "your turn"). Left out as for
  GE: launcher questions, 2DEMO / DEMO.EXE, the GRILLE copy protection. Not drawn: the 3D ship of JSCROLL
  (M0_00.3DW); the parallax steps and scene lengths are approximations. Any key skips a part, Esc to the menu.
- **Done since (see "AGE leftovers"):** the missile camera, the objective / journal / hints; the hit flash (see
  "AGE DOSBox check step 2"). **Not done:** the selector's 3D object view (while a weapon is armed the classic
  selector screen is filled red, as the original, with the name in dark).
- **Check:** `tests/test_age_shell.tscn -- --game=age` (117 checks): data, font, sounds, the three HUDs and F2,
  classic pixels (strips, window, bars, compass, message, radar, blink, live palette), remade set (surfaces,
  materials, housings, frustum), pointer buttons, message line, save / load round trip with the level cache,
  the Esc / death menu, the docs computer in 5 languages and both looks, the intro (IMD decode, ANI scenes,
  menu). Screenshots `art/screenshots/age_hud_{classic,remake,modern}_M1_00.png`, `age_hud_classic_M1_00_night.png`,
  `age_hud_remake_M4_00.png`, `age_hud_{classic_pointer_docs,remake_pointer_selector}.png`,
  `age_hud_{classic,modern}_room_M6_00.png`, `age_docs_{classic,remake}_*.png`, `age_intro_*.png`
  (`--pointer-hotspot=N` = pointer mode on region N).

### AGE DOSBox check step 2: combat, oxygen, night, start view (2026-10-04)
The original in DOSBox 0.74-3 (cycles fixed 20000, SB16; edited saves; 70 fps ZMBV captures decoded frame by frame)
against the remake; notes in `../reveng age/docs/player_travel_story.md` §6, side-by-sides
`art/screenshots/dosbox_age_*` (step 2: `_M1_00_start_step2_sbs`, `_M1_00_h126_sbs`, `_M1_00_night_sbs`,
`_M4_01_sbs`, `_bar_msg_sbs`, `_hit_flash`, `_shot_lines`, `_oxygen_out`). Check: `tests/test_age_dosbox2.tscn`.
- **DOSBox runs the game ~9x too fast at 20000 cycles:** ~130 game ticks a second (turning 6 degrees a tick turns
  ~720 degrees a second; oxygen -1 every 350 ticks takes 2.3..2.65 s; the arrival's 54 s took 7.5 s in step 1).
  The main loop (14D0:06E3) runs min(elapsed / 70, 5) + 1 ticks per frame from an RTC-interrupt counter
  (21A9:1DCE); in DOSBox it always gives 6. So DOSBox times are not the design pace; the remake keeps 70 ms ticks.
- **Start view (M1_00):** the remake's camera was wrong in every scripted 3D level: the scripts' `CutsceneCamera`
  entered the tree before the player and Godot made it current (a plain 75-degree perspective): the "brown slab
  overhead" was CASINO (the Astroshuttle 23 units from the start, 15..35 units above the eye), seen through it.
  `AgeMain.build` now makes the player's camera current. Position, heading 180, pitch (projection centre row 33)
  and the laser item then match the original to the pixel.
- **Classic look, segment repeaters** (1DEE:1E43..222F): a pool of 20 copies in all, placed each frame within a box
  of view range x params word 0x32 >> 4 around the player (M1_00: 450 units), only on segments with x1 == x2 (the
  other branch tests x the wrong way round: no copies on horizontal or diagonal segments; DOSBox: no tree on the
  plaza's z = 2900 edge), at (lo / spacing truncated) x spacing + spacing then every spacing below hi
  (`AgeMain.update_repeater_pool`; the remake look still draws every copy). Trees seen from the start at headings
  180 and 126 now match.
- **Classic look, view range** (2CAA:003E): an object is drawn only while |dx| and |dz| < its radius (header word 5
  / sprite radius) + the view range (`AgeMain.update_view_range`); the far districts and birds are gone.
- **Base colours:** a 3D level's entries 0..15 are not its CLT's but EMPIRE.EXE's table for its planet (116C:0003:
  DS:05A4 planet 1, 0574 planet 2, 05D4 planet 4, 0544 otherwise; `AgePalette.PLANET_BASE16`); DOSBox M1_00 road
  colour 10 = (27, 15, 29), not JOUR_1's (24, 13, 26); M4_01 road colour 9 = (14, 6, 0). M1_01's walls 9 / 13 match
  too (its road colour 11 not seen: the direct start draws M1_01 garbled).
- **Night** (1DEE:0E50): entries 4..14 = the saved colours (the base table, or a PALETTE op's) x (64 - w) / 64 per
  6-bit channel: half at night (M1_00 road (13, 7, 14) at clock 270, as DOSBox). Done in `AgePalette.set_weight`
  (both looks).
- **Sub-levels** (level number != 0: M1_01, M4_01, M2_01, M2_09; 116C:1794..18E6): JOUR_p / NUIT_p are not loaded;
  the sky ramp is filled with base colour [world +0x36] and the ground ramp with [+0x38], so the classic sky is
  flat (M1_01 / M4_01 / M2_01 black, M2_09 colours 8 / 5; DOSBox W401: black). `AgeMain.sub_flat`, classic only (the
  remake look keeps its skies).
- **Combat:** the wind-up shows nothing (anti-debugger trap, see "AGE gameplay"); a hit flashes the palette (gold-
  white dashboard, ~43 ms), shows "ATTACKED! n"; NPC shots are invisible; a player shot = two red lines (colour 1)
  from (25, 120) and (294, 120) to the aim for one frame (as the remake), the aim a green box and the selector
  screen red while a weapon is armed (the classic HUD now fills it red; step 3: whenever the item is switched on).
- **Oxygen out:** see `AgeStats` above (measured 72.6 survival a second at DOSBox speed = 0.52 a tick; the remake's
  4 clamp calls a tick kept: 1 a tick, 15 s).
- **2D rooms:** a hotspot click's MSG (the bar, Manuelle) shows in the top box for 6.0 s, as the remake.
- **Save format** (`EMPIRE_n.SAV`, for edited saves): clock [0x96F] u16 at offset 2130; player stats 7 x u16 at
  the last 1234 marker - 22 (heat +2, oxygen +4, survival +6, dose +10); the player's position that counts is
  object 1's record in the objects section (x, y, z as s32 units, found after its index / flags), not the header's.

### AGE DOSBox check step 3: classic radar, info line, gradient rows (2026-10-04)
Three classic-look (F2) differences from step 2, fixed from the asm and the step-2 captures (no new DOSBox run);
side-by-sides `art/screenshots/dosbox_age_M1_00_{start,h126,night}_step3_sbs.png` (original | before | after) and
`dosbox_age_gradient_rows_sbs.png`; checks in `tests/test_age_dosbox2.tscn` (section "classic radar, info line,
gradient bands"). Docs: `../reveng age/docs/gameplay_ge_age.md` §7.4 / §7.5, `format_3d.md` §1.
- **Radar (1DEE:0000).** Switched on: the 54 x 51 buffer (a copy of the screen at (16, 137) taken at level load,
  116C:2244) gets columns 1..52 x rows 0..50 filled with ALL.DAT radar word 0 (= 0, black), so the 2OMPTEUR grid
  lines never show; each listed object is one pixel at (27 + (X >> 6), 25 - (Z >> 6)), kept for 1..51 x 0..50;
  then a colour-1 pixel at (27, 25) (the player), and the buffer is blitted. Switched off: screen 17..68 x
  137..187 filled black, no dots. The list (rebuilt every 21 calls, redrawn at most once a second): objects with
  instance flags 0xC000 (drawn + radar-marked: the loader marks every object whose id is in one of ALL.DAT's 15
  ranges, 116C:24D4; the unused (0, 0) entries mark id 0, colour 4) within 27 << 6 = 1728 units of the player on
  both axes, in object order, at most 20; colour = the first range k holding the id (37 -> 1, creatures 2..30 ->
  2, Beings 31..60 -> 3). Turned by the player's yaw word with the sine / cosine tables DS:10BC / DS:0DEC (16384
  scale): Z = (dx sin >> 14) + (dz cos >> 14), X = (dz sin >> 14) - (dx cos >> 14), dropped unless |X|, |Z| <= 1728.
  DOSBox M1_00 start (heading 180): MEDUSE2 (creature) green at (24, 15), the merchant (Being 32) blue at (11, 29);
  MOTO2 (Being 33, 1712 units to the side) lands on column 0 and is not drawn: exactly the three dots of the
  capture. Missile mode: shift 8, the spheres and the FORMEC (unchanged). `AgeShell.radar_dots`,
  `AgeClassicHud._draw_radar`; `RADAR_UNITS_PER_PX` 10 -> 64 and `RADAR_RANGE` 260 -> 1728 (the remake HUDs'
  radars scale from those and saw only ~16 m: they now cover the original's range).
- **Info line (1DEE:0AA4, the selector redraw).** 224..314 x 188..195 cleared to colour 0, then the SELECTOR
  item's name (ALL.DAT message [item +2]) in EMPIRE8.LET, colour 1 (the font's red), at x = 269 - 3 x length,
  y = 188; nothing while the selector is empty (the M1_00 start: the laser still lies ahead). The aimed / clicked
  object's name is not shown there: 0FA4:0CC0 builds it ("%s", "%s (%d)" with units for subtypes 2 / 4 / 12, a
  Being's "Life:%s (%03d/%03d)" with debug on) and 0FA4:081B puts it in the top message strip. The classic HUD
  showed the gameplay's target label there ("Laser E" = the item lying ahead). The selector screen (1DEE:083A)
  is filled with colour 1 whenever the item is switched on ([0x813] != 0: a tool on or a weapon armed), else 0,
  then the item's object view is drawn (not rotating; ported in step 4). Pointer mode keeps the hovered
  region's label in the info line (remake addition). The remade / modern HUDs keep the target label.
- **Gradient faces (350F:04DF).** Colour >= 16: entry (colour & 0xF0) + shade, the shade counted in SCREEN ROWS
  from the polygon's first drawn row (its top, clipped to the view): flag nibble 0x00 = min(r, 31) / 2 (two rows a
  step, then the darkest), 0xC0 = min(r, 63) / 4, 0x40 = (31 - min(r, 31)) / 2, any other = ping-pong 0, 1 .. 15,
  14 .. 1 one row a step (period 30). The data use 0x00 (flags 0..2) and ping-pong (16..19, 33) only, all on the
  0xD0 ramp. DOSBox (missile view of EGLISE's spire): 142, 130, 113, 101, 85 = entries 0xD0.. one a row. The remake
  spread the ramp over the face's height; now `Model3D.build_mesh_v5` stores each face's corners in CUSTOM0..2,
  the classic shader projects them in the vertex stage (near-plane clipped) to find the face's top row and counts
  rows from FRAGCOORD; AgeShell feeds the grid (`classic_rows` = original rows over the viewport, `classic_row0`
  = the view row at its top; 0 outside the classic look = the old ramp). Godot's clip y points down the screen in
  the vertex stage here (measured on a shot); `Grad.DOWN4` (0xC0) is new. GE is unchanged: its models use EGA
  colours 0..15 only and its original has no gradient fill. The remake look keeps the height-relative ramp.
- **M4_01's striped tower** (`dosbox_age_M4_01_sbs.png`) is NOT a gradient: it is COLONE (flat colours 9..14),
  drawn on every other row with black between: the far-object interlace, ported in step 5.
- **Not done here:** the selector / preselected 3D object views and the M3_00 band's row banding: done in step 4.

### AGE DOSBox check step 4: dashboard 3D object views, M3_00 band rows (2026-10-04)
From the asm and the step-2 captures (no new DOSBox run). Side-by-sides `art/screenshots/dosbox_age_selector_views_sbs.png`
(original `dosbox_age_shot_lines.png` | remake F2, Laser E armed) and `dosbox_age_M3_00_band_rows_sbs.png`; remake
shots `age_item_view_{classic,remade}.png` (`tests/age_item_view_shot.tscn`, windowed via `godot_bg.sh`). Checks in
`tests/test_age_dosbox2.tscn` (section "dashboard 3D object views, M3_00 band rows"). Docs:
`../reveng age/docs/gameplay_ge_age.md` §7.4.
- **The views (1DEE:0AA4 -> 1DEE:083A x 3; `AgeItemView`, `games/age/scripts/shell/age_item_view.gd`).** Per slot
  (selector `[0x80D]`, preselected `[0x80F]` / `[0x811]`): the rect is filled (selector 232..302 x 135..181 with
  colour 1 while `[0x813]` != 0, else 0; preselected 125..139 / 169..183 x 131..146 with 0; an empty slot = the
  fill only), then the item's model (its record +0 -> the model table) is drawn by the scene painter 2B22:0091 in
  the view rect DS:094C = 234..302 x 135..181, DS:0954 = 125..139 x 131..146, DS:095C = 169..183 x 131..146 (the
  projection centre (w >> 1, h >> 1) of it, pitch `[0xD30]` forced to 0, the level's focal `[0xD2E]`), with a fixed
  identity camera (`[0x3430]`) and a scratch instance (`[0x246A]`) whose frame is the identity (31D2:051C type 0;
  318F:00CA only re-orthonormalises it): **the cockpit views do not rotate** (the three DOSBox frames of
  `shot_lines` are identical; the screens are redrawn only when `[0x967]` is set by a selection change; the
  inventory's rotating grid is 1A7E's, not this). Placement: x = -(sum x / n), y = -(sum y / n) (truncated
  means), z = R x scale / 2 with R = the largest |coordinate| over the vertices (31D2:06E8), scale 16 (selector) /
  32 (preselected): Laser E (LAZLEGER, R 10) sits at (2, 2, 80). During the draw the model's w7 (+0x14) is -1 and
  w6 (+0x18) 0 (no draw limit, no LOD switch: every group drawn), `[0x13B4]` = 1 (the normal fill 350F:07FB, never
  the interlaced one; gradient faces still band per row). No frame of its own: the 2OMPTEUR art around the screens.
- **Remake:** each view is a SubViewport (own world, the original pixel size 69 x 47 / 15 x 16, nearest-scaled)
  with the model's `build_mesh_v5("all")` and a copy of the level's flat palette material (its own row grid:
  47 / 16 rows from the view's top), drawn under the classic HUD's pixels through a window; a composite shader
  (`age_item_view.gdshader`) paints the empty pixels with the fill's live palette entry, so the pointer stays on
  top and the hit flash / night tint the views as the VGA DAC did. Measured against DOSBox (`shot_lines`): rows
  match exactly (146..163, the front face from 153), the left edge too (247); the right edge was 3 px wider (280 vs
  277): the views' nudged frame, fixed in step 6. The dark name stand-in is gone (the
  info line keeps the name).
- **Remade cockpit:** the selector and preselected screens show the item's remade art (`Model3D.instantiate`, the
  art scene's remake look), lit and turning slowly (a remake choice); the names moved to the screens' bottom.
  The modern HUD is unchanged.
- **M3_00's 3D band** (`AgeRoomHost._update_band_rows`): the band's flat material gets `classic_rows` = the room's
  view height (150) and `classic_row0` = 0 (the band's top row clips the faces), so its gradient faces (VAISSEAU,
  BAR, EXPRESS, LAZFIX, VIADUC...) band one ramp entry per screen row as in the 3D levels; 0 in the remake look.
- **Lead for M4_01's striped tower:** the far-object interlace (2B22:0531 -> 350F:0CB4), ported in step 5.

### AGE DOSBox check step 5: far objects interlaced (2026-10-04)
From the asm and the step-2 capture `dosbox_age_M4_01.png` (no new DOSBox run). Side-by-side
`art/screenshots/dosbox_age_M4_01_interlace_sbs.png` (original | remake F2 before | after); checks in
`tests/test_age_dosbox2.tscn` (section "far objects interlaced"). Docs: `../reveng age/docs/gameplay_ge_age.md`
§7.4, `format_3d.md` §1.
- **The test (2B22:0531..0546, per object in the painter 2B22:0091):** `[0x435F]` = 1 when depth - radius >
  `[0xD22]`; depth = the view-space z of the object's origin (3316:0164, original units, no pitch: the pitch is a
  projection-centre shift), radius = model +0x12 (header word 5). `[0xD22]` = low word of (view range `[0xD26]` x
  `[0xD32]`) >> 4 (2CAA:01E4, when the visible list is built). `[0xD32]` = 12 with `[0x277E]` (high detail: config
  `[0xA3C]`, default 2 = auto from a CPU benchmark, 21A9:1AAC; DOSBox runs high detail, its repeater spacing is the
  high-detail 100), 8 in low detail (10C3:0854, 116C:12A6, 14D0:05CF), 16 while the missile flies (07B9:035E).
  `[0x435F]` is cleared after each object (2B22:0A20), so ground polygons are never flagged.
- **The fill:** both polygon fills 32D0:0000 / 32D0:01C4 call 350F:0CB4 instead of 350F:07FB when `[0x435E]` (never
  set) or `[0x435F]` is set and `[0x13B4]` = 0 (`[0x13B4]` = 1 for the dashboard views 1DEE:09E3 and
  around other draws at 14D0:0E92 and in 1A7E, not traced). 350F:0CB4 starts at the polygon's first row made ODD (cs:[8] is 0 and never written: GE's "Half"
  toggle that flips it is gone) and steps 2 rows: odd view rows = even screen rows (view row 0 = screen row 31;
  DOSBox M4_01: rows 32, 34 .. 76). The skipped rows are not written: what was painted before shows (the black
  M4_01 sky, farther objects). The colour is `colour & 15` flat: no gradient ramp (and no edge blend). Lines
  (2 points: 27B1 / 2A59 / 2B16), single points, degenerate quads (2524:0622) and sprites (blitted by 2524:044D
  from 2B22:06E1) are never interlaced.
- **Remake** (classic look only): `AgeMain.update_far_interlace()` runs every frame, takes each drawn polygon
  object (and its LowDetail child, and the repeater pool's copies), computes its depth from the current camera and
  sets the per-instance shader uniform `far_interlace` (`age_palette_flat.gdshader`), which discards even view
  rows (`classic_rows` / `classic_row0` grid) and draws entry `UV2.y` = colour & 15 (`Model3D.build_mesh_v5` now
  stores it; lines get -1 and are never interlaced). `far_threshold()` = world view range (+0x28) x 12 >> 4 (16 in
  missile mode). Leaving the classic look clears every flag. M4_01's start: COLONE 11 at depth 600 (600 - 100 >
  450) interlaced, COLONE 6 at depth 300 solid, as DOSBox, to the pixel (stripe rows and colours 133/214 match).
  M1_00's start has no flagged object in view (threshold 675; its pooled trees are always within 450).
- **Not modelled:** the original's view range `[0xD26]` adapts to the frame rate (14D0:0BD3..0CF0, every 6th frame:
  6 frames > 714 ms -> -30, not below 300 (450 in missile mode); < 555 ms -> +30 while below 900), like GE's
  "Optimal mode"; the remake keeps the world's value for the culling, the repeater box and this threshold.
- **Selector view width (step 4's open 3 px):** rechecked, not found. 1DEE:083A's placement is as ported (x =
  -(sum of vertex word 0 / n) = 2, y = -(sum of word 2 / n) = 2, LDIV truncating; z = R x 16 / 2 = 80); 3316:039F
  divides x and y by z with the same focal (cs:[0xA0A]). LAZLEGER's body (x -10..3 at z -5..-3) then spans
  246.7..281.0 at focal 200: the remake's 247..280 is that geometry; DOSBox's 277 would need the x = 3 vertices
  at x ~ 1.5 (or a focal ~180 on x only, which the M1_00 3D view contradicts). Not a rounding detail of the
  painter; the cause was the frame (the model actually drawn): positive coordinates lose one unit, step 6.

### AGE DOSBox check step 6: the story replayed in the original, the selector views' frame (2026-10-04)
The original in DOSBox 0.74-3 played from a new game to the fortress with the debug menu (C+A+I, Ctrl+O: illimited
life, no collision, Display Vars) and teleports by edited slot saves of 3D levels; notes in
`../reveng age/docs/player_travel_story.md` §7 (the procedure, every beat, the variables at each stage), §3 rows
1..14 marked DOSBox-confirmed. Screenshots `art/screenshots/dosbox_age_story_00..21_*.png` (the key beats and two
Display Vars pages), `dosbox_age_selector_frame_step6_sbs.png` (selector screens, DOSBox | remake F2). Checks:
`tests/test_age_play.tscn` (objective stages on the original's own variables), `tests/test_age_scripts.tscn`
(the ship's five routes), `tests/test_age_dosbox2.tscn` (section "step 6").
- **Story order: as the scripts at every step** (bar -> Teknos -> bar -> church 1 (no variable) -> ship -> desert:
  the Priest, Monh -> church 2 -> palace (Lonasi's proposition) -> prison (Saar Soufi) -> church 3 -> desert: Monh
  gives the DARC -> M4_01: the DARC used three times on CERBER -> ship -> Teknos (the bomb) -> ship -> M2_00). The
  gvar effects read from the saves match §3; `AgeJournal.stage` gives bar, factory, bar_again, church, hermit,
  back_church, palace, prison, freed, monh, robots, darc_back, to_fortress, fortress on them: no change needed.
  M5_00's routes as replayed (desert / church / desert / Teknos with gvar45 cleared / fortress) now tested.
- **gvar100 consumed by the level load (fixed):** [0x254F] (gvar100) is the level loader's "play the M2_09 BIT01
  interlude first" flag (0357:1506 -> 1591..15A3, the SQ switch's flag): M5_00's drop at the fortress sets it, the
  next level load plays 0357:000D and clears it (a save's load clears it too, 0357:1552); DOSBox: the M2_09
  interlude played (1BIT01's red clouds, "Loading..."), then M2_00 with gvar100 = 0. `AgeLevelRuntime.start` now
  clears it. The interlude itself was ported in step 7 ("AGE step 7").
- **The selector / preselected views' frame (fixed; step 4's open 3 px):** the scratch instance's frame is the
  identity re-orthonormalised by 318F:00CA -> 318F:000A, which nudges a row of length >= 16384 down by v >> 13
  (16384 -> 16382); the vertex transform keeps (c x 16382) >> 14, an arithmetic shift: every positive model
  coordinate loses one unit, 0 and the negative ones are kept. One unit is 3..5 px in a dashboard screen. Four
  DOSBox selector captures (Laser E, Tekno pass, Rachnou pass, D.A.R.C) match to the pixel with it (their right
  edges 277 / 277 / 284 / 292; without it 281 / 280 / 288 / 294; left edges and rows already matched).
  `AgeItemView.classic_frame_coord` / `classic_frame_model` (the view's mesh; placement and R still from the
  model's own vertices). The views' lines are now one pixel wide (`classic_line_w`: 0.45 px half-width at the
  view's depth; `Model3D.build_mesh_v5(which, line_w)`), they were the 3D levels' 0.64-unit quads (2 px there).
  Residual: polygon edges can differ by one pixel (the original truncates the projected vertex and fills its own
  span rule; Godot covers pixel centres): Laser E's right edge 278 vs 277.
- **Original behaviour noted (not ported, no remake change):** the 3D message line keeps "ATTACKED! n" / the
  temperature alarm while they repeat, hiding a Being's dialogue lines (Monh's were unreadable among the
  octopuses' gas attacks); in M1_01 Ctrl+S and the menu's SAVE did nothing; a first talk with Saar Soufi under the
  temperature alarm showed no line and its AFTER never fired (a second one after resetting the heat worked; not
  traced). The debug list: 1 Illimited life sets the stats once (the heat came back), 3 Display Vars shows gvars
  1..45 / 50..94.
- **Not replayed:** the optional audience and the side branches. The ending was replayed in step 7.

### AGE step 7: the M2_09 fortress interlude; the ending replayed in DOSBox (2026-10-04)
Check: `tests/test_age_interlude.tscn -- --game=age` (48 checks). Shots: `tests/age_interlude_shot.tscn` (the
timeline stepped: `--steps=8,107,...` pass_step calls, `--hud=`); `art/screenshots/dosbox_age_interlude_M2_09_
classic_sbs.png` / `_remake_sbs.png` (DOSBox `S W2 SQ` at 20000 cycles | the remake at the same moments; the
classic sheet's last row is step 6's `dosbox_age_story_21`), `age_interlude_M2_09_{classic,remake}_{ship,slide,end}.png`.
- **What the original does** (0357:000D, read for this; `../reveng age/docs/gameplay_ge_age.md` "0357:000D"): the
  level loader plays it when gvar100 ([0x254F]) is set and clears it; only M5_00's drop at the fortress (T7) sets
  it. M2_09.3DW with the 1BIT01 picture as backdrop (the canopy, the red clouds, the fortress and its pyramids are
  pre-drawn) and palette 2BIT01.CLT; object 0 and the camera (the first id 1) hidden; one behaviour tick per loop
  pass (no 70 ms gate), the world drawn over the backdrop: a 320 x 150 view at screen row 25 (backdrop rows 0..149,
  pitch [0xD30] = 0x3D) until FLYMEC01's op 0x17 d = 1 (it has driven the FORMEC up to the camera) sets [0x18EC] =
  2: the 1OMPTEUR strips slide in, 180 steps, each waiting two whole VGA retraces (276C:0213 before each of the two
  blits: 35 Hz, 5.1 s; DOSBox: 35.3 rows a second; the top strip y -80 -> 0, the panel 300 -> 121; the band shows
  rows 25..158 only during it, black below; the 3D is not redrawn); then object 8 hidden, the dashboard's compass
  (heading 0) and meters (0A2D:077E), a 320 x 90 view at row 31 (backdrop rows 6..95, pitch 0xA9: the same axis
  row), until sequence 4 (VAISSEAU flying off) ends ([0x18EC] = 1): 50 frames tilting (pitch (49 - i) x 143 / 50 +
  26, backdrop rows + i), then the level loads ("Loading..." over the last frame). It reads no key: **not
  skippable** (DOSBox: Esc during it changed nothing).
- **Port:** `AgeInterludePlay` (`games/age/scripts/logic/`: the timeline headless on a WorldLoader or an
  AgeScriptWorld: AgeActorSystem, the two events, the stages BAND / SLIDE / COCKPIT / PAN / DONE, each frame's view
  / pitch / backdrop row) and `AgeInterlude` (`games/age/scripts/shell/`, scene `games/age/scenes/age_interlude.tscn`,
  definition `systems.interlude`). Hooks: `AgeTravel.leave` (scene hosts) -> `AgeInterlude.play_then(target)` when
  `AgeInterlude.wanted(state)` (gvar100 set): it clears gvar100 and changes scene; at the end (or a skip)
  `AgeMain.enter_level(target)`. `AgeTravel.enter` (in-process travel, tests) runs the timeline headless, appends
  "M2_09" to `history` and emits `interlude_played(level, passes)`. `AgeLevelRuntime.start` still clears gvar100
  (a save's load, 0357:1552). The shell data gained sheet 2BIT01 (1BIT01.IMS) and palette 2BIT01
  (`make_shell_data.py`).
- **Classic look (F2):** the original screen as above (the backdrop under a transparent 3D SubViewport, the flat
  palette with the row grid, the original focal / centre row; the strips as textures; after the slide an
  `AgeClassicHud` with `dash_only`: compass and meters only, as 0A2D:077E, no radar / screens / info / counters /
  message). Residuals: DOSBox's meter values are its run's (the `S` start's fresh stats); the white box round the
  weapon icon in DOSBox's top strip is not drawn; "Loading..." is not drawn.
- **Remake look:** the same world and timeline in the full window: the art models, AgeEnvArt's M2_09 ground,
  horizon and sky (through a small host, `AgeInterlude.EnvHost`) whose ramps are the backdrop's lit clouds (red)
  and ground, the lit palette material; a virtual 150-row view with the original's axis rows (the final tilt pans
  the same way); cinema bars at the band's 320:150 shape open while the cockpit slides in (remake choice: the full
  view stands for the FORMEC's own). The fortress exists only in the original's backdrop, so the remake look shows
  the pyramids and the land without it.
- **Remake choices:** pace: a pass every 7 ms (DOSBox at 20000 cycles: 320 passes before the slide in 2.3 s; the
  whole interlude ~8.3 s from the first frame to "Loading...", the remake 8.7 s), the slide at 35 Hz (the
  original's own retrace waits). **Skip:** any key (not F2 / modifiers), click or pad button ends it, as the
  intro (the original cannot be skipped). F2 cycles the cockpit setting as elsewhere. The FLYMEC the camera ends up
  inside: the original draws none of it from the slide's start (its faces are back-face tested); since step 8 the
  classic look does the same through the face flags, and the remake look (art drawn on both sides) hides its node.
- **The ending in DOSBox** (`../reveng age/docs/player_travel_story.md` §4, §8): confirmed. Zone 117 (inside the
  bunker) fires only with collision on: the debug "No Collision" skips the mover's zone tests (step 6's teleport
  with it on did nothing; driven in with it off: "Connect the Gravitik bomb!", gvar18 = 1); the bomb on the
  selector switched on (F1): "Put down the Gravitik bomb!" (gvar18 = 2); the dashboard's Throw button (Empty only
  puts it back in the inventory): "Have a good trip!", Loading, M2_01: the space backdrop, the transport ship
  flying into the big ship's bay, then seven computer lines (mission accomplished, the Empire rid of a pest, good
  terms with Lonasi, Dale waited in the vessel, the job came first, a promotion, congratulations), the last one
  staying. Frames `art/screenshots/dosbox_age_ending_0*.png`, `dosbox_age_ending_M2_01_sbs.png` (DOSBox | remake
  F2 | remake look). The remake's ending had the same backdrop and lines but lacked the ship's 3D flight and
  cleared the last line: both fixed in step 8 ("AGE step 8").

### AGE can be finished: the end-to-end walkthrough (2026-10-09)
`tests/test_age_walkthrough.tscn -- --game=age` plays the whole story from a new game to the ending through the
real game: the scenes the game opens itself (AgeMain / AgeRoomHost / AgeInterlude, changed by EXTERN 4 / 5 via
AgeTravel.leave; the test node stays on the root beside them), the scripts on their own ticks, the player's zone
test on the FORMEC driven by the move action, pointer-mode clicks on 3D objects (touch, talk, a pass / the
D.A.R.C switched on and used), the selector (select, F1, F10 throw) and 2D hotspot clicks; no gvar is poked.
**Route** (player_travel_story.md §3): M3_00 (ES 6) -> M1_00 -> bar door -> M6_00 (contact x4, weird one x2,
contact x2: Tekno pass 29; gvar20 1, 22 1) -> Tekno reader + pass -> M6_01 (worker x4, Karin: fusion gun 9; 21 1,
20 2) -> bar (Mother Lio x6: Rachnou pass 28; 20 3) -> church reader + pass -> M6_04 (priest x7) -> M5_00 -> M4_00
(the island zone 108: gvar28 1; the north edge 101 wraps and opens Monh's district 27 = 1; Monh: 23 1, AFTER 30)
-> M5_00 -> M6_04 (hotspot 2 x6: 23 2, 25 1, 22 4, 20 4, 14 1) -> M1_00 -> palace reader (touch) -> M6_02 (Lonasi
x7: Army pass 26; 23 3, 24 2) -> M1_01 (Saar Soufi, AFTER 20) -> M6_04 (24 reset; hotspot 2 x4: 25 2) -> M5_00 ->
M4_00 (label 15 next to Monh; the D.A.R.C 5; 21 2, 28 2; edge 101: the Teknotour, 27 2) -> door CLIPRIS -> M4_01
(the D.A.R.C used on CERBER x3: 45 1) -> M5_00 (45 cleared) -> M6_01 (Karin: the DARC for the Gravitik bomb 22; 21 3)
-> M5_00 (gvar100) -> the M2_09 interlude -> M2_00 (zone 117: 18 1; the bomb switched on: 18 2; thrown: label 11)
-> M2_01 (DAG 900, the game ended, a click opens the game menu).
**Blocker found and fixed:** carried items had no object outside their home level, so the selector's events
A(-object, 0x54 / 0x55) (07B9:0000) matched nothing there: in M2_00 switching the Gravitik bomb on never set
gvar18 = 2 (T135 is keyed on id 839, the bomb's OBJ.3DW catalogue id, and M2_00 has no such object) and the game
could not be finished. The original's loader (116C:0632..07C3) gives every item the player carries (+8 != 0) an
object in each level: its home object in its home level, else an object APPENDED to the world (count +0x1C) for
its OBJ.3DW catalogue entry (+0x12: model and id) whose index goes in the item's word +0. Ported as
`AgeLevelRuntime._bind_carried_items` (hidden until thrown; a thrown carried item now lands as that object). It
also brings the other keyed item events to life away from home (M1_00 / M4_01 id 838 / 841 / 848 ...).
**Not real input (documented in the test):** the player is stood next to each target (a teleport, as GE's
test_walkthrough); the debug "Illimited life" is on (guards, acid, the bunker's defences); Engine.time_scale 8;
the intro skipped; the scripts' yes / no questions are answered yes with a Y key through the shell's question
(README "AGE yes / no question"; e.g. Karin's bargain, label 118), or by a step's own `AgeLevelRuntime.yes_no`.
**Optional branches (2026-10-11), walked on the way; the main route then finishes from the state they leave:**
after the bar, the audience (customs walker DOUANE2 obj#152 T199: badge item 27; the badge on BADGPARR obj#17 T38 ->
label 13: gvar40 1, M6_02 gvar22 1, Lonasi x7 -> label 112's code (T9 / T10 share its offset): gvar22 2, AT T20 ->
M1_00, label 40 puts the player at (0, 0)); the arrest (Laser E picked up by the start, the walker shot: hostile, its
stunner hit T241 -> AFTER 3 15 -> label 15: weapons stashed, receipt 23, badge taken, gvar22 6 -> M6_02 action 56: x5,
gvar29 1, label 144 = label 112's code -> M1_00); the weapons back (ROBERT obj#247 T207, yes: UNSTASH, receipt taken);
the second arrest (gvar29 1: gvar22 3 -> M6_02 action 53: labels 120 / 121 start the timers, AT T21 30 s -> anim
chain labels 1 / 4 / 2 / 3 -> M1_01; Saar's talk -> label 3 (gvar24 != 2) -> M6_03; labels 100..108, a no at 105
asks again from 104, label 108: gvar24 1, gvar40 0 -> M1_00, whose entry sends the player to label 12 outside the
prison), the weapons back again; on the first desert visit the priest PRETRE2 obj#243 (T62: Tracer 33 and Laser C 83
given, Lasers E / D / B taken, gvar43 1; a second talk changes nothing). No remake blocker found: every gate held as
the scripts say. **Original dead end (guarded in the remake, user decision 2026-10-11; "Remake choices"):** an arrest
between the church's second visit (gvar22 = 4) and the palace overwrites gvar22 (6 / 3, then 2); gvar22 = 4 is set only
by M6_04 label 115 (gvar23 1), so in the original Lonasi's proposition (Army pass, Saar's release) can no longer come
and the game cannot be finished. Before the second church visit the arrest is harmless (label 115 sets 4 again);
after the proposition M1_00 is not revisited. The walkthrough now also walks an arrest in that window (the second
kind: prison, interrogation, weapons back) and then finishes the game; `tests/test_age_dead_end.tscn` covers both
arrest kinds in and out of the window and the saves. The confiscated
items never include a story item (passes 26..29, the D.A.R.C 5, the bomb 22, the tracer 33).

### AGE yes / no question (IF_YESNO, 2026-10-11; `games/age/scripts/shell/age_yes_no.gd`)
Before, `AgeLevelRuntime.yes_no` always answered yes. **The original (op 0x26, 1631:2861..297B):** no question box
of its own: the question is the MSG shown just before (its text ends with the hint: "Yes/No", "(Yes/No)", "Y/N",
"Yes or No"; "O/N" in French). The VM blocks in a key loop with the world frozen (no tick, no redraw): it waits until
the mouse buttons and the movement keys are up, reads a key (21A9:0EC7) and maps it, the same in every language:
Enter -> yes, Esc -> no; Y J O S (any case) = yes, N = no; other keys are read again. No mouse answer, no timeout,
no default; then it waits for the buttons / keys to be up and clears the mouse state. Then: the next instruction
runs when the answer equals the operand, else it is skipped. **Remake:** the runtime asks
`yes_no_host.ask_yes_no` (the shell hooks itself there; a test's `yes_no` Callable still wins; no shell = yes).
`AgeShell.ask_yes_no` pauses the tree (the world frozen; the message line is held), opens `AgeYesNo`, and logs the
question and answer (message log). Keys: the original's set (Y J O S Enter / N Esc, by the key's layout letter) plus
the pad's A / B and the rebindable answer_yes / answer_no; every other key is swallowed (no menu / quick save
mid-script); F2 still switches the look. **F2 (classic):** nothing but the question on the message line, keys only,
clicks ignored (pad A / B kept as a remake allowance). **Modern / remade:** a panel over the view (the question
without its hint and frame marks, Yes / No buttons for the mouse, the keys in the current language: Y / O / J / S
/ S for en / fr / de / it / es; texts `yesno_*` in age_strings.json); in 3D the cursor is shown while it is up.
**Audit (every IF_YESNO in the 14 levels, 3D and 2D):** M1_00 x5 (the formec change T76; ROBERT's "I'll take your
weapons?" T204 and "weapons back?" T207; the two "pass?" guards), M2_00 x4 (two "pass?" robots, the air regulator,
the medikit), M6_01 x1 (Karin, label 118), M6_03 x4 (the interrogation, labels 105 / 106 / 125 / 126). Every "no"
path ends the trigger or loops back (Karin: obj#1 = 5, her lines 115..118 come round again; M6_03: obj#1 = 3,
another dose and the question again; the 3D ones END or skip the gift / pass); none soft-locks. The bar (M6_00) has
NO question: its "leave the bar?" string is never shown by the script (label 87 leaves without asking).
Check: `tests/test_age_yes_no.tscn -- --game=age` (keys / pad / mouse / classic, the audit, both answers of Karin's
bargain and the interrogation in the real 2D host, the formec change in the real 3D host);
`test_age_walkthrough` answers through the prompt (a Y key).

### AGE step 8: sidedness, 3D objects over the 2D backdrops, the ending (2026-10-04)
The three leftovers of step 7, from the asm and the existing DOSBox captures (no new DOSBox run). Check:
`tests/test_age_step8.tscn -- --game=age` (33 checks; the interlude's in `test_age_interlude`). Side-by-sides
`art/screenshots/dosbox_age_step8_sidedness_sbs.png` (M1_00 / M4_01 / the M2_09 slide), `dosbox_age_step8_M2_01_sbs.png`,
`dosbox_age_step8_M5_00_sbs.png`, `dosbox_age_step8_M3_00_cull_sbs.png`. Docs: `../reveng age/docs/format_3d.md` §1
(flags), `gameplay_ge_age.md` §6, `dialogue_age.md` §3.3, `player_travel_story.md` §4.
- **Sidedness (classic look only).** The face loop 2B22:0D4A..15E8 draws each group in two passes. Pass 1
  (2B22:0E22..0EAE) tests the FULL flag byte: 0 or 2 -> the facing test 3316:0598 (GE's 2F39:056F): negative ->
  drawn now, >= 0 -> left for pass 2; 1 or 3 -> left for pass 2; any other byte (the gradient flags 16..19, 33) ->
  drawn now, untested. Pass 2 (2B22:121A..12B8) takes `flag & 3`: 1 / 2 and not drawn in pass 1 -> drawn when the
  test is >= 0; 0 / 3 -> never. So **flag 0 = one side, 1 = the other side, 2 = both, 3 = never, 16..19 / 33 =
  both**; lines and points are drawn in both passes. Both passes hand the polygon routine the same word (flag << 8
  | colour, 2B22:1197 / 15A2): **no half-bright back faces** (GE's pass 1 adds 0x80, AGE's does not). Port:
  `Model3D.age_side_code` / `age_side_alpha`; `build_mesh_v5` writes 1 - code / 4 into every vertex's COLOR.a (1 =
  both, so a mesh without it is unchanged); `age_palette_flat.gdshader` discards by `FRONT_FACING` (flag 0 =
  Godot's front face, as GE's pass 1; uniform `sidedness`, on). The lit remake shader is unchanged (the art and lit
  models stay double-sided). Checked against DOSBox: M1_00's Laser E loses the sliver right of its black end cap
  (as DOSBox), M4_01 and M1_00 at heading 126 unchanged, the selector views unchanged; the M2_09 slide: the FLYMEC
  the camera sits in is culled by its own flags in F2 (without sidedness one of its faces fills the view), so step
  7's workaround (hiding its node) now applies to the remake look only (`AgeInterlude._apply_inside_flymec`). Data:
  747 faces flag 1, 271 flag 2, 182 flag 0, 32 gradient flags, no flag 3.
- **3D objects over the 2D backdrops (`AgeRoomHost`).** The room loop (0357:0EFA..1225) draws every 2D level's
  world each pass: the behaviour tick (2ED1:093F), the backdrop rows 0..h-1 into the 320 x h buffer (2524:044D; no
  backdrop -> the sky / ground ramps, 1DEE:1176), the ground polygons (33B9:01C4), the ANI layers (0357:06D4), then
  **the objects last** (2CAA:000D from 0357:101A / 1220): the 3D levels' culling and painter, camera `[0x2446]` =
  the first id-1 object, the world's focal w3C and pitch w3A (0 in M2_01, M5_00, M9_00: the axis on the band's
  middle row). So objects go over the backdrop AND over the animations. `AgeRoomHost.wants_band(level,
  no_backdrop)` builds the band when the level has no backdrop (M3_00) or its world holds a model other than NULOS
  markers and the camera: M2_01 (VAISSEAU flying from behind the camera into the big ship's bay), M5_00 (VAISSEAU's
  crossings over the map), M9_00 (VAISSEAU and VEHIC01, out of the camera's view range: nothing drawn, as DOSBox's
  epitaph). M6_00..M6_04 hold only NULOS markers, item placeholders and the hidden FORMEC: no band (their DOSBox
  entries show no 3D). Over a backdrop the band's SubViewport is transparent (clear colour; no sky, ground plane or
  ground polygons), added after the room so it draws over it, in the room's CLT (`AgePalette.from_clt`); the remake
  look shows the art (VAISSEAU's remade model, lit, an ambient colour instead of the sky). **Classic culling in the
  band** (M3_00 too): an object is drawn only while |dx|, |dz| from the camera < view range + radius (2CAA:003E, as
  `AgeMain.update_view_range`), and gets the interlaced far fill when depth - radius > view range x 12 >> 4
  (`_update_band_culling`). M3_00's first key now shows DOSBox's empty horizon (6 objects culled; the remake drew the
  bar and a ship far off); M2_01's ship is striped at the bay. Residuals: the ground polygons are not culled per
  polygon (33B9:01C4 tests each one's box against a range; M3_00's first frame keeps a few far road strips DOSBox
  doesn't show); the classic pointer is drawn into the room buffer, so a ship passing over it hides it (the
  original draws the pointer last); the flights' pace is the 70 ms tick (the original steps once per loop pass).
- **The ending M2_01.** The original never ends the game by itself and does not quit to DOS: its room loop polls
  the mouse in M2_01 and M9_00 (0357:0E35 -> 0BC7:00C4) and opens the game menu (0FA4:00E2: New / Load / Save /
  Quit / About / Pause; only Quit returns to DOS) when a mouse button is down (`[0x235A]`, 0357:0E90); the keyboard
  buffer is flushed every pass (21A9:0E9B), so keys do nothing (M9_00 also opens it after 3 sequence ends,
  `[0x2B52]`). The last line stays because DAG 900 (all five languages) ends with an EMPTY line: show("") returns
  at once (0FA4:081B: nothing drawn, no expiry armed), and in a 2D scene the expiry does not clear the box
  (0FA4:0C62 only clears `[0x242B]`; a 3D level clears its strip, 0C70); only next_line on an empty queue clears it
  (show(NULL), 0FA4:0859). `AgeMonologue.next_line` / `advance` / `is_empty_line` do the same (the arrival's record
  500 still clears after its last line). Step 7's DOSBox note (a click opened nothing) was taken with the debug list
  open; the asm is unambiguous. **Remake (decided here):** M2_01 has no timed menu any more (it opened after 3 s):
  the ship flies, the seven lines play, "Congratulations, Major!" stays; a mouse click opens the ending menu ("Load
  last autosave" first, as the epitaph's) at any time, as the original's game menu; closed (Esc), it waits for the
  next click. Remake addition so a keyboard / pad player is not stuck: Esc, Enter, Space or a pad button open it
  too, but only once the lines are over (before, keys are swallowed, as the original's flush) (`AgeShell.end_input`,
  `end_lines_done`). M9_00 keeps its 3 s menu.

### AGE leftovers: missile camera, objective / journal, sprite animation, shot looks, art coverage, export (2026-10-03)
Check: `tests/test_age_play.tscn -- --game=age` (90+ checks; the missile node: shown and following the flight in the remake look, hidden in F2, freed at the end; the launch along the player's heading, the bank following the steering word, the F2 missile palette / flat sky and the remake camera feed); art coverage and the export filter in `test_game`.
- **Missile camera** (`games/age/scripts/gameplay/age_missile.gd`, `AgeMissile`; driven by AgeGameplay). The
  original's F2 key / dashboard button; F2 stays the remake's look toggle (GE decision carried over), so the remake
  key is **T** (pad **LT + A**), a per-game action (`Controls.GAME_ACTIONS {"age": ["missile_camera"]}`:
  `rebindable_actions()` / `for_game()` show it in Options → controls and Keys only in AGE, GE's lists unchanged;
  `saved_actions()` keeps its binding in controls.cfg). The dashboard's missile button (HELP 20) launches it too;
  the **right button** ends it (14D0:05A4, the original's way), T again too (remake). Read from the asm (addresses
  in the class comment): launch 07B9:02F8 = laser flight when the selector holds a laser (subtype 12 / 13) switched
  on, else a non-laser item switched on is switched off first; the camera object starts 50 units behind the player
  at y −15 and **flies along the player's heading, every launch** (confirmed in DOSBox 2026-10-04, below);
  A(WORLD, 1) / A(WORLD, 2) at start / end (the scripts' "missile launched", sound, cost, CALL 98 = the grey
  palette). Per tick (07B9:04F3): moves speed units along the flight matrix [0x2620], climbs 1 unit a tick to
  params +0x34 (M1_00 105, M4_00 100), speed +1 every 4th tick up to params +0x36 (30; 3 / 8 of it without a
  laser); steering word = (pointer x − 160) / 6 (the pointer is NOT re-centred, so the remake keeps a virtual
  pointer fed by mouse motion over the view's width), arrows / pad stick ±1 a tick, decays by 1 toward 0, ±18;
  the flight turns about its yaw axis by steer / 4 (integer) and **the drawn view banks by steer degrees** (no
  accumulation: `AgeMissile.bank()`).
  **Why (asm re-read 2026-10-04; the first port read the copy direction of 0:1885 = memcpy(dst, src, n)
  backwards):** at launch 07B9:0404 copies the player's matrix (snapped by 2D24:000B at a heading multiple of 90)
  into [0x2620] and 07B9:03EE copies his yaw word (+0x18, which the heading readout 0A2D:0811 prints) into the
  camera; the camera's own matrix is not touched there, but every tick 07B9:05F7 copies [0x2620] INTO the camera
  (memcpy(camera +0x1C, 0x2620)), then 07B9:069A turns it by steer / 4 (324A:000C axis 1: M = M x R, 3316:00B3),
  07B9:06B8 copies that back to [0x2620] (the flight matrix: yaw only, level), and only then 07B9:06D4 rolls the
  camera by steer degrees (axis 2). So the roll is applied to the drawn matrix only and dropped at the next tick:
  bank = the current steering word (18 degrees at the clamp with an arrow, 17 while the mouse holds it: the decay
  runs in the same tick), level when it is 0; and the first tick puts the player's matrix in the camera, so each
  flight starts along his heading (the remake sets it at launch; the original draws one picture with the stale
  matrix first).
  **DOSBox evidence (2026-10-04, first launch in M1_00 from the start (−3744, 3206), heading 180;
  `art/screenshots/dosbox_age_missile_{first_flight,steer_bank,church,banked}.png`):** the readout showed 180
  and the flight went straight at EGLISE (−3760, 0, −3070), centred about 3 s in; holding ← banked the horizon at
  once by 17.6 degrees (measured on `banked.png`, 2x frames, 640 px wide: the steering word at its clamp),
  constant while held, high on the left, and the heading went 180 → 120 (15 ticks at −18 / 4 = −4: about 1 s,
  the hold). That the bank snapped level on the first frame after the release and the heading stopped at 120 is
  not the arrow decay (−1 a tick: about 1.2 s of fading bank and 40 degrees more turn): DOSBox's mouse follows the
  Windows cursor, so the DOS pointer sat off 160 — (x − 160) / 6 gave −18 on the first tick, and after the
  release a pointer within 5 px of 160 (but not on it) sets the word to 0 at once. The same pointer noise explains
  the readout's 110 / 138 / 120 swings while steering. With the arrows only (pointer on 160) the bank fades with
  the word.
  While it flies: the FORMEC stays (AgePlayer.locked) and its own model is shown and shootable (a shot at it hits the
  player, 1A7E:2A41); only the fire button works (07B9:13EE: no dashboard keys / buttons, docs or journal); shots
  are free and have no range limit; the environment tick (heat, oxygen, screen) and the Beings / thrown items are
  not run (14D0:0109, 0257), creatures and actors are; no sprite is drawn in the classic look ([0x85D] = 0,
  `SpriteBillboard.hidden_all`); the radar is forced on, centred on the camera, heading = its yaw, range 27 shifted
  left by 8 (else 6), showing only the oxygen spheres (id 650, colour 15) and the FORMEC (colour 6)
  (`AgeMain.hud_state`); the compass follows the camera; Save is greyed (the shell's existing rule). View: the
  player camera made top-level on the camera object, interpolated between ticks in the remake looks, at tick poses
  in the classic look. Not ported: [0xD32] (draw distance = the whole view range) and [0xD34] (the three orbit
  spheres always drawn): the remake draws everything anyway.
- **Missile drawn (2026-10-04, remake looks only).** What the original draws: nothing. The camera object [0x1B04]
  is a model-less view node (10C3:0559 creates it with 2C81:005B type 0, like the outside-view camera [0x2432]; in
  missile mode 1DEE:139B renders from it); MISSIL.3D is only OBJ.3DW's object 26 (id -111), which no ALL.DAT item
  uses and the code never reads (116C:05ED fills the table of ids -100..-119 at [0x2632], and only its first entry,
  -100, is ever read); the launch scripts (M1_00 / M2_00 / M4_00 A(WORLD, 1)) only play 1LASER5, flash the palette
  and show "Hunt / Exploratory missile launched!". No NPC sees it and it has no impact: the flight only ends by the
  right button / T (or death). So **F2 shows no missile**, and the classic view stays on the camera object.
  Remake looks (`AgeGameplay` `missile_node`, `_spawn_missile_node` / `_place_missile_node` / `_free_missile_node`):
  the MISSIL art (`GameDefinition.art_scene`, turned round so its nose leads: the model's nose is on the original's
  -z) under a top-level "Missile" node on the host, placed every frame at the flight's pose between the last two
  ticks (the view's interpolation); an "Exhaust" marker at the art's tail (scale 0.45) tracked by ShotFX's
  "missile" family (exhaust flame + glow, grey smoke trail, flame puffs, a light), re-tracked when F2 comes back
  to the remake look; the view sits `CHASE` = 3.5 up, 20 back (original units, in the missile's own banked frame)
  so the missile is in sight just under the crosshair (gameplay, the radar and the shot range still use the camera
  object's position). End of flight: a last puff + flash at the exhaust (`ShotFX.muzzle`, the motor cutting out;
  the trail stays and fades), the node is freed. The art is rendered in the shot warm-up's viewport. Screenshots
  `art/screenshots/age_missile_{before,after}_{launch,flight_modern,flight_remade,flight_classic,side,end}.png`
  (`./godot_bg.sh --path . res://tests/age_missile_shot.tscn --quit-after 12000 -- --game=age --sandbox
  --prefix=after [--only=...]`; "side" = a second camera beside the flight; `flight_<look>_bank` = the pointer
  hard left, a 17-degree bank). To check in play: the chase view's feel while steering (the bank) and when flying
  close to walls (no collision, as the original).
- **Missile view look (2026-10-04; DOSBox: a monochrome "camera feed").** In missile mode 1DEE:148F draws the
  background with **327B:0000** instead of the sky / ground gradients of 1DEE:1176: ONE flat colour above and ONE
  below the camera's true horizon, world +0x36 (sky) and +0x38 (ground) passed by 1DEE:1496 (M1_00 / M4_00 /
  M3_00: 3 = blue 0 0 63 and 9; M2_00: 1 and 9). It projects two horizontal directions (forward ± a quarter
  sideways) through the camera matrix (3316:0164, 3316:039F), so the line tilts with the bank; |m12| > 0x3A98
  (looking almost straight down / up) fills the view with one colour. The greys come from the scripts: A(WORLD, 1)
  CALLs label 98 (M1_00 / M2_00 / M4_00): PALETTE 4..14 = greys (8 8 8 .. 48 48 48; 9 = 6 6 6, so the flat ground
  is (24, 24, 24) as captured), 21 / 22 = sky / ground flashes that the missile view never draws; colours 1..3 and
  15 keep their hue (the red and white details seen on EGLISE). A(WORLD, 2) restores (PALETTE 20, then label 97).
  Sprites are off ([0x85D] = 0). The laser flight draws the same; it differs only in speed, the orbit spheres
  ([0xD34]) and the adaptive draw distance's floor (14D0:0BF2: 450 without a laser, else 300). The objects go
  through 2CAA:000D (= 2CAA:003E with [0xD39] = 1: the visible list rebuilt every frame), not another renderer.
  Remake: **F2** `shaders/age_classic_sky.gdshader` `flat_mode` (EYEDIR above / below the horizon; colours
  `AgeMissile.flat_colours` from the live palette, set by `AgeMain._process` while the missile flies); the models
  already read the palette texture, so the script's greys apply. **Remake looks:** the remake's own art and light
  with a subtle camera feed over the 3D view (`games/age/shaders/age_missile_feed.gdshader` on a ColorRect, canvas
  layer 1 under the HUD, `AgeGameplay.feed`: desaturated halfway toward a slightly cool grey, scanlines 6 %; its
  shader warmed at level load). Screenshots: before `age_missile_roll_before_flight_{classic,remade,modern}.png`
  (north, N 000, gradients, the corkscrew), after `age_missile_after_flight_{classic,remade,modern}{,_bank}.png`
  (the shot tool applies label 98's greys itself: its host runs without the level scripts).
- **Objective, journal, hints** (`games/age/scripts/shell/age_journal.gd` `AgeJournal`, texts `AgeText` from
  `games/age/data/lang/age_strings.json`, the remake's own words in en / fr / de / it / es). GE's D1 / D2 / D3
  carried over: Esc menu "Objective: …" (`AgeShell.objective_line`), J / Esc → Journal (PauseMenu calls the
  parent's `open_journal` for a non-GE game). 17 stages from the story order the level scripts enforce (rechecked
  2026-10-04 against every SET_GVAR / IF_VAR / EXTERN, `../reveng age/docs/player_travel_story.md` §3; the original
  itself shows no objective): arrival, bar, factory, bar_again, church, **hermit** (the first desert trip: the
  church's first talk sets nothing, so it is the level), **back_church** (gvar23 = 1, Monh met once), palace,
  prison, **freed** (gvar23 = 3 with gvar25 = 1: Saar Soufi back in the church), monh, robots (gvar21 = 2: Monh has
  HANDED OVER the DARC; take it east to the Teknotour), darc_back, to_fortress, fortress, fortress_arm,
  fortress_drop. The mid-story stages had been inferred: the palace comes after two church visits, the post-prison
  church visit showed "find the imprisoned priest", the robots text said the DARC was inside the complex; fixed.
  Mapping in the class comment; none in M2_01. Journal: Being / computer lines and the level's own MSG
  strings heard (not the engine's ALL strings), once per level, saved with the game (AgeSave "journal"), cleared by
  New game. Hints 1-2 per stage, one at a time, only with "Show hints" ([assist] hints, **off by default**).
  Diverges as GE's (more information than the original). The action's name `act_missile_camera` lives in the shared
  UI strings (en strings.json; ui.json fr / de, and new it / es sections holding only that key).
- **Sprite animation (F2 original look):** the render hook 1631:3D2D (run on a main-loop pass at least 100 ms after
  the last, [0x85C]; never in missile mode) REWRITES THE MODEL's slot-0 frame, so an object shows the frame the
  previous call left: Beings (+0x1F != 0): idle, 1 pass in 10 the blink frame +0x20 − 1, the attack frame +0x20
  during the wind-up, and a wind-up of a non-hostile Being (mode != 0) is dropped; frozen → idle; creatures
  (+0x0A != 0) alternate idle / +0x0B − 1 every pass (walk) and show +0x0B in the wind-up (`AgeCombat.anim_pass`,
  every 100 ms over the drawn sprites far to near, `AgeGameplay.anim_step`). The classic billboard draws that frame
  in its nearest slot (`SpriteBillboard.frame0`; picture = the world sheet with the model's 1H / 1B band,
  `frame_image`); the other slots keep their distance frames. Frames params[0] .. +params[2] would come from the
  2OM sheet (`AgeCombat.sheet_frame`; no Being / creature frame falls there). Remake look unchanged (the art's rigs).
- **Shot looks (review 2026-10-03; `AgeGameplay.LOOKS`):** one distinct look per damage type, all ShotFX /
  ExplosionFX (warmed at attach; the test checks every material used was warmed): 1 spherogel a frost-blue gel ball
  with sparkles and mist, frost splat; 3 gas projector a drifting green cloud and burst; 5 fusion gun an orange
  plasma ball with ember trail, scorch; 7 grenade lobbed on an arc with a smoke trail, explosion; 9 stunner white
  beam with electric arcs; 12 lasers C / D / E red beam, sparks, small burn; 13 lasers A / B heavy beam (five
  lines), bigger burn. Flying shots are tracked nodes (two ticks to the target, drawn every frame), freed on
  arrival. Beings / creatures by shot type: 5 plasma, 12 twin red bolts, 13 big twin bolts, 9 electric, 1 frost,
  3 gas (every creature), 7 a grenade bursting short of the view, 0 (one NPC) bolts. Thrown items are drawn between
  ticks; mines and grenade / mine kills ExplosionFX. Classic: the two lines and the hit picture (AGE gameplay).
  Screenshots `art/screenshots/age_shots_<name>.png` (spherogel, gas, fusion with `_hit`, laser_light,
  laser_heavy, grenade, grenade_burst, npc_plasma / laser / heavy_laser / stunner / spherogel / grenade,
  creature_gas, mine, thrown, classic, missile_camera): `./godot_bg.sh --path . res://tests/age_shots_shot.tscn
  --quit-after 12000 -- --game=age --sandbox [--only=a,b]`.
- **Grenade blast (remake look, 2026-10-04; `games/age/scripts/gameplay/age_blast.gd` `AgeBlast`, child "Blast" of
  AgeGameplay):** level label 16 (grenade hits kind 7, grenade / mine kills of creatures, NPCs and items 800..809,
  the player hit with kind 0x60, M1_00 Gremlin, M2_00 MAGNET / MUTANTE) moves the kit to the triggering object and
  runs EXPLOS01 603 (`start_actors` NBC, `wait 1`, morph 915 -> 916, `show_self`, `block_until_done 4`,
  `hide_self`). When EXPLOS01 is shown (or its morph restarts while shown) or an NBC marker is shown / steps a frame
  (`sprite_frame_changed`), the remake looks play GE's ExplosionFX there (`ExplosionPool`: flash, fireball, flame
  puffs, shockwave, sparks, debris, drifting smoke, scorch decal, shake; pooled and warmed by
  `AgeGameplay._warm_up`). Size from EXPLOS02's spray (13.75 x 10.1 m): `AgeBlast.size_of()` = 2.98 m (about a
  mine's 3.1 m). It complements the group-2 EXPLOS01 art: the art keeps its shards on the original morph, its own
  small fireball / smoke / flash light are switched off at the first blast (`_retire_art`). One blast per event:
  every AGE explosion goes through `AgeBlast.play` (`AgeGameplay._blast_at`), which merges a blast within 0.8 s and
  max(4 m, 1.5 x size) of one already playing (a larger one restarts it at the larger size): so the kill's blast,
  NBC, EXPLOS01 and the grenade's burst make one explosion. **Timing:** the original's grenade hit is instant
  and the remake look draws it as a lob (0.35 s; an NPC grenade 2 ticks): `AgeGameplay._lob` / `_fly` register the
  landing (`expect_lob`), and a blast asked for near it before it lands waits and plays with the landing, at the
  landing point (requests resolve at the end of the frame, `_flush`, so hook order within a frame doesn't matter;
  a landing that never comes plays it 0.3 s late). Only that visual and the art's fireball / smoke retirement
  wait; the hit, sound, palette flash and classic look keep the original's timing. No grenade in flight (scripted
  blasts, NBC alone, a miss landing elsewhere): at once. Sound (0EXPLO.SND), the orange
  palette flash and damage are the scripts', unchanged. Classic look (F2): nothing added (the 915 -> 916 morph, NBC
  invisible). Test `test_age_play` (`_grenade_blast`); screenshots `art/screenshots/age_grenade_blast_<t>s.png`
  (0.08..7 s) and `_classic_0.25s.png` (`./godot_bg.sh --path . res://tests/age_grenade_blast_shot.tscn
  --quit-after 12000 -- --game=age --sandbox`; the label emulated without the scripts).
- **Remake additions, not in the original:** the DCA1 flak burst (`scripts/art/age/age_g2_sprite.gd` rig "flak")
  and this grenade blast effect. In the original the NBC / NBC2 / NBC3 and DCA1 frames (1MOND / 1MOND1 / 1MOND2) are
  blank (colour 0: `../reveng age/docs/format_3d.md` "NBC / NBC2 / NBC3"), so the blast is only EXPLOS01's red
  triangles and the flak draws nothing.
- **Art coverage per game** (`test_game`): GE fails on a model with neither art nor a declared exception
  (scripts/art/art_coverage.gd); AGE (`games/age/scripts/age_art_coverage.gd`, art = `GameDefinition.art_scene`,
  exception NULOS) fails the same way since 2026-10-04 (`REPORT_ONLY` off): **202 / 202** after the AGE art pass
  (157 / 202 before). NBC / NBC2 / NBC3 count through empty marker scenes (their original frames are blank:
  nothing to remake; the blast is AgeBlast's), NULOS through its declared exception (hidden marker).
- **AGE art shader warm-up** (`games/age/scripts/art/age_art_warmup.gd` `AgeArtWarmup`, started by
  `AgeGameplay._warm_up` at level load, not headless, `--no-warmup` skips it): GE's technique. One copy of every
  distinct look is drawn for 4 frames / 0.3 s in a 96 px SubViewport that shares the level's World3D and the main
  view's MSAA (4x) / AA, parked at y −3300, then freed: every MeshInstance3D / MultiMeshInstance3D under the art
  roots (meta `art_replacement`: placed art scenes and repeaters), **hidden ones too** (sprite Beings' / creatures'
  animation parts such as Charge glows and death / hit parts, door morph rig parts with `show` spans, EXPLOS01's
  shards, Fine / range children), opaque with the source's shadow casting and dissolving (`transparency` 0.5:
  the alpha pass a visibility-range fade uses), with and without the root's material_override; the classic
  palette materials (AgePalette lit / flat) on a hull; one Sprite3D per flag set (classic frames); the env art
  (ground plane, horizon; GroundDetail's own 1-instance nodes instead of its streamed chunks); and AgeGameplay's
  ShotFX / ExplosionFX warm instances and the MISSIL art (they had their own viewport **without MSAA** before, so
  the main view's pipelines were not the ones compiled). Copies are deduplicated by pipeline key
  (`AgeArtWarmup.key_of`: shader or StandardMaterial3D + vertex format + pass): M1_00 46 materials on 2978 art
  nodes -> 46 copies / 42 keys. AgeEnvArt's own sky / ground warm-up viewport now uses the main view's MSAA too.
  **Cost** (`tests/age_warmup_perf.tscn -- --game=age --level=<L> [--off]`, one process per run, 1600x900): setup
  on the main thread +43 (M2_00) .. +59 ms (M1_00) windowed (headless 3..28 ms); the frames after the build: no
  difference once the pipelines are in Godot's disk shader cache; the first run after the shaders changed spent
  ~2.3 s compiling pipelines (worst frame 2.6 s) that the run without it never compiled (hidden parts, alpha /
  shadow passes, MSAA FX), i.e. the stalls it moves out of play. Check: `test_age_art_env` (each of the 6 levels:
  every material any art node can draw, incl. LowDetail made by F2 and the palette materials, had its key drawn),
  `test_age_play` (the FX copies and the missile art in its MSAA viewport).
- **Export:** `export_presets.cfg` (Windows Desktop, `build/windows/`): include filter for the files the loaders read
  with FileAccess (`*.json, *.3D, *.3DB, *.idx, *.IMD, *.txt, *.RXY, *.CMP, *.LET, *.ASK`, both cases), excludes
  py / md / dot, the screenshots and the shot / perf tools; `test_game` checks every non-imported data file under
  data/, games/, cockpit/ matches. First exported 2026-12-13 (see "Build (Windows export)" below).

### Build (Windows export) (2026-12-13)
- **Templates:** the official Godot 4.7.2 export templates (`Godot_v4.7.2-stable_export_templates.tpz` from the
  godotengine/godot-builds GitHub release 4.7.2-stable, checked against its `SHA512-SUMS.txt`), unzipped so the
  `templates/` contents are in `%APPDATA%\Godot\export_templates\4.7.2.stable\` (`version.txt` = `4.7.2.stable`).
- **Export** (from the repo root; a fresh clone first needs `--headless --path remake --import`):
  `"$GODOT" --headless --path remake --export-release "Windows Desktop" "$(pwd -W)/remake/build/windows/GalacticEmpire.exe"`
  (GUI exe, ~40 s). Output: `GalacticEmpire.exe` (release template, ~104 MB) + `GalacticEmpire.pck` (~81 MB), a
  separate pck (`binary_format/embed_pck=false`: a plain exe is friendlier to SmartScreen / antivirus scans) and no
  console wrapper (only made for debug exports). `remake/build/` is git-ignored and in the preset's exclude filter;
  put a `.gdignore` in it so the editor does not scan it.
- **Preset filters:** `export_filter=all_resources` + the include filter above; the exclude filter also drops
  `tests/*`, `tools/*`, `build/*`, `stdout.txt` / `stderr.txt` (2026-12-13; nothing outside tests/ loads a tests/
  file). The pck holds data/, games/, cockpit/, art/ (prebuilt .scn / .res), scenes/, scripts (compiled), shaders,
  textures and the imported textures / sounds in `.godot/imported/`.
- **App icon** (2026-12-13, user request "an icon that looks like a FORMEC"): the FORMEC01 Warhound (soldier
  livery) rendered by `tools/icon_render.tscn` (transparent background, front three-quarter view, hover glow
  hidden), then `tools/make_icon.py <png>` puts it on a dark starry rounded badge with an amber hover glow and writes
  `icon.png` (256 px, `config/icon`) and `icon.ico` (16..256 px, the preset's `application/icon`, embedded in the exe).
  Command: `./godot_bg.sh --path . --resolution 1024x1024 res://tools/icon_render.tscn -- --out=<png> --dist=5.0
  --yaw=40 --pitch=22`.
- **Package:** zip the two files in a folder `gempire-windows-x64/` as `gempire-windows-x64-<date>.zip` (~97 MB),
  outside the repo, for a GitHub release; players follow `../INSTALL.md` "Quick start".
- **Smoke check** (the exported exe through `./godot_bg.sh`, `GODOT_GUI=<exe>`): `-- --sandbox --screenshot=...`
  (selector), `-- --world=1|4 [--hud=classic]`, `-- --game=age --world=M1_00|M2_00 [--hud=classic]`,
  `-- --game=age --world=M6_00` (2D room), `-- --game=ge|age` (intros), each with `--screenshot=`. 2026-12-13: all
  rendered as from the source, no errors beyond the usual "ObjectDB instances leaked" / "resources still in use"
  exit messages (the source run prints the same). Release builds refuse a scene path on the command line
  (`res://tests/...`, `age_room.tscn`), so the test suites and tools run from the source only.
- **Notes:** user data is `%APPDATA%\Godot\app_userdata\Galactic Empire Remake\` (no custom user dir), shared with
  source runs; the exported game also logs to `logs/godot.log` there. The AGE city cache key differs between the
  export and a source run, so a PC that runs both keeps one `cache/age_city/M1_00_*.scn` (~72 MB) of each.
  `SpriteBillboard._image`'s fallback (`Image.load_from_file` on the source PNG) only serves headless runs, which
  the export does not ship PNGs for; windowed exports use the imported textures. No app icon is set yet
  (`application/icon`), so the exe shows Godot's.
- **Missile camera, resolved 2026-10-04:** the "accumulating roll" and "north at the first launch" of the first
  port came from a misread copy direction (0:1885 is memcpy(dst, src, n)); DOSBox and the re-read asm agree on a
  bank equal to the steering word and a launch along the player's heading ("Missile camera" above).

### AGE arrival band art and servicing palette (2026-10-08)
Check: `tests/test_age_band_service.tscn -- --game=age` (22 checks). Screenshots `art/screenshots/age_arrival_band_*`
(`before_modern_*` = the old grey plane; `after_{modern,remade,classic}_*`; `checked_M2_01_modern`,
`checked_M2_09_modern`) and `age_service_*` (`before_classic_1.5s` = F2's sky staying blue; `after_<look>_{start,1.5s,
done}`; tool `tests/age_service_shot.tscn`, header for the command line).
- **Which intro scenes render a 3D world:** only the arrival band M3_00 (the flight over Shade that starts the game
  after the intro) showed the flat grey `WorldLoader` ground plane under a `ProceduralSkyMaterial` in the remake
  looks. The intro itself (`AgeIntro`) draws no 3D (JSCROLL's M0_00 ship is not rendered, see "AGE shell"); the
  M2_09 interlude already had AgeEnvArt; M2_01 / M5_00 / M9_00 draw their ships over the remade backdrops (no
  ground: unchanged).
- **Fix:** `AgeRoomHost._build_band` attaches AgeEnvArt to a band host (`AgeInterlude.EnvHost`: loader, palette, the
  band's own Environment / WorldEnvironment / sun for F2) when the band has no backdrop and the level has a look.
  `AgeEnvArt.LOOK_OF` maps M3_00 to M1_00's look (Shade: sky, soil, roads, city horizon, acid colours) with its own
  id 107 and its own baked masks (`ground_roads_M3_00.json`, `ground_acid_M3_00.json`; `bake_ground_roads.py`
  LEVELS has M3_00). The light stays at the new game's midday (`AgeRoomHost.BandDay`, clock 90): the band's CLT
  2S3_00 is Shade's daylight whatever the clock. F2 (`set_classic_look(true)`) hands back the original ramps,
  ground polygons and flat models, unchanged.
- **Servicing (M1_00's MEDIBL00 cabins; M2_00 has the same "Servicing now!" pattern):** using a cabin (A(obj, 99)) CALLs
  label 0: PALETTE 4..14 = a red-to-orange ramp (30,3,3) .. (63,41,22), 21 = sky flash (60,36,19), 22 = ground
  flash (33,4,3), stats refilled, EXTERN 10 1 (freeze), VIEW_MODE 0; the cabin's sequence moves the player through
  it and its ES trigger runs PALETTE 20 (restore), EXTERN 10 0, "Service carried out!". **The original tints:**
  1631:1ED1 writes entries < 16 to the DAC and the saved colours, 21 / 22 go through 1DEE:0BDD, which fills DAC
  0xE0..0xEF / 0xF0..0xFF with the flash colour; VIEW_MODE 0 does NOT switch the 3D view off: 1631:237F calls
  0BE3:057C, the mouse pointer's hide (05CD shows it), so the tinted view stays on screen. So F2 shows a flat
  orange sky, a dark red ground and the flat models in the red ramp, and the remake looks keep the tint (rule: tint
  only when the original does): palette-coloured faces in the ramp and AgeEnvArt's sky graded from the flash ramps;
  the remade textures and the soil are not recoloured. Fixed: F2's sky / ground ramps followed the flashes only at
  the next night-weight change (the sky stayed blue through the service, by day never); `AgeMainScripts._on_palette`
  now calls `AgeMain._update_sky` after PALETTE 20 / 21 / 22 (also the missile's label 98 and the oxygen hit's
  label 99, which flash the same way).

### AGE arrival flight smoothness (user report 2026-10-11: "the animation after the intro lags")
Measured windowed (RX 6800 XT, 2560x1377 window, vsync off; tools `tests/age_arrival_perf.tscn` = the real path
AgeMain -> intro -> M3_00 with a monitor outside the scenes, and `tests/age_band_perf.tscn` = the band alone with
per-viewport CPU / GPU, draw calls, pipeline compilations, 5 s buckets; headers have the command lines).
- **Cause 1, the main one: the flight moved 14 times a second.** AgeRoomHost put the band camera (and the ships)
  on the runtime's 70 ms tick poses: 13.6 camera updates / s at ~800 fps, steps of 0.5 m (p99 1.3 m) = judder,
  whatever the frame rate. The 3D levels had AgeTickLerp since 2026-10-08, the band did not. **Fix:** AgeRoomHost
  makes an AgeTickLerp for the band (`world` = the band's world, `classic_prop` = "band_classic") and draws its camera
  at lerp(previous tick, last tick, alpha) (`_band_camera_pose`, process priority 61, after the runtime and the
  objects; snaps on jumps / several ticks in a frame as AgeTickLerp). F2 keeps the tick poses (decision 2026-10-08).
  After: the camera moves every frame (~750 updates / s), steps 0.010 m median, 0.023 m p99.
- **Cause 2: a freeze at the cut from the intro to the flight**: 0.8..1.6 s (one frame) = building the host (2D
  room 80 ms, the band's world 330 ms = loading the art scenes, AgeEnvArt 290 ms: horizon ~85, ground detail
  ~105, city from cache ~45, sky / ground material ~35) + the band's first frame (72 pipeline compilations, ~30..65
  ms with a warm shader cache, ~2.5 s once after a shader / driver change). **Fix:** the intro preloads the host
  scene and the band's art scenes on a thread (`AgeRoomHost.preload_level`, called by AgeIntro._ready; build()
  takes them back with load_threaded_get): band world 330 -> 55 ms, **freeze ~0.8..1.6 s -> ~0.5 s**. Left (one-off
  build, not per frame): AgeEnvArt's procedural horizon / ground detail; the first frame's pipelines (an own-world
  SubViewport cannot be warmed before it exists).
- **Second pass (user, 2026-10-11: "cut the freeze further"): the host is prebuilt during the intro.** While
  the intro shows a still picture (its menu once the strips slid in, the 5.6 s logo in French / German) the flight's
  host is built ahead beside it, one step a frame (`AgeRoomHost.prebuild_tick`, called by AgeIntro._process): the
  2D room (~95 ms), the band's world (~60..150 ms), its environment (~300 ms, AgeEnvArt in one call), then the band
  is drawn hidden for 4 frames from the flight's first view (UPDATE_ALWAYS) so its pipelines compile in the menu.
  At "Start of game" AgeMain.enter_level takes it (`take_prebuilt`), `adopt()` makes it the current scene (no tree
  exit: the intro is freed) and runs the rest of the build (runtime, shell ~15 ms). Not prebuilt parts (the player
  pressed Start at once, the tour, `--skip-intro`, saves) are built at the cut as before; `--no-prebuild` turns it
  off (A/B). **Cut, warm shader cache: worst frame ~560..650 ms -> 23..34 ms** (transition 27..54 ms over 4 frames,
  3 pipeline compilations instead of 72); with an empty Godot shader cache (own user dir via a junction copy of
  the project): 756 -> 61 ms. The cost moved to the still menu: one ~300..400 ms step (the environment; ~600 ms
  with an empty shader cache, the pipelines compile there too) where only the hover highlight can lag (the mouse
  pointer is the OS's). A first run after a driver change also compiled ~2.5 s at the cut before; it now falls in
  the menu (not measurable twice: the driver keeps its own cache). Same picture at the cut (screenshots compared).
- **Frame cost was never the problem** (flight, 50 s, after the first frame): remake look city on 1.27 ms avg
  (1% low 1.8 ms; band GPU 0.58 ms, 95 draw calls, ~256k primitives; main view GPU 0.44 ms), city off 1.24 ms
  (221k primitives), remade cockpit 1.27 ms, F2 0.50 ms; no compilations after the first frames except ~6 at
  t ~13 s (4 ms); no frame over 13 ms in the real path. Same before / after (the interpolation costs < 0.05 ms).
- Before -> after, real path, modern look, city on: transition worst frame 1630 ms -> 500 ms; flight avg 1.26 ->
  1.25 ms, 1% low 1.6 -> 1.5..1.6 ms, worst 12.4 -> 5.3 ms; camera updates 13.7 -> ~750 / s.
- Vsync runs cannot be measured by an agent (a window behind others is throttled by Windows to ~4..7 fps).
- `AgeRoomHost.build_times` (ms per build step, `pre_N` = prebuild steps) stays for the tools. Check:
  `test_age_tick_lerp` (band camera on its lerp between ticks, tick poses in F2, the preload taken back, the
  prebuild one step a frame, hidden and inert, then adopted as the current scene with its band kept).

### Frame-rate counter (user request 2026-10-11; `scripts/fps_counter.gd`)
FpsCounter (a CanvasLayer, layer 120, made by the Display autoload, process always): "N fps  M ms" (frames per
second and the average frame time over 0.25 s, from the wall clock) in the window's top-right corner, 4 units from
the edges, small (15 px, dark backing), over every HUD / cockpit / menu / 2D room / intro, both games, every look
(F2 too). Off by default; **F12** (Display._input; F3 stays the rust-glow city) or Options -> Display "Frame-rate
counter"; saved as `[display] show_fps`; listed on the Keys screen (fixed entry). Tests start with empty settings, so
their screenshots never show it. Check: `test_controls` (default off, F12, the Options box following, saved, counting,
top-right at 5 window sizes x 3 UI scales); windowed pictures `tests/fps_counter_shot.tscn` (header).

### Anti-aliasing (user request 2026-10-13; `scripts/display_settings.gd`)
Options -> Display "Anti-aliasing" (both games): **Off / FXAA / SMAA / MSAA 2x / MSAA 4x (default) / MSAA 8x / TAA /
FSR 2**. Saved as `[display] anti_aliasing` (`off`, `fxaa`, `smaa`, `msaa2`, `msaa4`, `msaa8`, `taa`, `fsr2`; an
unknown value reads as the default), applied live. **Default MSAA 4x** = the look before the option:
`project.godot` `anti_aliasing/quality/msaa_3d=2` is the enum value of **4x** (not 2x), kept so editor runs match.
SMAA is Godot 4.5+'s SMAA 1x (`Viewport.SCREEN_SPACE_AA_SMAA`). FSR 2 sets the window's `scaling_3d_mode` to FSR 2
(its own temporal AA, `use_taa` off) at the "3D resolution" scale (100 % = native AA, below = upscaled); every other
mode keeps bilinear at 100 % and FSR 1 below. The screen-space roughness limiter (specular AA) stays Godot's default
(on) in every mode: no option. Convenience only, no gameplay divergence.
- **Where it applies:** the window (`Display._apply_main_aa`) and every SubViewport the game renders 3D into, each
  registered once with `Display.register_aa(vp, role)` (group `aa_viewports`; `apply_aa_all` on every change).
  Roles: **WORLD** follows the window (FSR 2 -> TAA, no upscaler): the shader warm-up's world view
  (`shader_warmup.gd`), the sky / env / AGE art warm-ups (`sky_art.gd`, `age_env_art.gd`, `age_art_warmup.gd`: the
  pipelines depend on the sample count, so they must match the window), the AGE room host's 3D band (also the
  prebuilt arrival host, `age_room_host.gd`) and the interlude's band (`age_interlude.gd`). **DETAIL**: small, frozen
  or on-demand renders, the setting but MSAA at least 4x in the MSAA modes and MSAA 4x under TAA / FSR 2 (no
  history to accumulate on a frozen / on-demand render; an animated head would ghost): the remade cockpit sets (GE
  `remade_cockpit.gd`, AGE `age_remade_hud.gd`; + FXAA in the MSAA modes, as before; they render 45 frames again
  when the setting changes), the talking head (`dialogue_ui.gd`, hair alpha to coverage) and its warm-up, the AGE
  item views in the remake looks (`age_item_view.gd`; were no AA; redrawn once on a change), the heads preview
  tool. **CLASSIC**: never AA, the GE classic cockpit's hand view. The AGE missile camera, the outside view and
  the arrival flight draw in the window, so they follow it. The HUD, menus and the FPS counter are 2D canvas: no
  AA mode changes them (checked: text pixels identical in every mode).
- **F2 (classic look) = always Off**, whatever the setting: the original is aliased VGA pixel art (flat palette
  polygons, interlace rows, palette-banded gradients, nearest-filtered sprites), and FXAA / SMAA would blur the
  rows, MSAA would soften the polygon edges, TAA would smear the tick-stepped picture. `Display.set_classic_look(on)`
  is called by GE `main.set_classic_look` (and false at scene start), AGE `AgeMain` / `AgeRoomHost` / `AgeInterlude`
  `set_classic_look`; WORLD views follow it, an AGE item view in F2 is off by its own `classic`. Leaving F2 gives the
  setting back at once. Switching F2 changes the sample count, so the first switch may compile pipelines (Godot's
  ubershaders cover it; no hitch seen in the tests).
- **Interactions:** alpha-cut AGE sprites (remake look) now use alpha to coverage (`SpriteBillboard._apply_look`,
  off in F2), so MSAA smooths their cut-out edges; the only other alpha-tested material is the head hair (already
  A2C). **TAA / FSR 2:** the tick interpolation moves objects every frame, so motion vectors exist; thin geometry
  (lamp wires, antennas) breaks up and ghosts while turning (`aa_taa_moving.png`; FSR 2 holds them better,
  `aa_fsr2_moving.png`), vertex-animated shaders (city craft, shot FX) are not motion-vectored and may smear. The
  rust-glow city's lamp halos look the same under MSAA and TAA (TAA softens their small horizontal flare;
  `aa_night_msaa4_taa.png`).
- **Cost** (`tests/aa_shot.tscn --perf`, M1_00 city on, noon, 1600x900, RX 6800 XT, window GPU ms, mean of 150
  frames, best of 3 round-robin rounds, 4 start yaws + aerial): Off 2.34, FXAA +0.01, SMAA +0.20, MSAA 2x +0.16,
  **MSAA 4x +0.39**, MSAA 8x +0.63, TAA +0.33, FSR 2 (100 %) +0.55. Single runs without the round-robin were
  dominated by the GPU's clock states (spreads of several ms), so only this measurement is quoted. MSAA 4x stays the
  default (cheap here, sharp, no ghosting).
- Screenshots (`tests/aa_shot.tscn --shots`, header): `art/screenshots/aa_<mode>.png` (a lamp arm and its wires
  against the sky on road1, 4x nearest zoom), `aa_<msaa4|taa|fsr2>_moving.png` (while turning), `aa_classic.png`
  (F2 with the setting on MSAA 8x: hard steps), `aa_night_msaa4_taa.png` (lamp halos; still / turning).
- Check: `test_controls` (row with 8 choices, default MSAA 4x on the window, every mode through the Options row on
  the window + a WORLD / DETAIL / CLASSIC SubViewport, saved and read back, F2 override and back, FSR 2 vs FSR 1 at
  75 %), `test_menu` (GE F2: the window has no AA; back: MSAA 4x; the remade cockpit view registered, 4x + FXAA).

## Art pipeline
Levels are built from original model names, so remodelling is incremental: make a realistic replacement,
save it as `art/<name>.tscn` with the same origin/orientation/scale as the blockout (compare in
`model_browser.tscn`), and every placement upgrades (built by `scripts/art/build_art.gd`, `art_builder.gd`).
Morph models (doors, gates, blinds, tables, bridge, plants) use door-art mode: the art follows
`WorldObj.morph_frame` (`scripts/art/morph_art.gd`) while collision comes from the blended blockout. Hit tints keep the
replacement models (`FxTint`). Details in `art/README.md`.
**FORMEC01 = the Warhound** (user decision 2026-10-02: design v1 of four proposals; the other three were deleted):
an armoured military hover gunship on the original FORMEC01 silhouette, gunmetal faceted armour, vision slits of
dark amber (opaque) glass, amber hover field, roles told apart by livery and kit (soldier gunmetal with the faction
in the accents, customs teal with chevrons, police black with checkers, merchant ochre with cargo, citizen white
with the red band), and a roof turret per weapon family (14 meshes by damage type: NPC `weapon_type`, the player's
own pod follows the selected weapon live); NPC shots are drawn from the turret muzzle. Collision, origin, scale
and the classic look are unchanged. Details: `art/README.md` "FORMEC01".
**Every model has remake art** (user decision 2026-10-02; the classic look keeps the originals): 188 original
models, each with `art/<name>.tscn` or covered by another system declared in `scripts/art/art_coverage.gd`
(talking heads, the animal rig, NULOS hidden, BOUCHE / OEI classic-head only); the projectiles and shot models
(FROID, AIGUIL, GAZ, ARACH, FUSIONP, FLAMME, ETOUR, MISSIL, LAZER02R, ROBOTT) got art in `models_fx.gd`.
`test_logic` fails if a model is left as a blockout (table: `art/README.md` "Coverage").
**Architecture detail pass** (user request 2026-10-03, art direction "gritty and dirty": used and neglected,
grime, soot / rust streaks, sand at the base, patched paint, exposed cables, unreadable spray marks, failing lamps,
muted colours): every building, wall, door / gate, fence post and monument of planets 1, 2, 4 (`models_arch.gd`,
`models_city.gd`, `models_doors.gd` with the helpers in `scripts/art/arch_kit.gd`): weathering decals, fittings,
roof kits, interiors where the player enters, sand drifts tinted per planet (`Detail/Ground`, `ground_tint.gd`),
small parts in a short-range `Detail/Fine` mesh. Same origins / footprints / collision, classic look unchanged,
cost +0.0..0.16 ms GPU at the starts (`tests/buildings_perf.tscn`). Details: `art/README.md` "Architecture detail pass".

**Shader rule:** don't compute per-instance varyings from `MODEL_MATRIX` in `vertex()`; the depth prepass compiles
them differently and the surface z-fights itself. Compute them in `fragment()`. All shaders were audited for this
(2026-09-29). The FX outline follows foliage sway (`shaders/foliage_sway.gdshaderinc`) and every moving part of
art replacements (`FxTint.set_outline`); the shader warm-up pre-compiles the foliage outline too.

**Coplanar faces (z-fighting):** the original draws with a painter's algorithm, so some models lay details in the
same plane as an earlier face and rely on file order (the TAB01..10 paintings and the TOM sign, id 270, the
message-66 "work of art"; FIGUR*, PIEDSA/B, OXYGENE, PORTE3, TETE09/10). `Model3D.stack_offsets()` finds coplanar
polygons with a positive overlap and gives each a layer in draw order (1 + the highest earlier overlapping
layer); `build_mesh()` moves each layer `LAYER_STEP` (4 mm) towards the viewing side, and the decor builders
(`models_decor.gd _from_blockout`, `view_side` -Z for wall decorations) move their plates t/2 per layer. The
viewing side ignores the faces' winding (inconsistent in the original: TOM's and TAB06's details are wound
opposite to their background). Fixed 2026-10-02 (TAB paintings flickered at oblique angles; before/after in
`art/screenshots/work_of_art_*`); `test_logic` checks it. A new builder that turns original polygons into geometry
should apply `stack_offsets()` too.

**Wall decorations must stay in front of their origin plane:** paintings are placed 2 units (12.5 cm) inside the
house's outer wall line, and planet 2's HOME2 walls are 12 cm thick, so the wall's inner face is only 5 mm behind a
TAB's origin. The canvas backing used to sit 1..3 cm behind it (buried in the wall on planet 2: wall showed between
frame and picture). Now `models_decor.gd painting()` keeps everything at z <= 0: canvas back on the origin plane,
picture 2.5 cm in front of it, frame 0..6 cm (fixed 2026-10-02; `art/screenshots/painting_backing_p2_*`,
`painting_backing_p1_check`).

**MAIMAIRE hall centre:** the remake's hall had a glowing teleport ring pad with six lit posts in the middle, which
players took for the exit teleporter. The original MAIMAIRE.3D has nothing on the floor there (11 shell faces; its only
extra is an unused vertex 17 at (0, 67, -18), 4.19 m up and 1.1 m towards the gate). Replaced 2026-10-02 by a pendant
ceiling lamp hanging at that vertex (with a warm `PendantLight`, replacing the blue `PadLight`), a painted walkway
(two worn yellow lines gate to consoles) and a plain floor drain grate (`art/screenshots/hall_no_ring_*`).

**No invisible walls in the remake looks (checked 2026-10-03):** every object solid at load on planets 1, 2 and 4
was checked against its drawn art: (a) points every 25 cm over its collision faces up to 2.5 m (the mode-2
ground-edge shape, and the live shapes after the start scripts, incl. SOLID_ON fences and hidden objects) each
have visible art within 30 cm; (b) the planet 1 arrival hall (MAIMAIRE 88 at (−775, 0, 350), MAIRH 296 / 297,
gate GRPORTE 41), the start area (50, 71) and the houses were looked at in both looks. Nothing solid draws nothing:
the hall's walls (outer MAIMAIRE faces z = 250 / 450, x = −875 and the gate wall x = −675 with the GRPORTE
jambs; the MAIRH inner faces one unit inside) are drawn in the remake and classic looks
(`art/screenshots/p1_hall_wall_{side,gate,back}_{remade,classic}.png`), so the hall art was left as it is. The
only collision with less drawn around it is declared and original: the laser pylons' and planet 4 flora's
prisms (remake collision, see Collision), the ramp curtains (2 m over the closed BLIND01 shields and under
the raised drawbridge's sides, see Collision: Ramps), the LIEN ground lines' 0.25 m curtains (drawn as the chain posts and
cables), and the NPC creature boxes (35 units, wider than the pods, 1F65:0B0A). `test_logic` (`_wall_art_cover`)
checks that each solid-at-load object's ground collision (to 2 m) lies inside its own art's AABB grown by 0.3 m.
**MURH, the wall "running through a house":** MURH (id 100, MONDE1 only, 20 objects) is the inner lining face of
the side walls of the 10 houses (MAISON / MAISNEW): the original draws each side wall as the house's outer face
plus a MURH face one unit inside it, facing the room, so in the original layout it lies inside every house's wall
by design; it doesn't block the room (its collision is the wall's), and the houses are entered as before. The
remake art had built MURH as a 6.4 m perimeter-wall panel, so in every house a perimeter wall stood in the side
walls: buttresses, waler beams, sand and spray marks in the room, and its front (lamp, sign, pilasters) proud of
the house outside, hiding the house's windows. The house art already draws both faces of those walls, so MURH
now draws nothing in the remake looks (`models_arch.gd murh`); collision and the classic look (original face)
are unchanged. `_wall_art_cover` checks each MURH lies in its house's art.
Screenshots `art/screenshots/p1_wall_in_house_{inside,outside}_{before,after}.png` (house 82, house 87),
`p1_wall_in_house_inside_classic.png`.
**MURH2 (planet 2) is the same** (2026-10-03): all 32 MURH2 (id 260) line the side walls of the 13 HOME2 and the
planet 2 MAISON / MAISNEW; their 0.2..0.4 m rampart art (sand on both sides) stood in every planet 2 house, so MURH2
also draws nothing in the remake looks (collision and classic unchanged; `art/README.md` "MURH2 draws nothing").
**Ground scatter stays out of buildings** (user request 2026-10-03): sand drifts (`Detail/Ground`) and loose rubble /
debris (`Detail/Scatter`) of every art placement are clipped at world load against the ground outlines of the other
solid-at-load objects (`scripts/art/scatter_clip.gd`, called by main.gd after `CardGates.dress_readers`), e.g. the
LIEN fence rubble in house 82 and in the planet 1 hall. Details: `art/README.md` "Ground scatter stays out of buildings".
**No tables or chairs in buildings** (user decision 2026-10-03, both games): the remake art puts no tables, chairs,
stools, benches, desks or cushions in building interiors (original objects such as the TABLE card readers and the
MA beds stay). See `art/README.md`.
**Planet 2 hall MAIMAIRE 31 (checked 2026-10-03):** it has a single MAIRH lining (33, west wall), so its east wall's
only face is MAIMAIRE's own. In EMPIRE.EXE every MAIMAIRE face has flag byte 2 = double-sided: the renderer's
pass 1 (2701:0D28) draws flag 0 / 2 faces whose facing test (2F39:056F) is negative, pass 2 (2701:112A) draws
flag 1 / 2 faces whose test is >= 0 (flag 1 = one-sided, e.g. MAIRH; flag 3 = never drawn), and in VGA pass 1 adds
0x80 to the colour (2701:10C5..10E1: the half-bright entries). So the original shows the east wall from inside, in
the half-bright colour. **Corrected by the DOSBox check step 3 (2026-10-04):** the classic look did NOT match: its
FRONT_FACING / back-face mapping was inverted, so it drew both hall walls full-bright from inside (and the outside of
every building half-bright); fixed in `shaders/classic_model.gdshader` (see "GE DOSBox check step 3"), which now also
culls flag-1 faces from behind. The remake art (wall slabs drawn both sides) is unchanged:
`art/screenshots/fix_hall31_east_wall_{classic,remade}.png` (before), `dosbox_ge_p2_hall_h084_sbs.png` (after).

**Props / vehicles detail pass (user request 2026-10-03, art direction "gritty and dirty"):** every prop, item,
terminal and the flying craft remodelled with much more detail and worn materials (`hull`, `grimy`, `soot`,
dusty amber `grimy_glass`, scuffed `screen_worn*`), same origin / footprint / collision / pick, classic look
unchanged. The craft near the start areas are the VOLANTs (planet 1 overhead, planet 2 nearby), now built on the
original silhouette; each dispenser shows whether it delivers oxygen or recharge (`prop_dispenser.gd`); the
terminal is back on the original wedge. Frame cost within noise at the start areas (`tests/props_detail_perf.tscn`).
Details, budgets and screenshots (`art/screenshots/props_detail_*`): `art/README.md` "Props / vehicles detail pass".

**AGE EXPRESS and PONT00 underside (2026-10-08):** EXPRESS = the original's 12 faces with per-face outward
hints (two arms' inner slopes and the bay ramps had been culled face-down, a duplicate triangle z-fought, decals
floated); PONT00 = one clear span with no pier: the player drives in the acid channel under the deck (the road
grid frees the deck's whole footprint, but 1 corner point of M1_00 #107; no collision, as in the original), so
nothing of the art may be below the FORMEC's 1.24 m top; the end transoms hang on the PONT01 lift towers.
Checked in `test_age_load`; details in `art/README.md` (group 2 "EXPRESS fixed", "PONT00, the overpass").
Note for builders: a `tri_out` centre must lie on the inner side of EVERY face it orients (a concave shell needs
one per face), and `PropKit.scratches` lines run up to half the patch width, so keep patches small on thin parts.

**Leftover detail pass (user request 2026-10-03, "gritty and dirty"):** the objects the other passes skipped got
the same treatment: card readers TABLE / TABLE01 (LEDs, gate numbers, scuffs, hazard collar, cables), the
medi-bloc (failing cross, worn screens, gauges, hoses, stains, the plain end faces fitted out), the generators
(cooling fins, coolant risers, gauge, a hum glow behind the louvres that goes off with the field), signs and
banners (faded, dirty, chipped, rusting; banners stained, torn and frayed; decals clipped to each plate so the
original designs stay readable), the paintings (picture untouched: foxed margin, chipped frame, dust, a hanging
wire), the hazard floor plates (full hazard border, warning marks, electrical burns, rust, oil; the lightning FX
unchanged), the obelisks (weathered stone, failing seams), the egg (glossy slime, mucus runs, a slime pool), and
the leftovers found in the coverage check: DECOBASE, the city bridge PONT00/01 and the guard ROBOT (its wear in a
separate Fine mesh, since the GROTTE mural bakes the robot mesh). Same origin / footprint / collision / rigs,
classic look unchanged, new materials `glow_hum` / `slime` in the shader warm-up. Frame cost at the start areas within the noise (best runs -0.16..+0.11 ms, `tests/props_detail_perf.tscn`).
Details and screenshots (`art/screenshots/leftover_detail_*`): `art/README.md` "Leftover detail pass".

**AGE NPC model pass (2026-10-08):** the sprite Beings' 3D remakes are checked against the frame F2 draws (each
sprite's close frame, at the same metres per pixel); CHEFSOLD, DOUANIER / DOUANE2, MARCHAND, FOURBE / FOURBE2,
TECHNO / 2 / 3, PRETRE / 2, TORTUE, GORE, MOTO / MOTO2, ROBOTBM / 2 and VERS were rebuilt to the frames'
proportions, silhouettes and liveries, and the polygon robots ROBOT1 / ROBOT2 got their originals' liveries
(parts, rigs, collision, classic look unchanged). AGE has no talking heads (message strip only), so the sprite
frames are the reference. Side-by-sides `art/screenshots/age_npc_*`, sheet
`age_npc_sheet.png`; details, tools and cost: `art/README.md` "AGE NPC model pass". Audit fixes (2026-10-09): CRABE / 2,
CLOPORT, FISH / 2, CRAPAUD, ESCARGO, MEDUSE / 2, GREMLIN, MUTANTE, PRETRE / 2 (head, hair, beard), TEKNOTE, ROBY,
YODA, ROBOT1 (open sensor bar) and TOUREL02 (livery) rebuilt to their frames / originals
(`art/screenshots/audit_npc/*_after_sbs.png`, `sheet_after.png`).
Pass 3 (2026-10-11, groups 1 / 2: ALIEN, BONZE / 2, BOSSU / 2, BOUYON / 2, CRABE / 2, CLOPORT, CRAPAUD, ESCARGO,
FISH / 2, FOURBE / 2, DOUANIER / DOUANE2, CHEFSOLD): two or three compare -> adjust rounds each against the close
frame (front and 3/4, same metres scale, plus the in-engine pose strip), closer silhouettes / liveries and more
detail; `art/screenshots/npc_pass3/<M>_rounds.png`, `sheet_g12.png`; details `art/README.md` "AGE NPC model pass".
Pass 3, groups 3 / 4 + polygon robots (2026-10-11: GORE, GREMLIN, MARCHAND, MEDUSE / 2, MOTO / 2, MUTANTE, PIEUVRE
/ 2, PRETRE / 2, ROBERT, ROBOTBM / 2, ROBY, TECHNO / 2 / 3, TEKNOTE, TORTUE, VERS, YODA, ROBOT1, ROBOT2, TOUREL02,
CERBER): two to four rounds each against the close frame / the original .3D; `npc_pass3/<M>_rounds.png`,
`sheet_g34.png`; tools `tools/age_npc_compare/multi_shot.tscn`, `p3.sh`.

**Godot pitfalls met so far:** JSON numbers are floats (`5 in [5.0]` is false; convert ids with `int()`); material
`modulate` propagates to children (use `self_modulate`); shader instance uniforms use fixed indices (creature 0..8,
seed_origin 14, fx_tint 15); `DisplayServer.keyboard_get_keycode_from_physical` fails headless.
