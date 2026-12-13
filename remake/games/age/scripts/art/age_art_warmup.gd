class_name AgeArtWarmup
extends Node
## Shader / pipeline warm-up of an AGE 3D level's art (GE's technique, scripts/shader_warmup.gd): at level load
## one copy of every distinct look is drawn for a few frames in a tiny SubViewport that shares the level's
## World3D (same environment, sun, fog, shadows) and the main view's MSAA / AA settings, parked far below the
## map, then freed. Godot 4.7 compiles a shader / builds a pipeline the first time something using it is drawn,
## so without this a model, an animation part or a door part that first comes into view (or crosses its
## visibility range, which fades it through the alpha pass) mid-game can stall a frame.
##
## Covered (started by AgeGameplay._warm_up, which also passes its own FX nodes in, see `run`):
##   - every GeometryInstance3D under the level's art roots (nodes with meta "art_replacement": the
##     games/age/art/*.tscn scenes placed by the loader, the segment repeaters), hidden ones too: the sprite
##     Beings' / creatures' animation parts (Charge glows, hit / death parts, flak), the door morph rigs' moving
##     and `show` parts, EXPLOS01's shards, the Fine / LowDetail range children; drawn opaque (with the source's
##     shadow casting, so the shadow pass too) and dissolving (`transparency` 0.5 = the alpha pass a
##     visibility-range fade uses); a copy without the root's material_override as well, so both looks' surfaces;
##   - the classic look's palette materials (AgePalette lit / flat) on a model hull, and the sprite frames'
##     Sprite3D material (classic look, missile mode);
##   - the env art (AgeEnvArt): the ground plane, the horizon, and GroundDetail's relief patch and scatter kinds
##     (its own 1-instance warm-up nodes; the streamed chunks are skipped); the sky is drawn by the copies' camera
##     (same world) and by AgeEnvArt's own warm-up (classic start);
##   - extra nodes handed in by the caller (AgeGameplay: ShotFX / ExplosionFX warm instances, the missile art).
## Copies are deduplicated by pipeline key (`key_of`: the shader, or a StandardMaterial3D itself, + the surface's
## vertex format + the pass); `seen` holds every material whose key was drawn (the test checks every art
## material of the level is in it). Not run headless by AgeGameplay (nothing is drawn there); tests call `run`.

const FRAMES := 4            # frames the copies stay drawn
const MIN_TIME := 0.3        # ... and at least this long (s)
const PARK := Vector3(0, -3300, 0)

## Last run's numbers, for logs / tests / tools/age_warmup_perf: {setup_ms, total_ms, copies, keys, materials}.
static var last_stats := {}
## The last run (null once freed).
static var last: AgeArtWarmup
## Off = only the caller's extra nodes (tests/age_warmup_perf.tscn --off: A/B of the art part).
static var art_enabled := true

var host: Node
## Every material collected from the level's art (key -> true once its pipeline key was drawn): Material -> key.
var seen := {}
## Pipeline keys drawn: key -> true.
var keys := {}
var copies := 0
var done := false
var _vp: SubViewport
var _frames := 0
var _t0 := 0
var _setup_ms := 0.0
var _slot := 0
var _sigs := {}


## Starts the warm-up of `p_host`'s level (an AgeMain after build()); `extra` = nodes to draw in the same
## viewport (freed with it). The copies are made now (setup), drawn over the next frames, then freed.
static func run(p_host: Node, extra: Array = []) -> AgeArtWarmup:
	var w := AgeArtWarmup.new()
	w.name = "AgeArtWarmup"
	w.host = p_host
	p_host.add_child(w)
	w._setup(extra)
	last = w
	return w


func _setup(extra: Array) -> void:
	_t0 = Time.get_ticks_usec()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vp = SubViewport.new()
	_vp.name = "Viewport"
	_vp.size = Vector2i(96, 96)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.audio_listener_enable_3d = false
	var main_vp := host.get_viewport()
	if main_vp:   # pipelines depend on the sample count: the main view's (Display anti-aliasing)
		_vp.use_debanding = main_vp.use_debanding
	Display.register_aa(_vp)
	add_child(_vp)   # shares the level's World3D
	var cam := Camera3D.new()
	cam.near = 0.05
	cam.far = 80.0
	cam.position = PARK + Vector3(0, 0, 14)
	_vp.add_child(cam)
	cam.current = true
	for n in extra:
		if n is Node3D:
			_place(n)
	if art_enabled:
		_collect_art()
		_collect_env()
	_setup_ms = (Time.get_ticks_usec() - _t0) / 1000.0


