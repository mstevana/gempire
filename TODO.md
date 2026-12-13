# Galactic Empire remake: open tasks

_Last updated 2026-10-14._ Only work not yet done goes here; remove items once finished. Decisions, remake choices,
engine facts, tooling and the game structure are in `remake/README.md` (read it first when resuming).

**2026-10-13 (bump agent):** `run_tests.sh age` 24 suites, 1 failure, also alone: `test_age_city` "M1_00: cache miss
after clearing it" (the city came from the cache, 56 ms, after `clear_cache`: the cached file not removed? a Godot
holding it?). Not related to the bump change (the city never touches the runtime); investigate.

**2026-10-13 (anti-aliasing agent):** full run 29 suites, 1 intermittent failure: `test_age_zones` "M2_00 centrifuge:
turning 20 degrees while carried adds to the drum's turn" (got 32 = 20 + 6 extra); passed twice alone right after.
Not related to the AA change (headless, no rendering); timing of the drum tick vs the turn? Investigate if it repeats.

**Status (2026-10-14):** full run 33 suites, 0 failed (`bash run_tests.sh all`). Intermittent failures seen in
parallel/agent runs (each passes alone): `test_age_walkthrough` `_arrest_in_window`, `test_age_zones` centrifuge turn,
`test_age_city` cache miss after clearing; investigate if they recur. No agents running. Done 2026-10-13/14: VIADUC
without struts, anti-aliasing option, armed-only firing, bump events + inflatable barriers, 2D-room mouse/pointer,
return position after the bar etc., pass gates open/closed + save restore. See "to check in play". Rules for future agents: max 8 agents, max 2 Godot each.

## Requested passes (user, 2026-10-08) — all AGE only
- **Code fidelity pass (AGE):** "the remake code is buggy". Systematically re-check the original AGE code (asm,
  `reveng age/` docs) against the AGE remake code, system by system: movement and collision, zones and triggers,
  event VM ops, behaviour scripts, NPC / creature AI, combat and shots (incl. aim), stats, items and tools, radar,
  travel, saves, HUD / cockpits, 2D rooms. List each mismatch, fix it with a test, and record the result per
  system in the README. Use parallel agents per system (max 8, max 2 Godot each); no DOSBox unless the user is away.
  *Status (agent, 2026-10-08; results in README "AGE code fidelity pass"; all AGE suites pass):* every system
  done (fixes: env-tick periods, item / shot / tool sounds, Being blocking + bump jolt, zone x floor, the stat
  alarm blink rate). Left, minor: the message counters' blink rate and the HUD meters / compass were not
  re-read (DOSBox-checked earlier); the headless 2D anim stand-in never ends looping layers (test-only).

- **"Check that AGE can actually be finished" (user, 2026-10-09):** done. `tests/test_age_walkthrough.tscn`
  plays new game -> ending M2_01 (+ its menu) through the real scenes / scripts / zone test / clicks / selector /
  travel (README "AGE can be finished"). Blocker fixed: carried items had no object outside their home level
  (116C:0632 appends one per carried item), so the Gravitik bomb's switch-on never set gvar18 = 2 in M2_00.
  The yes / no question is done (2026-10-11, see "Awaiting user confirmation"). The optional branches (the
  audience, both arrests, the prison / interrogation M6_03, the weapons back, the desert priest's tracer) are now
  walked too (2026-10-11): no remake blocker. The ORIGINAL dead-ends if the player is arrested between the
  church's second visit and the palace (gvar22 4 overwritten, Lonasi's proposition never comes): guarded in the
  remake (user decision 2026-10-11, see "Awaiting user confirmation").

## Awaiting user confirmation in play
Done and tested; remove once the user confirms:
- **AGE bump events / inflatable barrier (user bug 2026-10-13; README "AGE bump events and the inflatable
  barriers"):** the original's bump test (A(obj, 97), a proximity event every tick within the object's radius +
  params 0x14) was never ported, so no bump trigger ran. Now ported for every level (14 triggers, 17 objects). To
  check in play: drive toward either M1_00 barrier (628, -2890) or (-2590, 576): it inflates about 7 m before you
  reach it and blocks; get the Decompressor from the Tekno at (656, 3648) (F6 twice), use it on the barrier: it
  goes flat and you drive across; use again: it rises. The barrier at (-2590, 576) falls flat again within 10 s
  while you are nearby and rises at the next approach (original). Also now live, as in the original: the MAGNET
  bumps (M1_00 id 426, M2_00 obj#57: the weapons stashed when you drive close), the M2_00 CUBEs (stat 2 -1 a
  tick near it unless gvar11), the MERDOS / PANADMI / ROBOT1 messages, the M2_00 tunnel, M2_00 T131's NULOS.
