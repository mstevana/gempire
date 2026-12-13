class_name ShaderWarmup
extends Node
## Shader / pipeline warm-up at planet load (main.gd `_ready` -> `ShaderWarmup.run(self)`).
##
## Godot 4.7 (Forward+) compiles a material's shader the first time something using it is drawn (from the
## disk cache user://shader_cache when possible) and builds the render pipelines in the background (ubershader
## fallback), so things that first appear mid-game can hitch or stay blank for a frame or two. This node puts
## one instance of every look that is likely to show up later into two tiny hidden SubViewports, renders them
## for a few frames and frees them again, while the briefing text / arrival bands cover the view:
##   - world viewport (shares the planet's World3D, environment and sun, same MSAA/AA as the main view),
##     parked far below the map: enemy projectile models (CombatSystem.MODELS), the planet's animal variants,
##     egg and steak, the FORMEC01 weapon turrets (every family; one with FX outline + tint), the props' worn
##     materials, dispenser signs and flying craft (`_add_prop_looks`),
##     one copy of each distinct art look with the FX outline overlay + FX tint, and one with
##     `transparency` (dissolve, alpha pass), the flat FX colour material on a blockout, a danger-cordon band
##     (DangerCordon, alpha blended: its transparent-pass pipeline), the hazard looks (HazardFX: lightning,
##     gas / heat / cold haze particles, heat shimmer), the ground detail (GroundDetail: relief patch and
##     every rock / junk / grass scatter kind), a playing explosion (ExplosionFX; its pool is built
##     here too), the weapon shot looks (ShotFX.warm_instance; its pool too), and the 2D cockpit shaders (classic pixel
##     scaling, remade screen/glass) on tiny rects in its canvas;
##   - portrait viewport, built by DialogueUI.setup_head_viewport (own world, 4x MSAA, key light with shadows,
##     sky reflections): one TalkingHead per head library used by the planet's NPCs, plus the remade cockpit's
##     looks (library surface / glow shaders, glossy screen, stencil Label3D).
##   - the alien sky (SkyArt: own viewport drawing the planet's realistic Environment) and the horizon terrain
##     material (HorizonArt), so a start in the classic look does not leave them uncompiled.
## Head and model scenes load on a worker thread (on the main thread when headless, see `_threaded`) and stay
## referenced (`_keep`) so the first conversation / shot does not read them from disk. Work is spread over
## frames; everything is freed after the last batch (or MAX_TIME).

const FRAMES := 4          # frames each batch stays rendered
const MAX_TIME := 6.0      # safety net: give up (free everything) after this many seconds
const PARK := Vector3(0, -3000, 0)
const MAX_ART := 48        # distinct art looks copied with FX
const MAX_ANIMALS := 8
const AnimalArt := preload("res://scripts/art/animal_art.gd")
const FormecPod := preload("res://scripts/art/formec_pod.gd")
const Materials := preload("res://scripts/art/materials.gd")
const SkyArt := preload("res://scripts/art/sky_art.gd")  # sky / horizon pass
const HorizonArt := preload("res://scripts/art/horizon_art.gd")  # sky / horizon pass
const _OUTLINE := preload("res://shaders/fx_outline.gdshader")
const _CANVAS_SHADERS := ["res://shaders/cockpit_pixel.gdshader", "res://shaders/cockpit_screen.gdshader",
	"res://shaders/cockpit_glass.gdshader"]

## Scenes (heads, projectiles, egg, steak) of the current planet, kept loaded until the next planet's warm-up.
static var _keep: Array = []
## Last run's timings (ms), for logs/tests: {setup, total, scenes}.
static var last_stats := {}
## Headless (tests, --headless checks) runs Godot's dummy renderer, whose resource storages (mesh, material,
## texture RID owners) are not thread-safe: a scene loading on a worker thread creates meshes / materials while
## the main thread builds its own (the remade cockpit set, pixel-font textures, ...), and the two allocations
## race ("Attempting to initialize the wrong RID", "RID allocations ... leaked at exit"). There the scenes load
## on the main thread instead (nothing is drawn headless anyway). The real renderers' storages are thread-safe.
static var _threaded := DisplayServer.get_name() != "headless"