func _process(_d: float) -> void:
	_frames += 1
	if _frames >= FRAMES and (Time.get_ticks_usec() - _t0) / 1_000_000.0 >= MIN_TIME:
		_finish()


func _finish() -> void:
	if done:
		return
	done = true
	var mats := seen.size()
	last_stats = {"setup_ms": _setup_ms, "total_ms": (Time.get_ticks_usec() - _t0) / 1000.0, "copies": copies,
		"keys": keys.size(), "materials": mats, "frames": _frames}
	print_verbose("AgeArtWarmup: %s" % last_stats)
	_vp.queue_free()
	set_process(false)


func _place(n: Node3D) -> void:
	# a loose grid in front of the parked camera; the viewport is tiny, only being drawn matters
	var i := _slot
	_slot += 1
	n.position = PARK + Vector3((i % 8 - 3.5) * 1.2, (i / 8 % 6 - 2.5) * 1.2, -float(i / 48) * 0.5)
	_vp.add_child(n)


# ------------------------------------------------------------------ keys

## Pipeline key of material `m` drawn on a surface of vertex format `fmt` in pass `pass_` ("o" opaque + shadow,
## "a" alpha): a ShaderMaterial by its shader (materials sharing a shader share its pipelines), any other
## material (StandardMaterial3D: its shader follows its own features) by itself.
static func key_of(m: Material, fmt: int, pass_: String) -> String:
	if m is ShaderMaterial:
		var sh := (m as ShaderMaterial).shader
		return "S%s/%d/%s" % [str(sh.get_rid().get_id()) if sh else "-", fmt, pass_]
	return "M%d/%d/%s" % [m.get_instance_id(), fmt, pass_]


static func format_of(mesh: Mesh, s: int) -> int:
	if mesh is ArrayMesh:
		return (mesh as ArrayMesh).surface_get_format(s)
	return -1   # primitive meshes: one fixed format


## Every (material, format) a GeometryInstance3D can draw in either look: per surface the material_override,
## the surface override or the mesh's own material (the override may be dropped / set by the look switch, so
## both), the overlay, and their next_pass chains. Static so the test uses the same reading of a node.
static func materials_of(gi: GeometryInstance3D) -> Array:
	var out := []
	var mesh: Mesh = null
	if gi is MeshInstance3D:
		mesh = (gi as MeshInstance3D).mesh
	elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
		mesh = (gi as MultiMeshInstance3D).multimesh.mesh
	if mesh == null:
		return out
	for s in mesh.get_surface_count():
		var fmt := format_of(mesh, s)
		var own: Material = null
		if gi is MeshInstance3D:
			own = (gi as MeshInstance3D).get_surface_override_material(s)
		if own == null:
			own = mesh.surface_get_material(s)
		for m in [gi.material_override, own, gi.material_overlay]:
			var k := 0
			while m != null and k < 4:
				out.append([m, fmt])
				m = (m as Material).next_pass
				k += 1
	return out


# ------------------------------------------------------------------ art

func _collect_art() -> void:
	var roots: Array[Node] = []
	var gd: Node = null
	var env: Node = host.get("env_art")
	if env:
		gd = env.get("ground_detail")
	_find_roots(host, roots, gd)
	var hull: MeshInstance3D = null
	var sprite_keys := {}
	for r in roots:
		var nodes: Array[Node] = [r]
		nodes.append_array(r.find_children("*", "", true, false))
		for n in nodes:
			if n is GeometryInstance3D and (n is MeshInstance3D or n is MultiMeshInstance3D):
				_cover(n as GeometryInstance3D)
				if hull == null and n == r and n is MeshInstance3D and (n as MeshInstance3D).mesh is ArrayMesh:
					hull = n
			elif n is SpriteBase3D:
				var s := n as SpriteBase3D
				var k := "%d%d%d%d%d%d" % [s.billboard, s.alpha_cut, int(s.shaded), int(s.double_sided),
					int(s.transparent), int(s.no_depth_test)]
				if not sprite_keys.has(k):
					sprite_keys[k] = true
					var c := s.duplicate(0) as SpriteBase3D
					c.visible = true
					_place(c)
					copies += 1
	# the classic look's palette materials (F2) on a model hull: both AgePalette variants
	var pal: Object = host.get("palette")
	if hull and pal and pal.has_method("material"):
		for lit in [true, false]:
			var m: Material = pal.material(lit)
			if m:
				var c := MeshInstance3D.new()
				c.mesh = hull.mesh
				c.material_override = m
				_place(c)
				copies += 1
				for s in hull.mesh.get_surface_count():
					keys[key_of(m, format_of(hull.mesh, s), "o")] = true
					seen[m] = key_of(m, format_of(hull.mesh, s), "o")