- **Anti-aliasing option (user request 2026-10-13; README "Anti-aliasing"):** Options -> Display "Anti-aliasing":
  Off / FXAA / SMAA / MSAA 2x / 4x (default = the look so far: project.godot's msaa_3d=2 is 4x, not 2x) / 8x / TAA /
  FSR 2, live, both games, on the window and every 3D SubViewport (cockpit sets, head, item views, room / interlude
  bands, warm-ups); F2 is always without AA (the original's crisp pixels). To check in play: pick each mode and look
  at lamp wires / roofs against the sky in M1_00; TAA / FSR 2 while turning (thin wires break up / ghost a little,
  `art/screenshots/aa_taa_moving.png`); F2 stays hard-edged whatever the setting; the remade cockpit and the talking
  head stay smooth in every mode but Off / FXAA / SMAA. Cost here at 1600x900 was < 0.7 ms for every mode; tell me
  if a mode stutters at your resolution.
- **AGE "mound" near the M1_00 start + lift ride stutter (2026-10-11; art/README "VIADUC, the hump", README "AGE
  drawing between ticks"):** the dark hump with stair-like rails and the small triangle over it, seen at heading
  093 from the start road, is the VIADUC ramp pair (#100 / #101, with the GUIDE beacon), not a PONT01 lift: its
  art filled the space under the original's thin plates with dark concrete. It is now an open steel ramp (pale
  plates exactly on the original's surface, stringers, trestles; the ground shows through). The PONT01 lifts were
  checked and left as they were (flat, flush with the road). To check in play: the hump near the start no longer
  reads as a mound (`age_lift_platform_sbs.png`); and riding the bridge lifts up / down is now smooth (the camera
  stepped once a tick while the platform rose every frame).
- **AGE palace dead-end guard (user decision 2026-10-11; README "Remake choices", "AGE can be finished"):** an
  arrest after the church's second visit and before the palace no longer blocks Lonasi's proposition (gvar22 back
  to 4 when the next level or a save loads; dead-end saves repaired). To check in play: get arrested in that window
  (or load a save stuck there), then enter the palace: the proposition comes. Other arrests are unchanged.
- **AGE arrival flight smoothness + frame-rate counter (2026-10-11; README "AGE arrival flight smoothness",
  "Frame-rate counter"):** to check in play: the flight after the intro now glides (camera and ships drawn between
  the 70 ms ticks; it moved 14 times a second); the cut from the intro to the flight is now ~30 ms (was up to
  1.6 s: the flight is prebuilt while the intro's menu is on screen, so the menu may hold ~0.3 s once, unseen
  unless you hover a line right then; pressing Start at once still gives the old ~0.5 s); F2 stays stepped as the
  original. **F12** shows fps + frame ms top-right (both games, all looks; also
  Options -> Display; remembered). Tell me if the flight still stutters on your screen (then try with the counter on).
- **AGE click fires only an armed weapon (user bug 2026-10-13; README "AGE: a click fires only an armed weapon"):**
  to check in play: with a weapon only selected (selector screen not red) a left click / RT fires nothing in
  steering mode, the modern look and pointer mode (pointer mode: the click picks up / talks / touches instead); F1
  (or the selector button, or F with the weapon selected) arms it, then a click fires (beams, sound, dose). A tool
  switched on: pointer click uses it, steering click does nothing. The missile flight fires only with the laser
  armed. Also `test_age_city` "cache miss after clearing it" failed once in the full AGE run, passed alone (timing?).
- **AGE return from a room / level: the player's place (user bug 2026-10-13, "teleported to the starting point
  after the bar"; README "AGE travel" Where the player stands on return; tests/test_age_return):** to check in
  play: leave the bar (and the Tekno factory) -> M1_00 with the FORMEC at the door, facing as it was; the audience
  -> the city square (0, 0); the palace's own door and the church -> fresh M1_00 (the start; after the church
  outside the church, label 41); a save in the bar, loaded, then the exit -> still at the bar door.
- **AGE 2D rooms: the mouse as the original (user request / bug 2026-10-13, "no pointer in the bar"; README "AGE 2D
  rooms" Mouse):** to check in play: walk into the bar from M1_00 (and the other rooms: Tekno, palace, prison,
  church, the ship) in all three looks: a pointer shows at once (remake looks: the normal cursor, a hand over a
  hotspot with its outline; F2: the original's diamond, standing still, the Windows cursor hidden over the
  picture); clicking a person / object reacts once per press; nothing happens on empty space; Esc menu -> Resume
  keeps the pointer. As the original: no pointer and no clicks while a room plays a scripted sequence (the
  church's opening ~12 s, some Tekno / palace scenes; the ship and the epitaph never show one); both buttons
  together click nothing. (Full AGE run after it: 23/24 pass; `test_age_walkthrough` `_arrest_in_window` failed
  again in the sequential run, the known intermittent one above, and passed alone.)
- **AGE pass gates (user bug 2026-10-13 "the 'access forbidden without pass' gates look closed even when open";
  README "AGE pass gates", art/README GRILLE01 / GRILLE02):** to check in play: M1_00's checkpoints (BARRAGE:
  Centre pass on the readers at (0, 1721) / (0, 1619), Rachnou pass at (-2300, -514 / -617), Tekno pass at
  (1245, 1430 / 1534)) and M2_00's gate pairs (the army pass at (-2000, 350 / 450), (4500, -3816 / -3716),
  (4100, 1850 / 1950), (0, -1166 / -1066)): the bars slide apart into the posts and the
  rails rise into a lintel, a green LED lights; the other gate of the pair closes; after the bar / a save's load
  M1_00's gates are closed (the re-entry code) and open again with the pass; M2_00's open gate stays drawn open
  after a re-entry / load (F2 then shows the original's closed lines until the next morph, as the original).
  Note (original's script, not changed): T104 / T106 / T108 close the outer gate without SOLID_ON, so it can be
  driven through while drawn closed (also in the original).
- **AGE yes / no question (IF_YESNO, 2026-10-11; README "AGE yes / no question"):** to check in play: Karin's
  bargain (M6_01, both answers), the formec change / ROBERT's weapons / the "pass?" guards in M1_00 and M2_00, the
  interrogation (M6_03): the world freezes, the question stays on the line; F2 classic = keys only (Y J O S Enter /
  N Esc), modern / remade = the panel (mouse buttons, the cursor shown in 3D, pad A / B, the yes letter of your
  language). Note: the bar has no "leave the bar?" question in the original's script (its string is unused).
- **AGE street lamps (M1_00, user request 2026-10-11; README "AGE rust-glow city", art/README "AGE street
  lamps"):** with the rust-glow city on, the purple roadside trees are now tall rusty sodium lamp posts (arm over
  the road) that light the road and the lower facades from dusk; off by day; a few dead or flickering. F3 / the
  option swap trees <-> lamps live; F2 shows the original. Also, in every remake look, the paved roads keep a faint
  glow at night so their edges read. To check in play: night readability on the roads, the lamps' look by day,
  the halos in the haze, that nothing feels off around the lamps (they are scenery: no collision, as the trees).
- **AGE rust-glow city (M1_00, 2026-10-08/09; README "AGE rust-glow city"):** to check in play: the overall
  look against the setting bible (day / dusk / night), F3 and Options -> Display toggle, F2 shows none of it;
  that nothing hides what you need on the roads; neon / stencil glyphs; M3_00 arrival flight. **Second pass
  (2026-10-11), to check in play:** close-up detail on the roadside facades (window frames, bars, AC units,
  shutters, balconies, fire escapes, clamps, plates, cornices, parapets, sagging awnings); distant craft in the sky
  (day / night lights); the night wet film (now a dark damp film with light streaks: still too strong / too weak?);
  load time (city cached: the first load after an update rebuilds ~1.6 s, then ~0.1 s). Sheet
  `remake/art/screenshots/age_city2_sbs.png`. Possible follow-ups: better hauler / train shapes; the steam count
  (~650); close-up kits on corner buildings' second road face.
- **View distance + clickable cockpits**: starts at the planet's own distance; PgDn/PgUp; Options → View distance;
  right click frees the cursor in the classic/remade cockpit; hover labels; key names follow the keyboard layout.
- **Hazard effects** (electric plates now only the plate itself, ±51) and **danger cordons** (red and transparent).
- **Player shots and throws**, **sounds**, **rules and presentation** from the 2026-09-30 port.
- **Re-audit fixes** (2026-10-01): model radius from the .3D header (hazard boxes, reach, crush, drawn test);
  collision at load only for objects touching the ground (no invisible hidden fences); hit scripts first match only;
  SOUND src 0 only when drawn; touching an NPC (E) fires its touch script; death events; NPC aim search, floored
  vectors, tick order, mines, turrets, projectiles, hit freeze; animal race alarm, children, heading, eggs, steering,
  steak pool, hatchling scale; silent hand switching, armour shield rules, world paused during story screens, bumps
  every other tick (no creature bump sound), sprint removed, theft events on hand-taking, steaks outside the carry
  limit, fatigue per click, current hand saved.
- **Quality-of-life ideas 1–10** (`remake/README.md` § Quality-of-life additions says what diverges): autosave +
  death-menu load, confirmations, focus pause; display settings + UI scale; meter numbers, comfort band, early
  warnings; message log (L) + dialogue transcript; objective + journal (J) + optional hints (off); inventory panel (I);
  interaction prompt; full gamepad support + tone hotkeys.

## Known issues / small leftovers
- New in play to check: the inventory panel no longer pauses (as in the original, the world ticks behind it while
  the player is held); eggs are full slot animals (they can be shot, block, show on the radar); old saves load with
  the right door/lift states (version-1 remap); animals are saved, and a saved corpse stays a corpse until its death
  effect ends; the game starts in English when no language is saved; F aimed at nothing nearby always switches the
  tool on/off (never the weapon), and the fire key arms/disarms a selected mine; paintings ("work of art") and other
  models with stacked faces no longer flicker (screenshots `remake/art/screenshots/work_of_art_*`); the dialogue
  screen names items received / given / confiscated in a talk (gold, also in the transcript).
- New on 2026-10-11, to check in play: **AGE NPC pass 3, groups 1 / 2** (remake look; F2 unchanged; art/README
  "AGE NPC model pass", pictures `remake/art/screenshots/npc_pass3/<M>_rounds.png`, `sheet_g12.png`): CRABE / 2
  (high on thin legs, one claw raised, one low in front: the wind-up turns the raised claw over the face, is it
  ok?), CLOPORT (chestnut, red rims), CRAPAUD (oval eyes, ragged teeth, wide lower lip), ESCARGO (stump shell,
  face niche), FISH / 2 (eye bulges, crest, sharp spines), FOURBE / 2 (spine mane, bolstered sled), DOUANIER /
  DOUANE2 (rounded armour, T visor, black waist crescent), CHEFSOLD (white / teal suit, orange gloves), ALIEN (dark
  chest, straight horns), BONZE / 2 (high cowl, sloping mantle), BOSSU / 2 (teal / cream disc), BOUYON / 2 (lobed
  pine-cone body, hanging tentacles). Watch idle / move / wind-up / hit / death and that FISH sits on the ground.
- New on 2026-10-11, to check in play: **AGE NPC pass 3, groups 3 / 4 + polygon robots** (remake look; F2
  unchanged; art/README "AGE NPC model pass", pictures `remake/art/screenshots/npc_pass3/<M>_rounds.png`,
  `sheet_g34.png`): GORE (violet plates, thick arms), GREMLIN (mask face), MARCHAND (brown suit, straight yoke),
  MEDUSE / 2 (small dark mantle, thin black tentacles), MOTO / 2 (pale fairing, rider hidden), MUTANTE (arms over the
  bar, crystal shards: check the cage animation still reads), PIEUVRE / 2 (big side eyes), PRETRE / 2 (cowl, long
  staff gripped low), ROBERT (saucer hat, egg body), ROBOTBM / 2, ROBY, TECHNO / 2 / 3 (floats 0.16 m higher:
  check it does not look too high or clip doorways), TEKNOTE (slim), TORTUE (high cracked dome, fringe), VERS,
  YODA (stole instead of ears), ROBOT1 (wedge body, no tracks), ROBOT2 (blue ridge gun), TOUREL02, CERBER (tan /
  cream livery, red visor ramp). Watch idle / move / wind-up / hit / death.
- New on 2026-10-09, to check in play: **AGE NPC audit fixes** (remake look; F2 unchanged): CRABE / CRABE2 smaller
  (1.35 m) and orange with raised claws, CLOPORT (golden upright bug), FISH / FISH2 (spiky balls on the ground: check
  they don't float or sink where placed), CRAPAUD (toothy face plate), ESCARGO (horn shell), MEDUSE / MEDUSE2 (tall
  narrow mantle), GREMLIN (big orange head), MUTANTE (kneeling against the bars: check it stays inside the cage when
  it animates), PRETRE / 2 (hair, beard, gold hood), TEKNOTE (wide crouch: the raised gun arm in the wind-up), ROBY
  (hover bowl), YODA (ears, apron), ROBOT1 (open sensor bar on posts), TOUREL02 (red / teal livery). Watch the
  idle / move / wind-up / hit / death states; pictures `remake/art/screenshots/audit_npc/*_after_sbs.png`.
- New on 2026-10-08, to check in play: **AGE model audit fixes**: the v5 loader reads 5..8-vertex faces (CENTRIF
  ceiling, COIN, EGLISE, GARNIS, USINE, MAIPAR, BAR, TENTE, LUNET, LAZLEGER, TRACEUR, CERBER, TOUREL02: look in F2 for
  holes / odd fills, drive around them); **the centrifuge ride** (M1_00 zone 106, M2_00 zones 104 / 108): the view
  spins with the drum (3 / 6 degrees per tick), turning is still allowed while carried, the ramps sweep past the
  crosshair, the release keeps the new heading; smooth in the remake looks, stepped in F2. Art: CENTRIF (closed dark
  ceiling from inside, nothing at eye height), COIN (red octagon), DEPOBIS green / DEPOTDIS blue, PORCEL01 opaque,
  PORTAIL2 spikes (the morph from PORTAIL1), GROPOTO2, sprite-flora colours, VOLANT / FLYMEC liveries
  (README "AGE v5 n-gons", art/README "Model audit fixes").
- New on 2026-10-02, to check in play: **classic cockpit (F2) = the original look** (original models in the planet
  palette, original sky/ground, no remake overlays, original-coloured talking heads; screenshots
  `remake/art/screenshots/classic_*`); **radar** now north-up like the original (only the heading line turns), with
  true model outlines and the original scale (start zoom 48 = 32 m; screenshots `radar_after_*`; fences drawn once,
  not XOR-cancelled); **LIEN chain fences** block NPCs, animals and the player as in the original (robot 301 stays in
  its pen); **dispensers** deliver again when no oxygen/recharge with units is carried; **hall** without the teleport
  ring (`hall_no_ring_*`); **planet 2 paintings** backing out of the wall (`painting_backing_p2_*`); **original
  conversation screen** in the classic cockpit (`classic_dialogue_*`); **ground dots** (classic, view range > 525);
  **nod/tilt** fixed in the remake head; **fence corner posts** solid on all planets (planet 1 exit now needs card 40
  and badge 7, route in README; `corner_closed_*`).
- New on 2026-10-02, to check in play (second batch): **Warhound FORMEC pods** (role liveries, weapon turrets that
  follow the NPC's weapon / the player's selected weapon, amber glass; `formec_warhound_*`); **remade cockpit detail
  pass** (`remade_cockpit_detail_after_*`); **new projectile art** (`newart_*`); **classic look**: horizon row as the
  original, original pointer, conversation fades and wipes.
- New on 2026-10-03, to check in play: **detail passes** — ground (relief, cracks, stains, rocks, junk, alien grass;
  `ground_detail_*`), buildings (weathering, roofs, interiors; `buildings_detail_*`), props and the VOLANT ships
  (`props_detail_*`), sky and horizon hills (`sky_horizon_*`); **mine/grenade explosions** (`mine_explosion_*`);
  **weapon shot effects** with smooth interpolation (`shots_*`); **planet 4 hint mural** (`p4_hint_mural_*`);
  **original conversation screen** fills the window; animals no longer spawn in view (remake look) and no longer
  walk through/onto planet 4 plants (plants now block, as in the original; the player bumps into them too).
- New on 2026-10-03, to check in play: **planet 1 houses** no longer have a perimeter-wall panel inside them (MURH
  is the house's inner wall face; its art now draws nothing; `p1_wall_in_house_*`). The "invisible hall wall" was
  not found (every solid face has art within 30 cm; new test); tell me where it was if you meet it again.
- New on 2026-10-03, to check in play: **uneven ground no longer shimmers** when walking toward it (the fine patch
  now moves in 0.4 m steps so its triangle split stays fixed; `ground_shimmer_*`).
- New on 2026-10-03, to check in play: **FORMEC pods** no longer show a seam between base and cabin at eye level
  (cabin front cap + skirt; `formec_gap_*`).
- New on 2026-10-03, to check in play: **leftover detail pass** — card readers, MEDIBL, GENER (hum glow while the
  field is on), signs, banners, painting frames, electric plates, obelisk, egg, DECOBASE, city bridge, ROBOT
  (`leftover_detail_*`).
- New on 2026-10-08, to check in play (AGE): **NPC models redone after their frames** — CHEFSOLD (white spacesuit,
  M2_00), DOUANIER (M2_00) / DOUANE2 (M1_00) customs walkers, MARCHAND, FOURBE / 2, TECHNO / 2 / 3, PRETRE / 2,
  TORTUE, GORE, MOTO / 2, ROBOTBM / 2, VERS, and the liveries of the polygon robots ROBOT1 / ROBOT2. Check them in the levels (size next to the pods, animation: walk / wind-up / hit / death, the
  Charge glow at the gun / orb, nothing floating or sunk) and against F2 (`remake/art/screenshots/age_npc_sheet.png`).
- New on 2026-10-08, to check in play (GE): **service bay (MEDIBL01/02, "REVISION COMPLETE") is carved inside as the
  original** — an open-ended room you walk into (steel deck, back wall with ports / screen / cross, ceiling lights),
  brown service walls that slide in on rails with bellows and a pleated hood when you answer Y (magenta treatment
  lamps), and slide out when you leave; F2 shows the original. Check the walk-in, the walls closing round you, and
  that nothing clips the cockpit view inside (`remake/art/screenshots/ge_service_*`).
- New on 2026-10-04, to check in play (GE and `--game=age`): **low-health vignette** (user request): below 30 %
  health (GE life < 42/137, AGE survival < 65/215) the 3D view's borders fade to red, stronger and pulsing faster
  as health falls; modern HUD and remade cockpit only (not F2), hidden under menus / dialogue / story screens and
  during AGE's missile flight; Options → Display "Low-health alert" (on by default). Check its strength, the pulse
  and the fade feel right, and that the hit flash still reads over it (`low_health_vignette_*`).
- If test_logic hangs again, the new StallWatch line in the run_tests.sh output names the step; investigate then.
- test_ai "P=10: NPC flees" failed once in a parallel run (distance 120 -> 130, needs > +10); passed 7 runs after.
  Likely a timing flake; investigate if it recurs.

## Advanced Galactic Empire (AGE) in the same app
Comparison: `reveng age/docs/comparison_ge_age.md`. Decisions (all GE decisions carry over, F2 = original look per
game, art and shots rules) are in `remake/README.md` "Remake choices".
- New 2026-10-08, to check in play (`--game=age`, new game): **the arrival flight (M3_00) after the intro** now
  shows the 3D levels' remade ground, roads, city horizon, sky and sun (M1_00's Shade look) in the remake looks;
  F2 unchanged (`age_arrival_band_*`). **Servicing** (a MEDIBL cabin in M1_00 / M2_00) stays reddish: the original
  tints the same way (asm, README "AGE arrival band art and servicing palette"); F2 now also turns the sky orange
  and the ground dark red during it, and both come back after (`age_service_*`). Tell me if the remake look's tint
  should be toned down despite the original.
- New 2026-10-08, to check in play (`--game=age`, M1_00 (-2650, 2500) / (2650, 2500), M3_00): **EXPRESS stop
  fixed**: the two arms' inner slopes and the bay-side corner ramps were wound face-down (holes from above and
  from the bay), a duplicate end-slope triangle z-fought, weathering decals floated off the low end triangles, the
  ridge coping hung over the slopes; now exactly the original's 12 faces. F2 unchanged. If something else looked
  wrong to you, say what (`remake/art/screenshots/age_express_sbs.png` = original | before | after,
  `age_express_{top,open,corner,low}_{before,after}.png`).
- New 2026-10-08, to check in play (`--game=age`, the PONT00 bridges): **nothing stands under the deck any more**:
  the V pier (legs, plinth, braces, pipe, debris) stood in the acid channel with no collision, so the player drove
  through it; the deck is now one clear span (girders >= 1.45 m) whose end transoms hang on brackets bolted to the
  PONT01 lift towers; no collision, as the original (`age_pont00_open_*.png`, sheet `age_pont00_open_sheet.png`).
- New 2026-10-08, to check in play (`--game=age`, remake looks): **script motion drawn between ticks**
  (AgeTickLerp, README "AGE drawing between ticks"): the M1_00 bridge lifts (and the player riding them), doors /
  morph art, servicing, transit cars and moving actors / Beings (now also their turns) should move smoothly, with
  no slide across teleports or appearances; F2 keeps the original's per-tick steps.
- New 2026-10-08, to check in play (`--game=age`): **the inventory screen** (I / pad Y / the INVENT. button in
  pointer mode; it never existed before: AgeInventory, README "AGE shell" Inventory screen): drag items between
  the grid and the selector / preselected slots in F2, remade and modern; the selector item is switched off on
  closing (as the original). **The laser now hits where the crosshair / sight points** in F2 and the remade
  cockpit (the aim ray ignored the off-axis frustum, README "AGE gameplay" Aiming).
- New 2026-10-08, to check in play (`--game=age`): **pointer mode, a click in the 3D view acts at the cursor**
  as the original (it used to drop back to steering): with a weapon armed it fires at the cursor (beams to the
  cursor), with a tool on it uses it on the object there, with nothing active it picks up / talks to / touches
  it; the right button returns to steering (README "AGE shell" Pointer mode). **Quicksand** (M2_00, around
  (4350, 280); remake look): wet rippling sand, water film, crust plates at the edge, tracks sinking in, no
  longer slab road (`age_quicksand_{before,after}_*`). **M4_00 acid channel walls** lighter by day
  (`age_acid_walls_{before,after}_m4_00_*`); say if still too dark / now too flat. **F2 turret shot**
  (PROJECT.3D, M1_00 zone 418 around (300, -2464)): now drawn unrotated like the original's pool object (a short
  line along world x); not compared with DOSBox.
- Steps 1–2 done 2026-10-03 (core `scripts/` + `games/ge/`, `GameDefinition`, game select, per-game saves with
  migration; the backup `backup_remake_pre_split/` was deleted by the user on 2026-12-13; README "Structure"). To check in play: game select screen, Esc menu
  "Switch game", old saves found under the GE entry.
- New 2026-10-04, to check in play (GE): **no rubble/sand inside buildings** (one load-time rule, ScatterClip, all
  planets; `fix_lien_rubble_*`, `fix_murh2_sand_*`), **no tables/chairs/benches** in houses, hall, HOME2
  (`fix_furniture_*`). Planet 2 hall east wall: it did NOT match (DOSBox step 3, below); fixed with the classic
  look's sidedness.
- New 2026-10-04, to check in play (`--game=age`): **AGE art group 1** (4X4–CEL06, 41 models incl. 9 animated
  sprite beings; `age_art_g1_*`, sheet `age_art_g1_sheet.png`). CASINO (user): no neon glyphs or dark blotches,
  hung by cables from two 7.5 m masts with guy wires (the original floats); the masts and guys are art only, no
  collision (the player can drive through them): add collision if that bothers.
- New 2026-10-04, to check in play (`--game=age`): **AGE rooms, ground, roads, sky, day/night** remade (8 room
  backdrops + animation sheets at 6x; per-level ground and roads; skies with clouds/moons/stars; real night;
  `age_room_*_remade`, `age_ground_*`, `age_sky_*`). Cost measured uncapped 2026-10-04 (1600x900, vsync off):
  GPU +0.15..+0.80 ms, CPU +0.13..+0.21 ms per level, within budget.
- New 2026-10-04, to check in play (`--game=age`): **AGE art group 2** (CELULE–FOURBE2, 47 models: structures,
  CERBER sentry, flying craft, explosions, 16 animated sprite beings; `age_art_g2_*`, sheet `age_art_g2_sheet.png`).
- New 2026-10-04, to check in play (`--game=age`): **AGE art group 4** (PIGEON–YODA, 66 models: player FORMEC
  VEHIC01 in Warhound style, door rigs, prison/factory/viaduct, 18 animated beings; `age_art_g4_*`, sheet
  `age_art_g4_sheet.png`). TOUR: braced legs kept, lone post under the ramp end removed (user, 2026-10-04).
- New 2026-10-04, to check in play (`--game=age`, M1_00 east of the start on the z 3200 road, heading 089;
  also M1_00 (3550, 0), (2078, -2140), M2_00, M4_00): **PONT00 is now an overpass you drive under** (user report
  "more like a bridge rather than a wall"): a steel girder deck (since 2026-10-08 one clear span on the lift
  towers, no pier), open underneath, lamps under the deck at night; no collision, as in the
  original (id 716). Also fixed: the road grid now clears whole 8-unit cells like the original, so the road on
  top of each bridge is no longer blocked by a 6-unit invisible wall at the deck ends. Check the look by day and
  night and driving under / along it (`age_pont00_*`, `age_pont00_sbs.png`).
- New 2026-10-04, to check in play (`--game=age`, same places as PONT00): **PONT01, the deck-end pieces, is a
  bridge LIFT in the original**, not a ramp (its behaviour script lifts it 35 units = the deck top when the
  player enters the zone on it; both lifts of a bridge rise, the player rides up, crosses the deck, the other
  lift brings them down; the channel under the deck is acid). Your "approach ramp / abutment carrying the upper
  road up to the deck" is therefore built as a road-lift abutment: the platform (a slab of the deck's road with
  the original's A-lines as steel hoist frames) rides with the object; two concrete pier walls with steel guide
  towers, counterweights, cables, signals, floodlights and lamp posts stay on the ground outside the road. At
  rest you drive through it at ground level (nothing solid, lanes clear, as the original: id 605 is never
  solid). Check the look day / night and raised (`age_pont01_*`). User decision 2026-10-04: keep the lifts.
  Also fixed: behaviour-script motion (actors moving / turning their own object) is now drawn in AGE.
- New 2026-10-05, to check in play (`--game=age`): **AGE player zones now fire** (the original's per-tick zone
  test 0600:0C33; README "AGE player zones and the acid channels"): driving onto a PONT01 lift raises the bridge
  and carries you to the deck, the other lift brings you down; strafing off a raised deck costs 200 survival;
  acid burns (M1_00 / M2_00 -10 a tick, the M1_00 lake -2, M4_00 -20 / -40) with "CAREFUL ACID!"; the quicksand,
  guide checkpoints, gates, tutorial monologues, M4_00's wrapping edges and the ending's zone 117 work; turret
  zones (LAZFIX / LOSANGE) shoot (16 damage a hit at screen 10 in M1_00). Faithful quirk: in M4_00 the deck zone
  107 is on from the start, so crossing its rectangle at ground level (over the acid) also costs 200.
- New 2026-10-05, to check in play (`--game=age`, remake look): **acid channels** (tag-3 polygons, no longer
  roads): a sunken channel of murky glowing acid (bubbles, scum, foam, glow at night), pitted coping, warning
  stripes, stained banks; PONT00 now spans an acid channel. Check the look day / night (`age_acid_{before,after}_*`,
  user view (3050, 3200) heading 089) and say if it should be brighter / darker.
- New 2026-10-04, to check in play (`--game=age`, F2): **morphing objects** (explosions, FLYMEC, gates, barriers)
  draw in the level's VGA palette (they were black; `age_classic_morph_{before,after}_*`).
- New 2026-10-04, to check in play (`--game=age`): **AGE art shader warm-up** (`AgeArtWarmup`): no stall when a
  Being attacks / dies, a door opens, an object crosses its draw range or F2 is pressed for the first time. Costs
  +43..59 ms at level load; the first run after shader changes spends ~2.3 s once compiling (then Godot's cache).
  AGE art coverage is now 202/202 and enforced by `test_game`.
- New 2026-10-04, to check in play (`--game=age --scripts`, a grenade on a creature / NPC): **the grenade blast**
  (level label 16) gets GE's explosion in the remake looks (fireball, shockwave, sparks, debris, drifting smoke,
  scorch, flash, shake) around the EXPLOS01 shards; one blast per event (merged with the grenade's own burst);
  F2 = the original morph only. The explosion now waits for the lobbed grenade to land (sound and flash stay
  at the hit, as in the original): check the size and whether that split feels right; `age_grenade_blast_*`.
- Step 3 done 2026-10-03 (16 suites pass): data, loaders, AgeState, 3D host + FORMEC, 2D rooms, scripts + travel
  (cache restore faithful incl. stats/clock), gameplay (stats, selector, combat, Beings/creatures), shell (classic
  and remade cockpits, sounds, saves/autosave, Esc menu, docs computer, intro). To check in play: everything AGE
  (`--game=age`).
- New 2026-10-04, to check in play (`--game=age`): **AGE art group 3** (FUSION–PIEUVRE2, 47 models: buildings,
  barrier/gate morphs, items, sway plants, animated creatures; F2 keeps the sprites; AGE items are now drawn, as
  they weren't before; `age_art_g3_*`, sheet `age_art_g3_sheet.png`).
- New 2026-10-04, to check in play (`--game=age`, T with a laser on): **the missile is drawn** in the remake looks
  (MISSIL art at the flight's pose, exhaust flame / glow / smoke trail / light, the view slightly behind it, a puff
  where it was when the flight ends); F2 shows nothing, as the original (which never draws MISSIL.3D). Check the
  chase view's feel while steering and near walls; `age_missile_{before,after}_*`.
- New 2026-10-04, to check in play (`--game=age`, T): **missile camera as in DOSBox** (README "Missile camera"):
  every flight starts along the FORMEC's heading (readout = his heading, not N 000); steering banks the view by
  the steering word (up to 18 degrees, level again when it decays; no corkscrew); F2 = the original's grey
  "camera feed" (flat blue sky, flat dark-grey ground, grey models), the remake looks a light desaturation with
  faint scanlines. Check the bank's feel with the mouse and the arrows, and that the feed stays subtle;
  `age_missile_after_flight_*` (`_bank`), before: `age_missile_roll_before_flight_*`.
- AGE leftovers done 2026-10-03 (README "AGE leftovers"): missile camera on T / pad LT+A, objective + journal +
  hints, F2 sprite animation, per-weapon shot looks, art-coverage check, Windows export preset.
- New 2026-10-04, to check in play (`--game=age`; DOSBox check step 1, README "AGE 2D rooms" / "AGE scripts and
  travel" / "AGE shell", `reveng age/docs/player_travel_story.md` §3 / §5; side-by-sides
  `remake/art/screenshots/dosbox_age_{arrival_M3_00,rooms,M1_00_classic}_sbs.png`): **objective stages** follow the
  scripts' real order (17 stages: hermit, back_church and freed added; robots / bar_again texts fixed): read the Esc
  menu objective through a playthrough; **the 2D message box** in F2 (red, rows 0..7 / 8..15, one face per mark,
  two-row lines split); **the arrival M3_00** in F2 (Shade's daylight sky / ground ramps, the roads, horizon as the
  original; the remake looks with the art) and its 54 s pace (the original's depended on the PC); **the classic
  HUD's text** in red, the original compass table at the top left, the horizon 12 rows higher (view row 33) and
  the sky / ground ramps two rows per entry from the view's top; **road polygons** flat on the ground in F2 in
  every 3D level (M1_00, M2_00, M4_00, M1_01 colour 11, M4_01 colour 9; M4_01's colour checked in DOSBox step 2).
- New 2026-10-04, to check in play (`--game=age`; DOSBox check step 2, README "AGE DOSBox check step 2",
  `reveng age/docs/player_travel_story.md` §6; side-by-sides `remake/art/screenshots/dosbox_age_{M1_00_start_step2,
  M1_00_h126,M1_00_night,M4_01,bar_msg}_sbs.png`, `dosbox_age_{hit_flash,shot_lines,oxygen_out}.png`): **the view
  in every scripted 3D level** is the player's cockpit camera again (it was the scripts' cut-scene camera: a wide
  perspective, the M1_00 "slab" was the Astroshuttle overhead); F2: **segment trees** only near the player as the
  original's 20-copy pool (none on horizontal road edges), **far objects not drawn** beyond the view range,
  **colours 0..15** from the original's planet tables (M1_00 roads a little lighter), **night** halves the roads and
  flat-coloured models, **sub-levels** (M1_01, M4_01, M2_09) have a flat sky / ground (black indoors); **being hit**
  flashes the palette gold-white for ~43 ms in F2 (a short warm-white veil in the remake looks; it was a red veil);
  the classic selector screen turns red while a weapon is armed. The oxygen-out drain stays at 1 survival a tick
  (15 s; DOSBox shows 3 s, but DOSBox runs the game ~9x too fast).
- New 2026-10-04, to check in play (`--game=age`, F2; DOSBox check step 3, README "AGE DOSBox check step 3";
  side-by-sides `remake/art/screenshots/dosbox_age_M1_00_{start,h126,night}_step3_sbs.png`,
  `dosbox_age_gradient_rows_sbs.png`): **the classic radar** is a black box with one-pixel dots (64 units a pixel,
  1728 units around you, heading-up, at most 20, red centre; the M1_00 start shows the original's three dots), no
  grid lines; the remade / modern HUD radars now cover the same range (they showed only ~16 m); **the classic info
  line** under the selector screen shows the selector item's name in red (empty while the selector is empty; the
  aimed object's name no longer appears there), and the selector screen turns red whenever the item is switched
  on (tools too); **gradient faces** (robots, the bar's rim, EXPRESS, LAZFIX, ADMINI...) band one ramp entry per
  screen row from the face's top (the remake look unchanged).
- New 2026-10-04, to check in play (`--game=age`; DOSBox check step 4, README "AGE DOSBox check step 4";
  `remake/art/screenshots/dosbox_age_selector_views_sbs.png`, `age_item_view_{classic,remade}.png`,
  `dosbox_age_M3_00_band_rows_sbs.png`): F2's **selector and preselected screens show the items' 3D models** (the
  original's, not rotating, over the red / black fill; the dark name stand-in is gone); the remade cockpit shows
  the items' remade art turning slowly in the same screens (names at the screens' bottom); the **M3_00 arrival
  band** bands gradient faces per screen row in F2. (The 3 px wider selector view was explained and fixed in step 6.)
- New 2026-10-04, to check in play (`--game=age`, F2; DOSBox check step 5, README "AGE DOSBox check step 5";
  `remake/art/screenshots/dosbox_age_M4_01_interlace_sbs.png`): **far objects are drawn on every other row** (odd
  view rows, black / the sky between, one flat colour per face) once their depth minus radius passes view range x
  12 / 16 (M4_01's start: the COLONE 600 units ahead is striped as in DOSBox, the one 300 ahead solid; M1_00:
  beyond ~675 + radius); sprites, lines, road polygons and the dashboard views are never striped.
- New 2026-10-04, to check in play (`--game=age`, F2; DOSBox check step 6, README "AGE DOSBox check step 6",
  `reveng age/docs/player_travel_story.md` §3 / §7, `remake/art/screenshots/dosbox_age_story_*.png`): the story
  order was replayed in the original from the bar to the fortress and matched the remake's scripts, objective stages
  and ship routes; **the selector / preselected screens' models** now lose one unit on every positive coordinate
  (the original's nudged frame): items sit 3..5 px narrower on the right (Laser E's right edge 277 as DOSBox);
  **gvar100** (the fortress drop) is consumed by the next level load, as the original.
- New 2026-10-04, to check in play (AGE step 7, README "AGE step 7"): **the M2_09 fortress interlude** plays
  between the ship (M5_00's drop, gvar100) and M2_00, in both looks (F2: the original screen with the 1BIT01
  backdrop, the 1OMPTEUR strips sliding in at 35 Hz, the dashboard, the final tilt; remake look: the art, AGE's
  M2_09 sky in the backdrop's red, cinema bars); any key / click skips it (the original cannot be skipped);
  `art/screenshots/dosbox_age_interlude_M2_09_{classic,remake}_sbs.png`. Look at the remake look's pacing
  (~8.7 s as DOSBox) and whether its fortress is missed (the original's fortress exists only in the backdrop).
- New 2026-10-04, to check in play (AGE step 8, README "AGE step 8"; side-by-sides
  `remake/art/screenshots/dosbox_age_step8_{sidedness,M2_01,M5_00,M3_00_cull}_sbs.png`): **F2 draws faces one-sided
  by their flags** (flag 0 / 1 one side, 2 both, 3 never; no half-bright backs): look for holes or missing walls,
  and insides of buildings / tunnels that should or shouldn't show (the M2_09 slide's FLYMEC is now culled by its
  flags in F2, hidden in the remake look); **2D levels draw their world's ships over the backdrop**: the ending
  M2_01 (the transport flying into the bay, remade art in the remake look), the ship M5_00 (VAISSEAU crossing the
  map); M3_00's arrival band now culls by view range and stripes far objects in F2 (the empty horizon at its first
  key); **the ending** keeps "Congratulations, Major!" on screen and opens no menu by itself: a click opens the
  ending menu at any time, Esc / Enter / Space / a pad button only once the lines are over (your call whether keys
  should work earlier). Not done: per-polygon culling of the ground polygons (M3_00's far road strips); the
  classic pointer can be hidden under a passing ship.
- New 2026-10-03, to check in play: the 8 closed BLIND01 gates (planets 1, 2, 4) block (5-corner faces kept; ramp
  curtains; `p2_bridge_*`). (DOSBox steps 3 / 4 settled the original: the drawbridge blocks raised, and the closed
  gate blocks by itself: planet 4 gate 241, whose laser is never solid, stops the player from the south; README
  "GE DOSBox check step 4".) Someone set
  `RAMP_NY` in `scripts/world/world_object.gd` to 2.0 (switching the fix off) around 19:31; restored to 0.6 — if it
  changes again, find out who.
- New 2026-10-03, to check in play: **access cards named by gate** ("Access card — Gate 3"; numbers stencilled on
  the matching readers; F2 keeps original names; mapping in README Quality-of-life; `card_names_inventory.png`).
- New 2026-10-04, to check in play (GE, F2; DOSBox check step 3, README "GE DOSBox check step 3",
  `reveng ge/docs/game_rules.md` §8 / §12; side-by-sides `remake/art/screenshots/dosbox_ge_{p1_start,
  p2_hall_h084,p2_bridge_raised,p2_gate50}_sbs.png`, `dosbox_ge_hud_bottom_sbs.png`,
  `dosbox_ge_control_screen_sbs.png`): **classic look sidedness** (surfaces facing you full colour, insides of halls
  and houses half-bright; one-sided faces no longer drawn from behind: look for holes or missing walls),
  **per-model draw limit** (obelisks, laser posts, dispensers, pods etc. vanish beyond their .3D limit as in the
  original: check nothing important pops out too early), **cockpit frame colours** (much brighter: they were
  squared), **meters** (original gradients; shield centre boxed without armour), **compass** ("N 090 S" in red),
  **message line** (centred red text, no incoming animation, no ticker: long translated lines may run over the
  frame), **control screen** (the current hand's item model, red when armed; the pose is approximate).
- New 2026-10-04, to check in play (GE, F2; DOSBox check step 4, README "GE DOSBox check step 4",
  `reveng ge/docs/game_rules.md` §8 / §12; `remake/art/screenshots/dosbox_ge_{far_interlace,sight,radar_p2,plate_p1}_sbs.png`):
  **far objects striped** (every other row) once depth minus radius passes view range x 12 / 16 (with F2's
  Optimal range since step 5, only beyond ~94 m); **the original's sight** (a small
  blue / white box with a red dot at the middle of the windscreen) replaces the crosshair in look mode, none in
  pointer mode (the pointer sprite); **the classic radar panel**: black while you move or turn, drawn when you
  stand still, then frozen until you move (animal / FORMEC detectors refresh every frame on alternate rows,
  projectile radar leaves trails), outlines in the plain blip colour (white fences, not blue), no name label;
  the remake looks lost the radar blink (it was a misreading of the alternate-row copy).
- New 2026-10-04, to check in play (GE; DOSBox check step 5, README "GE DOSBox check step 5";
  `remake/art/screenshots/dosbox_ge_diamond_interlace_sbs.png`, `dosbox_ge_projectile_radar_p4.png`):
  **F2 starts in Optimal view range** (your decision): F2 climbs to 2000 within a second (mostly solid, ground
  dots, as the DOSBox shots); the remake looks keep the planet's value; Options / PgUp / PgDn while in F2 set F2's
  own range (shown as "(F2)" in Options), and switching F2 swaps the range live. In F2 the NPC / animal ranges
  follow the larger range too, as in the original: check NPCs far away don't feel too active. **The aim axis
  goes through the original's sight in every look** (your decision): the classic sight, and in the remade
  cockpit / modern HUD the crosshair now sits about 5-6 degrees above the view's centre (55 px at 900 px); the
  interaction ray and shots follow it, so they rise slightly (~0.6 m per 6 m): check that picking up, talking
  and shooting low or distant targets still feel right (to revert only the remake looks: `Cockpit.aim_tan`
  returning 0 outside the classic mode). Settled: the MURINVIS diamond was not a mismatch (the step 4 DOSBox shot
  was taken 11 units further on; the rule holds at the boundary); the projectile radar shows projectiles in the
  original too (pool slots id 997: colour-6 trails while standing), as the remake does.
- AGE data export done 2026-10-03: `reveng age/export/` (validated byte for byte; `docs/export_formats.md`,
  `opcodes_age.md`, `player_travel_story.md`). Open unknowns listed in those docs.

## Doc leftovers
None (done 2026-10-01).