var _host: Node
var _prev: Array = []
var _world_vp: SubViewport
var _head_vp: SubViewport
var _pending := {}         # scene path -> {head: DialogueDB head dict} or {slot: grid slot}, loading on a worker thread
var _frames := 0
var _t0 := 0
var _setup_ms := 0.0
var _stage := 0


## Starts the warm-up under `host` (main.gd). Cheap to call; the work runs over the next frames.
static func run(host: Node) -> ShaderWarmup:
	if "--no-warmup" in OS.get_cmdline_user_args():  # debug / A-B timing
		return null
	var w := ShaderWarmup.new()
	w.name = "ShaderWarmup"
	w._host = host
	host.add_child(w)
	return w


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the briefing / dialogue may pause the tree
	_t0 = Time.get_ticks_usec()
	_prev = _keep  # still referenced while this run reloads them (same planet again / shared heads)
	_keep = []
	_start_head_loads()
	# the remade cockpit's 3D set: build it now instead of on the first F2 / Options switch
	var hud = _host.get("hud")
	if hud and hud.cockpit and hud.cockpit.remade:
		hud.cockpit.remade.prebuild()
	_world_vp = _viewport(false)
	var main_vp := get_viewport()
	_world_vp.use_debanding = main_vp.use_debanding
	Display.register_aa(_world_vp)   # the main view's anti-aliasing (the pipelines depend on the sample count)
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.far = 60.0
	cam.position = PARK + Vector3(0, 0, 12)
	_world_vp.add_child(cam)
	cam.current = true
	_head_vp = _viewport(true)
	_head_vp.transparent_bg = false
	Display.register_aa(_head_vp, Display.AA_ROLE_DETAIL)   # as the talking head's own view
	DialogueUI.setup_head_viewport(_head_vp)
	_setup_ms = (Time.get_ticks_usec() - _t0) / 1000.0


func _viewport(own_world: bool) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(96, 96)
	vp.own_world_3d = own_world
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.audio_listener_enable_3d = false
	add_child(vp)
	return vp


func _process(_delta: float) -> void:
	var t := Time.get_ticks_usec()
	if (t - _t0) / 1_000_000.0 > MAX_TIME:
		_finish()
		return
	# one batch per frame, then let them render
	match _stage:
		0: _add_combat_and_animals()
		1: _add_fx_looks()
		2: _add_cockpit_looks()
	if _stage < 3:
		_stage += 1
		_setup_ms += (Time.get_ticks_usec() - t) / 1000.0
		return
	_poll_loads()
	_frames += 1
	if _pending.is_empty() and _frames >= FRAMES:
		_finish()


func _finish() -> void:
	if is_queued_for_deletion():
		return
	last_stats = {"setup": _setup_ms, "total": (Time.get_ticks_usec() - _t0) / 1000.0, "scenes": _keep.size()}
	print_verbose("ShaderWarmup: %s" % last_stats)
	_prev = []
	queue_free()


## A threaded load must be collected (load_threaded_get) or its loader token leaks until exit: loads still
## running when the warm-up ends (MAX_TIME) or is freed with the scene (load / new game) are collected here.
func _exit_tree() -> void:
	for path: String in _pending:
		if not _pending[path].has("scene"):
			ResourceLoader.load_threaded_get(path)
	_pending.clear()


func _place(n: Node3D, i: int) -> void:
	# a loose grid in front of the parked camera; the viewport is tiny, so only being drawn matters
	n.position = PARK + Vector3((i % 8 - 3.5) * 1.2, (i / 8 % 6 - 2.5) * 1.2, -float(i / 48) * 0.5)
	_world_vp.add_child(n)


# ------------------------------------------------------------------ batches

