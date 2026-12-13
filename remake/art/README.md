# Art replacements (remodelled realistic)

Everything here is generated procedurally by GDScript (no imported assets). `art/<model>.tscn` replaces the
blockout of `<MODEL>.3D` everywhere through `Model3D.instantiate()`, which asks the current game's definition
(`GameDefinition.art_scene`: `<art_dir><model>.tscn`, GE's `art_dir` is this folder; AGE's will be
`games/age/art/`, because 20 AGE models reuse GE names with new geometry; see the main README "Structure").
The kits (`scripts/art/*_kit.gd`, `materials.gd`, `art/materials/`, shaders, FX) are shared by both games. Regenerate at any time:

```
godot --path remake --quit-after 3000 res://scenes/art_preview_build.tscn -- [--models=MURH,MAISON] [--force-tex]
```

(`--force-tex` re-bakes the noise textures in `textures/`; otherwise they are reused.)

## Checking the work
- Side by side with the blockout: `res://scenes/art_preview.tscn -- --models=MAISON,MURH [--mode=pair|art|blockout] [--planet=1|2|4] [--yaw= --pitch= --dist=] --screenshot=C:/x.png`
- In the real level layout, with the planet environment: `res://scenes/art_preview_world.tscn -- --world=2 --model=HOME2 [--nth=3] --dist=16 --height=3 --yaw=180 --pitch=12 --screenshot=...`
  (also `--start` for the player-start view, `--at=<object index>`, `--cam=x,y,z --look=x,y,z`). No gameplay runs there.
- The real game: `-- --world=1 --screenshot=...`. Regression tests: `tests/test_logic|test_save|test_dialogue|test_ai.tscn`.
- Always pass `--quit-after N`.