## The art roots under `n` (not descending into a root, the warm-up itself or GroundDetail's streamed chunks).
func _find_roots(n: Node, out: Array[Node], gd: Node) -> void:
	for c in n.get_children():
		if c == self or c == gd:
			continue
		if c.has_meta("art_replacement"):
			out.append(c)
		else:
			_find_roots(c, out, gd)


## The drawn geometry under the loader outside the art roots and GroundDetail (the ground plane, the horizon).
func _find_env(n: Node, gd: Node) -> void:
	for c in n.get_children():
		if c == gd or c.has_meta("art_replacement"):
			continue
		if c is MeshInstance3D or c is MultiMeshInstance3D:
			_cover(c as GeometryInstance3D)
		_find_env(c, gd)


## Draws `gi` (opaque and dissolving) if one of its (material, format) keys was not drawn yet, and records
## its materials as seen.
func _cover(gi: GeometryInstance3D) -> void:
	# nodes sharing mesh + override + overlay (most: one mesh per model / part) are read once
	var sig := ""
	if gi is MeshInstance3D and _no_surface_overrides(gi as MeshInstance3D):
		var mesh := (gi as MeshInstance3D).mesh
		sig = "%d/%d/%d" % [mesh.get_instance_id() if mesh else 0,
			gi.material_override.get_instance_id() if gi.material_override else 0,
			gi.material_overlay.get_instance_id() if gi.material_overlay else 0]
		if _sigs.has(sig):
			return
		_sigs[sig] = true
	var ms := materials_of(gi)
	if ms.is_empty():
		return
	var need := false
	for e in ms:
		if not keys.has(key_of(e[0], e[1], "o")) or not keys.has(key_of(e[0], e[1], "a")):
			need = true
			break
	if need:
		# the node as drawn now, and (when it has an override) its own surface materials
		_copy_pair(gi, true)
		if gi.material_override:
			_copy_pair(gi, false)
		for e in ms:
			keys[key_of(e[0], e[1], "o")] = true
			keys[key_of(e[0], e[1], "a")] = true
	for e in ms:
		seen[e[0]] = key_of(e[0], e[1], "o")


func _copy_pair(src: GeometryInstance3D, with_override: bool) -> void:
	for alpha in [false, true]:
		var c: GeometryInstance3D
		if src is MultiMeshInstance3D:
			var mm := MultiMeshInstance3D.new()
			mm.multimesh = (src as MultiMeshInstance3D).multimesh
			c = mm
		else:
			var mi := MeshInstance3D.new()
			var s := src as MeshInstance3D
			mi.mesh = s.mesh
			for k in s.get_surface_override_material_count():
				mi.set_surface_override_material(k, s.get_surface_override_material(k))
			c = mi
		if with_override:
			c.material_override = src.material_override
		c.material_overlay = src.material_overlay
		if alpha:
			c.transparency = 0.5      # the alpha pass (visibility-range fade, dissolve)
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			c.cast_shadow = src.cast_shadow
		_place(c)
		copies += 1


# ------------------------------------------------------------------ env art

func _collect_env() -> void:
	var env: Node = host.get("env_art")
	var gd: Node = env.get("ground_detail") if env else null
	var loader: Node = host.get("loader")
	if loader:
		# the ground plane and the horizon (and anything else drawn under the loader outside the art roots)
		_find_env(loader, gd)
	# the rust-glow city (AgeCityArt, under AgeEnvArt; M1_00 / M3_00): its blocks, far layers, train and steam
	var city: Node = env.get("city") if env else null
	if city:
		_find_env(city, gd)
	# the street lamps (AgeStreetLamps, under AgeEnvArt; M1_00 / M2_00): lamp, far lamp and halo MultiMeshes
	var lamps: Node = env.get("lamps") if env else null
	if lamps:
		_find_env(lamps, gd)
	if gd and gd.has_method("warmup_nodes"):
		for n in gd.warmup_nodes():
			if n is GeometryInstance3D:
				for e in materials_of(n):
					keys[key_of(e[0], e[1], "o")] = true
					seen[e[0]] = key_of(e[0], e[1], "o")
			_place(n)
			copies += 1


static func _no_surface_overrides(mi: MeshInstance3D) -> bool:
	for k in mi.get_surface_override_material_count():
		if mi.get_surface_override_material(k) != null:
			return false
	return true