func _add_combat_and_animals() -> void:
	var i := 0
	var models := {}
	for dtype in CombatSystem.MODELS:
		models[CombatSystem.MODELS[dtype]] = true
	models[CombatSystem.TURRET_MODEL] = true
	models["OEUF.3D"] = true
	models["STEAK.3D"] = true
	for model: String in models:
		# art replacement scenes load on a worker thread (see _poll_loads); blockouts are built right away
		var path := Game.def.art_scene(model)
		if not (ResourceLoader.exists(path) and _request(path, {"slot": 32 + i})):
			_place(Model3D.instantiate(model), 32 + i)
		i += 1
	i = 0
	var variants: Array = GameState.world_data.get("animal_variants_e", [])
	var combos := {}
	for v in variants:
		var key := AnimalArt.combo_key(v.get("models", []))
		if combos.has(key) or combos.size() >= MAX_ANIMALS:
			continue
		combos[key] = true
		var a: Node3D = AnimalArt.build(v)
		_place(a, i)
		i += 1
		if combos.size() == 1:  # a tinted, dissolving animal too (FX on a dying / cycling animal)
			var b: Node3D = AnimalArt.build(v)
			_place(b, i)
			i += 1
			FxTint.apply(b, Palette.color(4), true)
			var d := b.get_node_or_null("Detail") as GeometryInstance3D
			if d:
				d.transparency = 0.5


## Every distinct art look of the planet (Detail mesh surfaces' shaders + vertex format), twice: with the FX
## outline overlay and tint, and dissolving (transparency -> alpha pass). Plus the blockout FX materials.
func _add_fx_looks() -> void:
	var loader = _host.get("loader")
	if loader == null:
		return
	# mine / grenade explosions (ExplosionFX): build the pool now and render one playing copy (fireball, flame
	# puffs, smoke, sparks, debris, shockwave, flash light, scorch decal), so the first blast compiles nothing
	ExplosionPool.of(_host)
	_place(ExplosionFX.warm_instance(), 190)
	# weapon shot looks (ShotFX: glow / smoke / streak / strand / flame / haze layers, the laser beam, scorch and
	# splat decals, a light): build the pool now and render one of everything, so the first shot compiles nothing
	ShotFX.of(_host)
	_place(ShotFX.warm_instance(), 191)
	var looks := {}
	var blockout: MeshInstance3D = null
	for wo in loader.objects:
		if wo.visual == null:
			continue
		if not wo.visual.has_meta("art_replacement"):
			if blockout == null and wo.visual is MeshInstance3D and (wo.visual as MeshInstance3D).mesh:
				blockout = wo.visual
			continue
		var d := wo.visual.get_node_or_null("Detail") as MeshInstance3D
		if d == null or d.mesh == null:
			continue
		var key := _look_key(d)
		if not looks.has(key) and looks.size() < MAX_ART:
			looks[key] = d
	var i := 64
	for key in looks:
		var src: MeshInstance3D = looks[key]
		var a := _copy(src)
		FxTint.outline_node(a, Palette.color(12), true, _OUTLINE)  # foliage gets its swaying shell pass
		_place(a, i)
		FxTint.set_tree(a, Palette.color(12), true)
		var b := _copy(src)
		b.transparency = 0.5
		_place(b, i + 1)
		i += 2
	if blockout:
		var flat := StandardMaterial3D.new()  # main.gd apply_fx colour on a plain blockout
		flat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var c := _copy(blockout)
		c.material_override = flat
		_place(c, i)
		var e := _copy(blockout)
		var om := ShaderMaterial.new()
		om.shader = _OUTLINE
		e.material_overlay = om
		e.transparency = 0.5
		_place(e, i + 1)
	# danger cordon band (shaders/danger_cordon.gdshader, alpha blended -> transparent pipeline): its zone may
	# start out of view. Same shared material as the real bands, so the same pipeline variant.
	var band := MeshInstance3D.new()
	band.mesh = DangerCordon.band_mesh({"x1": -8, "z1": -8, "x2": 8, "z2": 8}, true, 0.0)
	band.material_override = DangerCordon.material()
	band.rotation.x = PI * 0.5  # face the parked camera
	_place(band, i + 2)
	# hazard looks (HazardFX): lightning (additive) and the haze / shimmer particles (alpha, screen texture),
	# same shared materials as the real ones; the hazards may start out of view
	var bolts := MeshInstance3D.new()
	bolts.mesh = HazardFX.electric_mesh(0.5, 0.8, 0.0, 1.0)
	bolts.material_override = HazardFX.material("electric")
	bolts.rotation.x = PI * 0.5
	_place(bolts, i + 3)
	var j := i + 4
	for kind in ["gas", "heat", "cold"]:
		var holder := Node3D.new()
		for p in HazardFX.haze(kind, 0.5, 1.0, 2.0):  # with the vent layers (their own materials)
			holder.add_child(p)
		_place(holder, j)
		j += 1
	# ground detail (GroundDetail): relief patch material and every scatter kind (rocks / junk / grass, as
	# MultiMeshes); chunks stream in as the player walks, so a kind may first appear mid-game
	var gd := (loader as Node).get_node_or_null("GroundDetail") as GroundDetail if loader is Node else null
	if gd:
		var gi := 200
		for n in gd.warmup_nodes():
			_place(n, gi)
			gi += 1
	_add_formec_turrets(j)
	_add_prop_looks(j + FormecPod.TURRETS.size() + 2)