## Replacement contract (`scripts/art/art_builder.gd`)
```
<NAME> (MeshInstance3D, layers = 0, shadows off)   mesh = original blockout (art/meshes/<name>_hull.res)
  Detail (MeshInstance3D)                           realistic mesh (art/meshes/<name>.res), one surface per material, LODs
  ...extras (e.g. OmniLight3D in MAIMAIRE)
```
The root keeps the blockout so the world loader builds exactly the original collision. The classic cockpit's original look draws that root instead of the art (`scripts/art/classic_models.gd`, see the main README), so a replacement must not rely on the root staying hidden. Root metas:
`art_replacement = true`, `morph_mode = "blockout" | "static"` (see engine hooks). Same origin, axes and scale as the
blockout (1/16 m per unit, +Y up, the model's front is -Z).

## Style and palette
- **Planet 1 (arrival compound)**: imperial prefab: precast concrete, painted steel panels with seams and rivets,
  hazard stripes, bolted pilasters, service pipes, wall lamps, vents, antennas. Weathered: edge wear, grime rising
  from the ground, rain streaks, a little rust.
- **Planet 2 (Tiph-Ether)**: alien city: battered jade stucco on dressed-stone footings, fluted pilasters with
  glazed ceramic capitals, carved glyph friezes with a luminous teal inlay, bronze fittings, teardrop finials,
  steep shingled spires.
- **Planet 4 (wilderness)**: alien flora: goblet palms, reed clumps with flower heads, canopy trees with leaf fans,
  succulents, tentacle "anemones"; blue/cyan/green leaves with magenta tips, bioluminescent pods.
- Every model keeps its original EGA colours as base tints (`Parts.ega(i)` = muted realistic versions), usually
  lerped towards a natural material colour so they read as paint / glaze / foliage rather than flat EGA.
- **Gritty and dirty** (user art direction 2026-10-03, whole world): used and neglected; heavy grime, soot and rust
  streaks under vents and edges, water / sand staining, chipped and patched paint, mismatched repair panels, exposed
  cables and pipes, unreadable spray marks, a few flickering / broken lamps, muted desaturated colours, low
  specular, nothing pristine. The architecture applies it through `ArchKit` (see "Architecture detail pass").

## Files
| File | What |
|---|---|
| `scripts/art/build_art.gd` + `scenes/art_preview_build.tscn` | build runner (materials, textures, every registered model) |
| `scripts/art/mesh_kit.gd` | modelling toolkit: bevelled boxes, beams, lathes, tubes, prisms, panels; geometry per material key; transform + tint stacks; optional `key_map` (material-key remap) and `grade` (muted tints) |
| `scripts/art/parts.gd` | reusable parts: windows, hazard strips, lamps, vents, pipes, antennas, HVAC, junction boxes, bolts, signs, rubble; `ega()`, `wall_xf()`, `hexa()`, `slab()` |
| `scripts/art/materials.gd` | material library (presets -> `art/materials/*.tres`) |
| `scripts/art/texture_baker.gd` | tileable noise + normal textures -> `textures/*.res` |
| `scripts/art/art_builder.gd` | saves `art/<name>.tscn` (contract above) |
| `scripts/art/models_arch.gd` | imperial: MURH, MURINVIS, FIL*, LIEN, MAISON, MAISNEW, MAIMAIRE, MAIRH, OBELISQU, PLATER, PLATEF |
| `scripts/art/models_city.gd` | Tiph-Ether: MURH2, MURM2, HOME2, BETON, DECOBASE |
| `scripts/art/arch_kit.gd` (`ArchKit`) | architecture detail pass (see "Architecture detail pass"): `grit()` / `kit()` (weathered materials + muted grade), weathering decals in the wall's own material (`smudge`, `streak(s)`, `base_stain`, `crack`), flat marks (`ribbon`, `graffiti`, `stencil_digits`, `stencil_chevrons`, `hazard_sign`), fittings (`patch`, `keypad`, `handle`, `lamp` lit / flickering / broken, `cable`, `cable_bundle`, `conduit`, `cable_tray`), ground contact (`sand_drift`, `drifts_around`, `debris`; loose scatter `rubble` / `ground_debris` -> `scatter()` = Detail/Scatter, clipped per placement by `scatter_clip.gd`), roof kit (`solar`, `tank`, `vent_stack`, `railing`), interior props (`crate`, `shelf`, `lockers`, `ceiling_light`, `rug`); `fine()` / `ground()` / `extras()` make the Fine and Ground children |
| `scripts/art/ground_tint.gd` | script of the "Ground" child (sand drifts): takes the planet's soil material `sand_p<n>` at runtime |
| `scripts/art/models_chars.gd` | ROBOT, MALCOUT (the Malkout) |
| `scripts/art/models_formec.gd` + `formec_pod.gd` | FORMEC01, the human-NPC hover-pod (the Warhound): role meshes, weapon turrets + kit parts (builder) and the runtime script on the scene root (role/livery, turret by weapon, aim, muzzle, idle hover) — see below |
| `scripts/art/models_flora.gd` | PALMIER, HERBE, HERBE1, PLANTE, JARB1, GRASS, PLANT, VERDUR, ANEMONE; `leaf()`, `blade()`, `ribbon()`, `stem()` |
| `scripts/art/models_props.gd` | DISTRIBU, BORNE, RADHUMAN, RADHUM01, OXYGENE, CARTE, BADGE, MUNITION, GRENADE, MINE, VOLANT (the flying craft), FLECHE, LAZFIX, ETOURDIS (detail pass 2026-10-03, see "Props / vehicles detail pass") |
| `scripts/art/prop_kit.gd` | detail parts of the props pass: stencilled 7-segment digits, warning stripes / triangles, bolted patches, soot / oil / rust streaks, scorches, LEDs, bezelled screens, keypads, grilles, sagging cables, heat-stained nozzles, rings, a lightning pictogram; `plane_xf` (decal frame on a face), `mute` (desaturate); leftover pass: `face_xf`, `blotch`, `scratches`, `gauge`, `hose`, `fins` |
| `scripts/art/prop_dispenser.gd` | runtime script on the DISTRIBU root: shows the oxygen or the recharge face per dispenser (`KIND` planet -> object index -> item kind) |
| `scripts/art/models_decor.gd` | signs/pediments/banners (MA, JARCH1/2, JFENETRE, BAND1/2, TOM), paintings TAB01-10 and the GROTTE hint mural (a bas-relief of the remake ROBOT and TETE03, see "GROTTE hint mural"): the original 2D designs made physical; weathered since the leftover detail pass (`_weather`, clipped / soft decals `_decal`) |
| `scripts/art/models_doors.gd` | door-art mode (morphing models): PORTE, PORTE3, GRPORTE, PORTAI01, BLIND01, MEDIBL01, TABLE, MUR, BALANCE, PONT00, GENER01, PLANCA02 and their morph destinations (PORTE01, PORTE4, GRPORTE1, PORTAI02, BLIND02, MEDIBL02, TABLE01, MURA, BALANC01, PONT01, GENER02, PLANCA01); `PAIRS`, `FLORA_PAIRS`; rig helpers `_part()`, `_rig()` |
| `scripts/art/morph_art.gd` | runtime rig on the root of every morphing replacement: `set_morph(t, src, dst)` poses the parts (see "Door-art mode") |
| `scripts/art/models_items.gd` | parametric builders for low-count pickups: `weapon` (9 guns), `device` (9 shield/field devices), `remaster` (8 small objects); worn materials and extra detail since 2026-10-03 (`_gritty`) |
| `scripts/art/environment_art.gd` | per-planet sun/fog/tonemap, ground material, classic-look environment (`build()`, `dress_world()`); calls SkyArt / HorizonArt (the old hill ring `_backdrop` stays only for the A/B tool `tests/sky_perf.gd`) |
| `scripts/art/sky_art.gd` + `shaders/alien_sky.gdshader` | per-planet alien sky (see "Sky / horizon pass") |
| `scripts/art/horizon_art.gd` + `shaders/horizon_terrain.gdshader` | layered distant ranges, mesas, badlands and structures around the play area (see "Sky / horizon pass") |
| `scripts/art/fx_tint.gd` (`FxTint`) + `shaders/fx_tint.gdshaderinc` | FX colour tint of art replacements (see "FX tint") and the FX outline shell (`set_outline`, see "Animals") |
| `scripts/art/ground_detail.gd` (`GroundDetail`) + `shaders/ground.gdshader`, `ground_height.gdshaderinc`, `ground_rock.gdshader`, `ground_grass.gdshader` | remake addition (2026-10-03): the gritty ground of planets 1 / 2 / 4. A 48 m patch of 0.2 m quads (diagonals alternating in a checkerboard) follows the camera snapped to two cells (0.4 m: one cell flipped every quad's triangulation, the relief shimmered while walking; the fades follow the unsnapped camera, `gd_view`; the patch origin is `gd_patch`) and carries the visual relief (0..~0.2 m, `gd_height()` in the include, shared with the scatter so they agree); the big plane sits 3 mm below it with the same shading. Mask textures (0.5 m texels): distance to the nearest object footprint and to a danger-cordon zone edge (RG8, 4 m range) and the movers' lane field (L8, `data/worlds/ground_traffic_<n>.json`); the relief is 0 on footprints, lanes, cordons, the start and under 16 dynamic discs (creatures / moved objects near the view). Scatter kinds: pebble / rock / slab (noise-deformed icospheres), junk (bent painted plate, pipe stub, hex nut, rod, bracket; faded paint, chipped, rusting), grass0 / grass1 (tapered 4-segment blades, COLOR.a = flex for `foliage_sway`); per-planet colours and densities in `PLANETS`. No collision, no physics layer; hidden in the classic look (main.gd remake overlay); `warmup_nodes()` for the shader warm-up; `set_detail(false)` = plain ground (A/B). Screenshots `screenshots/ground_detail_*` |
| `scripts/art/danger_cordon.gd` (`DangerCordon`) + `shaders/danger_cordon.gdshader` | remake addition: worn red-and-transparent hazard band painted on the ground around harmful zones: red stripes and red edge lines, the ground shows between the stripes (one mesh per zone record, one shared material, no collision, no shadow; alpha blended with no depth write and render_priority at the minimum, so lasers and glows above it always draw over it; a faint self-lit share keeps the red readable in shadow and on planet 2's red soil; stripes antialiased and averaged to a semi-transparent red far away, chipped wear antialiased and fading with distance; drawn 0.15 % nearer the camera instead of a big lift). Screenshots `screenshots/danger_cordon_*.png` |
| `scripts/art/hazard_fx.gd` (`HazardFX`) + `shaders/hazard_electric.gdshader`, `hazard_haze.gdshader`, `hazard_shimmer.gdshader` | remake addition: a look on every object whose "player near" (ACTION 97) trigger harms the player every tick, picked from what the script does: **electric** (life drain: PLATER, PLATEF) = lightning crackling across the plate (additive, unshaded, stepped re-strikes, width kept to about a pixel with the light scaled down so far plates do not turn into a glowing sheet, gaussian halo), arcs jumping up to ~1.3 m on three crossed vertical quads, a few stray arcs reaching the edge of the damage box, and a flickering blue-white omni light (no shadow); **gas** (oxygen drain) = sickly yellow-green haze; **heat** (temperature up) = rising orange glow + screen-texture heat shimmer; **cold** (temperature down) = sinking pale blue frost mist. The haze looks are GPUParticles3D billboards (lit, partly self-lit, soft against geometry by depth fade) in three layers: filling the damage box, seeping out in a ring along the ground just outside it, and a plume from the top of the house around the NULOS marker; plus a tinted omni light. One node per object, shared materials per look (`<look>_out` for the denser outside layers), no shadows, all in the shader warm-up. Screenshots `screenshots/hazard_fx_*.png` |
| `scripts/art/egg_art.gd` | OEUF runtime: rocks and cracks open as hatching nears (`set_hatch()`) |
| `scripts/art/models_fx.gd` | projectiles / shot models: FROID, GAZ, ARACH, FUSIONP, FLAMME, AIGUIL, ETOUR, ROBOTT, MISSIL, LAZER02R (see "Coverage") |
| `scripts/art/art_coverage.gd` | which system covers each original model (`covering()`: art / animal_rig / heads / declared); checked by `test_logic` |
| `scripts/art/art_preview*.gd`, `scenes/art_preview*.tscn` | preview tools (`art_preview_door`: a door opening in the real game, with a collision probe) |
| `shaders/` | `surface` (uber PBR, triplanar), `creature` + `creature_rig.gdshaderinc` + `creature_outline` (animals), `foliage` + `foliage_sway.gdshaderinc` + `foliage_outline`, `fx_outline` (plain FX outline shell), `glow`, `laser`, `screen`, `window`, `sky` (old sky, A/B only), `alien_sky`, `horizon_terrain`, `ground`, `danger_cordon`, `ground_height.gdshaderinc` + `ground_rock` + `ground_grass` (ground detail), `hazard_electric` / `hazard_haze` / `hazard_shimmer` (hazard looks); FORMEC01: `formec_livery` (surface + per-instance colours), `formec_signal` (beacons / light bars), `formec_glass` (dark amber opaque vision-slit glass with a painted-on reflection), `hover_glow` (additive hover field); props: `prop_glass` (dusty amber opaque glass), `prop_screen` (scuffed displays: data / supply gauge / radar sweep) |

## FX tint (FX bits 3/8 colour cycling, 6/7/9 flat EGA colour)
`main.gd apply_fx` used to put a flat `StandardMaterial3D` on `Detail.material_override`, which froze animated
art (the creature rig and foliage sway run in the vertex shader) and turned glass opaque. Now, for art
replacements, it calls `FxTint.apply(visual, colour, on)`:
- if the root has `set_fx_tint(colour, on)` it decides (FORMEC01 pod: hides the hover glows; door / morph rigs:
  tints every part and hides "glow" parts; animals: the Detail);
- otherwise the Detail and every GeometryInstance3D below it get the per-instance shader parameter `fx_tint`.

`fx_tint` (vec4: linear colour, a = strength 0.72) is declared by `shaders/fx_tint.gdshaderinc`, included by
`surface`, `foliage`, `window`, `glow`, `screen`, `prop_screen`, `creature`, `formec_livery`, `formec_signal`: lit materials pull
their albedo towards the colour while keeping the texture's light/dark detail (plus a little self-light),
emissive ones take the colour. The model keeps its shape, shading and animation; plain StandardMaterial3D glass
(canopies, windows) is not tinted, so it stays glass. The outline overlay (bits 1/12), blink, dissolve and shrink
are unchanged. Non-art blockouts keep the flat material.

**Instance-uniform slots are fixed** (materials on one node share one slot table): `fx_tint` = 15,
`surface.seed_origin` = 14, `formec_livery` 0..5, the creature rig 0..8 (explicit, `creature_rig.gdshaderinc`). Before this, `seed_origin` (auto
slot 0) collided with `livery_a` (slot 0) on the pods' steel / paint surfaces, and adding a uniform could turn
the pods' livery black.
Previews: `art_preview.tscn -- --formec --tint=1 [--tint_colour=7]`, `art_preview_animals.tscn -- --mode=close
--variants=0,1,5,9 --walk=1.2 --tint=12` (every second creature). Screenshots: `formec_fx_tint.png`,
`animals_fx_tint.png`.

## Material library (`materials.gd`, all ShaderMaterials sharing two baked textures)
Colour comes from vertex tints, so one material serves every model (few materials, good batching).
Vertex `COLOR.a` = edge mask (bevels, drives edge wear) or, for foliage, the wind flex weight.

| key | shader | use |
|---|---|---|
| `paint`, `paint_panel` | surface | weathered painted metal (edge wear, grime, streaks, rust); `_panel` adds procedural seams + rivets |
| `steel`, `rust` | surface | bare / galvanised steel (metallic, brushed), heavily rusted steel |
| `concrete`, `stucco`, `rock` | surface | precast concrete; alien plaster; stone (coarse normals) |
| `plastic`, `rubber`, `cloth`, `skin` | surface | gear, seals, suits, canvas |
| `chitin` | surface | glossy iridescent ceramic / shell (city glazes, spire shingles) |
| `organic`, `organic_glow` | surface | bark, stems (stretched grain); with bioluminescent spots |
| `foliage`, `foliage_glow` | foliage | two-sided leaves with veins, backlight, wind sway |
| `glass`, `window` | std / window | glass; windows with a parallax lit interior |
| `glow`, `glow_soft` | glow | lamps, LEDs, inlays (unshaded, HDR, pulse) |
| `screen`, `screen_amber` | screen | animated displays |
| `laser` | laser | additive laser fence beams (fog disabled so they stay visible) |
| `grime_paint`, `grime_panel`, `grime_steel`, `grime_concrete`, `grime_stucco` | surface | the architecture's weathered variants of `paint` / `paint_panel` / `steel` / `concrete` / `stucco` (heavy grime up to ~1.8 m, rust / water streaks, chipped edges, low specular, toned-down rust); selected per model by `ArchKit.grit()` through `MeshKit.key_map` |
| `sand`, `sand_p1`, `sand_p2`, `sand_p4` | surface | drifts at wall bases: near-white vertex tint, hue = `base_tint` (planet soil: tan / red / muddy green); `sand` in previews, `sand_p<n>` set by `ground_tint.gd` |
| `matte` | surface | spray marks, stencils, cracks, soot (rough, almost no specular) |
| `glow_flicker` | glow | failing lamps: a deep, fast pulse, out of phase per lamp (the glow shader phases by world position) |
| `hull`, `grimy`, `soot` | surface | props / vehicles detail pass ("gritty and dirty"): battered panelled hull paint (heavy wear, grime, streaks, rust, coarse dents, low specular), the same without seams, scorched sooty metal (engine bells; heat-stain colours from the tint) |
| `grimy_glass` | prop_glass | dusty, yellowish (amber) opaque glass of canopies, portholes, lenses, gauges (matches the FORMEC01 glass, no FX tint) |
| `screen_worn`, `screen_worn_amber`, `screen_o2`, `screen_charge`, `screen_radar` | prop_screen | scuffed dusty displays: data rows, supply gauge (oxygen blue / recharge yellow), radar sweep |
| `glow_blink` | glow | navigation / warning lights with a deep pulse |
| `glow_hum` | glow | leftover detail pass: the generators' hum behind the vent louvres (slow, shallow throb) |
| `slime` | surface | leftover detail pass: the egg's wet shell and mucus (glossy, cellular, a little backlight) |
| `volant_lift` | lift_jet | VOLANT lift thrusters: additive amber jet cones (heat-shimmer bands, slow throb) and halo cards, the FORMEC01 hover-field look; takes the FX tint |
| `formec_livery`, `formec_signal`, `formec_emitter`, `formec_hover`, `formec_glass` | formec_* / glow / hover_glow | FORMEC01 only: livery paint and lights coloured per instance, emitter discs, hover glow, dark amber tinted opaque glossy vision-slit glass (`std_glass` presets still take `opaque` / `specular` overrides) |

## Adding a model
1. Look at the blockout (`art_preview.tscn --mode=blockout --models=X`) and its geometry (faces, colours, bbox).
2. Add `"X": "method"` to `MODELS` in the right `models_*.gd` and write `static func method(k: MeshKit, rng) -> Dictionary`.
   Build in model space (metres, +Y up, front -Z), keep the footprint, use `Parts.ega()` for the original colours.
   Return options: `visibility_end` (m), `no_shadow`, `lods` (default true), `extras` (nodes), `morph_mode`.
3. `art_preview_build.tscn -- --models=X`, then check `art_preview.tscn` and `art_preview_world.tscn`.

## Status
**Done (119 + OEUF/STEAK):** MURH, MURH2, MURINVIS, MURM2, FILASER, FILASER1, FILROUGE, FILVERT, FIL, LIEN, MAISON, MAISNEW,
HOME2, MAIMAIRE, MAIRH, OBELISQU, BETON, DECOBASE, PLATER, PLATEF, FORMEC01, ROBOT, MALCOUT, PALMIER, HERBE, HERBE1,
PLANTE, JARB1, GRASS, PLANT, VERDUR, ANEMONE, DISTRIBU, BORNE, RADHUMAN, RADHUM01, OXYGENE, CARTE, BADGE, MUNITION,
GRENADE, MINE, VOLANT, FLECHE, LAZFIX, ETOURDIS, MA, JARCH1, JARCH2, JFENETRE, BAND1, BAND2, TOM, TAB01-TAB10, GROTTE,
weapons (LANCEGAZ, LANCFLA, LAZLEGER, ARACNOPI, FUSIGAU, FUSION, PISTOFRO, LANCAIGU, LASERLOU), devices (ECLAZER,
ECHOC, ECRANFEU, ECRANSON, ECRGAZ, PSYCHO, CHAMTRAC, TRACEUR, AIRCON), remasters (SORTIE, PIEGE, CLE, PASSE, POID,
PIGEON, LOSANGE, DECO); door-art mode (see below): PORTE/PORTE01, PORTE3/PORTE4, GRPORTE/GRPORTE1,
PORTAI01/PORTAI02, BLIND01/BLIND02, MEDIBL01/MEDIBL02, TABLE/TABLE01, MUR/MURA, BALANCE/BALANC01, PONT00/PONT01,
GENER01/GENER02, PLANCA02/PLANCA01, and the planet-4 plants GRASS/GRASS1, PLANT/PLANT1, PLANTE/PLANTE1,
VERDUR/VERDUR1, ANEMONE/ANEMONE1 (one instance of each "breathes" for ever in the original; they are rigged too).
Every model referenced by `data/worlds/MONDE*.json` (objects + op-28 morph frames) now has a replacement except the
exclusions below.

**Projectiles (2026-10-02):** FROID, GAZ, ARACH, FUSIONP, FLAMME, AIGUIL, ETOUR, MISSIL, LAZER02R and ROBOTT
(`models_fx.gd`), see "Coverage". **Every one of the 188 original models now has remake art or is covered by
another system** (heads, animal rig, hidden / classic-only), declared in `scripts/art/art_coverage.gd` and
checked by `test_logic` (`_art_coverage`). Animals, OEUF and STEAK: see "Animals" below.

## Coverage (user decision 2026-10-02: every model has remake art; the classic look keeps the originals)
Assessment of the 67 model files that had no `art/<name>.tscn`: where the remake uses them and whether the player
could see the raw blockout in the modern / remade looks.

| model | where used | covered by |
|---|---|---|
| FROID | projectile of damage type 1 (Sphérogel): NPC / animal shots (`CombatSystem.MODELS`), player shot model (`PlayerShot.MODELS`) | was a blockout: **new art** (gel ball, frost crystals) |
| AIGUIL | type 2 (needles) and the fallback of NPC types 8, 10, 12, 13; player needle shot | was a blockout: **new art** (sleep dart: needle, glowing ampoule, red vanes) |
| GAZ | type 3 (gas); player gas shot | was a blockout: **new art** (olive canister venting a green plume) |
| ARACH | type 4 (web); player web shot | was a blockout: **new art** (silk glob in strands, trailing threads) |
| FUSIONP | types 5 and 14 (fusion; NPC Gauss); player fusion shot | was a blockout: **new art** (white-hot core in containment rings, flares) |
| FLAMME | type 6 (flame); player flame shot (leaves a trail of copies) | was a blockout: **new art** (fireball, flame tongues yellow -> red, embers) |
| ETOUR | type 9: an NPC stunner's projectile (the player's stunner is a beam) | was a blockout: **new art** (electric ball, crackling arcs) |
| MISSIL | type 11 (police pods' `weapon_type` 11); player missile shot | was a blockout: **new art** (missile: seeker, red band, delta wings, tail fins, exhaust) |
| LAZER02R | laser turret shots (planet 2 turret zones 751..760, `CombatSystem.TURRET_MODEL`) | was a blockout: **new art** (two red bolts, hot core + additive halo); in game `newart_LAZER02R_game.png` |
| ROBOTT | loaded by the original with the shot models (1E5D:018D) but never fired or placed | never drawn; **new art** anyway (a blaster bolt), so every model has art |
| NULOS | one-vertex "null" marker: planet 1 / 4 off-map store, planet 2's four gas-hazard markers (id 899) | `hidden`: `WorldLoader` always hides its visual; `HazardFX` draws the gas plume |
| BOUCHE, OEI | open-mouth / closed-eye morph targets of the original talking head | `classic_head`: only the classic look's head uses them; the art heads have their own jaw and eyelids |
| FIGUR?_FIGUR?1..4 (32: FIGUR, B, C, D, J, K, L, M) | dialogue head morph targets (mood) | `heads`: `art/heads/<library>.scn` (all 8 libraries; `TalkingHead`) |
| TETE01..12, CORPS01..04, PATTES01/02, PIEDSA/B, AILES01/02 | animal part templates (off-map store objects id 50, never drawn) and creature parts | `animal_rig`: `AnimalArt.build` (`art/animals/<part>.res`; even / B keys alias the odd / A part) |

GRENADE (type 7) and the Gauss rifle's own model already had art. All projectile art keeps the blockout's origin,
axes (flight along -Z, `CombatSystem._place` / `PlayerShot` `look_at`) and size, keeps the blockout as the root hull
(so the classic look shows the original, `ClassicModels`), uses the shared library (`glow`, `glow_soft`, `laser`,
`glass`, `steel`, `paint`, `plastic`, `chitin`, `skin`, `organic_glow`: all in the shader warm-up, which already
places every shot model), casts no shadow (MISSIL does) and fades out at 90 m (LAZER02R 120 m, no LODs).
Colours follow the original planet palette's meaning (index 4 ice blue, 5 green, 6 red, 15 white), not raw EGA.
Screenshots: `screenshots/newart_<NAME>_before.png` / `_after.png`, all in `newart_projectiles_sheet.png`;
preview: `art_preview.tscn -- --models=FROID --mode=art --lift=0.3 --labels=0 --yaw=215 --pitch=20`
(`--lift` raises items centred on their origin, `--labels=0` hides the name labels).
**Test** (`test_logic _art_coverage`): every original model has a covering (`art_coverage.gd covering()`), every model
the remake draws (level objects of the three planets, animal variants, every shot model) is covered by its system
(shot models by art), and every shot model keeps its hull, sits on its blockout and switches to the original in
the classic look.

**Ideas for the next pass:** hand-made versions of the parametric pickups (weapons/devices); richer interiors for MAISON/MAISNEW.
(Ground scatter is done: `GroundDetail`, above.)

## Architecture detail pass (user request 2026-10-03)
Every building, wall, door / gate, fence post and monument of planets 1, 2, 4 got a full detail and weathering
pass in the "gritty and dirty" direction (`models_arch.gd`, `models_city.gd`, `models_doors.gd`, helpers in
`arch_kit.gd`). Origins, axes, scale, footprints and the hull (= collision) are unchanged; the classic look still
shows the originals (`screenshots/buildings_detail_w1_street_classic.png`); door-art rigs, FX tint and outline
work as before (the new children sit under Detail: blink and tint / outline reach them; the FX dissolve sets
`transparency` on Detail only, as it already did for the rigs' moving parts).
- **Weathering decals**: drawn in the wall's own material, rim vertices in the wall colour and the core in the stain
  colour, so they fade into the wall and its texture runs on (`ArchKit.smudge / streak / base_stain`): dirt rising
  over the plinths, water streaks from eaves / copings, rust under sills, bolts, patches and lifting eyes, soot over
  vents and lamps, cracks; layered at least 4 mm apart (`ArchKit.LAYER`) and in front of every coplanar trim.
- **Materials**: `ArchKit.grit(k)` sets `MeshKit.key_map` (paint -> grime_paint, ... see the material table) and
  `MeshKit.grade` 0.3 (desaturates and darkens every non-emissive vertex tint; glows, screens, windows, glass and
  sand keep theirs). The medi-bloc maps its plastic to `grime_paint` (chipped enamel).
- **Per model**: MURH (later emptied, see "MURH draws nothing" below); MURINVIS streaks, dirt, pictograms / unit
  numbers, loose cables, sand at the column and along the
  arms; LIEN sand heaps and wired hazard plates; MAISON / MAISNEW per-wall weathering, keypad, house number,
  pictogram, patches, spray marks, an AC unit on brackets with its conduit and condensate stain, a broken (MAISON) /
  flickering (MAISNEW) wall lamp, cable bundles; MAISON roof railing, solar panels (one dead cell), tank with ladder
  and bands, vent stacks, hatch, cable runs, sand in the lee of the plant; MAISNEW gutters + downpipes, vent stacks
  through the slope, a solar panel on the back slope, a mismatched sheet patch, rust / water runs on the facets;
  interiors of both: floor seams, lining panels, conduit, shelf with boxes, crates, rug, two
  ceiling fixtures (one failing), cables, debris, a warm `RoomLight` (omni, range 5.5 m, fades out at 30..40 m);
  the old rubble scatter that fell inside the houses now stays outside. MAIMAIRE outside: bays weathered between
  the buttresses, spray marks, patches, junction boxes and conduits, an AC unit, bay numbers 01 / 02 / 03 / 07,
  chevrons to the gate, a flickering and a broken lamp, cable bundles, sand drifts; roof railing, two solar
  arrays, tank, vent stacks, hatch, cable trays on posts; inside: hazard band over the gate, chevrons, bay number,
  gate lamps (one flickering), keypad + conduit, lockers, notice boards with blank sheets, an
  extinguisher, pipes, cable trays and hanging cables under the beams, crates in the corners, streaks / soot on the
  upper walls, scuffed dado, oil stains on the floor, one ceiling strip flickering. OBELISQU sand skirt + plaque.
  MURH2 (later emptied, see "MURH2 draws nothing" below); MURM2 dust heaps; BETON rust runs from the lifting eyes, cracks, spray marks, a spalled
  ridge end with bent rebar; HOME2 outer stone footing, **round windows rebuilt flush with the wall** (they stood
  16..36 cm off the battered wall face: wrong sign of the batter offset) with a bronze frame, cross bars, a stone
  drip mould and sill and verdigris runs, plaster scars, cracks, glyph marks, conduit + junction box, AC unit, an
  aerial, a cable up to the spire, a flickering lantern, a keypad, sand drifts, and a room (rug, shelf, pots, sacks,
  lantern chain, debris, warm light). Doors: GRPORTE dirt / rust / soot on the posts, keypad + conduit, bay number
  on the lintel, scuffed slats; PORTE3 dirt and rust on the frame, scuffed leaves, the keypad's cable; PORTE a worn
  hazard band on the threshold; BLIND01 sand outside the hinge beds, the reader post's conduit, pictogram and number;
  MEDIBL01 grimy cabinets and fascia, loose cables on the roof; PORTAI01 dust at the hinge footings; MUR dirt and
  spray marks on both faces of both sections (they move with the sections). Every door / morph part is weathered.
- **MURH draws nothing** (2026-10-03): MURH (id 100, planet 1 only) is not a free-standing wall but the inner
  lining face of a MAISON / MAISNEW side wall (the original draws each side wall as two one-sided faces: the house's
  outer face and a MURH one unit inside it; all 20 MURH are the 10 houses' side walls). Its art used to be a 6.4 m
  perimeter-wall panel, so every house had a perimeter wall in its side walls: buttresses, waler beams, sand and the
  back-face spray marks in the room, and the front (lamp, sign, chevrons, pilasters) standing proud of the house
  outside over the house's own windows. The house art already draws both faces of those walls, so `murh()` now
  builds an empty Detail; the root keeps the original face (collision, classic look). `test_logic`
  (`_wall_art_cover`) checks each MURH lies inside its house's art. Screenshots
  `screenshots/p1_wall_in_house_{inside,outside}_{before,after}.png`, `p1_wall_in_house_inside_classic.png`.
- **MURH2 draws nothing** (2026-10-03): the same on planet 2: all 32 MURH2 (id 260) are the inner lining faces of
  the side walls of the 13 HOME2 and the planet 2 MAISON / MAISNEW (171, 176, 182), one unit inside the house's outer
  face. Its art was a 6.4 m rampart panel 0.2..0.4 m thick with a stone footing, pilasters, a frieze and sand drifts
  on both sides, so every planet 2 house had sand, stone courses and a frieze in its room. HOME2's walls are 12 cm
  stucco slabs (both faces drawn) and MAISON / MAISNEW draw both faces too, so `murh2()` builds an empty Detail;
  collision and the classic look are unchanged. `_wall_art_cover` checks each MURH2 lies in its house's art.
  Screenshots `screenshots/fix_murh2_sand_{home2,maison}_{before,after}.png`.
- **No tables or chairs in buildings** (user decision 2026-10-03, both games): building interiors get no furniture
  to sit at or on: no tables, chairs, stools, benches, desks, cushions. Removed: the table + two stools of every
  MAISON / MAISNEW room (`ArchKit.table_set`, deleted), the two benches in front of the MAIMAIRE lockers, HOME2's
  low stone table and its three cushions. Kept: original game objects (TABLE / TABLE01 card readers, the MA beds,
  dispensers, terminals) and non-furniture detail (shelves with boxes, lockers, crates, rugs, pots, sacks, notice
  boards, the hall's control consoles). Screenshots `screenshots/fix_furniture_{house,hall,home2}_{before,after}.png`.
- **Ground scatter stays out of buildings** (user request 2026-10-03, `scripts/art/scatter_clip.gd`): an art mesh is
  shared by every placement, so its ground contact can land in a neighbour (the LIEN fence's rubble, 3 m round its
  centre, lay inside house 82 and the planet 1 arrival hall's west wall). Ground contact therefore lives in two
  children of Detail that are clipped per placement when a world loads (`ScatterClip.apply(loader.objects)`, in
  main.gd and art_preview_world.gd): `Ground` (sand drifts: each triangle whose centre is blocked is dropped) and
  `Scatter` (loose rubble / debris drawn with `ArchKit.rubble` / `ArchKit.ground_debris` into a side kit; meta
  `scatter_pieces` = Vector4(centre, radius) per piece, a blocked piece goes whole). Blocked = within the margin of,
  or enclosed in 3 of 4 axis directions by, the ground outline (the mode-2 collision edges cut at y = 0) of another
  object solid at load. The rule is generic (all planets, every model with Ground / Scatter: LIEN, MURINVIS,
  MAISON / MAISNEW yard debris, MAIMAIRE apron, OBELISQU, MURM2, BETON, DECOBASE, PONT00/01, and all sand drifts of
  walls, doors and plates); an object's own drifts are never clipped by itself; 98 of the
  placements on planets 1, 2, 4 lose something. Classic look unaffected (Detail hidden). `test_logic` (`_scatter_clip`) checks that no
  Ground triangle / Scatter piece is left inside another solid object on planets 1, 2, 4. Screenshots
  `screenshots/fix_lien_rubble_{house82,hall}_{before,after}.png`.
- **Fine / Ground children**: small parts (bolts, stencils, keypads, cables, interiors) are built into a second
  kit committed as `Detail/Fine` (`art/meshes/<model>_fine.res`, visibility 45..70 m, no shadow); every `sand`
  surface is moved into `Detail/Ground` (`<model>_ground.res`, 180 m, no shadow, `ground_tint.gd`), whose material
  follows the planet's soil (`GameState.planet` -> `sand_p<n>`), so the same model's drifts are tan on planet 1, red
  on planet 2 and muddy green-brown on planet 4.
- **Signs / banners / the GROTTE mural** (`models_decor.gd`) were not part of this pass; the signs, banners and
  paintings got theirs in the "Leftover detail pass" (below), the mural in its own.
- **Shader warm-up**: nothing to add: the new materials use the existing `surface` / `glow` / `window` shaders and
  the MeshKit vertex format, which `ShaderWarmup._add_fx_looks` already compiles per planet (pipelines depend on
  shader + format + render state, not on uniform values).
- **Cost** (`tests/buildings_perf.tscn`: 1600x900, vsync off, four views from the player start, building Detail
  shown vs hidden in 8 interleaved rounds, best round kept; old art vs new art measured back to back on a machine
  shared with other Godot runs, so frame times are noisy): GPU cost of all architecture 0.12 -> 0.28 ms (planet 1),
  0.16 -> 0.28 ms (planet 2), 0.02 -> 0.02 ms (planet 4); CPU frame cost 0.85 -> 0.91, 0.72 -> 1.51, 0.44 -> 0.55 ms
  (all well under +2 ms). Detail meshes: MAISON 10.8k tris, MAISNEW 7.9k, HOME2 16.8k, MAIMAIRE 17.9k, MURH 5.4k
  (since emptied), MURH2 7.3k, MURINVIS 2.5k (+ Fine / Ground); LODs as before.
- Screenshots (before / after, in the real game at 1600x900): `screenshots/buildings_detail_<w1|w2|w4>_<start|street|
  interior|door|gate|fence|hall>_<before|after>.png`.

## Sky / horizon pass (user request 2026-10-03)

Remake looks only (modern HUD, remade cockpit); the classic look keeps the original flat ramps (its own
Environment) and hides the horizon root (main.gd `_remake_overlays`, via `d.backdrop_node`). Gritty, dusty worlds.

- **Sky** (`scripts/art/sky_art.gd`, `shaders/alien_sky.gdshader`): on the planet Environment's Sky, so it is also
  the ambient and reflection source. Layers: scattering gradient (zenith / mid / horizon + a sun-side Mie glow, the
  anti-solar side darker), faint twinkling stars where the sky is dark, a gas giant / big moon (bands or craters,
  lit by the sun, tilted ring with its back half behind the disc and a shadow band across it) and up to two small
  rocky moons, the sun disc + glare from LIGHT0 (the scene's DirectionalLight3D, so it matches the light), an
  optional companion star, wispy cirrus, a low cloud deck (fbm density with banks and gaps, one light step towards
  the sun: dark bellies, bright sun-side rims; drifts with `wind`), the farthest mountain range as a sky impostor
  silhouette, and the horizon haze with streaky dust strata. The radiance pass (AT_CUBEMAP_PASS) drops the hot disc,
  stars, dust strata and the finest cloud octave. Colour direction from the original header sky entry: planet 1
  cyan (dusty teal, ochre haze, ringed gas giant, two moons, a pale blue companion star), planet 2 light red (rose
  sky under brown-red smog, heavy smoggy deck, pale cratered moon + a rust one), planet 4 light grey (humid grey-green
  overcast, mist, a veiled ringed planet). The scene fog takes the sky's haze colour and no longer veils the sky
  (`fog_sky_affect` 0): the sky paints its own horizon haze.
- **Horizon** (`scripts/art/horizon_art.gd`, `shaders/horizon_terrain.gdshader`): replaces the single hill ring.
  Three polar height-field bands far outside the play radius R, heights as elevation angles (alike on every planet
  size): A badlands 1.22..2.1 R (terraced hummocks; its floor runs on 0.35 m under the ground plane out to the
  plane's corners), B mesas 2.0..3.1 R (flat tops, stepped strata cliffs with jagged eroded edges, talus aprons),
  C mountains 3.0..4.7 R (massifs carved by ridged noise, ledges), D = the sky impostor beyond. Mesh resolution drops
  with distance (640 / 448 / 448 segments) and each band is split into 12 sectors so frustum culling drops most of
  the ring (~45k triangles in all, ~1/3 drawn). Structures on the bands: planet 1 antenna masts with blinking red
  beacons, a dish array, ruined towers, a wrecked hull; planet 2 two city districts (towers with setbacks and lit
  windows, pyramids echoing the local roofs, domes, beacon spires) and ruins; planet 4 overgrown ruins, broken
  arches, a relay mast. One material for all (vertex COLOR.a: terrain / structure / beacon): strata rock, dusty or
  mossy ledges, cliff streaks, gullies, packed-normal grit; aerial perspective done in the shader (fog_disabled):
  fade into the sky's haze colour (brighter towards the sun), density per play radius (at least 0.6 x the scene
  fog), capped (0.62..0.7) so the silhouettes stay readable. Draw only: no physics body (collision, picking, radar
  and the game never see it), no shadows. Build ~0.1 s at world load.
- **Warm-up**: `ShaderWarmup` draws the realistic Environment in a tiny own-world viewport (`SkyArt.add_warmup`)
  and one horizon sector with the shared material (`HorizonArt.add_warmup`), so a start in the classic look leaves
  nothing to compile.
- **Cost** (`tests/sky_perf.tscn`, RX 6800 XT, 1600x900, vsync off, new vs the old sky + hill ring at the outdoor
  spot, 4 directions, best of 3 alternations): GPU +0.03 ms (planet 1), +0.02 ms (2), +0.07 ms (4); the CPU frame
  time difference is within the noise (-0.5..+0.1 ms).
- Check: `test_menu` (`_sky_horizon`: alien sky on the remake Environment, horizon meshes without bodies beyond the
  play radius, both in the warm-up; classic look: horizon hidden, flat sky). Screenshots (`tests/sky_shot.tscn`,
  outdoor spots p1 150,300 / p2 300,320 / p4 200,200, yaw 0 / 120 / 240, pitch 6):
  `screenshots/sky_horizon_p{1,2,4}_{before,after}_yaw{0,120,240}.png`, classic look
  `screenshots/sky_horizon_p1_after_classic_yaw0.png`.

## Props / vehicles detail pass (2026-10-03)
User request: every prop, vehicle, item and terminal much more detailed, in particular the craft near the start
areas; art direction "gritty and dirty" (worn, battle-used, muted desaturated colours, low specular, nothing
pristine; pickups dusty but readable at a glance). Builders: `models_props.gd` (all 14 models rewritten),
`models_items.gd` (weapons / devices / remasters), parts in `prop_kit.gd`. Contract unchanged for all of them:
same origin, axes, scale and footprint (art AABB = the blockout's within a few cm, apart from ground cables and the turret barrels the old art already had), the root
is still the blockout (collision, pick, `ClassicModels`: the classic look shows the originals), FX tint and the
FX outline walk the Detail subtree (`screenshots/props_detail_outline_after.png`), LODs + distance fade as before.
Decals (stencils, stripes, streaks, scorches, patches) sit 2..6 mm off their face, never in its plane.

**The craft near the start areas = VOLANT** (planet 1: objects 333 / 334, flying 15.6 m over the arrival compound
11..15 m from the player start; planet 2: two at 5.6 m, ~80 m from the start; planet 4 places none; the
FORMEC01 pods nearby are the final Warhound and were not touched). The old art was a round saucer that ignored the
original silhouette; it is now built **on the original faces**: a faceted fuselage (flat belly at 0.625 m, slab
flanks to the chine, roof rising to a spine), the narrower overhanging nose whose EGA 11 triangle is the
windscreen, and per side the triangular pylon (upper wing from the chine, lower strut from the outrigger strake,
meeting at the high wing tip). Detail: framed canopy of grimy amber glass, chine / spine / nose trims, bolted
repair patches in other paints, grime blotches, engine-bay grilles with soot running aft, non-slip walkway
stripes, stencilled hull numbers ("07", "334"; digits only, no text), a warning triangle, a dorsal hatch, whip and
blade antennas, a sensor dome, a crew door and a cargo hatch with seams, handles and an oil run, portholes, a
conduit with clamps, rust run-off, near-miss scorches; the belly (what the player mostly sees from below): two
lift-fan wells with grilles over a dim amber glow, fan-wash soot, a closed ventral ramp with hazard bands and a
hydraulic leak, nose-gear doors, landing lights, ventral blade antennas, a sensor ball, chin guns with scorched
muzzles; two main engines and two nacelle engines (intake, spinner, guard bars, cowling bands) with heat-stained
bells (straw -> blue -> violet -> soot at the lip, dark inside with a dim glow), skids under the nacelles; red /
green wing-tip lights, white strobes and red anti-collision beacons (`glow_blink`). 7.8k triangles, 9 surfaces,
LODs, fades out at 260 m. Screenshots: `props_detail_volant_close_*`, `_volant_below_*`, `_volant_pair_*`,
in game `_w1_ships_wide_*` (from the player start), `_w1_ships_close_*`, `_w2_ship_close_*`, `_w2_ship_wide_*`
(`_before` = the old saucer).
**Lift engines below** (user request 2026-10-03: glowing engines under the craft, like the FORMEC01 pods' hover
glow; same amber as the pods' field, `_V_LIFT` / `_V_LIGHT` in `models_props.gd`): the two lift-fan wells now
carry a bright amber emitter (`formec_emitter`, its soft pulse) behind the grille bars around a dark fan hub,
and each of the four engines has a ventral lift nozzle (a bleed duct + bolted collar under each main engine, one
on the inner underside of each nacelle, clear of the skid) with a heat-stained bell and a bright emitter inside.
`Detail/Jets` (`volant_jets.res`, 0.6k triangles, material `volant_lift` = `shaders/lift_jet.gdshader`): from
every emitter an outer plume and a brighter narrow core (fans 2.0 m, nozzles ~1 m, fading downwards, heat-shimmer
bands drifting down, a slow throb + fast flicker phased per craft) and a halo card just under it (reads from
straight below where the cones are edge-on); no shadow, fades out at 200 m; it takes the FX tint (the shader
includes fx_tint) and carries the `glow` meta so the FX outline skips it. `LiftLight` (root child): one
shadowless amber SpotLight3D straight down (energy 10, range 24 m, 42 deg, distance fade 90..120 m): a faint pool
on the ground / roofs below, visible under planet 2's craft at 5.6 m, hardly under planet 1's at 15.6 m (daylight
swamps it, as it should). The classic look hides both (root children). Origin, collision and the Detail AABB are
unchanged; Detail 7.8k -> 9.1k triangles, 10 surfaces. Shader warm-up: `volant_jets.res` is in `PROP_MESHES`.
Screenshots (in game): `volant_engines_w1_start.png` (from the player start), `_w1_below`, `_w1_wide`,
`_w2_side`, `_w2_below`.

**Dispensers (DISTRIBU) read their function**: they share one model but each delivers oxygen or recharge
(README "Dispensers deliver again"). The root runs `prop_dispenser.gd`: `KIND` (planet -> object index -> item
kind, read once from the triggers with `EventVM.dispenser_item`: planet 1 objects 20/69/70/295 oxygen, 2/68/71
recharge; planet 2 231/232/234/237/238 oxygen, 229/230/233/235/236 recharge) shows `Detail/Oxygen` (supply gauge
screen in blue, a backlit "O2" sign, blue bay lip, blue bands on the corner posts) or `Detail/Charge` (yellow
gauge, lightning sign with hazard ticks, yellow bands) and colours `Detail/StatusLight` (an OmniLight3D: 1.6 m,
energy 0.45, no shadow, fades out at 24..32 m). Unknown objects (previews) show oxygen. The rest: steel skid base
with fork channels and anchor bolts, battered panels with corner posts, a delivery bay with a hazard flap, keypad,
card slot, LEDs, side grilles and warning plates, conduits, a service hatch with a padlock and a stencilled "202",
the holo emitter and the original's hovering frame. Screenshots `props_detail_dispenser_*`, `_w1_dispenser_*`
(oxygen), `_w1_dispenser_recharge_after`.

**Terminal (BORNE)** is now the original wedge (the body prism 0.08..0.69 m and the EGA 6 head band up to 1 m;
the old art had a sloped head and swapped face colours): console on the flat -X face (the side planet 4's start
faces) with a scuffed screen, keypad, card reader, a handset on a coiled cable, a backlit info strip and the
stencilled "357"; a side screen on the +Z face, grilles and a warning plate on the -Z face, cables into the
ground, a grimy amber beacon dome, a soft screen light (energy 0.12). `props_detail_terminal_*`,
`_w4_start_terminal_*`.
**Others**: scanners (rubber bumpers, radar-sweep screen, toggles, LEDs, stencils), the oxygen tank (white "O2"
band, red handwheel, gauge under glass, feet), key card (contacts, stripe, data line, hologram chip), badge
(engraved ring, rivets), ammo case (ribs, hinges, rope handles, lot number, yellow band), grenade (ribbed body,
stencil), mine (hazard ring, rust runs, blinking arming light), turret LAZFIX (cooling fins, scorched muzzles,
sensor eye, power cables from a junction box, bolted plates, hazard band), the guidance arrow (joints, worn paint,
tyre tracks, a dead guide light), the stunner (rail, trigger guard, battery LEDs, copper coils, insulators,
lanyard); weapons get a scope with grimy lenses, trigger guard, shroud vents, charge LEDs, a stencil and a sooty
muzzle; devices an LED row, warning plate, stencil, bolts and a cable; all three item builders switch to the worn
materials (`MeshKit.key_map`). Screenshots `props_detail_items_*`, `_weapons_*`, `_devices_*`, `_misc_*`,
`_turret_close_after`.
Not in this pass (other owners' files): TABLE / MEDIBL01 / GENER01 (door-art rigs in `models_doors.gd`), the
signs and paintings of `models_decor.gd`, PLATER / PLATEF / OBELISQU (`models_arch.gd`), OEUF (`models_animals.gd`):
done since in the "Leftover detail pass" (below).

**Budgets** (triangles before -> after): VOLANT 1076 -> 7.8k, DISTRIBU 878 -> 2.0k (+ two 0.1k sign meshes),
BORNE 240 -> 1.5k, LAZFIX 374 -> 1.6k, OXYGENE 1.2k -> 1.5k, scanners 0.6k -> 1.1k, small items 0.2..0.9k, weapons
/ devices ~0.9..1.0k. **Frame time** at 1600x900 (`tests/props_detail_perf.tscn`: main scene, player posed at the
start-area views, 600-900 frames, vsync off; old vs new art interleaved, 6 runs each; the machine was shared with
other agents' Godot runs, so single runs varied by up to 3x): medians old -> new, frame / main-viewport GPU ms:
planet 1 start looking at the craft 9.9 -> 5.9 / 4.1 -> 1.3, planet 1 start towards the dispenser 7.1 -> 7.2 /
2.9 -> 2.2, planet 2 start 6.7 -> 7.7 / 2.9 -> 3.1, planet 4 start (terminal) 6.8 -> 5.8 / 2.9 -> 2.7: the
difference is within the run-to-run noise (worst median +1.0 ms frame, +0.2 ms GPU, planet 2); +10..20 draw
calls and +10..40k primitives (shadow passes included) in those views.
**Shader warm-up**: `ShaderWarmup._add_prop_looks` draws one quad per new material (`PROP_KEYS`) and the
dispenser sign meshes and the craft with its lift jets (`PROP_MESHES`), so a hidden sign or a craft overhead never compiles on first
sight; the FX looks of placed props come through `_add_fx_looks` as before.

## Leftover detail pass (2026-10-03)
User request: the objects the architecture / props / ground / sky passes skipped because they live in other
builder files get the same "gritty and dirty" treatment. Contract as before: same origin, axes, scale and
footprint, the root is still the blockout (collision, pick, `ClassicModels`: the classic look shows the originals),
door-art rigs keep their parts and motions, FX tint and outline walk the whole Detail subtree
(`screenshots/leftover_detail_outline_after.png`), LODs + distance fade as before, small parts in a short-range
`Detail/Fine` mesh (no shadow), sand in `Detail/Ground` (planet soil colour).
- **TABLE / TABLE01** (card readers, `models_doors.gd table`): static collar on a bolted foot flange with a worn
  hazard band, amber marker lamps (two dead), a dirt film and two cables running into the ground; Base part: per
  slot a green ready LED and a red fault LED (one reader shows a flickering fault), the reader's gate number above the slot and large on the hood faces (added per reader at load, `table_gate_meshes` / `CardGates`, 2026-10-03; it replaced per-face 1..4 slot numbers), card
  scuffs round the slot, bezel screws, an oil run to the tip; Hood part: rust runs from the apex fittings, dirt
  along the rim, scuffs, a bolt row, soot round the sensor eye, a bolted repair plate. Parts, pivots and motion
  unchanged (reader states / retracting into the ring: `leftover_detail_morph_table_*`).
- **MEDIBL01 / MEDIBL02** (medi-bloc; the core / wings / bays below were replaced on 2026-10-08 by the carved room, see "Service bay"): failing cross (one bar `glow_flicker` on the back), scuffed `screen_worn` /
  `screen_worn_amber` displays, a dead LED, two gauges, a sooty vent grille, the unit number, dirt rising up the
  core, a dried brown-red spill and water runs, scuffed kick panel, two corrugated hoses into the floor; the long
  end faces (were plain): service hatch with handle and rusting hinges, vent with soot, junction box with conduit
  into the ground, a hazard pictogram, gas bottles in a wall rack, scuffs, dirt and water staining; roof vent stack
  and AC unit. Bays (hidden inside the closed wings): stained pads, hoses from the instrument head, a side monitor,
  a canister. Wings: kicked-in dirt, hand grime by the pull, scuffs, a rust run, a dent patch, all behind the core's
  front plane so they slide into it as before (`leftover_detail_morph_medibl_*`).
- **GENER01 / GENER02** (field generators): cooling-fin blocks beside every vent (one face has two coolant risers
  instead), a **hum glow** behind the louvres and a ring round the mast sleeve (`glow_hum`: slow shallow throb;
  its own part "Hum", shown only while the field is on, `show` 0..0.5 like the emitters, hidden while FX-tinted),
  a pressure gauge, a status strip (one LED flickering, one dead), stencilled number, soot breathed out of the
  vents, rust / verdigris runs, scuffs, dust on the glaze, verdigris on the corner posts, rusty anchor bolts, soot
  and bolts on the top, a cable bundle into the ground; mast with insulator collars, a taped cable, sooty
  emitter arms (`leftover_detail_morph_gener_*`).
- **Signs / pediments** (MA, JARCH1/2, JFENETRE, TOM; `models_decor.gd sign`): enamel faded (muted 0.4, worn
  `grimy` paint), weathering decals per plate **clipped to the plate's own outline** (`_cap_frame`, `_cap_poly`,
  `_decal` with Geometry2D, so nothing overhangs a triangular pediment): a soft sun-bleached patch, dirt and soot
  rising from the lower edge (soft decals: stain in the middle, fading to the plate colour at the rim), chips to bare
  / rusting metal along the edges, bolts at the inset corners each with a rust run, long rust / soot runs from the
  top edge, scratches; rusty brackets. MA is line art only (rods). The designs keep their shapes and colours.
- **Banners** (BAND1/2): faded cloth (muted 0.45), sun-bleached patch, dirt band, water marks, mould spots, a tear,
  a frayed hem (ragged teeth and loose threads under every downward edge), a rusty rod and tie cords to the cloth.
  Banner decals stay within 4 mm of the cap (the stacked detail plates are only t/2 = 5 mm apart).
- **Paintings** TAB01-10: **the picture itself is untouched** (readable; the coplanar stacking fix and the
  z <= 0 rule hold: canvas margin decals 1.5..4.5 mm in front of the canvas and outside the picture's box, frame
  decals on the frame front): foxing and a water mark on the canvas margin, a darkened lower margin, the gilt frame
  chipped to dark gesso, grime in the inner corners, dust on the top rail, a hanging wire on a nail.
- **PLATER / PLATEF** (electric hazard plates, `models_arch.gd _plate`): hazard border on all four sides (was two),
  worn through to the steel in places, warning triangles and stencilled numbers in two corners, electrical scorch
  blooms with a bluish heat ring and dark fault lines, rust blooms along the plate seams, oil stains, boot scuffs,
  countersunk corner bolts (some missing), one plate sprung at a corner, mismatched repaint plates, sand lapping
  over the concrete bed on two sides. Everything stays below 0.07 m: the `HazardFX` lightning (y 0.085) and its
  light are unchanged and still draw over the plate (`leftover_detail_w1_plates_*`).
- **OBELISQU**: weathered stone (lighter, less black), per face (clipped decals): lichen / dirt rising from the
  foot, rust runs under the steel bands, water and dust runs, pale lichen rosettes, spalled pits, hairline cracks;
  the luminous seams fail in places (dead dark segments, one flickering stretch).
- **OEUF** (the egg, `models_animals.gd`): band colours kept but muted to fleshy leathery tones with mottling, the
  shell in the new glossy `slime` material, warty nodules, 11 mucus runs from the crown with hanging beads, a wet
  sheen band at the base, mucus strings to the nest, a slime pool with bubbles. Cracks / hatching (`egg_art.gd`)
  unchanged (`leftover_detail_egg_*`).
- **Leftovers found** (every model in `art_coverage.gd` checked against the passes): **DECOBASE** (city monument,
  only had the material switch: now dust / verdigris / soot runs, crazed glaze chips, hairline cracks, verdigris on
  the bronze bands, sand skirt), **PONT00 / PONT01** (city bridge: worn walking path, grit along the parapets,
  rot-dark and split slats, verdigris on the posts, scuffs; sill with moss stains and cracks, sand banked against
  it, debris; all deck details move with the deck), **ROBOT** (the guard robot: weathering only in a new
  `Detail/Fine` mesh, because the GROTTE mural bakes `robot.res` into its bas-relief and must stay as it is: mud on
  skirts and tracks, scorches, rust / soot runs, scratches, stencilled numbers, a repair plate, oil from the sensor
  bar, a sooty muzzle, a loose cable). FLECHE and DECO were already done by the props pass (`models_props.gd`,
  `models_items.gd`), GROTTE by the mural pass. Left as they are on purpose: flora and the planet-4 flytrap PLANCA
  (living plants), MALCOUT (organic avatar), STEAK (meat), the projectiles and laser beams (FX), FORMEC01 (own pass).
- **Materials**: `glow_hum` (glow shader) and `slime` (surface shader) are new presets; both use existing shaders,
  so no new pipelines; they are in `ShaderWarmup.PROP_KEYS` (with `glow_flicker`) anyway, since the hum part and the
  egg can first appear mid-game.
- **Helpers**: `prop_kit.gd` gained `face_xf`, `blotch`, `scratches`, `gauge`, `hose` (corrugated), `fins`;
  `models_decor.gd` `_cap_frame`, `_cap_poly`, `_decal` (clipped, optionally soft), `_blob`, `_run` (also used by
  OBELISQU, DECOBASE and ROBOT).
- **Budgets** (base LOD triangles, Detail / + Fine): TABLE 392 (+ parts), MEDIBL01 2.4k, GENER01 1.6k, PLATER 6.3k,
  PLATEF 1.8k, OBELISQU 0.5k, OEUF 8.3k, DECOBASE 0.4k, PONT00 0.7k, ROBOT 5.0k (unchanged) + Fine; signs 0.3k,
  paintings 0.3..0.7k.
- **Cost**: `tests/props_detail_perf.tscn` (main scene at the start-area views, 1600x900, vsync off, 600 frames;
  old art (backup) vs new art swapped and interleaved, 6 rounds for the planet-1 views, 3 for the others; machine
  shared with other agents' Godot runs, single runs varied up to 1.6x). Best round old -> new, frame / GPU ms:
  planet 1 start up at the craft 2.33 -> 2.38 / 1.34 -> 1.42, planet 1 start towards the compound (plates, card
  reader, obelisks) 2.51 -> 2.47 / 1.70 -> 1.67, planet 2 start 3.11 -> 2.95 / 2.00 -> 2.02, planet 4 start
  2.17 -> 2.28 / 1.79 -> 1.83; medians differ by -0.4..+0.2 ms frame: within the noise, well under the +1 ms target.
  +7..30 draw calls and +5..10k primitives in those views.
- Screenshots (`screenshots/leftover_detail_<name>_<before|after>.png`): `table`, `medibl`, `gener`, `signs`,
  `banners`, `paintings_a`, `paintings_b`, `plates`, `obelisk`, `egg`, `decobase`, `pont`, `robot`, `morph_table`,
  `morph_medibl`, `morph_gener`, `outline`; in the real level layout (`art_preview_world`): `w1_table`, `w1_plates`,
  `w1_medibl`, `w1_sign`, `w1_tom`, `w2_gener`, `w2_plates`, `w2_decobase`, `w2_banner`.

## FORMEC01: the human-NPC hover-pod (the Warhound)
Every human NPC (soldiers, customs / police officers, merchants, citizens) and the player's own pod (outside
view, B, and the death orbit) is one FORMEC01. **User decision 2026-10-02: design v1 "Warhound"** of the four
proposals (`formec_proposal_sheet.png`, `formec_proposal_v1_*.png`; v2 Spectre, v3 Enforcer, v4 Nightwarden were
dropped and their code deleted) replaced the box-cover "hover car": an **armoured military hover gunship** back on
the ORIGINAL FORMEC01.3D silhouette (a hull flaring out from a narrow belly to a flat deck the full width, a sloped
glacis from a low nose lip, a cabin with tumblehome and a raked windscreen, the original's dorsal peak = the roof
turret). Gunmetal-hard flat facets; three bolted applique plates per flank and a skirt plate; a glacis armour
plate; an **armoured canopy with two vision slits of dark amber glass** (opaque, nobody inside) and side vision
blocks; slit headlights in the nose lip; red running lights on the waist crease; a scanner bar across the
windscreen top (`formec_signal`, colour / pattern per role); a **turret ring carrying a swappable weapon turret**;
a sensor mast with a red tip; exhaust grilles, tail light bars and a number plate (livery B) at the stern; four
skirted hover emitters with an **amber plasma field** (`formec_hover` glow colour, emitter discs, jets, ground glow).

**Modelling** (`scripts/art/models_formec.gd`): lofts of flat facets (`_loft`: half-profiles `W_HULL` / `W_CAB`
at a few z stations, mirrored); markings, glass, plates and slits are laid onto facets in their (u, v)
coordinates (`_fq` facet, `_sub` flat quad, `_slab` raised plate, `_stripes` diagonal stripes). Hull edges: 0
belly, 1 bottom chamfer, 2 lower chamfer (skirt), 3 flank (plates, role bands), 4 shoulder chamfer (accent
stripe), 5 deck / glacis; cabin edges: 0 wall, 1 upper side chamfer (vision blocks), 2 roof; cabin gap 0 is the
windscreen (vision slits).

**The glass is not transparent**: `shaders/formec_glass.gdshader`: dark amber albedo, a faint warm inner glow
(reads yellowish even in shade), glossy, fully opaque, with a painted-on warm-tinted sky / horizon reflection and a
soft glint; the same on every role. No fx_tint include: an FX-tinted pod keeps its glass. Close-ups:
`formec_warhound_glass.png`, `formec_warhound_glass_citizen.png`.

**Contract**: same origin, axes (front -Z) and scale; collision = the blockout (x +-0.62, z -0.75..0.62,
y 0..1.25). Hull x +-0.615 (plates +-0.64), nose lip z -0.77, stern 0.625, roof 0.945, turret ring 0.925..0.97,
turrets up to y ~1.19, mast tip 1.25. Kits reach out: chin guns / bull bar / ram plate to z -0.84, panniers
x 0.75, merchant platform z 1.06, turret barrels to z -0.56 (heavy laser, Gauss).

```
FORMEC01 (MeshInstance3D, layers 0, script formec_pod.gd)   blockout = collision
  Detail                  role mesh (art/meshes/formec01_<role>.res), bobs / sways / banks
    Jets                  additive emitter cones
    Turret                formec01_turret_<family>.res, swapped by weapon, aims (added by configure())
    Armour | Cargo        optional kit (formec01_armour, _cargo0-2), added by configure()
  HoverGlow               additive ground glow
```
**Roles** (by `entities[].name_str`: 33 soldier, 31 customs, 65 police, 32 merchant, 37 citizen; else by title;
planet 4's guardians are ROBOT / MALCOUT, not FORMEC01): **soldier** gunmetal for both factions, the faction in
livery C (scarlet / green: shoulder stripe, a V chevron on the glacis, the turret band) and the sweeping scanner
(faction colour, flash 2); chin guns, smoke dischargers on the rear cabin chamfers; heavy armour if `armour_class`
>= 5 (Armour kit: hazard-striped ram plate, bars over the vision slits, cabin wall plates, a second skirt).
**customs** dark teal, yellow / black chevron band over the flank plates, yellow accent, gold shield + star on the
glacis, amber light bar on the scanner, scanner dish on the rear roof, stun projector under the nose.
**police** black, black / white checker band, white accent, red / blue strobe bar, bull bar, searchlight,
loudhailer, shield emblems on the cabin walls, stun projector. **merchant** weathered ochre, dark brown accent,
cargo platform with one of 3 loads, panniers, lantern, pennant, amber pulsing scanner. **citizen** the cover's
pale silver-white with a red band over the plates and a pinstripe in the NPC's colour, pennant, spare oxygen
bottle on the rear deck, steady red scanner. Colours are instance shader parameters (`livery_a` role paint with a
small per-NPC variation, `livery_b` = the NPC's original EGA `colour` (unit mark, number plate, pinstripe,
pennant), `livery_c` = the role's / faction's accent; `signal_a/b`, `flash`), so all pods share meshes and
materials. Lineup: `formec_warhound_roles.png`.

**Weapon turrets** (user request 2026-10-02): one mesh per weapon family on the roof ring, chosen by the weapon's
damage type (reveng ge/docs/game_rules.md 5.1; `formec_pod.gd TURRET_BY_DTYPE`): 0 none = bare sensor head, 1 Spherogel =
cryo bulb + frost-finned barrel, 2 needles = open needle rail + magazine, 3 gas = wide-mouth tube between green
canisters, 4 Arachnopistol = web spinner (spinneret, three nozzles, silk spool), 5 fusion = reactor bulb with
glowing rings + flared nozzle, 6 flamethrower = nozzle with a blue pilot light + red fuel tanks, 7 grenade / 8 mine
= revolver drum launcher, 9 stunner = twin prongs, copper coil, arc ball, 10 sonic = dish + horn, 11 missile = 2x2
box pod, 12 light laser = the Warhound's turret with twin cannons, 13 heavy laser = big housing, one finned barrel
with a glowing coil band, 14 Gauss = coil rail with copper rings. NPCs use `weapon_type` (planets 1 and 2 use
0, 1, 3, 4, 5, 6, 7, 11, 12, 13); **the player's own pod** (`player.gd set_external` -> `follow_player()`) shows
the selected weapon (the item kind of `GameState.hand.weapon`), checked every frame, so it changes live. 220..830
triangles each; every turret carries a livery C band and takes the pod's livery / FX tint / outline. All turrets
are drawn in the shader warm-up (`ShaderWarmup._add_formec_turrets`, plus one tinted + outlined). Sheet:
`formec_warhound_turrets.png`.
**Turret aim**: about `TURRET_PIVOT` (0, 1.04, 0.08); while the NPC hunts (`ai_state` 1..10, `hp` > 0) it tracks
the camera (yaw +-2.3 rad, pitch -0.08..0.35, 2.2 rad/s), else it swings back to the front; the player's pod
stays forward. **Muzzles**: `TURRET_MUZZLE[family]` (model space); `muzzle_point()` gives it in world space and
`CombatSystem.fire` starts an NPC shot's *drawn* node there, joining the logical path over 3 ticks (the shot's
position, hits and walls still use the original path).
Preview: `art_preview.tscn -- --formec [--only=1,3] [--tint=1] [--hunt=1] [--grid=30]` (lineup of the role
samples next to the blockout; `--yaw=215` front 3/4 view); `-- --formec --turrets=1 [--cols=7] [--role_npc=k]`
(one pod per turret family). In game: `tests/classic_shot.tscn -- --npc=n --npc-dist=4 --npc-side=35`,
`--outside --weapon=<dtype>`. Triangles per role mesh: 2.5k (citizen) .. 3.5k (police), 9 surfaces, LODs.
Screenshots in game: `formec_warhound_w1_*` (soldier, customs, merchant, citizen, own pod with the light laser;
`_w1_soldier_classic` = the original look), `formec_warhound_w2_*` (police, green soldier with heavy armour, own
pod with the fusion rifle), `formec_warhound_w4_*` (own pod with the Gauss rifle and the needle gun).
Older passes (box-cover hover car, halfway, intro style): `formec_halfway_*`, `formec_cover_style_*`,
`formec_intro_style_*`, `formec_canopy_*`, `formec_weapon_aim.png`, `formec_fx_tint.png`.
**Cabin seal** (bug fix 2026-10-03, "seen from eye height some pods show a gap between the base and the cockpit at
mid-height"): the cabin loft is an open-bottomed shell and had no front cap, so the windscreen's lower edge (y 0.6 at
the corners rising to 0.628 on the centre line) left a slit above the deck (0.61); level with it (the player's eye,
10/16 m = 0.625, right at the pod's deck), the background showed through the slit and the empty cabin. Mostly
pods facing the viewer, and only near eye level, hence "some". Fix (`models_formec.gd _hull`): a front cap on the
cabin loft (a thin dark strip under the windscreen) plus a skirt from every cabin wall base down to `CAB_FOOT_Y`
0.57 inside the hull (also seals where the deck dips aft of z 0.52); +18 triangles per role mesh, collision and
everything else unchanged. Not LOD, bob or scale: the Detail mesh bobs / tilts as one piece. Screenshots:
`formec_gap_isolated_before_after.png` (nose-on against magenta, eye 0.625 / 0.6 m), `formec_gap_near_w{1,2,4}_before_after.png`,
`formec_gap_far_w{1,2,4}_before_after.png` (10..40 m, LODs), `formec_gap_before_w*` / `formec_gap_after_w*` (full frames).

Screenshots of this pass are in `art/screenshots/` (`before_game_w*` vs `after_game_w*`, `world*` = in-level with the
planet environment, `pair_*` = blockout vs art).

## Service bay: MEDIBL01 / MEDIBL02 carved inside (user request 2026-10-05)
"In GE the service building should look carved inside as the original." The service building is the medi-bloc
(id 206 on planets 1, 2, 4; planet 1 zone 110 = its interior): entering asks "SOUHAITEZ-VOUS UNE REVISION
COMPLETE? O/N", Y refills every stat and plays ANIM_GOTO label 1 = morph MEDIBL01 -> MEDIBL02; leaving plays it back.
**The original geometry** (MEDIBL01.3D, 20 vertices, 13 faces) is a room, not a block: white (15) side walls 3 units
thick (outer x +-40, inner x +-37), brown (6) inner faces from the floor to y 25, grey (8) chamfers from their tops up
to the roof edge (x +-40, y 35), a double-sided back wall and roof, **open at the model's +Z end (original -z) up to
the roof**, no floor. MEDIBL02 only moves the inner faces to x +-22 (a 2.75 m bay; chamfers magenta 13). F2 shows it:
red walls, black chamfers, grey back wall (`ge_service_*_classic.png`). The 2026-10-02 art had read it as a solid
block (a core with sliding wings), so the remake showed a closed white wall and, inside, the back faces of the art.
**Remade** (`models_doors.gd medibl`, `_medibl_side`, consts `MB_*`): thin white shell, roof slab and back wall
round the original's open volume; steel jambs with worn hazard stripes and a lintel angle at the open end; a steel
deck with guide rails, a worn "keep clear" band over the walls' travel, a stand-here box, chevrons, a drain grille,
oil, a dried spill and tracked-in sand. Back wall inside: cross light box (one bar failing), worn screen, LED row,
keypad, gauges, oxygen port (blue corrugated hose to a nozzle holster) and charge port (heavy cable to a plug
holster), vent with soot, junction box, conduit, two service pipes with a hand wheel, dirt blotches, rust runs,
scuffs, a repair patch, stencils. Ceiling: two strip lights (one flickering), a scanner beam with a red sensor,
conduits, soot and a damp patch; a cool bay light (`BayLight`). Per side, moving parts (all linear in t, as the
original's vertex blend = the collision hull): **Wall** (brown `paint_panel` service wall on the original's inner
face: kick plate, cap rail, hazard leading edge and end face, warning plate, scanner slot with a cyan scan line,
treatment head with lens and folded tool arms, vent, screen, LEDs, umbilical port with hose / cable, unit number,
dirt, rust runs, hand grime, scuffs, a patch, bolts; `move` 15 units in), its child **Treat** (magenta lamps, shown
for t 0.3..1); **Bellows** (pleated rubber built squashed between the wall's back and the skin, `scale` x from the
skin); **Hood** (pleated rubber chamfer with stiffeners, a `strut` from the roof edge to the wall top, new spec in
`morph_art.gd`) with **HoodTreat** lamps; **Gusset** (closes the hood's cavity at the open end). `TreatLight`
(magenta omni) shows with the lamps. The exterior keeps the leftover-pass detail (back end panel, end faces, roof
kit) plus a cross sign on the roof over the open end. Old `medibl_wing_*.res` removed. 4.6k tris (Detail).
- **Collision**: unchanged (the root's blended hull); the art never fills the open volume.
- **Tests** (`tests/test_logic.gd`): `_service_bay_art` (no art vertex inside the original's interior at t 0..1,
  less 0.15 m for wall equipment / 0.25 m at the back wall / 0.2 m under the roof / 0.08 m over the floor; the
  walls' inner faces on the original's planes), `_service_bay` (a player-sized body drives in to the back wall;
  standing inside -> service, life refilled, morph to frame 31, art t = 1; leaving -> frame 0, t = 0).
- **Screenshots** `screenshots/ge_service_*`: `before|after_outside|inside_remade|classic` (real game, F2 = classic),
  `*_sbs.png` (before / after / F2 side by side: outside, inside), `after_morph0|16|31` + `morph_sbs` (walls
  closing), `after_inside_wide[_closed]`, `before_morph`.

## Engine hooks (not done here: engine files belong to the gameplay engineer)
1. **Environment** (`main.gd`): replace `_setup_environment()` body with `EnvironmentArt.build(planet)` (+ sun) and
   call `EnvironmentArt.dress_world(planet, loader, d)` after `loader.load_world()`. `art_preview_world.gd` does
   exactly this.
2. **FX colours** (`main.gd apply_fx`): done, art replacements go through `FxTint.apply` (see "FX tint").
3. **Door / morph art**: done (3 lines at the end of `WorldObj.set_morph_frame`, see "Door-art mode").
4. **Animals**: done with a parts rig, see "Animals" below (one call in `ai/animals.gd _spawn_at`).

## Door-art mode (morphing models)

The original changes the shape of doors, gates, shutters, a moving wall, the drawbridge, pumps, the generator
masts, the card readers, the medi-bloc, the flytrap and five plants with a morph: op 28 `morph_setup(id a -> id b)`
takes the models of the last objects with ids a and b, and `WorldObj.set_morph_frame(f)` blends their vertices
(frame 0 = source, 31 = destination). The remake rewrites the root's (invisible) hull with that blend, so
**collision is still exactly the original's per frame** (a door blocks when closed, lets through when open; the
`solid` flag and `rebuild_collision()` are unchanged). The art follows the frame through a rig:

```
<NAME> (MeshInstance3D, layers 0, script morph_art.gd)  hull = the blended blockout = collision
  Detail                                              static part (frame, posts, housing, stand)
    <Part> (MeshInstance3D, meta "morph" = motion spec) moving parts, own meshes (art/meshes/<family>_<part>.res)
      <Child part>                                    optional: two-stage motions (moves inside its parent)
root metas: morph_pair = [SRC, DST], morph_rest = 0 (SRC scene) | 1 (DST scene, the store template)
```

**Engine hook** (the only engine edit), end of `WorldObj.set_morph_frame` in `scripts/world/world_object.gd`:
`if visual.has_method("set_morph"): visual.set_morph(t, morph_src.name, morph_dst.name)` with t = frame / 32
(1 at frame 31), the same t the hull blend uses. `morph_art.gd` then poses every part; a reversed pair (DST -> SRC)
plays backwards, any other pair shows the original morphing blockout instead (root layers 1, Detail hidden).
Save games restore through `set_morph_frame`, so they need nothing else.

**Motion spec** (meta "morph" on a part, all optional; the pose is built from the spec at t, so it never drifts):
`span` (Vector2 sub-range of t), `ease` (Godot `ease()` curve), `pivot` + `axis` + `angle` (rotation), `frame` +
`scale` (scale about the pivot in that frame: accordion leaves, bellows), `move` (translation), `strut` [a, b0, b1] (a part built along a -> b0: a fixed, the far end runs straight to b1, the part turns and stretches along its length only), `seg` [a0, a1, b0, b1]
+ `anchor` (a part stretched between two lerped end points: telescoping walls), `show` (visible only for t in range).
Parts are built in model space at their t = 0 pose, so the surface shader's grime / object-space texturing stay put.
Moving parts would re-hash the shader's per-instance texture offset (it hashes the node origin): `surface.gdshader`
now has `instance uniform vec4 seed_origin` (w = 1 -> use xyz instead of the origin) and the rig sets it to the
root's position on every part. FX tints: `set_fx_tint()` on the rig tints Detail and every part (see "FX tint");
parts with meta "glow" hide while tinted.

| model (-> destination) | original morph | remade as |
|---|---|---|
| GRPORTE (arrival-hall gate, EGA 3 frame / 2 curtain) | curtain shrinks up to a strip under the lintel | 11-slat stacking shutter: the curtain rises, each slat tips flat into the housing |
| PORTE3 (house door, 4 yellow triangles) | triangles collapse onto the frame | 4 pleated leaves fold into their frame edge (iris) |
| PORTE (A-frame door, 3 kites) | cyan centre triangle grows | 3 pleated leaves fold into the A-frame, cyan light line, lock hub |
| PORTAI01 (Tiph-Ether double gate) | leaves blend to 90 degrees | bronze / jade leaves swing on hinge pins |
| MUR (Tiph-Ether sliding wall) -> MURA | 6.25 m wall becomes 3.75 m turned 90 degrees | two telescoping sections following both end paths, ground rails |
| BLIND01 (badge-reader blast shields) | flat triangles rise to 1.56 m walls | armoured plates hinge up and telescope; the second shield stands on one corner in the original (full-width edge on top), so an open steel truss fills its lower triangle (`doors_blind_truss.png`) |
| MEDIBL01 (medi-bloc, the service bay) | a carved room open at one end: its brown inner faces move in from x +-37 to +-22 units, the chamfers following | the room kept open (see "Service bay"): brown service walls slide in on rails with a pleated bellows behind, a pleated hood (`strut`) as the chamfer, magenta treatment lamps while in |
| TABLE (card reader) | double pyramid flattens | reader base and hood retract into the floor ring |
| BALANCE (Tiph-Ether bellows pump) | beam tips, box halves | beam pivots 28 degrees, push rod + pleated bellows, hanging counterweight |
| PONT00 (drawbridge) | raised triangle lowers | full stone-and-bronze deck with parapets rotating on its hinge sill |
| GENER01 (force-field generator) | antenna drops 6 units | telescoping mast with emitter cross; emitters go dark when down |
| PLANCA02 (planet-4 flytrap) -> PLANCA01 | open lobes close into a bud | two cupped lobes with marginal spines snap shut about the midrib |
| GRASS, PLANT, PLANTE, VERDUR, ANEMONE | endless ping-pong morph | blades stretch up / leaves arch up / fans lift / leaves close into a cone / fronds rise with hanging tendrils (VERDUR's leaves are lighter and `foliage.gdshader` now turns the normal towards the viewer, so the closed cone's outside is no longer near-black: `doors_verdur_closed.png`) |

Check them: `art_preview.tscn -- --models=GRPORTE --morph=0,0.5,1 [--mode=art]` (blended blockout + art at each t),
`art_preview_world.tscn -- --world=1 --at=41 --morph=31` (every morphing object of the level at frame 31), and in
the real game `art_preview_door.tscn -- --world=1 --id=154 --close --out=C:/x` (fires the object's ACTION event,
screenshots while it opens / closes, prints `frame, t, solid` and whether a ray through the doorway is blocked).
Screenshots: `art/screenshots/doors_*.png`.

## Animals (wildlife parts rig)

Animals are assembled at runtime from three original part models of a variant (`animal_variants_e` of
`MONDE<n>B_entities.json`): head `TETE*` (the race), body `CORPS*`, locomotion `PATTES*` (walk), `PIEDS*` (hop) or
`AILES*` (wings). Breeding mixes parts across races, so **every head fits every body and every locomotion**
(`scenes/art_preview_animals.tscn -- --mode=mix` shows all 6 x 4 x 3 = 72 combinations).

Designs (original creatures, each keeping its part's silhouette and EGA colours):

| part | design |
|---|---|
| TETE01 | tall narrow skull, ringed gas proboscis (magenta tip, green gas pores), yellow snout ridge, long swept-back serrated crest, fluttering side fins |
| TETE03 | needle beak (grey, red bands) with a hinged lower mandible, crown of quills that bristle (the needle shooter) |
| TETE05 | furred feline head, brown muzzle and fangs, whisker fins, glowing tri-colour fusion crest (EGA 11 / 10 / 9) |
| TETE07 | frog head: turret eyes, wide jaw, pulsing throat sac, long forehead lance with spiral ridges, warts |
| TETE09 | segmented carapace dome, ivory spiral horn, lateral bone horns, spider eye clusters, chelicerae, glowing spinnerets (web) |
| TETE11 | hammerhead plate rising into a sloped roof, eyes at the plate tips, glowing flame glands, yellow chin |
| CORPS01 | upright wedge torso, dorsal scutes with spines, grey chest bands, keel spur, stub tail |
| CORPS02 | pangolin-armoured body, long banded tail with lateral spikes and a spiked club, scalloped neck frill |
| CORPS03 | flat wide body, ribbed membranous dorsal sail and rear fin (flutter), flank ocelli, belly plates |
| CORPS04 | thorax + hanging yellow/grey banded abdomen, tall segmented dorsal stinger with a venom tip (upper half ~3 units further back than the original, tip hooked backwards: no head touches it while looking / nodding, `animals_corps04_heads.png`) |
| PATTES01 | two digitigrade walking legs, scaled thighs, spurs, three clawed toes + hallux |
| PIEDSA | grasshopper hop legs (knees above the back), spiny grey shins, long feet with the original's coloured toe pads |
| AILES02 | bat/insect wings: leading-edge arm, finger struts, scalloped translucent membrane (yellow -> magenta), glowing eye spots |

### Attachment scheme (the standard every part is built against)
All part models share one frame (original units, 1/16 m, +Y up, **front = -X**: animals move and shoot along -X).
The original parts already agree on two sockets, which the remake formalises (`scripts/art/animal_parts.gd`):

| socket | position (units) | body provides | attached part provides | motion |
|---|---|---|---|---|
| NECK | (-7, 21, 0) | a ball of radius `NECK_BALL` 2.5 centred on it | head: its geometry starts with a collar ring of radius `COLLAR` 2.1 centred on it (inside the ball) | the head rotates about the neck point, so the collar never leaves the ball: no gap and no visible interpenetration at any angle |
| HIP L/R | (0, 12, +-6.5) | a ball of radius `HIP_BALL` 2.0 on each side | legs / wings: a coxa cap / shoulder of radius `HIP_CAP` 2.35 centred on it (covers the body ball) | walking thighs rotate about it (Z), hop thighs about X; wings flap about X at a root just outside it |

Rules for a new part: build in that frame (`k.begin_units()`), keep the original silhouette (compare with the
blockout), start heads at NECK with a ring <= COLLAR, start legs / wings with a cap >= HIP_CAP at HIP, keep head
geometry out of the body's volume behind the neck and body geometry below the head (crests and stingers must not
collide). Colours: `AnimalParts.E(i)` = EGA colour i (realistic, slightly richer), countershaded with `shade3()`.

### Rig (bone-less, in the vertex shader `shaders/creature.gdshader`)
Every vertex stores `CUSTOM0 = (pivot xyz in metres, rig code)` and `COLOR.a` = flex weight; the kit
(`scripts/art/creature_kit.gd`: `k.rig(code, pivot)`, `k.flex(w)`) writes them. Codes: BODY (breathing), HEAD (dip /
look / nod about NECK), JAW (hinge, then head), HEAD_FLEX (ears, fins, trunk, quills), HEAD_PULSE (throat sac),
LEG / SHIN (two-bone walk: thigh about HIP, shin about the knee), HOP_THIGH / HOP_SHIN (tuck / push-off about X), WING
(flap about X, the tip lags by its flex), TAIL (sway), BODY_FLEX (sails), STATIC. The motion targets are the original
second keys: TETE02/04/../12 = head dipped (`HEAD_DIP` per head; TETE07 lifts), PATTES02 = legs swapped, PIEDSB = legs
extended, AILES01 = wings down (rest pose = AILES02, wings up). The B keys alias to the same art (`ALIAS`).

Per-instance uniforms, set every frame by `scripts/art/animal_rig.gd` (the root node's script):
`gait_phase, gait_amount, tuck, flap_phase, flap_amount, head_dip, jaw_open, idle_amount, seed`. By default the rig
**measures its own motion** (world position delta, so `ai/animals.gd` needs no calls): horizontal speed -> stride
(1.3 m per cycle, at most 3.5 cycles/s), hop height / vertical speed -> tuck and push-off, flyers flap faster when
climbing and glide when dropping; idle = breathing, looking around, occasional grazing (head dip + jaw). Optional:
`set_motion(speed_m_s, flying)` (-1 = back to auto), `attack()` (head lunge, open jaw), `set_frozen(bool)` (dead /
paralysed), `pose(dict)` (previews). Read-only: `speed`, `vspeed`, `kind` (walk / hop / wings).

### Runtime API (`scripts/art/animal_art.gd`, preload it: no class_name)
```
const AnimalArt := preload("res://scripts/art/animal_art.gd")
var mi: MeshInstance3D = AnimalArt.build(v)   # v = a row of animal_variants_e (uses v.models, v.behaviour_mode)
```
Returned node: `ANIMAL` (MeshInstance3D, script animal_rig.gd, layers = 0, mesh = the merged original blockout,
metas `art_replacement = true`, `morph_mode = "static"`, `model3d` = the merged Model3D) with the child **`Detail`
(a MeshInstance3D, i.e. a GeometryInstance3D)**: FX tints arrive through `set_fx_tint()` on the rig (per-instance
`fx_tint` in `creature.gdshader`), so the pose keeps animating while tinted. Helpers: `merged_model(models)`, `collision_shape(variant)` (BoxShape3D around the blockout, creature-local),
`prewarm(variants)` (build every combination at level load), `combo_mesh(models)`, `part_mesh(name)`.
Meshes are shared: one ArrayMesh per part (`art/animals/<part>.res`), one merged ArrayMesh per head / body /
locomotion combination (cached), 9 materials (`art/animals/materials/cr_*.tres`: skin, scales, chitin, fur, membrane,
horn, eye, glow, mouth; one surface each). Missing .res files are rebuilt procedurally on first use (~10 ms per part).

Integration in `ai/animals.gd _spawn_at` (replaces the merge loop and the blockout MeshInstance3D):
```
var mi: MeshInstance3D = AnimalArt.build(v)
var merged: Model3D = mi.get_meta("model3d")
body.add_child(mi)
...
proxy.model = merged
proxy.visual = mi
```
OEUF and STEAK are normal replacements (`art/oeuf.tscn`, `art/steak.tscn`, contract above; builders in
`scripts/art/models_animals.gd`, which is in `build_art.gd`'s SOURCES), so `_lay_egg` / `drop_steak`
(`Model3D.instantiate`) pick them up. **Hatching**: the egg's root runs `egg_art.gd`; `ai/animals.gd _egg_call`
calls `set_hatch(ticks_left, egg_ticks)` (one line) each time the egg ticks: it rocks in jolts that come more
often and harder, and three stages of glowing cracks (`Detail/Crack1..3`, `art/meshes/oeuf_crack*.res`) open at
25 / 55 / 80 %. Preview: `art_preview.tscn -- --models=OEUF,OEUF,OEUF,OEUF --mode=art --hatch=0,0.3,0.6,0.9`
(`animals_egg_hatch.png`).

### Build, preview, performance
```
godot --path remake --quit-after 3000 res://scenes/art_preview_animals.tscn -- --build     # parts, materials, OEUF, STEAK
godot --path remake --quit-after 900 res://scenes/art_preview_animals.tscn -- --world=4 [--range=0-35] [--studio] --screenshot=...
  --mode=sheet (blockout | art pairs, default) | close --variants=0,5 | anim --variants=2 [--keys=walk|misc]
  | mix [--heads=TETE01 --bodies=.. --locos=..] [--persp] | ingame --world=4 --advance=14     (--bench = timings)
```
OEUF / STEAK: `art_preview.tscn -- --models=OEUF,STEAK`. Budget: parts 1.6-2.1k triangles, combinations 4.9-6.0k
(TETE09 was 2.8k, now 2.1k: lighter carapace bands and horns, spider eyes as glossy beads), 7-9 draw calls per creature. First build of a combination ~5 ms (then cached,
~0.03 ms per spawn); the rig update is a few microseconds per animal per frame. Screenshots:
`art/screenshots/animals_*.png` (`sheet_w1`, `sheet_w4_a/_b/_all` = every variant next to its blockout, `mix_all` =
the 72 part combinations, `close_*`, `anim_*` = animation keys, `ingame_w1/_w4` = in the level with the planet
environment, `items` = OEUF + STEAK).

Known limits: flyers have no legs and float at the original height (as in the original).

**FX outline (bits 1/12)**: the rig lives in `shaders/creature_rig.gdshaderinc` (uniforms, explicit instance
slots 0..8, `creature_pose(p, CUSTOM0, COLOR.a, t)`), included by `creature.gdshader` and
`creature_outline.gdshader` (the inflated back-face shell of `fx_outline.gdshader`, posed first). `main.gd apply_fx`
places the shell with `FxTint.set_outline(visual, target, colour, on, fallback)`: a root with `fx_outline_shader()`
(`animal_rig.gd`) supplies its own overlay shader; art replacements get a shell on **every GeometryInstance3D of
the Detail subtree** (so door / morph-rig moving parts and the pods' weapon / armour / cargo kits are outlined;
nodes with meta "glow" and additive glows such as the pod jets are skipped); a mesh with **foliage** surfaces gets,
per surface, a cached duplicate of its material with the shell as `next_pass` (`FxTint.outline_node`): foliage
surfaces use `foliage_outline.gdshader`, which sways with the same wind (`shaders/foliage_sway.gdshaderinc`, shared
with `foliage.gdshader`; `sway` / `sway_speed` copied from the surface's material), the others the plain shell.
Everything else keeps the plain `fx_outline.gdshader` overlay. Previews: `art_preview.tscn -- --models=PLANTE,HERBE,JARB1
--mode=art --planet=4 --outline=15 --sway=0.5 [--outline_old=1]` (`screenshots/fx_outline_foliage.png`: top = now,
bottom = the old unswayed shell), `-- --models=GRPORTE,PORTE3,PORTAI01 --morph=0.5 --mode=art --outline=15`
(`fx_outline_doors.png`, same layout; `fx_outline_morph_flora.png`), `-- --formec --outline=12`.
Not done (outside `scripts/art`): `shader_warmup.gd` doesn't prewarm `foliage_outline.gdshader` yet, so the first
outlined plant may hitch once (it could call `FxTint.outline_node(copy, colour, true, _OUTLINE)` on a foliage copy). The shell now walks, flaps and
nods with the animal (`screenshots/animals_fx_outline.png`: top = now, bottom = the old rest-pose shell;
preview: `art_preview_animals.tscn -- --mode=close --variants=0,1,5,9 --walk=1.6 --outline=15 [--outline_rest=1]`).

## Talking heads (dialogue screen)
Procedural replacements for the FIGUR head libraries: `art/heads/<lib>.scn` (self-contained binary scenes:
meshes and materials embedded). Build / preview (always pass `--quit-after`):
```
godot --headless --path remake --quit-after 9000 res://art/heads/heads_build.tscn -- [--libs=FIGURB,FIGURD]
godot --path remake --quit-after 900 res://art/heads/heads_preview.tscn -- [--libs=..] [--moods=calm,fear,anger,both]
      [--jaw=0..1 --blink=0..1 --pucker=0..1] [--yaw= --pitch=] [--fov= --cx= --cy=] [--hide=LidU,Gear] --cell=300 --out=C:/x.png
```
| lib | role | headgear (original colour zones read through the planet-1 palette) | species (face) |
|---|---|---|---|
| FIGUR | citizen / merchant | quilted khaki pilot hood, white trim, comm pods | grey-green, fine scales, big amber slit eyes, forehead crest |
| FIGURB | customs / police | beige peaked cap, blue band + gold badge, blue headset with red/green LEDs, boom mic | ochre reptile, spotted scales, orange horizontal-slit eyes, knobbed brow plates, drooping barbels (the moustache) |
| FIGURC | merchant (planet 2) | tall wrapped sand headdress, gold brow band + red jewel, blue (left) / green (right) lappets with red edging | dusky mauve, freckle clusters, glowing green eyes, cheek ridges, barbels + chin tendrils (moustache + goatee) |
| FIGURD | soldier (Scarlet) | blue-steel helmet, red side plates, green faceted crest, raised clear visor standing off the shell in a steel frame with side hinges, cheek guards, ear pods | slate, coarse armour scales, small deep-set glowing red slit eyes, heavy brow / cheek / jaw ridges, fangs, dark eye mask |
| FIGURJ | customs / Green soldier | khaki dome helmet, smooth cambered swept blue fins, pale-yellow ear discs | pale teal amphibian, huge all-black eyes, no nose (slits), tiny mouth, narrow chin, dappled |
| FIGURK | merchant / citizen | old one: khaki hood with smooth white-lined flared wings, cord band | pale lavender, one continuous bony brow shelf, bulging frontal dome, narrow tapering lower face, deep sockets with dark milky slit eyes, forehead chevrons, temple pits, white tendril beard (fewer human folds) |
| FIGURL | merchant | pointed khaki cowl with side flares, braid | olive, striped, hooked beak nose, yellow slit eyes slanted up, angular cheek ridges, chin tendril (goatee) |
| FIGURM | merchant | shaven head, tan topknot, gold earrings, one-ear headset | sandy with dark stripes, scalp ridges, swept-back fin ears, violet eyes, heavy drooping barbels (moustache) |
`heads.gd` `HELMET` lists each library's dominant headgear colour (for the pod pilot's helmet, if wanted).

**How it works.** `heads_kit.gd` evaluates one parametric skin surface S(theta, y) (superellipse slices + bone and
soft-tissue features, a real mouth opening with rolled lips) under several expressions; the results are the blend
shapes of one mesh (NORMALIZED mode = absolute targets): `fear`, `anger`, `fear_anger` (the original's FIGUR?2..4;
calm = base), `jaw` and `pucker` (speech). Brows / beards / moustaches are hair shells sampled on S, so they follow
every expression; teeth / tongue / mouth cavity ride the skull or the jaw hinge. Eyes (procedural iris shader with
parallax, pupil dilates with fear) and eyelids (skin shells + lash cards) are rigid nodes rotated by `heads_rig.gd`.
`TalkingHead` keeps the original behaviour: bilinear (P, A) weights eased 3 units/s, nod/shake/tilt codes, blink every
rand(50)+20 frames (at 18 fps), mouth flap while an NPC line is shown (`DialogueUI` calls `speak()`), eye darts and a
tiny idle sway. Missing `.scn` -> the original blockout morph.

Fins and wings are smooth cambered sheets (`heads.gd _sheet()`: Catmull-Rom resampled root / outer curves,
tapered ends, two-tone faces, rounded edge), not flat slabs.
**Gear materials**: the shared `surface` materials (`paint`, `plastic`, `steel`, `rubber`, `cloth`; glass / glow as in
the world), duplicated with no grime / streaks / rust and light edge wear (`heads_build.gd materials()`).
*The "leopard" blotches (fixed 2026-09-29)*: with `surface` the gear showed large dark patches in the game's dialogue.
They were the backdrop showing through, not shading: the pixels were exactly the clear colour, they vanished with
`depth_test_disabled` or `depth_prepass_alpha`, changed from run to run and with the head's idle sway, and even a
debug shader that only wrote EMISSION had them. Bisecting the shader: `surface.gdshader`'s `vertex()` computed the
per-instance texture offset (`v_off`, a hash of `MODEL_MATRIX[3]` / the `seed_origin` instance uniform) as a
varying. That makes the depth-prepass and colour-pass variants compile the position maths differently (in the
prepass the varying is dead code), so their depths differ slightly and the colour pass fails the depth test in
per-triangle patches (z-fighting against itself), worst with the heads' x66 model scale and MSAA 4x. The offset
is now computed in `fragment()` (same for `formec_livery.gdshader`; `window` already did), so `vertex()` of those
shaders is position-only; world objects using them benefit too. Audit of the other shaders (2026-09-29): `ground`
(world position from `MODEL_MATRIX` in `vertex()`) and `head_eye` (object-space view direction from
`inverse(MODEL_MATRIX)`, at the heads' x66 scale) were at risk and now derive them in `fragment()`;
`formec_signal` / `hover_glow` compute their per-instance phase (`NODE_POSITION_WORLD`) in `fragment()`;
`creature` no longer passes the rig rotation / rig time as varyings (the rest-pose detail normal is carried onto the
posed `NORMAL` by the shortest rotation in `fragment()`, which differs from the rig rotation only by a twist about
the normal); `foliage` lost an unused varying. What remains in `vertex()` are copies of the vertex attributes
(`VERTEX`, `NORMAL`, `COLOR.a`, UVs) and the position maths itself (rig pose, wind sway). (The previous notes blamed metallic / the baked
textures: those only changed how visible the patches were. Separately, full `paint` edge wear turned whole thin
fins into dark metal reflecting the backdrop, hence the light wear.) In game: `screenshots/heads_dialogue_gear_t3.png`
/ `_t4.png`. Rule for new shaders: keep `vertex()` free of extra work that isn't needed for the position.
**Barbels** hang like whiskers (the path's outward reach saturates while gravity takes over, nearly even
thickness with a rounded tip, short ones lengthened, matte) instead of reading as tusks from the side;
FIGURB uses `barbel_style: "whisker"` (`heads.gd _whisker()`: table values used as given, roots on the muzzle
beside the nose instead of at the mouth corners, sweeping out sideways, slender, tapering to a fine tip with a
slight wave; `taper` / `wave` per barbel in `heads_kit.gd`), because the hanging pair beside the mouth still read as
fangs from straight on (`screenshots/heads_figurb_whiskers.png`, in game: `-- --world=1 --skip-intro --talk=299`); FIGURM's
(and FIGURL's) stripes meander on a broad warp (`head_skin` stripes: fbm at ~0.5 tile per head, one-pixel AA edge)
instead of fraying on the fine grain.
**Alien anatomy** (`heads.gd` `ALIEN` defaults + per-library `SPECS`, parameters documented in `heads_kit.gd` `DEFAULT`):
eye scale / spacing / slant / lid opening (`eye_s`, `eye_a`, `eye_tilt`, `lid_open`; sockets follow), flat noses
with carved nostril slits (`nose`, `alae`, `slits`), fleshy brow plates instead of hair brows (`brow_plate`,
`brow_knobs`; soft features, so they carry the fear/anger brow motion), bony ridges (`cheek_ridge`, `jaw_ridge`,
`forehead_ridges`, `crest`, `scalp_ridges`, `temple_pits`), skull shape (`brow_shelf`, `forehead_bulge`, `face_taper`), fewer human soft-tissue cues (`folds`), fin ears
(`ear_style`), painted pigment (`marks`), and **barbels** (fleshy tendrils rooted on the skin of every blend shape,
the lower ones swing with the jaw) where the originals had moustaches / beards. Per-head skin material (`skin_fx`):
`head_skin` scales (3D Voronoi in rest space + screen-space bump), spots, stripes, scatter colour, masked by UV2.y
(no pattern on lips / mouth / lid rims). Per-eye instance params (`eye_fx`): `head_eye` `sclera` (dark = no whites),
`iris_size`, `slit` / `slit_h` pupils (they still dilate with fear), `glow`. No hair shells or lashes are used
any more (`brow_hair` / `lashes` / `moustache` / `beard` still work for a human head).
Shaders: `head_skin` (wrap + scatter, rest-position pores, scales / spots / stripes), `head_eye`, `head_hair` (alpha-to-coverage strands;
the head viewport runs MSAA 4x). Cost: ~23-27k face tris (x5 blend shapes) + 1.5-13k gear tris per head, one head on
screen; build ~3-5 s per head.
Screenshots: `screenshots/heads_contact_sheet.png` (8 libs x calm/fear/anger/both), `heads_mouth_open.png`,
`heads_blink.png`, `heads_three_quarter.png`, `heads_djk_three_quarter.png` (FIGURD / J / K), `heads_dialogue_w1.png`
(FIGURK in game: `-- --world=1 --skip-intro --talk=22`), `heads_dialogue_w2_*.png`.

## Remade cockpit lighting
`games/ge/scripts/cockpit/remade_scene.gd`: a higher, softer key light (-55 deg, energy 1.0), ambient 0.45 and a less
mirror-like bright trim (metal 0.65, roughness 0.36), so the dashboard lip and the frame edges no longer catch a
hard white specular band. Screenshot: `art/screenshots/cockpit_remade_lighting_p1.png`.

## GROTTE hint mural (planet 4 start hall, object 228)
GROTTE.3D is used once (MONDE4 object 228, the slab facing the start). Its original drawing (EGA 1 stick-figure
robot at +X = the viewer's left, EGA 12/13/8 wedge head at −X on an EGA 8 neck, EGA 6 dashes between them, EGA 2
alarm marks) is the hint that a needle animal (head TETE03) kills the planet-4 badge guard. `models_decor.gd`
`mural` keeps the composition but draws the remake models: `_relief()` copies a built mesh (`art/meshes/robot.res`,
the Logimec ROBOT; `art/animals/tete03.res`, the animal rig's TETE03 head) into the slab's MeshKit as a bas-relief
(scaled, turned towards the other figure, flattened along Z to 13-20 %, faces turned into the slab dropped, its back
1 cm inside the slab face). Surfaces map onto shared world materials: painted / skin / chitin parts become
`grime_stucco` (pigment on stone, tints graded and faded 20 % towards the stone), steel `grime_steel`, lamps and the
creature glow `glow`, eyes `plastic`; the slab itself is `grime_stucco` (grime and streaks). Added: a flattened neck
down the original EGA 8 line, a TETE03 needle (grey shaft, red band, cream point) at the leading end of each
original dash (kept as faded pigment streaks), three needles stuck in the robot, the EGA 2 marks and the glowing
fungus spots. No new material or shader (so nothing new for the shader warm-up). The root meta
`mural_relief = ["ROBOT", "TETE03"]` is checked by `test_logic`. **Rebuild GROTTE after changing the ROBOT or the
TETE03 head** (`--models=GROTTE`; it reads their built meshes). The classic look draws the original drawing.
Screenshots: `screenshots/p4_hint_mural_start_{modern,remade,classic}.png`, `p4_hint_mural_close_{remade,classic}.png`.

## AGE rooms, ground and sky (AGE art pass, 2026-10-03)

Remake looks only; F2's classic look keeps the original pictures, ramps and flat palette models untouched.

**2D room backdrops and animation sheets** (`games/age/rooms/make_room_art.py`, numpy + Pillow, deterministic,
no external art; `python games/age/rooms/make_room_art.py [M6_00 ...] [--scale=6]`, ~1 min per room). Writes
`games/age/art/rooms/<level>.png` (320 x 6 by view_height x 6, the AgeRoom remade-art hook) for the 8 rooms with a
backdrop (M6_00 bar, M6_01 Tekno district, M6_02 palace, M6_03 interrogation, M6_04 church, M5_00 ship's view,
M2_01 ending, M9_00 epitaph) and `games/age/art/rooms/sheets/<SHEET>.png` (RGBA, 1920 x 1200) for every ANI sheet.
Composition, hotspots and animation alignment are exact by construction: source pixel (x, y) is the 6 x 6 block at
(6x, 6y), a sheet rect [l, r, t, b] the block rect at 6x. Steps:
1. *Cluster upscale*: the room's colours are grouped by k-means (24 clusters on colour + luminance, so a shape's
   shading ramp mostly stays one cluster); each output pixel takes the cluster whose bicubic-upsampled membership
   (blurred 0.7 source px, half mixed with the sharp one so 1-pixel details survive) is largest, and that
   cluster's own smoothed colour field (normalized convolution): smooth contours, ramps and dithers turned into
   gradients, nothing bleeding across shapes.
2. *Edge-aware smoothing* (domain-transform recursive filter) of the remaining banding, then *de-jagging*: a
   line-integral blur along the local edge direction (structure tensor, weighted by coherence; alpha too), which
   turns the pixel art's staircases into straight / curved edges, and an unsharp mask across them.
3. *Relief and wear*: lighting from a height field (smoothed luminance + fbm) with a per-room light direction;
   cavity grime, soot / water streaks running down, stain blotches, rust on the unsaturated (metal) parts, bright
   edge chips, scratches (light scuffs and dark grooves, mostly on metal), micro texture, dust towards the floor,
   a smoke / light-scatter haze tint in the darks, film grain; water ripples (M5_00); a dense fine star field and
   faint nebulae in the black of the space rooms (M2_01, M9_00). Per-room amounts in `ROOMS`.
4. *Sheets*: the same rect by rect (cut out alone, colour 0 transparent, anti-aliased alpha edge, colours bled out
   under it), with the noise fields sampled at the room position where the rect is drawn, so a sprite's grit
   matches the backdrop under it and does not crawl between frames.
Runtime (`games/age/rooms/age_room.gd`, `room_remake.gdshader`): the backdrop texture replaces the original
backdrop; each composition hands the visible pieces (draw order, up to 48, two sheets) to the shader as rects and it
samples the remade sheets at full resolution over the backdrop (half a texel inside each rect: no bleeding). No CPU
image work per animation step (`tests/age_art_perf.tscn -- --game=age --rooms`: composition 0.1..1.2 ms, the same as
without the remade sheets; a first version blitting a 1920-wide image per step cost 3..10 ms). Screenshots:
`screenshots/age_room_<level>_remade.png` (1920x1080, first hotspot focused), `age_room_<level>_before.png` (the
earlier Scale4x remake look).

**3D levels: ground, roads, sky, horizon, day / night** (`AgeEnvArt`, `games/age/scripts/art/age_env_art.gd`; hooks
in `AgeMain`: attached at the end of `build`, `set_classic` from `set_classic_look`, `update` from `_update_sky` and
on every clock step). Built on GE's pieces with per-level presets (`AgeEnvArt.LEVELS`, ids 101..106 registered in
`SkyArt.EXTRA` / `HorizonArt.EXTRA` and passed to `GroundDetail.build(..., preset, lanes)`; shared files changed only
additively: GE looks and behaves exactly as before):
- *Ground*: `games/age/shaders/age_ground.gdshader` = GE's `ground.gdshader` (keep the two in step) plus AGE roads,
  on the loader's Ground plane (enlarged to meet the horizon, no shadow casting) and GroundDetail's relief patch
  (the shimmer-free snapped patch, cracks, grime at object bases, stains, rocks, junk, alien grass per level).
  Looks: M1_00 Shade city: grey-green urban wasteland verges, weeds and junk, worn asphalt; M1_01 prison: grimy
  concrete slab floor; M2_00 fortress / M2_09: cracked maroon clay, dusty concrete slabs; M4_00 desert island:
  wind-rippled sand, dry tufts, rocks, dirt tracks; M4_01 robot complex: oily dark sand with rust-red mud, metal
  deck plates.
- *Roads*: the .3DW ground polygons (the outlines that carve the collision grid) baked by
  `games/age/scripts/art/bake_ground_roads.py` into `games/age/data/worlds/ground_roads_<LEVEL>.json` (0.5 m texels,
  0.5 on the polygon edge, 1 from 2 m inside, 0 from 1.5 m outside; the desert's polygons, which carve nothing, as
  3.2 m tracks along their outlines). AgeEnvArt hands it to GroundDetail as its lane field: roads are flat (no
  relief), free of scatter, carry skid marks; the shader paints worn asphalt (tar patches, ravelled stony wear,
  open and tar-sealed cracks, potholes holding water, polished tracks, faded edge paint), concrete slabs or rivetted
  deck plates (seams, chipped corners, replaced slabs, rust), or rutted dirt, with dirt spilled on the edges. GE's
  mover-lane soot, soil scuffs and chemical stains stay off the roads.
- *Sky*: GE's alien sky shader; its scattering colours (zenith / mid / horizon / haze / floor) follow the level's
  live VGA sky and ground ramps (AgePalette: JOUR / NUIT blended by the night weight), desaturated and dusted per
  level, so day, dusk, night and dawn keep the original's colour direction (planet 1: blue day, pink city glow at
  night; planet 2: rose day, dark red night; planet 4: deep blue day, teal night). Per level: clouds, cirrus, a
  ringed gas giant or a pale moon, small moons, dust strata, the far-range impostor. Clouds are lit warm by a low
  sun and lit from below by the horizon glow at night; stars fade in as the palette darkens.
- *Light*: one DirectionalLight3D is the sun by day (rises ~clock 350, highest at 90, sets ~205; warm and orange when
  low) and the moon by night (fades in 205..215 and out 335..345, cold and dim; the sky draws it as a small bright
  disc with a soft glow, so the gas giant shows a lit crescent); the ambient is a colour from the live sky ramps
  (dim and blue at night), exposure up and saturation down at night. Night looks like night: dark ground, lit
  windows on the horizon city, stars.
- *Horizon*: HorizonArt with per-level presets (Shade: city districts with lit windows, more of them at night;
  fortress / M2_09 and the robot complex: outposts, masts, dishes; desert: ruins), haze and sun direction updated
  with the clock.
- *Frame budget*: no radiance cubemap (the animated sky would re-render it every frame): ambient from a colour,
  reflections off, no SSAO, no glow, the light's shadows in 2 splits over 80 m. Cost at the level start
  (`tests/age_art_perf.tscn`, 1600x900, RX 6800 XT, 4 directions, best of 3, art vs the earlier remake look; tool
  windows are capped at 20 fps, so these are the viewport's measured render times and the GPU runs at low clocks,
  which inflates GPU times compared with GE's uncapped measurements): render CPU +0.20..+0.38 ms on every level;
  GPU +0.9 (M1_01) / +2.1 (M2_00) / +2.2 (M4_00) / +2.5 (M1_00, M2_09) / +2.7 ms (M4_01). By piece (`--parts`, M1_00):
  ground detail (GE's GroundDetail patch + scatter) the largest, then shadows, sky, fog; glow (dropped) was
  0.2..1.4 ms. CPU is within budget; the GPU numbers exceed the ~1 ms target in this capped measurement (GE's own
  ground detail measured +0.4..0.6 ms uncapped); levers if needed: GroundDetail density / patch size per level,
  the light's shadow distance, the sky's cloud octaves. Level build +140..440 ms. Warm-up: a tiny own-world viewport draws the sky, the ground
  patch and every scatter kind for 0.5 s at level start (not headless).
- Check: `tests/test_age_art_env.tscn -- --game=age` (in `run_tests.sh age`): remade backdrops / sheets at 6x, pieces
  to the shader and the logical mask, AgeEnvArt on all 6 levels, horizon without bodies beyond the play area,
  GroundDetail preset, roads in the lane field and the start on a road, sun / moon and sky by clock, F2 hands back
  the original environment. Perf A/B: `tests/age_art_perf.tscn -- --game=age [--levels=] [--clock=]`.
- Screenshots: `screenshots/age_ground_<level>_{day,night}.png`, `age_sky_<level>_{day,dusk,night,dawn}.png` for
  M1_00, M1_01, M2_00, M2_09, M4_00, M4_01.

## AGE rust-glow city (M1_00, user request 2026-10-08)
`AgeCityArt` (`games/age/scripts/art/age_city_art.gd`, attached by AgeEnvArt after its ground detail; `city.grade()`
at the end of `AgeEnvArt.update`, `city.refresh()` from `set_classic`) + `games/age/shaders/age_city.gdshader` (one
material for the whole city) + `city_*` uniforms in `age_ground.gdshader`. Setting bible:
`reference/rust_glow_setting.md`. Rules and toggle: README "AGE rust-glow city".
- *Placement:* a 2 m mask over the road grid + 110 m: blocked = AgeCollision's free cells (exact cell spans) + 2.5 m,
  object footprints (all drawn parts) + 3.5 m, event zones + 1 m, segment-repeater lines + 1.6 m. Lots on a 12 m grid
  (summed-area table), quarter lots in tight corners, 2 x 2 lots for towers > 22 m from a road, ~7 % hauler yards.
  Heights by distance to the nearest road (chamfer field): 8..24 m shopfront blocks along the roads, 14..46 m
  behind, 24..110 m towers deeper and beyond the map. Seeded (7101): the same city every load.
- *Near blocks:* tiered boxes in the warm palette (mustard, ochre, cream, sand, rust red, brick, soot, gunmetal),
  cornices, painted stripe bands, leaning slabs beyond the map; road faces with pipes, balconies with railings and
  planters, neon blade signs and boards (invented glyph strokes, red / orange / warm white, rare cyan screen,
  some flicker), canvas awnings with lantern bulbs, kerb clutter (crates, barrels, spools, planters) on a 1.6 m
  pavement strip; roofs with AC units, water tanks on legs, masts with beacons, rooftop gardens and palms, cranes.
  Cylinder towers with disc rings and crowns. Facade shader: window grid by floor (3.3 m), lit share by time
  (0.14 day .. 0.5 night; blinds / curtains / lamp falloff, warm-white tubes, rare cyan), shopfront shutters,
  panel seams, repainted patches, rust bleed and soot streaks, base grime, hazard stripes, invented stencil codes;
  windows average to a warm speckle with distance (no shimmer).
- *Above the streets:* 28 truss / enclosed sky-bridges between towers, ~110 cables / pipes / lantern strings
  between facades (>= 6 m, never over a footprint), the rust-red elevated rail loop (superellipse at 30..42 m, truss
  deck, pylons only on free ground) with a 5-car mustard train running at 13 m/s, ~650 steam columns (one
  MultiMesh, camera-facing scrolling noise).
- *Far:* ~65 megastructures at 1.1..1.75 R (cylinders with disc rings, stacked discs, tiered blocks, leaning slabs,
  sand stone-block giants with a canyon gap; antenna / crane crowns, neon toward the city, truss bridges), 64 hazy
  silhouettes at 2.2..4 R (towers, domes with cupolas, spires), 3 floating mustard spheres with window rows and
  cables, a ring-city with rim spires and a centre needle at 4.2 R, 700 m up. Haze in the material: fade to the
  haze colour (emitted: warm lit air by day, neon-lit fog by night), k 0.0013 / m, max 0.93.
- *Grade (per clock, over AgeEnvArt's day / night; clock unchanged):* golden sun colour, pale blue-grey zenith,
  amber horizon / haze / fog colour by day, deeper amber at dusk; by night a dark slate zenith, red-orange glow on
  the horizon and fog, warm ambient; per-channel colour-correction curve (warm-lifted blacks, amber mids); the
  ground's wet film on the roads (`age_ground.gdshader` city_wet / city_reflect / city_reflect_b / city_neon): by
  day puddles (sun specular); at dusk / night a damp dark film everywhere on the roads, slicker in the puddles, with
  a faint sheen of the lit fog and sparse long streaks of warm window light and red / orange neon toward the
  viewer, broken along their length and Fresnel-weighted (a fake reflection, no SSR / probes). 2026-10-11: the
  earlier night film (red emission over hard puddle blobs, thin hair streaks) read as blotchy red paint / lava.
- *Close-up (front row, 2026-10-11):* the road faces of the front-row blocks (lot < 14 m from a road, not the
  quarter lots) get real geometry within CLOSE_RANGE 130 m: instanced kits (`_make_kits`, one MultiMesh per kit and
  96 m chunk, white x the instance colour, seed from the instance position): window surrounds (jambs, hood with a
  drip, deep sill, mullion, transom) on every window the facade shader draws above the ground floor (same grid:
  the face's u from the box corner, cell 2.6 + fract(seed x 13) x 0.8 by 3.3 m), ~10-20 % with security bars, ~12 %
  with an AC unit on brackets with a drip pipe; ground floor roller-shutter housings, guide rails and shutters
  (shader kind 9: corrugated, flaking paint) down or half up over a dark opening with a step; balconies (slab,
  lip, posts, top / mid rails, brackets); fire escapes on ~40 % of faces >= 3 floors (grating landings, kind 10,
  rails, brackets, flights alternating, a drop ladder ending 2.3 m up; balconies and boards keep clear); pipe
  clamps; riveted repair plates (some over a window). In the chunk meshes: profiled cornices (corbel band, fascia,
  overhanging coping), floor ledges on half the faces, parapets with coping (some with a guard rail), sagging
  awnings (4 x 2 canvas quads drooping between two arms, scalloped valance, roller box, diagonal arms), blade-sign
  steel frames with arms and a stay wire, sign boards in a case standing off the wall, pipe hopper heads and shoes.
  Own RNG stream (7102): the layout (lots, heights, everything else) is the same as before. 5361 kit instances in
  327 MultiMeshes, +0.15 M vertices in the chunks.
- *Distant craft (2026-10-11, M1_00):* 9 red darting craft (stubby wings, engine glow, blinking wing lights;
  weave +-15..30 m and bank), 4 capsule airships (lit window decks via the facade kind, fins, gondola), 6 boxy
  haulers with four engine pods, 2 galleons (hull, lit superstructure, masts), 1 colossal dark carrier covered in
  window lights, 150 specks; each flies a chord of a 5.5 R circle at its altitude (140..950 m; >= 160 m whenever
  its line passes within 1.2 R + 60 m of the centre), wrapping; moved in the city shader's vertex() from
  INSTANCE_CUSTOM (s0, speed, path length, weave): no CPU cost, custom AABB, no shadows. Kind 11 = blinking beacon
  (also lit by day, brighter at night). Not level objects: no collision, not on the radar. The haze makes most of
  them pale specks; a few large vessels per view.
- *Cache (2026-10-11):* the built nodes (chunk meshes, kit MultiMeshes, far layers, steam) are saved as a
  PackedScene to `user://cache/age_city/<level>_<key>.scn` (~72 MB M1_00, 3 MB M3_00), key = sha256 of GEN_VERSION,
  the engine version, the level, mode, centre / radius, the road cells, object footprints and tops, zones, segment
  lines and this script's source; a hit instantiates it and reattaches the materials (MultiMesh instances from the
  nodes' "buf" meta: a headless run keeps no instance data); a miss builds, writes a temp file and renames it;
  4 keys kept per level (saved games can differ in object positions). Train and craft are rebuilt (cheap). Sky
  bridges now use a seeded shuffle (Array.shuffle used the global RNG: the city differed per run).
  `AgeCityArt.cache_enabled = false` forces a build. Load of M1_00 (shot tool, whole `host.build`): 4.63 s before
  (city 1168 ms) -> 3.0..3.5 s (city 106..128 ms) on a hit; a miss costs ~1.6 s (build + save).
- *Cost* (`tests/age_city_shot.tscn -- --perf`, 1600x900, RX 6800 XT, uncapped, vsync off, best of 3, city on vs
  off). 2026-10-11 (close-up kits, craft, new film; before -> after, same session): start 4 yaws GPU +0.04 / +0.20 /
  +0.01 / +0.13 -> +0.08 / +0.17 / +0.07 / +0.14 ms, CPU -0.00..+0.05 -> +0.03..+0.06 ms; road1 GPU +0.23 -> +0.14;
  close (pavement edge, looking up at the facades) GPU +0.14 -> +0.26, CPU +0.07 -> +0.06; aerial GPU +0.35 ->
  +0.28, CPU +0.11 -> +0.05 ms (within the +0.5 ms budget). 1.65 M vertices in 195 chunks (96 m; detail meshes cut
  at 260 m, close-up at 130 m) + 2 far meshes + 327 kit MultiMeshes. Earlier (2026-10-09): start GPU +0.07..+0.33,
  road +0.30, aerial +0.40 ms.
  Warm-up: the city and steam materials join AgeEnvArt's warm-up viewport, and AgeArtWarmup covers the city's
  nodes (`_collect_env`, MeshInstances and MultiMeshInstances). The city node lives under AgeEnvArt, not under the
  loader (the loader's children are the level's objects: a node there broke object lookups in the walkthrough test).
- Check: `tests/test_age_city.tscn -- --game=age` (also: kit instances' bounds clear of drivable cells below 6 m
  and of footprints, craft altitudes, cache miss -> save -> hit with the same city). Screenshots
  (`tests/age_city_shot.tscn -- --shots`): `screenshots/age_city_<view>_<clock>_{before,after}.png` (views start /
  road1 / road2 / bridge / aerial; day 90, dusk 185, night 270; before = toggle off), sheet
  `screenshots/age_city_sbs.png`. Second pass (`-- --shots --prefix=age_city2 --tag=before|after`, city on only;
  extra views close, sky, kit, craft_<kind>; `--views=a,b --clocks=90,270` to narrow):
  `screenshots/age_city2_<view>_<clock>_{before,after}.png`, sheet `screenshots/age_city2_sbs.png` (before | after,
  then, new: the kit view by day / night, a capsule airship, the sky with craft and specks).

## AGE street lamps (M1_00, user request 2026-10-11)
`games/age/scripts/art/age_street_lamps.gd` (attached by AgeEnvArt after the city; `grade()` from
AgeEnvArt.update, `refresh()` from set_classic) + `games/age/shaders/age_lamp.gdshader` (lens) /
`age_lamp_halo.gdshader` (halo) + `lamp_*` uniforms in `age_ground.gdshader` and `age_city.gdshader`. Rules and
decision: README "AGE rust-glow city" (shown only with the city on; F3 swaps live; F2 the original).
- *What:* every GROPOTO segment repeater (634 in M1_00) drawn as a lamp post on its spot; the repeater node
  stays, its g3 art's Detail hidden (meta `art_suppressed`, honoured by `age_g3_driver.gd`). Arm toward the road:
  the side with more of the ground's lane mask within 9 m (568 of 634 heads over the drawn road; line ends turn
  toward the road they meet). Seeded (7301): 17 dead, 25 failing (flicker: buzz, burst dropouts, off now and then;
  `lamp_state` in both shaders and the script), brightness 0.82..1.08.
- *Design (rust-glow, worn):* 8.1 m tapered octagonal pole in two sections with a collar, chipped concrete plinth,
  base plate and nuts, black / yellow hazard bands, rust bloom, bolted access hatch, cream stencil plate with
  invented digits, a poster scrap, soot ring; a conduit up the back with clamps into a junction box, a cable tied
  up to the top; curved arm 2.5 m over the road with a brace and a sagging cable loop. Variants: 0 mustard box
  lantern (hood, heat fins, gasketed amber lens), 1 rust-red with a short rear arm and a district board (invented
  glyph strokes) and bird spikes, 2 gunmetal with a round riveted cowl; ~1.2-1.4k tris; far lamp 46 tris.
  Meshes saved in `games/age/art/meshes/street_lamp_{0,1,2,low}.res` (rebuild: `tests/age_lamps_shot.tscn --
  --build` after raising `MESH_GEN`).
- *Light:* lens emission (sodium amber) and camera-facing additive halos (core, soft scatter, faint horizontal
  flare; grow with distance, faded by the fog and near the camera), on from dusk (palette night / low sun), off by
  day. The pools: a baked field (1.5 m texels, each steady lamp's falloff of a point 6.5 m up cut at 21 m,
  screen-blended with `Image.blend_rect`, ~11 ms) read by the ground (albedo x light, a little sheen on the wet
  film) and the city's lower facades (below ~10 m, not undersides above the heads); x 1.6 at night. 4 real
  OmniLights (no shadows) follow the lamps nearest the camera (flickering with them) for objects / creatures /
  the lamps; the ground and the city move to render layer 20 while the lamps are on so those lights skip them.
- *Drawing:* per 48 m chunk MultiMeshes: full lamp per variant (to 120 m), far lamp (120..950 m), far lamp as
  shadow caster only (to 120 m); halos per 64 m chunk. 76 chunks. Load ~40..65 ms (collect 12, meshes 6..30,
  chunks 8, field 11).
- *Night road readability (all remake looks):* `road_night_lift` in age_ground.gdshader (AgeEnvArt.update: 0.3
  x night): the paved roads keep a faint warm glow at night.
- *Cost* (`tests/age_lamps_shot.tscn -- --perf --reps=4`, 1600x900, RX 6800 XT, lamps vs trees, render CPU mean,
  GPU 5th percentile: other agents' renders made means jump +-1 ms): night start 4 yaws GPU +0.05..+0.06, road1
  +0.09, lamp +0.08, aerial -0.04 ms; day -0.04..+0.09 ms; CPU +0.0..+0.18 ms. Warm-up: AgeEnvArt's warm-up
  viewport (`warmup_nodes`) and AgeArtWarmup (`_collect_env`: the lamps node).
- Check: `tests/test_age_lamps.tscn -- --game=age`. Screenshots (`tests/age_lamps_shot.tscn -- --shots
  --tag=before|after --clocks=185,270`; before = the trees with the city on and no road lift):
  `screenshots/age_lamps_<view>_<dusk|night>_{before,after}.png` (views start, road1, road2, lamp, side, aerial),
  sheet `screenshots/age_lamps_sbs.png`.

## AGE art, group 3 (FUSION .. PIEUVRE2, 2026-10-03/04)
47 models, all with a remake scene in `games/age/art/<model>.tscn` (AGE's `art_dir`; GE's `art/` untouched; the
GE-named LAZFIX, LAZLEGER, GRENADE, MINE, MISSIL, OXYGENE, LOSANGE, FUSION get their own AGE builds).
- **Build:** `./godot_bg.sh --headless --path . --quit-after 6000 res://scripts/art/age/age_g3_build.tscn -- --game=age [--models=GARNIS,GORE]`
  (`age_g3_build.gd`: saver, meshes in `games/age/art/meshes/`). Builders: `models_age_g3_build.gd` (buildings and
  placed props), `models_age_g3_items.gd` (items / shot model), `models_age_g3_flora.gd` (sprite plants),
  `models_age_g3_beings.gd` (Beings / creatures); helpers `age_g3_kit.gd` (AGE CLT index -> muted colour, per planet
  ramp; weathering, rivets, slabs) and `age_g3_arch.gd` (`faces()`: every original polygon becomes a thick weathered
  slab in the original's exact shape / footprint, then dressed by kind: trims, base grime, streaks, patches, spray
  marks, roof grime; 2-point faces become struts). Shared kits only read (ArchKit / PropKit / MeshKit / materials).
- **Roots / looks:** polygon models: root = MeshInstance3D with the original AGE mesh (collision, F2's original in
  its VGA palette) + `age_g3_art.gd`; sprite models (Beings, creatures, plants, NBC*): root = a **SpriteBillboard**
  (`age_g3_sprite.gd`, slots filled from `art_model` at load, Frame made at load and never saved), so F2 keeps the
  original distance / animation frames and missile-flight hiding, and `Model3D.instantiate()` still gives a
  billboard; MERDOS (one-point model) = Node3D. Both scripts drive `age_g3_driver.gd`: the look switch (group
  "age_art", `set_classic_look`, called by `AgeMain.set_classic_look`; new roots read `SpriteBillboard.classic`),
  focal scaling of sprite art (built for focal 200, x 200 / 250 in M1_01), door-art morphs, creature animation.
- **Animation (Beings / creatures):** parts by role (rig, torso, head, arm, fore, leg, shin, glow, jaw, gun, hover,
  bell, tent, sleg, knee, chain, spin) posed per frame from AgeCombat's record (found via the host's `gameplay`):
  hp 0 = death (collapse kept; already dead at load = lying), hp dropping / a stun = hit, `rt_fire_delay != 0` = the
  10-tick wind-up (AgeCombat.anim_state's attack state), its end = the shot's recoil, measured root motion = move,
  else idle. Kinds: humanoid (GORE, GREMLIN, MARCHAND), biker (MOTO / MOTO2), jelly (MEDUSE / MEDUSE2), spider
  (PIEUVRE / PIEUVRE2), caged (MUTANTE). Beyond 90 m a third of the updates. `set_anim_state(name, t)` for previews.
- **Designs:** GARNIS garrison (V gallery with gun slits, door, barred windows, closed back the original leaves open,
  roof kit), GARRAGE vehicle shelter (corrugated roof, purlins, strip lights, A-frame I-beam legs, oily pad, barrels,
  tyre, crates; no furniture), GOD01 bronze idol (plinths, mask, arms with hands, offerings), MAIPAR hall (portal,
  canopy, banners, red enamel wings), MAGNET magnetic lift (lattice pylons, coils, floating electromagnet), MIRADOR
  sensor tripod, MEDIBL00 medical post (screen, crosses, hose, scanner head), PANADMI floor plate with indicator
  lamps, PASSVERT / PASSVE01 hinged road barrier (door-art: wings swing up, ridge rises on a ram, gables fold up),
  GRILLE01 / GRILLE02 barred gate (door-art: GRILLE02 is the OPEN gate, bars at the ends and rails at the top in
  the original, so the four bars slide apart into the end posts, the two rails rise into a lintel and a green LED
  lights; fix 2026-10-13, it was drawn as the closed bars plus an "energised field", user report "the 'access
  forbidden without pass' gates look closed even when open"; `age_gate_open_m1_{closed,half,open}_{before,after}`,
  `_original` = the original model at frame 0 / 31; check `tests/test_age_gates.tscn`), GUIDE floating beacon,
  LAZFIX laser emplacement, LOSANGE crystal in a turning gimbal, MONTAGNE subdivided sandstone (+0.02..0.2 m out, so
  the collision stays inside), items FUSION / LAZLEGER / GRENADE / MINE / LUNET / MASGAZ / OXYGENE / OXYFLY / MERDOS
  (gas projector, shown only where the object is the item, id >= 800; the id 621 / 733 markers stay invisible as in
  the original) / MISSIL (nose at +Z, the original's delta apex), plants GROPOT41/4D/4F agave, GROPOT4C/4E/GROPOTO4
  flame bush, GROPOTO coral tree (also the 788 road repeaters in M1_00), GROPOTO2 seed pod (431 in M2_00).
  NBC / NBC2 / NBC3: their sprite frames are fully transparent, so the remake draws nothing either (declared hidden,
  like GE's NULOS; the billboard root is kept). NULOS stays hidden (WorldLoader).
- **Loader fix (shared, `scripts/world_loader.gd`):** AGE item placeholders (NULOS objects with an `item_model`)
  were hidden by the NULOS rule, so no item was drawn in AGE's levels; only the plain null marker hides now.
- **Screenshots** (`art/screenshots/`, tool `tests/age_art_g3_shot.tscn -- --game=age --sandbox --spec=<json>
  [--before]`): `age_art_g3_<name>_{before,after}.png` (the real level, remake look; `--before` shows each group-3
  root's original = the level before this art), close-ups `age_art_g3_<name>_close_after.png`, F2 checks
  `age_art_g3_<name>_classic_after.png`, animation states `age_art_g3_<name>_anim_<state>_after.png`, contact sheet
  `age_art_g3_sheet.png`.
- **Cost** (`tests/age_art_g3_perf.tscn`, 1600x900, vsync off, RX 6800 XT, level starts, 4 headings, best of 3,
  before = the originals): frame / GPU M1_00 (724 roots, mostly the GROPOTO road plants) -0.66 / +0.29 ms, M1_01
  +0.06 / -0.01, M2_00 -0.63 / -0.12, M4_00 -0.27 / +0.27, M4_01 -0.03 / -0.03 (inside the +1 ms budget). Static
  sprite art stops its per-frame processing in the remake look (the old billboards ran every frame); the host's
  look switch wakes it for F2.

## AGE art, group 1 (4X4 .. CEL06, 2026-10-03/04)
41 models, all with remake art in `games/age/art/<name>.tscn` (meshes in `games/age/art/meshes/`; nothing written
to GE's `art/`). Builders `scripts/art/age/models_age_g1_build.gd` (buildings / structures), `models_age_g1_items.gd`
(badges, cell numbers, items), `models_age_g1_beings.gd` (the sprite-only models); helpers `age_g1_kit.gd`;
runner / saver `age_g1_build.gd` (+ `.tscn`), runtime scripts `age_g1_art.gd` (polygon roots) and
`age_g1_being.gd` (sprite roots); tools `age_g1_preview.tscn` (original | remake pairs, pose sheets) and
`age_g1_shot.tscn` (before / after / classic shots in the real levels, `--perf`).
```
./godot_bg.sh --headless --path . --quit-after 6000 res://scripts/art/age/age_g1_build.tscn -- --game=age [--models=BAR,CASINO]
./godot_bg.sh --path . --quit-after 400 res://scripts/art/age/age_g1_preview.tscn -- --game=age --sandbox --models=ALIEN --level=M2_00 [--mode=pair|art|orig] [--pose=sheet|idle|move|wind|hit|dead] [--cam=x,y,z --look=x,y,z] --screenshot=C:/x.png
./godot_bg.sh --path . --quit-after 20000 res://scripts/art/age/age_g1_shot.tscn -- --game=age --sandbox --level=M2_00 "--shots=BUNKER@141:20:2:20:2;BORNE@164" --mode=before,after,classic --out=C:/dir/prefix   (or --perf --rounds=4)
```
- **Contract.** Polygon models: root = the original AGE model (v5 palette mesh = collision hull, layers 0), child
  `Detail` (+ `Detail/Fine`: small parts, no shadow, short range) and lights marked `art_part`. `age_g1_art.gd`
  follows `SpriteBillboard.classic` (set by `AgeMain.set_classic_look`): in F2 the root is drawn (the host's flat
  palette material and its LOD child) and the art hidden, so F2 shows the original in its VGA palette; collision
  is untouched. Sprite models (no geometry in the original): the root **is a `SpriteBillboard`**
  (`age_g1_being.gd` extends it; the `art_model` setter fills the distance slots at instantiation), so F2 shows
  the original frames exactly as before and code / tests treating sprite models as billboards keep working; no
  mesh on the root = no collision, as the original. The 3D model is built for focal 200 and scaled by
  200 / focal (M1_01: 250), matching the billboard's world size.
- **Built on the original faces** (`AgeG1Kit.shell` / `_dress`: every polygon of the original drawn in place,
  oriented by an inside test, then articulated): same origin, axes, scale, footprint and proportions; colours are
  the level palette's (JOUR_<planet>) muted and pulled a little toward natural materials (the original's colour
  identity stays). Per face: lift joints / formwork tie holes, steel plate seams with bolt rows, plank joints or
  block courses (`panelize`), and weathering clipped to the face outline (dirt band from the ground, rust / water
  / soot runs from the top edge, blotches, cracks, scuffs, spray marks; `weather`). Shared materials only
  (`grime_*`, `hull`, `grimy`, `rust`, `soot`, `plastic`, `glow*`, `window`, `formec_emitter`...): nothing new for
  the shader warm-up. No furniture inside buildings.
- **Per model.** ADMINI: brutalist battered concrete, barred slit windows, steel-clad roof funnel with solar
  arrays, double door with lamp and keypad in the recess, notice boards and a bench in the (open) recess, cameras,
  downpipes, aerial mast + dish. BAR: rendered block (neon-framed door, barred windows, torn posters, crates, bins,
  bags), ribbed flare soffit with downlights, the band as a ring of pink / cyan neon (dead and flickering tubes),
  plated upper slopes with portholes and rust runs, roof cap with fans, dish, aerial. CASINO: U-shaped marquee:
  plated deck, fascias with chaser bulbs (some dead / flickering) and abstract neon glyphs (no text), mirrored
  inner fascias, soffit downlights, hanging cables, warm lights. BARRAGE: concrete checkpoint, steel portals with
  hazard jambs and lintel, raised red / white boom, floodlights (one flickering, one dead), keypad, camera, roof
  kit, sandbags, downpipe, tyre tracks and oil in the passage. BUNKER: formwork-concrete tower, firing slits with
  visors and soot, pocks, plated skirt, hatch + ladder, the four legs as concrete buttresses on steel shoes, roof
  with parapet, sandbags, searchlight, aerial. BLINDAG: welded armour plate, rivets, pocks, scorches, razor wire on
  the cap, culvert grating, sandbags. BETON00 / BETON01: precast concrete, steel angle trims / armoured nose,
  lifting eyes, rebar stubs, hazard band (BETON01 slides: skid marks). CASE01: island hut of sun-bleached planks,
  rusty corrugated hipped roof, porch posts, plank door, shuttered windows, lantern, barrels, crates, net, oars.
  CASE02: open-topped plank stall (rafters, torn tarp), corrugated awning, goods on the counter, fish on hooks,
  lantern. ANTENN: faded radome, panel-antenna wings, lattice pole, V struts with turnbuckles to an anchor block,
  guy wires, equipment box + solar panel, blinking beacon. 4X4: hover sled: tread-plated deck, tie-down rails,
  strapped crates, console + seat, four glowing lift fans under grilles, skids, nav lights, a downward spot light.
  BORNE: kiosk with steel canopy, V housing on a foot, red diamond screens on both open sides, keypads. BALANCE:
  hovering sentry probe: plated pyramid, sensor eye at the apex, glowing thruster grille in the red base, fins,
  whips. Badges (9): cards die-cut on the original's convex outline, rim in the outline colour, the emblem raised
  in enamel on both faces, embossed border, clip ring, serial digits and a chip on the back, chips and scratches.
  CEL01..06: blue enamelled bar numerals on rusty stand-off studs. ACCELER: three coil yokes on a glass beam tube
  with a glowing core, LEDs, cable. ANCRE: forged grapnel (thick crown webs, eye ring, curved arms with spade
  flukes, rope coil). BOMBE: red armoured petals round a core canister, timer display, wires, blinking antenna.
- **Sprite models (3D remakes, `models_age_g1_beings.gd`).** ALIEN (teal horned cyclops brute, ~12k tris), BONZE /
  BONZE2 (levitating monk, green / purple robe with tattered hem, ~13k), BOSSU / BOSSU2 (orange hunchback on a hover
  disc, cyan / beige disc, ~11.6k), BOUYON / BOUYON2 (furry five-eyed ball on tentacle legs, ~10k, 16 parts),
  BALISE (banded beacon post with a blinking red dome, ~2.2k), CACTUS (two spiny purple clumps, ~8k). Parts are
  separate MeshInstance3Ds named by role; `age_g1_being.gd` animates them from the gameplay: idle (breathing,
  looking, sway / hover bob), move (measured from the node's own motion: arms / legs / tentacles swing, lean),
  wind-up (`AgeCombat.anim_state` = the attack state with a running fire delay: arms raised, `Charge` glow grows),
  hit (`npc_hit` / `creature_hit`: recoil, eye stalks retract), death (hp 0: collapse, eyes / lamps go dark, kept).
  Pose sheets: `screenshots/age_art_g1_<name>_poses.png` (idle, move, wind-up, hit, dead).
- **Screenshots** (`screenshots/`): `age_art_g1_<name>_{before,after}.png` in the real levels (free walk, remake
  look; before = the original models as the game drew them), `age_art_g1_<name>_close.png` (original | remake),
  contact sheet `age_art_g1_sheet.png`.
- **Cost** (`age_g1_shot.tscn --perf --rounds=4`, the player's start view in 4 headings, before / after
  alternated; the windows of agent runs are capped at 20 fps, so the CPU frame time read 50 ms both ways and only
  the main viewport's GPU time is meaningful): GPU median before -> after M1_00 5.45 -> 5.77 ms, M2_00 4.15 -> 4.51,
  M4_00 4.48 -> 4.49, M1_01 3.17 -> 3.66 (+0.0..+0.5 ms, inside the +1 ms budget). Triangles: buildings 0.9k
  (BETON01) .. 19.5k (CASINO, its bulbs) + Fine, items 0.3..3.8k, beings 10..13k.

## AGE art, group 2 (CELULE .. FOURBE2, 2026-10-03/04)
47 models, all with a remake scene in `games/age/art/<model>.tscn` (AGE's `art_dir`; GE's `art/` untouched; the
GE-named DECO, DECOBASE and ETOURDIS get their own AGE builds from the AGE geometry).
- **Build:** `./godot_bg.sh --headless --path . --quit-after 6000 res://scripts/art/age/age_g2_build.tscn -- --game=age [--models=EGLISE,CRABE]`
  (`age_g2_build.gd`; saver `age_g2_save.gd`, meshes in `games/age/art/meshes/`, materials only loaded from the
  shared library + GE's creature materials `art/animals/materials/cr_*.tres`). Builders: `models_age_g2_struct.gd`
  (buildings / structures / street props: CELULE, CENTRE, CENTRIF, CLIPONT, CONSI, EGLISE, EXPRESS, DECO, DECOBASE,
  DISROU1 / DISVER1 / DISBLU1, DEPOT, DEPOBIS, DEPOTDIS, DERRIK, DERRIK2, COLONE, COIN, CUBE, CLIKFLIC, CLIPRIS),
  `models_age_g2_craft.gd` (CERBER, DELTA, FLYMEC01 / FLYMEC02, the items CONSIGNE and ETOURDIS),
  `models_age_g2_fx.gd` (EXPLOS01 / EXPLOS02, FOND01), `models_age_g2_beings.gd` (the 16 sprite models); helpers
  `age_g2_kit.gd` (level looks from the JOUR_1 / 2 / 4 ramps: M1 violet-grey plaster, M2 verdigris military, M4
  sandstone / rusted tan; per-face weathering in one call; slabs on the original's planes; dust drifts in the
  level's soil colour). Shared kits only read (MeshKit, PropKit, ArchKit drawing helpers; ArchKit's fine() /
  ground() savers write into GE's folder and are not used).
- **Contract:** every builder works from the original's vertices (quoted in the builder comments): same origin,
  axes, footprint and proportions; collision stays the original's (root mesh). Gritty: weathered material
  variants, grime from the ground, rain / soot / rust / oil streaks, scratches, cracks, spray marks, bolted
  patches, stencils, sand drifts. No furniture inside buildings (user rule): the cell CELULE and the kiosk CONSI
  are bare inside (lamps, wall wear, floor stains, litter only).
- **EXPRESS fixed (2026-10-08, user "the Express station model is buggy"):** the shell is now exactly the
  original's 12 faces (horseshoe ridge 6 units, open to -X; the pole is the original's line 9 -> 17), each turned
  to its own outward hint (`_express_face`). Before, every face was `tri_out` away from one point under the bay,
  which turned both arms' inner slopes and the bay-side corner ramps face-down (culled: holes seen from above and
  from inside the bay); an extra copy of each end's outer-slope triangle z-fought with the first; the end faces'
  weathering quads (3.75 x 0.375 m) floated beyond the low end triangles; the ridge coping (5 cm) hung over the
  slopes (now 13 cm deep, meeting both). Collision and F2 unchanged (the root is the original). Side-by-side
  `art/screenshots/age_express_sbs.png` (blockout | before | after: top, open side, corner, low), singles
  `age_express_{top,open,corner,low}_{before,after}.png`, F2 `age_express_classic.png`.
- **Roots / looks:** polygon models: root = MeshInstance3D with the original AGE mesh + `age_g2_art.gd`: F2 (the
  host flips `SpriteBillboard.classic` and puts the palette material on the root) draws the root in its VGA
  palette and hides the art; one "leader" node polls the flag and switches the whole group (`age_art_g2`), so the
  30 columns of M4_01 cost one compare a frame. `age_g2_anim.gd` (CERBER, FLYMEC01) adds moving parts by meta
  (`anim` spin / scan / bob / roll / flicker, `wind` = wind-up glow, `glow`), the record's death and the morph;
  `age_g2_explos.gd` (EXPLOS01 / 02) follows the scripted morph. Sprite models: root = a **SpriteBillboard**
  (`age_g2_sprite.gd`: slots filled from `art_model` at load, the Frame made at load and never saved), so F2 keeps
  the original distance / animation frames (`frame0`) and the missile flight's `hidden_all`; the 3D remake is
  `Detail` (part MeshInstance3Ds named by role), scaled 200 / focal (M1_01). `force_original(on)` on both roots
  shows the original in the remake look (comparisons, `tests/age_art_g2_perf.tscn`).
- **Sprite remakes (16):** the crabs CRABE / CRABE2 (ridged pitted carapace, barnacle nodules, scar, red mouth
  plate, eye stalks, two heavy claws with moving fingers, eight legs in two gait groups a side), CLOPORT (a
  rearing armoured woodlouse: plated segments with pale rims, red compound eyes, mandibles, whip antennae, fourteen
  legs in gait groups), CRAPAUD (a warty desert toad: eye turrets, toothed lip, hinged jaw with throat sac, stubby
  clawed legs), ESCARGO (a spiral horned shell over a slimy foot, eye stalks, feelers), FISH / FISH2 (spiny
  floating puffers: red eyes, fanged jaw, frilled fins, tail), FOURBE / FOURBE2 (crested gaunt aliens in ragged
  mantles on battered hover sleds with a green lift strip), DOUANIER / DOUANE2 (customs walker suits: chest
  console, visor dome with beacon, ochre pads, scanner and stun pistol arms), CHEFSOLD (a veteran in scuffed
  off-white plate with a red rank badge and a rifle), the plants CHARDON (thistle rosette, orange flower head)
  and CRISTAU (teal crystals in a cracked rock bed), COMREB (a seven-segment countdown box that shows the digit the
  level script sets: the actor's sprite frame, op 0x2B, frames 59..68 = 0..9, read from the host's
  `actors.sprite_frames`), DCA1 (a flak burst whose fire core and smoke grow through the script's frames 5..10).
- **Animation (Beings / creatures, remake look):** from AgeCombat's record of the object (found through the
  host's `gameplay`): idle (breathing, looking around, sway; a tremble while stunned), move (measured root
  motion: leg groups by phase / side, arm swing), wind-up (`AgeCombat.anim_state` = the attack state while
  `rt_fire_delay` runs: claws / arms raised, jaw open, the `Charge` glow), attack (the strike at the wind-up's
  end, 0.3 s), hit (hp dropping: 0.45 s recoil), death (hp 0: collapse, legs curled, kept). The Detail eases
  towards the object's heading (the gameplay turns 12 degrees a tick); walkers keep their feet on the ground
  while the object hovers (`ground_lock`); nothing animates beyond 120 m. Previews: `pose_override`.
- **Morphs:** EXPLOS01 -> EXPLOS02 (actor 603): torn glowing shards on the blended faces' centres, a fireball that
  flashes in the first half, a growing smoke cloud, a short light. FLYMEC01 -> FLYMEC02 (M2_09, actor 652): the
  small courier drone grows box-to-box into the hauler (`Big` child = FLYMEC02's art), swapped at half way.
- **Shots:** `tests/age_art_g2_shot.tscn` (spec `tests/age_art_g2_shots.json`; `--no-art` gives the "before"
  pictures: AGE's art folder ignored for the run). `screenshots/age_art_g2_<name>_{before,after}.png` (in the
  real levels, remake look, the level's object or a spawned copy), `_close_*` close-ups, anim states
  `age_art_g2_crabe_{move,wind,hit,dead}_after.png`, `age_art_g2_douane2_{move,wind,dead}_after.png`, morph
  frames `age_art_g2_explos01_{t30,t70}_after.png`; contact sheet `age_art_g2_sheet.png`.
- **Budgets:** buildings 1.2..5k triangles + Fine (EGLISE 5k + 3.3k), props 0.1..3.7k, sprite remakes 0.6..5.9k
  in 3..25 part surfaces (crabs 4.8k / 25), LODs and distance fades on the polygon art.
- **Cost** (`tests/age_art_g2_perf.tscn`: level start, four view directions, remake look, 1600x900; "before" =
  every group-2 root showing its original via `force_original`; main viewport render CPU / GPU, best of 3
  alternations; machine shared with other agents' runs): M1_00 (60 roots) CPU +0.10 / GPU +0.60 ms, M1_01 (9: the
  cells and their lamps) +0.04 / +0.52, M2_00 (104) +0.15 / -0.15, M2_09 (7) +0.12 / +0.09, M4_00 (58) +0.11 /
  +0.09, M4_01 (44: the columns, corner lights) +0.09 / +0.43: all within the +1 ms target.
- **Open / limits:** the AGE classic look of a morph draws `WorldObj.set_morph_frame`'s blend through the v3 mesh
  path (GE palette colours, not the level's VGA palette): not changed here (shared engine file). The flak / digit
  frames come from the actors' `sprite_frames` (no other consumer draws them yet).

## AGE art, group 4 (PIGEON .. YODA, 2026-10-03/04)
66 models, all with a remake scene in `games/age/art/<model>.tscn` (meshes `games/age/art/meshes/`; GE's `art/` is
never written: the GE-named PIGEON, PISTOFRO, PONT00, PONT01, TRACEUR, VOLANT get their own AGE builds).
```
./godot_bg.sh --headless --path . --quit-after 60000 res://scenes/age_art_g4_build.tscn -- --game=age [--models=SAPIN,VIADUC]
./godot_bg.sh --path . --quit-after 40000 res://tests/age_art_g4_preview.tscn -- --game=age --sandbox --models=TECHNO --level=M2_00 [--mode=pair|art|blockout] [--views=4|1 --yaw= --pitch= --zoom=] [--anim=move|attack|hit|death] [--classic] --out=C:/dir
./godot_bg.sh --path . --quit-after 400000 res://tests/age_art_g4_shot.tscn -- --game=age --sandbox --spec=<shots.json> --out=<dir> --suffix=after|before [--only=A,B]
./godot_bg.sh --headless --path . --quit-after 40000 res://tests/age_art_g4_check.tscn -- --game=age --sandbox      # 1073 checks
./godot_bg.sh --path . --quit-after 400000 res://tests/age_art_g4_perf.tscn -- --game=age --sandbox [--rounds=4] [--levels=M1_00]
```
- **Files:** runner `scripts/art/age/age_g4_build.gd` (+ `scenes/age_art_g4_build.tscn`); kit / saver
  `age_g4_kit.gd` (`pal` / `mpal`: the original's colour index in the level's day CLT, muted; `save_model`,
  `_save_sprite`, `fine`, `part_kit`, `slab`, `weather`, `skirt`, `rock`, `lamp`, `light`); builders
  `models_age_g4_props.gd` (items, markers, small scenery, sprite scenery), `models_age_g4_arch.gd` (structures,
  door-art rigs), `models_age_g4_craft.gd` (VEHIC01, VOLANT / VOLANT2, VAISSEAU), `models_age_g4_beings.gd`
  (Beings / creatures); runtime `age_g4_art.gd` (polygon roots) and `age_g4_sprite_prop.gd` (static sprite props).
  Shared kits only read (MeshKit, PropKit, ArchKit, Parts, materials; GE's `models_formec._emitter` and
  `models_props._volant_jets` are called, not changed). No new material or shader.
- **Roots / looks.** Polygon models: root = MeshInstance3D with the original AGE mesh (collision, F2's original in
  its VGA palette; layers 0 in the remake look) + `age_g4_art.gd`; `Detail` (+ `Detail/Fine`: small parts, no
  shadow, short range; lights with meta `remake_only`). The look switch is one call in the host:
  `AgeMain.set_classic_look` -> `get_tree().call_group("age_art", "set_classic_look", on)` (added by this group,
  also used by group 3); a root made later reads `SpriteBillboard.classic`. Sprite models: the root is the shared
  **SpriteBillboard** of the sprite remakes (`age_g1_being.gd`; `age_g4_sprite_prop.gd` extends it without the idle
  sway for QUARTZ, ROCHE, POTO2, POTO3), so F2 shows the original frames, missile-flight hiding and the billboard
  code keep working; parts named by role (Body, Head, Jaw, ArmL / ArmR, LegL / LegR, Stalk*, Tent*, Spin, Charge,
  Glow, Hover) play idle / move / wind-up / hit / death from AgeCombat (see group 1).
- **Polygon Beings** (ROBOT1, ROBOT2, TOUREL02: ids 38, 39, 43): `age_g4_art.gd` rig (`Detail/Rig`, parts with meta
  `role`: body, head, gun, glow, hover, arm_*, leg_*, spin, sway, jaw, tail): AgeCombat's record of the object (found
  through the host's `gameplay`) drives it: hp 0 = death (killed now: plays; dead at load: lying), hp dropping /
  a stun = hit, `rt_fire_delay != 0` = the 10-tick wind-up (AgeCombat.anim_state's attack state), its end = the
  shot's recoil, measured root motion = move, else idle. `set_anim_state(name, t)` for previews / shots.
- **Door-art rigs** (`set_morph(t, src, dst)` from `WorldObj.set_morph_frame`; parts with meta `morph` {move, rot,
  scale, span, ease}; `morph_pair` / `morph_rest` metas, the DST scene starts at t = 1): PORCEL01 -> PORCEL02 (the
  barred cell gate, backed by an opaque plate like the original's solid face, telescopes up into its lintel),
  PORTAIL1 -> PORTAIL2 (each leaf draws up into a spike over its outer post, x 0.46 / y 1.67 about the hinge = the
  original's own morph: tips 3.1 m up at x = +-50; no striped ground rail, the original has none; 2026-10-08), TUNNEL -> TUNNEL1 (two armoured leaves slide 1.19 m
  into the wall pockets). Collision stays the blended original per frame.
  Audit 2026-10-13 (every op-28 gate / door pair, the destination model's vertices against the rig's open pose):
  PORCEL02 (lower edge 2 m up), TUNNEL1 (leaves +-1.19 m), PORTAIL2 (2026-10-08 / 09) match; GRILLE01 -> 02 was
  wrong (group 3, fixed). DERRIK -> DERRIK2 moves no vertex; PASSVERT not audited (its own agent).
- **Designs** (original shape / footprint / proportions, colours from the original's indices, worn and dirty):
  PIGEON the gate's diamond call plate (bird glyph, green edge light, post); PISTOFRO cryo pistol (tank, frost
  prongs, coolant window); SPHERO spherogel launcher (blast shield, gel globe); RADIO field transceiver (loop
  antenna, dials, handset); RECHENER / RECHVIE energy / life cells (crystal caps in cages, bolt / cross plates);
  TELEPOR teleporter (four green arrow emitters on a hub); TNT / TNT2 floating octahedral mines, TNT3 ground mine
  (hazard band, sensor lenses, contact horns); TRACEUR tracer beacon (cowlings, telescopic aerial, dish);
  PROJECT a red bolt of light (glow core + additive halo); TRIBLAN / TRIBLU / TRIVER triangular signal lamps with
  a light each; REPERE holographic landing target; STAND02 timber market stall (patched canvas, awnings on poles,
  goods, lantern); TOURN01 mine boom (lattice mast and boom, counterweight, claw holding the TNT); TERMITE baked-clay
  termite tower; PYRAM01 stone beacon pylon, PYRAM02 the crystal hovering over it (+ light); SAPIN wind-blasted
  dry conifer; POIREAU bulb plant, POTO2 / POTO3 tripod beacons, QUARTZ smoky crystal cluster, ROCHE rock pile.
  PLAF the prison ceiling seen from below (waffle ribs, beams, caged strips: one flickering, one dead, duct, pipes,
  stains); PLATINT bunker landing plate; PONT00 a V-pier overpass you drive under (see "PONT00" below);
  PONT01 the bridge lift at each deck end (see "PONT01" below); PORTIC A-frame gantry with a hanging
  lantern; PRISON the cell block (battered board-marked concrete, barred slits, canopy, barred gate, floodlights,
  razor wire, cameras); RESERVE riveted tank on braced legs (ladder, catwalk, valve, gauge); TECHTOUR stepped
  communications tower (blast gate, window band, gallery, spire mast + beacon); TENTE patched canvas tent (poles,
  guy ropes, sandbags); TOUR lookout tower top (the original draws only the top: braced legs added under its
  deck), plank deck, roof, boarding ramp, searchlight; TUNNEL2 tunnel block (lined passage, lamps, cable trays);
  USINE works (brick / clad halls, window bands, roller door, lean-to, annex, chimney, pipes, junk); VIADUC an open
  steel ramp (see "VIADUC" below) with the trolley wire on cantilever masts. VEHIC01 the player's FORMEC in the Warhound language
  (gunmetal facets, applique plates, glacis plate, canopy band with two dark amber vision slits, side vision
  blocks, scanner bar, slit headlights, red running lights, twin-laser roof turret, exhaust grilles, tail lights,
  number plate, four skirted emitters with the amber plasma jets and a hover light); VOLANT / VOLANT2 delta
  interceptors (framed canopy, wing flaps, red tip fins with nav lights, engines with heat-stained nozzles, amber
  lift fans); VAISSEAU the transport ship (hex hull, pyramid roof with a bridge window band, three arms with
  engine bells and walkway lights, landing struts). Beings: PRETRE / PRETRE2 robed priest (orb with the red star,
  staff, hood collar, jewel), ROBERT floating orb droid (dish head, red band, pincers, turning ring), ROBOTBM /
  ROBOTBM2 big mech (skull head, sphere torso, ball-topped pylons, claw hands, thruster legs + jets), ROBY capsule
  robot on a hover sled, TECHNO / TECHNO2 / TECHNO3 technician in a hover chassis (goggled helmet, panel, jets),
  TEKNOTE cyborg kneeling on a hover board with a raised gun, TORTUE shelled crawler (horned plated shell, toothed
  jaw, tentacle legs), VERS sand worm out of a mound (ring mouth), YODA levitating monk (sparkles, aura in the
  wind-up). Mechanical Beings carry rivet rows, seams, scuffs and rust (`_rivets`).
- **PONT00, the overpass (redone 2026-10-04, user report "it should look more like a bridge rather than a wall,
  it can be crossed below"):** the original (12 vertices, id 716) is an inverted wedge: the deck 6.25 x 8.75 m at
  2.19 m, its long sloped faces straight down from the deck's z ends to a 1.25 m ground line along x at z 0
  (y = |z| / 2), the x ends a "wine glass" (1.25 m at the ground, 3.75 m at 0.62 m, 6.25 m at the deck). All five
  placements (M1_00 x3, M2_00, M4_00, each with a PONT01 at both deck ends) put the deck over the gap of a tag-10
  road (100 x 140 units, exactly the deck) and the ground line along the tag-3 road that crosses there: one road
  carried over the other, and the player (fixed height) drives under it. The first remake filled the wedge with
  concrete (read as a wall); the second (2026-10-04) was a V-pier overpass whose four legs, plinth and braces stood
  on the original's ground line, i.e. in the channel the player drives along, with no collision: driven through
  ("bridge not solid underneath", 2026-10-08). **Now one clear span** (2026-10-08): deck slab (asphalt, kerbs,
  railings, four lamp posts, scuppers, expansion joints, drip fascia), four I-girders along z with a flat bottom
  at 1.45 m (the FORMEC's capsule top is 1.24 m), cross-frames and two diaphragms, end transoms under the deck
  ends hung on bearing brackets + struts bolted to the deck-side columns of the PONT01 lift towers (x +-3.85, the
  lifts always 83..85 units from the deck centre, so the column face is at z +-4.67..4.79); under-deck caged
  sodium lamps (one flickering) + an OmniLight, clearance plates and hazard stripes, a drain pipe along the outer
  girder, rust runs, efflorescence, soot. Nothing of the art (Detail + Fine) is below 1.31 m. 8.4k tris.
  Collision: none, as in the original (id 716 >= 600 is never rasterised, 0600:1B1B; no script SOLID_ONs it): the
  body keeps only the crosshair's pick shape. The original's road grid leaves the deck's whole footprint free
  (but 1 point at a corner of M1_00 #107). `test_age_load` drives under every placement both ways along the
  channel at 13 offsets across the deck (z -4.2..4.2) and along the deck road (x 0, +-1.6) through the lifts at
  rest, wherever the grid allows the whole path, casts rays at 0.15 m / eye / 1.2 m along each path, and checks
  that no art vertex lies below 1.3 m. Screenshots `art/screenshots/age_pont00_open_*` (the channel both ways,
  day / dusk, oblique, under the deck, the bracket, M2_00, M4_00; sheet `age_pont00_open_sheet.png`); the older
  `age_pont00_*` show the V pier. Also fixed: girder-web scratches were drawn as one 5 m patch, so some 2.5 m
  scratches hung in the air under the girders; now short ones kept on the web.
  In play (scripts on) the channel under the deck is acid (since 2026-10-05 drawn as a sunken channel of glowing
  acid, README "AGE player zones and the acid channels"; the "tag-3 road" above is that channel) and the deck is
  reached by the PONT01 lifts (below), which the player zone test now starts; driving under it burns.
- **PONT01, the bridge lifts (redone 2026-10-04; user decision "an approach ramp / abutment carrying the upper
  road up to the deck, matching the original's shape and position"):** the original (9 vertices, id 605) is a
  flat quad on the ground (5 x 1.88 m, colour 7) whose z ends stop 1 unit short of the deck's end, plus two
  A-shaped line pairs at its x sides from the quad's corners up to (+-3.125, 1.56 m) at mid-length (the other 3
  vertices are unused). Ten placements, always in pairs at the two deck ends (+-84 units) of a PONT00, same
  matrix as the overpass, never alone: M1_00 #91 / #92, #105 / #106, #108 / #109, M2_00 #8 / #9, M4_00 #247 /
  #248. **It is a lift, not a ramp:** id 605 >= 600 is never solid (0600:1B1B), but its behaviour script (id 605:
  label 1 velocity y -1 then wait 33, = 35 units up = exactly the deck top; label 2 the same down; then
  clear_actor_5E and event 5 = ride off) is driven by the level scripts: entering the zone on one lift (M1_00
  zones 119 / 120, M2_00 100 / 101, M4_00 105 / 106) raises BOTH lifts of the bridge, ACTOR_ATTACH makes that
  one carry the player (eye 50 units = 15 above the deck), switches the bridge zone on and the acid contact
  zone under the deck off (M1_00 109 / 108, "CAREFUL ACID!": the tag-3 polygon the deck spans is an acid
  channel, blue in F2); the player drives over the deck at that height, and entering the zone on the other
  lift (var 1 now) brings both down with the player; leaving the bridge zone sideways = survival -200 and the
  player's fall (ACTOR_GOTO obj 1). A ramp would have contradicted this (it would ride up 2.19 m with the
  object), so the decided "abutment carrying the road up to the deck" is built as a **road-lift abutment**:
  the moving part (root, Detail, Detail/Fine) is the platform, a slab of the deck's road (asphalt between
  steel-edged kerbs, flush with the road at rest and with the deck top when up, hazard-striped lips, slot
  drains, lane paint, low 0.79 m side rails) with the original's A-lines as its two steel hoist frames (box legs,
  tie with a load plate, gussets, lifting eye + shackle, amber beacons, a guide outrigger whose roller shoes
  run in the tower); the static part stays on the ground while the root rides (new `age_g4_art.gd` lift mode:
  root meta `lift`, Detail parts with meta `lift_follow` f move f x the rise, `lift_cable` [length, k] = a
  cable anchored at its node, stretched to length + k x rise; the rise is the WorldObj's height above
  `init_pos`, `set_lift(r)` for previews): two concrete pier walls outside the road (|x| >= 3.63 m; the road
  grid at the lifts' road ends stops inside 3.56 m) with a two-column steel guide tower each (base plates,
  guide channels, X bracing, crosshead, an arm with the sheave over the lifting eye), counterweights in the
  towers (`lift_follow` -1: they sink as the platform rises), the hoist and counterweight cables, winch
  cabinets (vents, warning lamp, conduit), red / green signals facing both ways, floodlights under the arms
  (one flickering) + a light, two lamp posts in the deck's style, a ladder, downpipes to gullies, the pit frame
  and the oily pit floor seen when the platform is up; rust runs, water and efflorescence streaks, cracks,
  soot, hazard panels and graffiti on the walls, sand and debris at the outer feet. Symmetric in z (the deck
  lies on +z for one lift of a pair and -z for the other); lamp posts and ladders point-symmetric. 11.2k tris.
  F2 = the original (quad + lines) riding as before. **Driving through at ground level** (the free walk, and
  the remake as long as the player's zones are not raised, see TODO): nothing solid, the lanes (+-2.3 m) are
  clear, at eye height only the hoist frames' legs at |x| >= 2.6 m, the abutment entirely outside the road.
  Also fixed for it: `AgeActorSystem._integrate` now syncs an actor's moved object to its node (behaviour-
  script motion was computed but never drawn). `test_age_load`: every placement not solid with the lift art,
  driven through both ways along the deck's road (x 0, +-1.6) with no eye-height ray blocked, the road grid
  ends inside |x| 3.6 m at each lift's road end, no abutment triangle between 0.05 and 1.5 m inside |x| 3.6 m,
  no platform triangle at eye height inside |x| 2.6 m; M1_00 with scripts: zone 119 raises both lifts 35 units
  carrying the player (eye 50), art platform up 2.19 m, abutment on the ground, counterweights down, cables
  short; driven over the deck at that height; zone 120 brings both down with the player. Screenshots
  `art/screenshots/age_pont01_*`: the user's view (M1_00 (3050, 3200) heading 089) day / night / F2, overviews
  of the whole bridge day / night, lifts down and raised, the deck view from the raised lift, the approach
  along the road (day, F2), close-ups day / night, M2_00, M4_00; `age_art_g4_pont00_*` / `age_art_g4_pont01_*`
  regenerated with the new art. The shot tool takes `"raise": {"id": 605, "units": 35}` for the raised state.
- **VIADUC, the hump near the M1_00 start (redone 2026-10-11, user report with a screenshot at heading 093 from
  the start road: "fix the lift platform so it looks closer to the original model, it should not look like a
  mound"):** what the user saw is not a PONT01 lift but the VIADUC pair #100 / #101 (id 345, yaw 270 / 90, 70
  units apart: two ramps back to back = a hump) with the GUIDE beacon #139 floating over it (the "small
  triangle"). The original VIADUC is only its top surface: three flat pale quads (colours 14 / 13 / 11: a 5 m
  wide slope from the ground at x 2.19 up to 1.25 m at x 0.94, a steeper piece to 1.88 m at x -0.94, the 2.5 m
  flat top to x -2.19) and the overhead line; in F2 it reads as thin pale plates. The first art closed the space
  under the plates with dark concrete flanks down to the ground and dark asphalt on top: a dark solid mound with
  stair-like rails. **Now an open steel ramp:** thin pale steel deck plates whose top is exactly the original's
  quads (anti-slip bars across the slopes, a centre seam with bolts, scuffs, oil, grit, hazard lips at the
  ground toe and the top end), two edge stringers following the bends (bolt rows, rust runs), cross girders
  under the bends and nothing below them (the three trestle bents with X bracing and ties were removed: user
  decision 2026-10-13 "the VIADUC should have no struts at the bottom"; `age_viaduc_no_struts.png`), so the
  ground shows through underneath, a toe plate on the ground, a hazard-striped fascia with a
  stencil number at the top end, the low pipe rail along both edges, the trolley wire on its two masts as
  before. 4.0k tris. Collision unchanged (the original blockout). All placements share the scene (M1_00 x11,
  M2_00 x6, M3_00). `test_age_load` (M1_00, M2_00): no large z-facing face under the deck (the old flanks: ~24
  m2, now 0) and nothing on the flat top more than 3 cm above the original's 1.875 m. The PONT01 lifts were
  checked too (all ten placements, at rest and raised, day / dusk / night, `age_lift_platform_after_m*_lift*`,
  `_raised_*`) and left unchanged: their platform is already a flat road slab flush with the road at rest, now
  checked in `test_age_load` (upward faces over the road part at 0.012..0.017 m, nothing above 3 cm).
  Screenshots: `art/screenshots/age_lift_mound_before_*` (incl. `via_*` = the user's view and around it, F2
  `_classic`), `age_lift_platform_after_*`, side by side `age_lift_platform_sbs.png` (F2 | before | after); tool
  `tests/age_lift_shot.tscn` (`--views=via,user,...`, `--probe=x,z;...` heading-093 views, `--info`).
- **Triangles** (Detail + Fine): items 0.4..2.1k, structures 1.5k (PORTIC) .. 13.6k (TECHTOUR), USINE 10.9k, PRISON
  8.5k, craft 1.6k (VOLANT) .. 4.6k (VAISSEAU), Beings 2.5..5.6k (VERS 1.3k), polygon Beings 0.6..0.7k + rig.
- **Check** (`tests/age_art_g4_check.tscn`, 1073 checks, PASS): every group-4 object of M1_00, M1_01, M2_00, M4_00,
  M4_01, M2_09 (219) gets its art; F2 shows the originals (polygon roots drawn, billboard frames) and hides the art,
  and back; a Being turned to the player faces it with the art's -Z; the three door rigs follow frame 31 and return
  at frame 0; the polygon Beings' rig goes to attack on a wind-up and to death at hp 0.
- **Screenshots** (`art/screenshots/`): `age_art_g4_<name>_{before,after}.png` in the real levels (remake look;
  before = the same view with the group's art scenes switched off, i.e. the original models / billboards as the
  game drew them; items without a placement in a 3D level are spawned in M4_00's desert), close-ups
  `age_art_g4_<name>_close_{before,after}.png`, animation states `age_art_g4_<name>_anim_<move|attack|hit|death>_after.png`
  (PRETRE, ROBOTBM, TECHNO2, TORTUE, ROBOT1, YODA), contact sheet `age_art_g4_sheet.png` (original | remake).
- **Cost:** (`tests/age_art_g4_perf.tscn`, 1600x900, vsync off, RX 6800 XT, the level start view, group-4 art on / off (off = the originals as before) interleaved, 4 rounds, best median): frame / main-viewport GPU M1_00 +0.21 / +0.08 ms, M2_00 +0.90 / +0.60, M4_00 +0.95 / +0.76, M1_01 -0.04 / -0.11, M4_01 +0.10 / +0.01 (M1_01 / M4_01 from the first round of measurements, before the trims below). Inside the ~+1 ms budget after: no shadows on the small items and sprite scenery, visibility ranges 60..170 m for props / Beings, 170..600 m for structures (fog hides beyond), door / Being rig parts with ranges, SAPIN thinned (M2_00 / M4_00 were +1.5 / +1.3 ms before).
- **Shader warm-up:** done since 2026-10-04 by `AgeArtWarmup` (`games/age/scripts/art/age_art_warmup.gd`, README
  "AGE leftovers"): every art scene's looks, hidden animation / morph parts included, are drawn once at level load.

## AGE NPC model pass (2026-10-08)
The sprite Beings' 3D remakes compared with the frame F2 draws (each sprite's close frame,
`games/age/data/sprites/<M>/0_*.png`, 66 px = 1.73 m at focal 200; visible extent per model from `bbox.py`) and
rebuilt where the silhouette, proportions or livery were off. Same part names / roles, rigs, Charge glows, root
(SpriteBillboard), collision and classic look; only the builders changed.
- **CHEFSOLD** (`models_age_g2_beings.gd`): was a thin 1.75 m grey robot; now the frame's squat 1.31 m white
  spacesuit: barrel torso, open round helmet with the dark moustached face and cigar, red dot and aerial, red arm
  stripes, chest unit with two green lights, green belt light, gloved fists on the belt, bent knees, brown boots,
  the rifle slung upright on the right.
- **DOUANIER / DOUANE2**: was a narrow box robot with a small head; now the heavy walker of the frame (1.47 m,
  1.28 m feet spread): domed helmet sunk between the shoulders with a black T visor and green beacon, broad torso
  with the pale chest console (green LEDs, red / blue pips), ochre shoulder plates and waist ring, ribbed ochre knee
  rings, treaded feet, an ochre right glove with the stun pistol. Liveries lighter teal / lilac as the frames.
- **MARCHAND** (`models_age_g3_beings.gd`): was a thin brown robot with sideways arms; now the stocky orange
  trader: ribbed suit, round helmet with the blue mark and aerial, round breathing mouth, lilac ribbed braces and a
  yoke of hoses out to side canisters, red buckle, blue arm patch, blue knee pads, brown trousers and boots.
- **FOURBE / FOURBE2**: was a head over a black cloak cone; now the frame's big head with a crown of broad pale
  spines, huge red eyes, a dark grin with teeth, bony arms crossed below the face, crouched on a brown sled with
  an orange rim, green lift strip, red lights and pale claws on its front edge.
- **TECHNO / 2 / 3** (`models_age_g4_beings.gd`): was a small head floating over a box on a flat ring; now the
  frame's egg shell on a fat hover ring, pale chest plate with the small console and blue mark, big shoulder pods
  with struts down to the ring, the dark face sunk in a collar under a helmet with an ochre crest stripe, side
  fins and two big white-rimmed goggles; three jets.
- **PRETRE / PRETRE2**: robe wider (1.32 m hem, as the frame), whiter (PRETRE) / cream (PRETRE2), violet hood
  rim, wider sleeves with the hands in front of the robe, the orb moved to the frame's left hand.
- **TORTUE**: lower brown shell (was an iridescent grey dome) with a pale crown and crack lines, the face a wide
  orange plate with radiating ridges and the tall toothed mouth slot.
- **GORE**: squat as the frame: hood-like cone head widening into the shoulders, big slanted green eyes, violet
  armour bands over an orange ribbed chest, belt with the red buckle, thicker arms, crouched splayed legs.
- **Second round (2026-10-08):** MOTO / MOTO2 (`models_age_g3_beings.gd`): was a rider on a big ball; now the
  frame's wide, low bike seen nose-on: two round intake pods low at the sides, a ribbed chin grille, a deck with
  blue side panels, stubby ochre wings at shoulder height, the green orb lamp in the middle, the rider small
  behind it (crested helmet, dark visor). ROBOTBM / 2: the skull face plate (pale bone, dark sockets with green
  eyes, nose hole, teeth), round ear knobs, the red bow at the neck, bigger ribbed orange claw hands, thinner
  pylons. VERS: the frame's bristling column (widens upward, ~150 orange-brown bristles, wider head ring, darker
  body). PRETRE / 2: the staff hand comes to the middle of the chest and holds the top of a staff that stands on
  the ground (as on the frame). TORTUE: the crack lines now follow the shell (visible). Polygon robots compared
  with their F2 originals (`screenshots/age_npc_robot1_robot2_pair.png`, M2_00 palette: original | remake):
  ROBOT1 got the original's livery (off-white body, near-black base, the red striped sensor bar on blue posts
  with green barrel tips), ROBOT2 keeps its M2_00 teal saturated and got the red striped front roof face and the
  blue ridge bar; shapes / collision / rigs unchanged.
- **Audit fixes (2026-10-09):** the 14 models the NPC audit flagged (`screenshots/audit_npc/<M>_sbs.png`, sheet
  `audit_npc/sheet.png`) rebuilt to their close frames; pictures `audit_npc/<M>_after_sbs.png` (original | before |
  after, same scale; the polygon robots original .3D | before | after at yaw 0 / 35), sheet
  `audit_npc/sheet_after.png`. CRABE / CRABE2 (`models_age_g2_beings.gd`): 1.35 m across the legs (was 2.2), the
  shell high on the legs, both claws held up over the shell (the -X one higher, pincers turned inwards), saturated
  orange (the creature kits' grade lowered to 0.05 for it: `_pk(pivot, grit, grade)`), the pale brow band.
  CLOPORT: a compact 1.44 m golden / ochre isopod reared upright, dark brown joints, pale-ringed gold belly, the
  head with the red rim, pale eyes, short orange antennae, short legs. FISH / FISH2: a 0.73 x 0.58 m spiny ball
  sitting on the ground (no hover bob), short dark spines, a crest along the top, no fins (the Tent / Tail parts are
  now spine tufts). CRAPAUD: 1.44 m saturated orange toad, a flat face plate with the toothy mouth slot (two rows),
  a crown of knobs, small eyes in the cheek bulges, short black legs. ESCARGO: an upright tapering horn shell
  (streaked, thorny twigs, the tip hooked over), the dark face with the pale mark and orange limbs ending in black
  knobs at its base, a splayed foot. MEDUSE / MEDUSE2 (`models_age_g3_beings.gd`): a tall narrow (0.4 m) upright
  mantle narrowing to a stalk, dark tentacles with orange tips. GREMLIN: the big orange bulbous head under a
  pointed purple hood with pale horns down its sides, a short body with the orange belt, short bent legs.
  MUTANTE: slim and muscular, kneeling coiled against the bars with both arms raised to the chains. PRETRE / 2
  (`models_age_g4_beings.gd`): bigger head (r 0.19) with golden hair to the shoulders and a full beard, the hood's
  gold lining (staff hand / robe kept). TEKNOTE: a wide (1.65 m) crouched figure on a wide board, the +X leg
  folded out, the gun arm raised high, long hair, bulkier armoured limbs. ROBY: a segmented bronze robot with
  striped shoulder posts in a round pale gold hover bowl with the red cross. YODA: big pale ears swept back, a tan
  apron edged with blue straps over the shoulders. ROBOT1: the body box removed, the red striped sensor bar (teal
  cone caps) on bare blue posts over the low box (white top, black sides); TOUREL02: the housing coloured per face
  (bright red front, teal sides / back), blue side skids (the loader's 5..8-vertex fix changes only the F2
  original). Part names, roles, rigs, Charge / Glow parts, collision and facing unchanged.
  Tests: test_game, test_age_play, test_age_art_env, test_age_rules, test_age_load pass, age_art_g4_check 1073 / 0
  failures. `age_art_g4_perf` (4 rounds, group-4 art on / off, also counts the other agents' work in progress):
  M1_00 +0.83 / +0.41 ms frame / GPU, M2_00 +0.49 / -0.32, M4_00 +0.63 / +0.71, M1_01 +0.06 / +0.03, M4_01 +0.15 /
  -0.01 (within the budget; the builders' part / triangle sizes stay in the earlier 3..7k Being range).
- **Talking heads:** AGE has none to compare (`../reveng age/docs/dialogue_age.md` §3.3: conversations are a
  message strip only; the `1H*` / `1B*.CMP` sheets are the sprites' band images, not portraits), so the sprite
  frames are the only reference.
- Left as they were (close enough to their frames): ALIEN, BONZE / 2, BOSSU / 2, BOUYON / 2, the crabs, CLOPORT,
  CRAPAUD, ESCARGO, FISH / 2, GREMLIN, MEDUSE / 2, MUTANTE, PIEUVRE / 2, ROBERT, ROBY, TEKNOTE, YODA, TOUREL02.
- **Shots:** `screenshots/age_npc_<name>.png` (original F2 frame | remake before | remake after, front view at
  the same metres per pixel; CHEFSOLD has no "before" panel), contact sheet `screenshots/age_npc_sheet.png`.
  Tools `tools/age_npc_compare/` (work folder `NPC_WORK`, default `tools/age_npc_compare/work/`, which has a
  `.gdignore`): `refs.py <sprites dir> <work>` reference frames x4, `bbox.py <sprites dir> M,M` visible extent /
  width profile, `shot.sh <M> <tag>` front render through `age_g1_preview.tscn` (`SUN=` yaw), `compose.py`,
  `final.py <out dir> [M,M,..]` the per-model pictures + sheet, `splice.py` (replace one builder function).
- **Cost:** triangles CHEFSOLD 2.9k, DOUANIER 3.2k, MARCHAND 4.1k, FOURBE 4.9k, TECHNO 6.7k, PRETRE 4.0k, TORTUE
  5.1k, GORE 3.8k (all inside the earlier 10..13k Being budget). `tests/age_art_g4_perf.tscn` (group-4 art on /
  off, 1600x900): M2_00 frame / GPU +0.60 / +0.28 ms (4 rounds; before this pass +0.90 / +0.60), M1_00 +0.41 /
  +0.42 (2 rounds; was +0.21 / +0.08, within the noise of 2 rounds). Tests: test_game (art coverage),
  test_age_play (sprite animation, warm-up), test_age_art_env (warm-up keys), test_age_rules,
  age_art_g4_check (1073 checks) pass. After the second round (4 rounds): M2_00 +0.66 / -0.42 ms, M1_00 +0.20 /
  +0.02; MOTO 2.6k, ROBOTBM 7.0k, VERS 3.4k triangles.
- **Pass 3 (2026-10-11), groups 1 / 2** (`models_age_g1_beings.gd`, `models_age_g2_beings.gd`; the g3 / g4 Beings
  and the polygon robots are a separate pass): every Being / creature built there went through two or three
  compare -> adjust rounds against its close frame (front and 3/4 view at the frame's metres size, plus the
  in-engine pose strip original | idle, move, wind-up, hit, death). Pictures `screenshots/npc_pass3/<M>_rounds.png`
  (original | before | round 1 | round 2 [| round 3], rows front / 3/4 / poses), sheet `npc_pass3/sheet_g12.png`
  (original | before | after). Tools: `tools/age_npc_compare/views.tscn` (one Godot run renders many models: front,
  3/4 and the pose strip; `-- --models=A,B --out=DIR --tag=T [--views=front,q34,poses]`), `rounds_g12.py` (the
  per-model rounds picture `<sprites> <work> <out> <M> tag:label,..[ poses_tag]`, and `--sheet <sprites> <work> <out>
  <before_tag> <after_tag> M,M,..` the contact sheet; `NPC_PPM` = output pixels per metre; group 3 / 4: `rounds_g34.py`). Changes:
  - CRABE / 2: shell raised high on thin hanging legs (0.62..1.19 m, as the frame), the -X claw arched over the
    shell, the +X claw held low in front under the face (was both raised), big pale eyes at the shell's outer
    front corners, pale mouthparts in a dark face, carapace grooves, serrated rim, barnacles, leg bristles, dark
    joint bands, black tips; deeper orange-brown.
  - CLOPORT: chestnut carapace with tan rims (was gold), the red rim round the head running down the body sides,
    eyes ringed red with lids, pear-shaped body widening to the shoulders, thin tan legs splayed sideways with
    dark joints and curled tips, curled antennae, a forked tail on the ground.
  - CRAPAUD: the frame's tall oval eye sockets on the cheeks (orange, black slit; were hex lamps), no brow bar,
    ragged yellowed teeth top and bottom, a wide lower lip flaring out to the sides, brown cracks over the face,
    bigger knobs at the crown's corners, more saturated orange.
  - ESCARGO: an upright gnarled stump shell (was a leaning horn) with a cream +X side, dark streaks, a pale hooked
    spur at the top, long thin twigs to both sides; the face sunk in a dark arched niche under an orange rim,
    orange arms straight out ending in black knobs; a foot of root-like lobes. Matte shell (`cr_skin`).
  - FISH / 2: an upright lump with the red eyes in bulges at the top corners, a tall central crest spine, the big
    dark mouth in the middle with pale teeth, thin sharp spines down the sides (new `_spine` helper: a real point;
    the horn-based `_spike` keeps a 2 cm blunt tip), scale rows, rust flecks.
  - FOURBE / 2: the mask face framed by a mane of broad pale spines (crown on top, down both sides), huge red eyes
    in dark rims, a nose ridge, a wide dark grin with ragged teeth and the red tongue tip, bony arms with the
    forearms crossed under the face; the sled with rolled brown side bolsters curving up, the brown drop shield in
    the middle of the front, the green strip, red lights.
  - DOUANIER / DOUANE2: rounded armour instead of boxes (the grime-paint patches gone: clean `paint` with
    hand-placed chips `_scuffs`, seams, rivets), the domed helmet with the black T visor and a glint, the black
    waist crescent with its ochre rim under the console (was a hazard stripe), round ochre pauldrons, rounded feet
    with black toe treads, ribbed knee rings.
  - CHEFSOLD: a padded white suit shaded teal (was patchy grey), quilting seams, a round hood with the black visor
    band and the red brow dot, the red shoulder patch, orange cuffs and gloves on the hips, the teal chest unit,
    the big green buckle light, dark teal knee pads, wide laced boots, a teal-white rifle with red bands.
  - ALIEN: the chest, belly and legs near black (deep teal) under the pale face plate as the frame, the horns
    long and nearly straight sideways, bigger white toe claws.
  - BONZE / 2: a high cowl round the back and sides of the head with a pale rim (the frame's white edges beside
    the face; the pointed ears removed), a mantle sloping from the collar to the knees (the frame's pyramid), the
    knees lower at the sides.
  - BOSSU / 2: the disc in the frame's livery: pale teal (BOSSU) / cream (BOSSU2) rim in `plastic` (the worn
    `hull` read grey), a dark band round its edge carrying seven green lights.
  - BOUYON / 2: the body lobed like a pine cone (nine lobes, rows of overlapping scales, dark grooves; was a fur
    ball), tapering towards the bottom, thinner darker lips, the tentacles hanging down the sides from high on the
    body, thin and wavy (were splayed like legs).
  Part names, roles, rigs, Charge / Glow parts, ground lock, idle styles and facing unchanged (no collision: sprite
  roots). Note: the generic wind-up turns CRABE's raised claw forward over the face (rig unchanged). Triangles:
  ALIEN 12.1k (=), BONZE 13.3k (13.0), BOSSU 11.7k (11.6), BOUYON 11.7k (10.3), CRABE 8.8k (5.1), CLOPORT 11.4k
  (8.2), CRAPAUD 6.6k (5.5), ESCARGO 4.3k (3.7), FISH 4.1k (5.4), FOURBE 6.6k (5.2), DOUANIER 5.5k (3.2), CHEFSOLD
  5.0k (2.9): all inside the 10..13k Being budget except BONZE (+2 %). Frame cost, art on / off at the level
  starts: `tests/age_art_g2_perf.tscn` (all group-2 roots) M1_00 +0.10 / +0.09 ms render CPU / GPU, M2_00 +0.03 /
  +0.04, M4_00 +0.26 / -0.45; `age_g1_shot.tscn --perf` (all group-1 art, 4 rounds) M2_00 +0.76 / +0.17 ms frame /
  GPU. Tests: test_game, test_age_play, test_age_art_env, test_age_rules, test_age_load pass; age_art_g4_check
  1073 / 0 failures.
- **Pass 3 (2026-10-11), groups 3 / 4 + polygon robots** (`models_age_g3_beings.gd`, `models_age_g4_beings.gd`,
  CERBER in `models_age_g2_craft.gd`): every model there went through two to four compare -> adjust rounds: the
  sprite Beings against their close frame (front / 35 / 90 degrees at the frame's metres size), the polygon
  robots against their original .3D in the F2 look (0 / 35 / 90 degrees, M2_00 / M4_01 palettes), plus the
  in-engine pose strip (original | idle, move, wind-up, hit, death). Pictures `screenshots/npc_pass3/<M>_rounds.png`
  (original | before | round 1 | round 2 [| round 3 | 4]: front for the sprites, 35 degrees for the robots), sheet
  `npc_pass3/sheet_g34.png`. Tools (`tools/age_npc_compare/`): `multi_shot.tscn` (one Godot run renders many
  models alone at the origin from a fixed fov-20 camera: `-- --game=age --sandbox --models=A,B --out=DIR --tag=T
  [--views=0,35,90] [--orig=1] [--strip=1] [--span=m] [--level=L]`, prints the triangles), `p3.sh <tag> <M,M>
  [level] [span]` (build g3 / g4 / g2 builders headless, render, compose), `compose3.py` (one row of panels at one
  px-per-metre scale), `rounds_g34.py <out dir>` (the rounds pictures + sheet). Changes (part names, roles, rigs,
  Charge / Glow parts, facing, collision unchanged; new detail helpers `warts`, `plate`, `scars` in g3, `_lk`
  (lifted part kit) and `_dome_r` in g4):
  - GORE: squat bulky orange-brown trunk, violet slotted plates down both sides of the ribbed orange chest, layered
    violet shoulder pads, ridged cone head with a knobbed crest, cheek spikes, slanted green eyes with pupils and
    glints, a fanged mouth slot, two pairs of thick banded arms out to the frame's edges, short heavy legs on wide
    feet with violet toe bands; warts, scars, rivets, a hip pouch.
  - GREMLIN: the head carved like a mask (brow arches, nose ridge, cheek plates, mouth with lilac studs), widest at
    the top; dark faceted hood with seams, rivets and green lamps at its rim ends; lilac shoulder balls, ringed
    horns down to them; thinner arms with dark claws and orange tips; the orange belt under the chin.
  - MARCHAND: brown suit (was all orange) with the orange ribbed chest panel, lilac braces, a straight ribbed yoke
    to flat caps (1.42 m), the violet pack with red lamps and the aerial, a big helmet with brim over a dark face
    with the breathing ring, the red buckle in a lilac frame, orange gloved fists, big blue knee pads, a hip tool.
  - MEDUSE / 2: a smaller dark mottled mantle narrowing to a stalk, veins and a pale glint, a frilled collar, thin
    black beaded tentacles spreading sideways then down with orange tips (was a big lilac bell).
  - MOTO / 2: pale faceted front fairing, small black intakes with a hub between, tall blue side panels, broad
    orange wedge wings with brown undersides, the green lamp over a brown bar, the grille down to the ground, a big
    rider helmet with goggles and the orange crest almost hidden behind the fairing; hoses, rivets.
  - MUTANTE: a narrow dark cage with teal trim (posts at +-0.31 m), the arms thrown over the top bar and hanging
    outside the posts, heavy coiled legs out past the -X post, a chain down the +X post, pale-teal crystal shards
    bursting out at the top corners and the sides; warts, scars, rust.
  - PIEUVRE / 2: a round mantle with two big brown-orange eyes (pupils, glints) on its sides, pale bristles with red
    beads radiating from the crown, the beak stripe with its red bead, thin black legs out and curling down to
    hooked tips with orange joint spots.
  - PRETRE / 2: a five-sided cowl framing the head (violet rim, gold lining, the red jewel and studs on top), a
    smaller face in a golden mane with a dark beard, brown epaulettes, lilac stoles with blue key trims and stitch
    lines, green breast lights; the black staff from the ground to the chin with gold rings and chain, gripped low;
    the orb on the left hand under its red ornament, a gold collar under the orb.
  - ROBERT: a smaller glossy violet egg (0.43 m) with the bright sheen, orange flank studs, a wide flat dark saucer
    hat with the red visor slot, pale collar and red pegs, an orange knob with a green light; orange ball shoulders,
    thin arms to three-fingered claws, the tail bulb with feelers; a slim equator ring.
  - ROBOTBM / 2: round body and head of the frame's size, ear rings, pale skull plate with a 6-tooth grille, red
    antenna studs; double-column side pylons under balls (red stud / aerial), struts head -> balls, brown cables
    looping down, big ribbed claw hands under the pylons, flared thruster boots right under the body.
  - ROBY: wider segmented torso and chest, shoulder plates with pale worn edges, chest vents, cables, a bigger
    head with the red visor, an orange mouth light, rivets.
  - TECHNO / 2 / 3: the whole Being lifted 0.16 m (the frame floats higher), a wider ring with a pale rim, black
    slots and dark claw feet at its sides, a bigger chest plate, bigger head (x1.22), pale struts on the pods.
  - TEKNOTE: slim (was bulky): thin limbs, slim cuirass, the +X thigh level to a high knee, the -X shin swept back to
    a curled toe on the board's end, the pistol at chest height pointing up / out, the -X arm akimbo, longer
    antenna bar, the hair down the -X side, a 1.4 m board with rivets; arm rings, plate trims.
  - TORTUE: a high cracked brown dome (to 1.58 m) with crack rings and scale lumps, thin dark horn spikes, the
    orange face patch following the dome (blobs, veins into the cracks, pores) round the tall toothed mouth, a
    thick layered orange fringe under the dome over a dark belly, six thin knobbly legs.
  - VERS: brighter orange hide, a dense coat of ~380 short orange / dark / pale bristles, mottles, a column widening
    to a wider head ring, a smaller mound.
  - YODA: wrapped crossed legs in worn brown cloth (folds, patch, bare feet), heavier arms down to the knees, the
    blue disc as a ring on the tan apron (stitched edge), the pale stole spread flat behind the shoulders (was
    ears), small pointed ears, a double chin, dark dust and pale sparks round him.
  - ROBOT1: the original's wedge (black front / back, dark teal sides sloping in to the narrow bottom; the tracks
    removed: skid rails and hover pads), teal triangular end fairings on the sensor bar, rivets, worn rim.
  - ROBOT2: the gun is the original's slim blue bar along the ridge (clamps, dark muzzle), sensor slits narrowed
    to the stripe face, rivets along skirt and roof edges.
  - TOUREL02: rivets down the housing edges and round its base, a seam band.
  - CERBER: the original's M4_01 livery (tan body, cream faceted side bulges replacing the grey pods, cream / tan
    head slopes, brown top) and the red striped visor face sloping from the head down to the waist.
  Triangles (before -> after): GORE 4.0k -> 6.9k, GREMLIN 2.6 -> 4.2, MARCHAND 4.1 -> 6.0, MEDUSE 1.5 -> 3.2, MOTO
  2.7 -> 5.0, MUTANTE 3.2 -> 4.1, PIEUVRE 2.1 -> 3.4, PRETRE 4.7 -> 5.7, ROBERT 4.3 -> 4.3, ROBOTBM 7.0 -> 8.3, ROBY
  2.6 -> 3.5, TECHNO 6.7 -> 7.2, TEKNOTE 5.8 -> 6.9, TORTUE 5.2 -> 7.6, VERS 3.4 -> 6.4, YODA 4.3 -> 5.0, ROBOT1
  0.8 -> 1.5, ROBOT2 0.5 -> 3.2, TOUREL02 0.7 -> 2.7, CERBER 2.1 -> 2.2 (all inside the 10..13k Being budget).
  `age_art_g4_perf` (4 rounds, art on / off, includes the other agents' work): M1_00 +0.67 / +0.39 ms frame / GPU,
  M1_01 +0.05 / 0.00, M2_00 +0.50 / +0.20, M4_00 +0.34 / +0.35, M4_01 +0.20 / -0.01 (as before the pass). Tests:
  test_game, test_age_play, test_age_art_env, test_age_rules, test_age_load pass; age_art_g4_check 1073 / 0.

## Model audit fixes (2026-10-08)
An audit (renderer reading every vertex; `art/screenshots/audit_models/`) found the AGE v5 loader cut 5..8-vertex
faces (README "AGE v5 n-gons") and some liveries washed out. Fixed (side by sides after each fix:
`art/screenshots/audit_models/<MODEL>_after_sbs.png`, left the F2 original | remake pair, right the remake):
- **CENTRIF**: the roof is the original's full octagon ceiling at 1.56 m (one-sided, colour 8): a lattice frame
  open from above over a dark down-facing soffit (closed from inside); the winch hook at eye height and the 2.6 m
  bar on the hub are gone (nothing in the 0.6..1.4 m band inside).
- **COIN**: rebuilt on the full red octagon (6.25 x 5 m): housing ring, a red glowing underside, guard grid.
- **DEPOBIS / DEPOTDIS**: the A-frame plates painted pure green / pure blue (the colour tells them apart), worn.
- **PORCEL01**: an opaque steel plate behind the bars (the original face is solid).
- **PORTAIL2**: see the door-art rigs above.
- **GROPOTO2**: an angular white / teal kite-shaped bud of flat facets, large red diamonds with dark cores over the
  shoulder, two long antennae. Sprite flora / props pushed to the sprites' colours: GROPOT41 / 4D / 4F golden
  yellow / orange leaves, GROPOTO lilac-purple branches with orange / yellow leaves, POTO2 teal + white, POTO3
  lilac + orange dome, ROCHE saturated orange.
- **VOLANT / VOLANT2 / FLYMEC01 / FLYMEC02**: the original liveries kept under the wear: VOLANT's blue nose facet
  (colour 3), orange flanks / top / wings (4..7); FLYMEC's blue dorsal (3), orange rear and ramp (4..7). Shapes kept.