## FORMEC01 weapon turrets (formec_pod.gd TURRETS, one shared mesh per weapon family): every family, so a
## turret swap (the player's weapon, an NPC first seen) draws at once, plus one with the FX outline + tint
## (the turret takes its pod's FX). The meshes stay referenced (_keep).
func _add_formec_turrets(j: int) -> void:
	var first: MeshInstance3D = null
	for key: String in FormecPod.TURRETS:
		var path := FormecPod.turret_path(key)
		if not ResourceLoader.exists(path):
			continue
		var mesh: Mesh = load(path)
		_keep.append(mesh)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		_place(mi, j)
		j += 1
		if first == null:
			first = mi
	if first:
		var a := _copy(first)
		FxTint.outline_node(a, Palette.color(12), true, _OUTLINE)
		_place(a, j)
		FxTint.set_tree(a, Palette.color(12), true)


## Props / vehicles detail pass (2026-10-03): their worn materials (models_props.gd, models_items.gd: "hull",
## "grimy", "soot", the grimy amber glass, the scuffed screens, the blinking lights) on one plain quad each, in the
## MeshKit vertex format, plus the dispensers' oxygen / recharge sign meshes (one of the two is hidden on every
## dispenser) and the flying craft (VOLANT, usually high above the player at load; its additive lift jets
## volant_jets.res = "volant_lift"): their first sight does not
## depend on the FX-look cap (MAX_ART) or on what was in view at load. One shared mesh, freed with the warm-up.
## Leftover detail pass (2026-10-03): the generators' hum ("glow_hum", a part shown only while the field is on) and the
## egg's "slime" (the egg is laid mid-game) are in the list too.
const PROP_KEYS := ["hull", "grimy", "soot", "grimy_glass", "screen_worn", "screen_worn_amber", "screen_o2",
	"screen_charge", "screen_radar", "glow_blink", "glow_hum", "slime", "glow_flicker"]
const PROP_MESHES := ["res://art/meshes/distribu_o2.res", "res://art/meshes/distribu_charge.res", "res://art/meshes/volant.res",
	"res://art/meshes/volant_jets.res"]


func _add_prop_looks(j: int) -> void:
	var mesh := ArrayMesh.new()
	for key: String in PROP_KEYS:
		var m := Materials.get_mat(key)
		if m == null:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in [Vector3(-0.4, -0.4, 0), Vector3(0.4, -0.4, 0), Vector3(0.4, 0.4, 0), Vector3(-0.4, 0.4, 0)]:
			st.set_color(Color(0.5, 0.5, 0.5, 0.5))
			st.set_normal(Vector3.BACK)
			st.set_uv(Vector2(v.x + 0.5, 0.5 - v.y))
			st.add_vertex(v)
		for i in [0, 2, 1, 0, 3, 2]:
			st.add_index(i)
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	_place(mi, j)
	for path: String in PROP_MESHES:
		j += 1
		if ResourceLoader.exists(path):
			var pm := MeshInstance3D.new()
			pm.mesh = load(path)
			_keep.append(pm.mesh)
			_place(pm, j)


func _look_key(mi: MeshInstance3D) -> String:
	var parts := [str(mi.material_override.get_rid()) if mi.material_override else ""]
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s)
		var sh := ""
		if m is ShaderMaterial and (m as ShaderMaterial).shader:
			sh = (m as ShaderMaterial).shader.resource_path
		elif m:
			sh = m.get_class() + str(m.get_rid()) if m is StandardMaterial3D else m.get_class()
		parts.append("%s/%d" % [sh, mi.mesh.surface_get_format(s) if mi.mesh is ArrayMesh else 0])
	return "|".join(parts)


func _copy(src: MeshInstance3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = src.mesh
	mi.material_override = src.material_override
	for s in src.get_surface_override_material_count():
		mi.set_surface_override_material(s, src.get_surface_override_material(s))
	return mi


## Remade cockpit looks in the portrait viewport (own world, 4x MSAA like the cockpit's SubViewport): the
## library surface / glow shaders of remade_scene.gd (vertex colours), its glossy screen StandardMaterial3D and a
## shaded stencil Label3D; and the 2D cockpit shaders. (The set itself is prebuilt and rendered for its first
## frames during the warm-up too, RemadeCockpit.prebuild.)
func _add_cockpit_looks() -> void:
	# sky / horizon pass (2026-10-03): the alien sky (own viewport with the realistic Environment) and the horizon
	# terrain material, compiled even when the planet starts in the classic look (sky_art.gd, horizon_art.gd)
	SkyArt.add_warmup(self, _host, get_viewport())
	HorizonArt.add_warmup(_host, _place, 250)
	var mats: Array[Material] = [Materials.get_mat("paint_panel"), Materials.get_mat("glow")]
	var screen := StandardMaterial3D.new()
	screen.metallic_specular = 1.0
	mats.append(screen)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.WHITE)
	st.set_uv(Vector2.ZERO)
	st.set_normal(Vector3.BACK)
	for v in [Vector3(-1, -1, 0), Vector3(0, 1, 0), Vector3(1, -1, 0)]:
		st.add_vertex(v)
	var tri := st.commit()
	for k in mats.size():
		var mi := MeshInstance3D.new()
		mi.mesh = tri
		mi.material_override = mats[k]
		mi.position = Vector3(k * 3.0 - 3.0, -8, 0)
		_head_vp.add_child(mi)
	var label := Label3D.new()
	label.text = "AIR"
	label.shaded = true
	label.double_sided = false
	label.position = Vector3(6, -8, 0)
	_head_vp.add_child(label)
	for k in _CANVAS_SHADERS.size():
		var r := ColorRect.new()
		r.size = Vector2(8, 8)
		r.position = Vector2(k * 10, 0)
		var sm := ShaderMaterial.new()
		sm.shader = load(_CANVAS_SHADERS[k])
		r.material = sm
		_world_vp.add_child(r)


# ------------------------------------------------------------------ talking heads

func _start_head_loads() -> void:
	var db = _host.get("dialogue_db")
	if db == null:
		return
	var seen := {}
	for npc in GameState.npc_table:
		var head: Dictionary = db.head_for(int(npc.get("npc_type", 0)))
		var lib: String = String(head.get("library", "FIGUR.STL")).get_basename().to_lower()
		var path := TalkingHead.ART_DIR + lib + ".scn"
		if seen.has(path) or not ResourceLoader.exists(path):
			continue
		seen[path] = true
		_request(path, {"head": head})


## Starts loading the scene at `path` for `job` (on a worker thread unless headless, see _threaded).
func _request(path: String, job: Dictionary) -> bool:
	if not _threaded:
		job["scene"] = load(path)
	elif ResourceLoader.load_threaded_request(path, "PackedScene") != OK:
		return false
	_pending[path] = job
	return true


## Scenes that finished loading: talking heads go into the portrait viewport, models into the world one.
## Both stay referenced (_keep) so their first real use does not read them from disk again.
func _poll_loads() -> void:
	for path: String in _pending.keys():
		var job: Dictionary = _pending[path]
		var scene: PackedScene
		if job.has("scene"):  # loaded on the main thread (headless)
			scene = job.scene as PackedScene
		else:
			var st := ResourceLoader.load_threaded_get_status(path)
			if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				continue
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				scene = ResourceLoader.load_threaded_get(path) as PackedScene
		_pending.erase(path)
		if scene == null:
			continue
		_keep.append(scene)
		if job.has("head"):
			var th := TalkingHead.new()
			_head_vp.add_child(th)
			th.set_head(job.head)  # load() hits the cache: the scene is referenced by _keep
		else:
			_place(scene.instantiate(), job.slot)
		_frames = 0  # render each new arrival for FRAMES frames
