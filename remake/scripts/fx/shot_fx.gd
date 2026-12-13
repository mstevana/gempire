class_name ShotFX
extends Node3D
## Remake look of weapon shots (user request 2026-10-03): trails, glows, beams, impacts, lights and decals around
## the original shot models, which stay where and when they are (CombatSystem projectiles, PlayerShot); nothing
## here changes gameplay, and nothing is drawn in the classic look (the original's own shot drawing is the whole
## look there).
##
## One pooled node under main.gd (child "ShotFX", `of(host)`, built during the shader warm-up), sharing:
##   - six MultiMesh layers of camera-facing quads, simulated on the CPU (no node per puff): additive HDR glows
##     (shaders/shot_glow: energy balls, frost sparkles, embers, shock rings), lit smoke / gas / mist / dust puffs
##     (shot_smoke), additive streaks (shot_streak: tracers, sparks, ice shards, crackling arcs), web strands
##     (shot_strand), flame puffs (the explosion's explosion_fire shader) and heat haze (the hazard looks'
##     hazard_shimmer, screen distortion). A puff with life 0 is drawn for one frame only (heads, arcs, tracers);
##     the layers' capacities bound the cost (an emitter just skips when its layer is full);
##   - the player's laser beams (shot_beam, an ImmediateMesh rebuilt each frame while a beam shows);
##   - LIGHTS pooled OmniLight3Ds shared by impact / muzzle flashes and the brightest flying shots (the strongest
##     requests win each frame);
##   - DECALS pooled decals (scorch marks, frost and web splats) that fade out.
## Callers: CombatSystem.fire (track a projectile + muzzle flash), CombatSystem._process (impact when a finished
## shot's drawn model reaches its end), PlayerShot (beams, flying models, impacts at the point hit).
## The shader warm-up renders `warm_instance()` (every layer, the beam, both decal textures, a light), so the
## first shot of a planet compiles nothing.

const _GLOW := preload("res://shaders/shot_glow.gdshader")
const _SMOKE := preload("res://shaders/shot_smoke.gdshader")
const _STREAK := preload("res://shaders/shot_streak.gdshader")
const _STRAND := preload("res://shaders/shot_strand.gdshader")
const _BEAM := preload("res://shaders/shot_beam.gdshader")
const _SHIMMER := preload("res://shaders/hazard_shimmer.gdshader")

## Layers, in draw order (smoke behind, additive on top).
enum { SMOKE, STRAND, FIRE, HAZE, GLOW, STREAK }
const LAYER_NAMES := ["smoke", "strand", "fire", "haze", "glow", "streak"]
const CAPS := [320, 128, 224, 64, 512, 384]
## Modes per layer (the shaders' INSTANCE_CUSTOM.w integer part).
const MODES := [4, 1, 1, 1, 4, 2]
const LIGHTS := 8
const SHOT_LIGHTS := 4         # of which flying shots may hold at most this many
const DECALS := 16
const SPLATS := 5               # of which frost / web splats (the rest scorch marks)
const DECAL_LIFE := 12.0
const BEAM_TIME := 0.07        # PlayerShot.BEAM_TIME: the original's one frame
const NEAR := 0.5              # PlayerShot.DEPTH: where beams leave the guns, metres in front of the camera
const OVERLAY_LIFE := 0.15     # puff lifetimes of a player shot's flying model (drawn close to the camera)
const STRIDE := 20             # floats per MultiMesh instance: 12 transform + 4 colour + 4 custom

## Glow colour of each family.
const COL := {
	"frost": Color(0.55, 0.8, 1.0), "needle": Color(0.7, 0.92, 1.0), "gas": Color(0.62, 0.78, 0.22),
	"web": Color(0.93, 0.92, 0.86), "plasma": Color(1.0, 0.42, 0.12), "flame": Color(1.0, 0.55, 0.18),
	"electric": Color(0.5, 0.72, 1.0), "missile": Color(1.0, 0.6, 0.28), "grenade": Color(1.0, 0.25, 0.15),
	"turret": Color(1.0, 0.14, 0.07), "laser_white": Color(0.75, 0.85, 1.0), "laser_grey": Color(0.6, 0.62, 0.68),
	"laser_red": Color(1.0, 0.12, 0.05), "laser_heavy": Color(1.0, 0.12, 0.05)}
const BEAM_FAMILY := {9: "laser_white", 10: "laser_grey", 12: "laser_red", 13: "laser_heavy"}

static var _shared := {}
## Frames the warm-up copy has rendered (tests).
static var warm_count := 0
## Material keys the effects have used / the warm-up copy drew (tests: used must be a subset of warmed).
static var used := {}
static var warmed := {}

var warm := false
## Counters (tests, the measuring tool).
var stats := {"tracked": 0, "impacts": 0, "beams": 0, "flashes": 0, "decals": 0}
var _host: Node
var _layers: Array = []
var _tracked: Array = []
var _beams: Array = []
var _flashes: Array = []
var _lights: Array[OmniLight3D] = []
var _decals: Array = []        # {node, t, life, a, glow}
var _beam_mi: MeshInstance3D
var _beam_mesh: ImmediateMesh
var _was_classic := false
var _time := 0.0
## Effect-clock time of the last impact (the measuring tool).
var last_impact := 0.0


class _Layer:
	var name := ""
	var mi: MultiMeshInstance3D
	var mm: MultiMesh
	var cap := 0
	var n := 0
	var drawn := 0
	var pos := PackedVector3Array()
	var vel := PackedVector3Array()
	var ax := PackedVector3Array()
	var age := PackedFloat32Array()
	var life := PackedFloat32Array()
	var s0 := PackedFloat32Array()
	var s1 := PackedFloat32Array()
	var drag := PackedFloat32Array()
	var grav := PackedFloat32Array()
	var rot := PackedFloat32Array()
	var spin := PackedFloat32Array()
	var stretch := PackedFloat32Array()
	var energy := PackedFloat32Array()
	var tag := PackedFloat32Array()
	var col := PackedColorArray()
	var buf := PackedFloat32Array()

	func _init(p_name: String, c: int, mat: Material, mesh: Mesh) -> void:
		name = p_name
		cap = c
		pos.resize(c)
		vel.resize(c)
		ax.resize(c)
		age.resize(c)
		life.resize(c)
		s0.resize(c)
		s1.resize(c)
		drag.resize(c)
		grav.resize(c)
		rot.resize(c)
		spin.resize(c)
		stretch.resize(c)
		energy.resize(c)
		tag.resize(c)
		col.resize(c)
		buf.resize(c * 20)
		mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = c
		mm.visible_instance_count = 0
		mi = MultiMeshInstance3D.new()
		mi.name = "Shot_" + p_name
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 1000, 10000))

	## Adds a puff (life <= 0: drawn for one frame only). Returns its index, -1 when the layer is full.
	func add(p: Vector3, v: Vector3, lf: float, a0: float, a1: float, c: Color, e: float, mode: int) -> int:
		if n >= cap:
			return -1
		var i := n
		n += 1
		pos[i] = p
		vel[i] = v
		ax[i] = Vector3.ZERO
		age[i] = 0.0
		life[i] = lf
		s0[i] = a0
		s1[i] = a1
		drag[i] = 0.0
		grav[i] = 0.0
		rot[i] = randf() * TAU
		spin[i] = 0.0
		stretch[i] = 0.0
		energy[i] = e
		tag[i] = mode + randf() * 0.98
		col[i] = c
		return i

	func _kill(i: int) -> void:
		var j := n - 1
		if i != j:
			pos[i] = pos[j]
			vel[i] = vel[j]
			ax[i] = ax[j]
			age[i] = age[j]
			life[i] = life[j]
			s0[i] = s0[j]
			s1[i] = s1[j]
			drag[i] = drag[j]
			grav[i] = grav[j]
			rot[i] = rot[j]
			spin[i] = spin[j]
			stretch[i] = stretch[j]
			energy[i] = energy[j]
			tag[i] = tag[j]
			col[i] = col[j]
		n = j

	func step(dt: float) -> void:
		var i := 0
		while i < n:
			var lf := life[i]
			var a := age[i] + dt
			if lf <= 0.0 or a >= lf:
				_kill(i)
				continue
			age[i] = a
			var v := vel[i] * maxf(0.0, 1.0 - drag[i] * dt)
			v.y += grav[i] * dt
			vel[i] = v
			pos[i] += v * dt
			rot[i] += spin[i] * dt
			i += 1

	func write() -> void:
		if n == 0 and drawn == 0:
			return
		for i in n:
			var k := i * 20
			var lf := life[i]
			var t := age[i] / lf if lf > 0.0 else 0.0
			var u := 1.0 - t
			var s := s0[i] + (s1[i] - s0[i]) * (1.0 - u * u)
			var c := col[i]
			var al := c.a * (minf(1.0, t * 10.0) * u if lf > 0.0 else 1.0)
			var p := pos[i]
			var a := ax[i]
			if stretch[i] > 0.0:
				a = vel[i] * stretch[i]
			elif a == Vector3.ZERO:
				a = Vector3(0, s, 0)
			buf[k] = s
			buf[k + 1] = a.x
			buf[k + 2] = 0.0
			buf[k + 3] = p.x
			buf[k + 4] = 0.0
			buf[k + 5] = a.y
			buf[k + 6] = 0.0
			buf[k + 7] = p.y
			buf[k + 8] = 0.0
			buf[k + 9] = a.z
			buf[k + 10] = s
			buf[k + 11] = p.z
			buf[k + 12] = c.r
			buf[k + 13] = c.g
			buf[k + 14] = c.b
			buf[k + 15] = al
			buf[k + 16] = rot[i]
			buf[k + 17] = t
			buf[k + 18] = energy[i]
			buf[k + 19] = tag[i]
		RenderingServer.multimesh_set_buffer(mm.get_rid(), buf)
		mm.visible_instance_count = n
		drawn = n

	func clear() -> void:
		n = 0
		if drawn > 0:
			mm.visible_instance_count = 0
			drawn = 0


# ------------------------------------------------------------------ pool

## The shot effects of `host` (main.gd), created on first use.
static func of(host: Node) -> ShotFX:
	var f := host.get_node_or_null("ShotFX") as ShotFX
	if f == null:
		f = ShotFX.new()
		f.name = "ShotFX"
		f._host = host
		f.top_level = true
		host.add_child(f)
	return f


## The copy the shader warm-up renders: every layer and mode, a beam, both decal textures, a light.
static func warm_instance() -> ShotFX:
	var f := ShotFX.new()
	f.warm = true
	f.name = "ShotWarm"
	return f


## The family of an NPC / animal / turret projectile (CombatSystem.MODELS), "" for none (thrown items).
static func family(dtype: int, shooter = null) -> String:
	if shooter is String and shooter == "turret":
		return "turret"
	match dtype:
		1: return "frost"
		2, 8, 10, 12, 13, -1: return "needle"
		3: return "gas"
		4: return "web"
		5, 14: return "plasma"
		6: return "flame"
		7: return "grenade"
		9: return "electric"
		11: return "missile"
	return ""


## The family of a player shot of weapon type `kind` (beams 9 / 10 / 12 / 13 are lasers there).
static func player_family(kind: int) -> String:
	if BEAM_FAMILY.has(kind):
		return BEAM_FAMILY[kind]
	return "" if kind == 9 else family(kind)


func _init() -> void:
	process_priority = 100  # after CombatSystem has placed the projectiles for this frame
	var quad := _quad()
	for i in LAYER_NAMES.size():
		var l := _Layer.new(LAYER_NAMES[i], CAPS[i], _mat(LAYER_NAMES[i]), quad)
		l.mi.sorting_offset = float(i) * 0.01
		add_child(l.mi)
		_layers.append(l)
	_beam_mesh = ImmediateMesh.new()
	_beam_mi = MeshInstance3D.new()
	_beam_mi.name = "ShotBeams"
	_beam_mi.mesh = _beam_mesh
	_beam_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_beam_mi.custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 1000, 10000))
	add_child(_beam_mi)
	for i in LIGHTS:
		var l := OmniLight3D.new()
		l.shadow_enabled = false
		l.light_specular = 0.5
		l.omni_attenuation = 1.4
		l.visible = false
		add_child(l)
		_lights.append(l)
	# each decal keeps its textures for good (scorch: albedo + embers; splat): changing a decal's texture
	# re-packs the renderer's decal atlas, a hitch of several ms
	var tex := ExplosionPool.scorch_textures()
	for i in DECALS:
		var d := Decal.new()
		var scorch := i < DECALS - SPLATS
		d.texture_albedo = tex[0] if scorch else splat_texture()
		d.texture_emission = tex[1] if scorch else null
		d.emission_energy = 0.0
		d.upper_fade = 0.3
		d.lower_fade = 0.3
		d.visible = false
		add_child(d)
		_decals.append({"node": d, "tex": 0 if scorch else 1, "t": 0.0, "life": 0.0, "a": 0.0, "glow": 0.0})


func _ready() -> void:
	if warm:
		_warm_fill()
	else:
		_prime = PRIME_FRAMES


## The live pool's first frames (at planet load, behind the briefing): one faint, tiny instance of every layer and
## a beam in front of the camera, so the main view's own passes (screen / depth texture copies for the haze and
## the soft puffs, the beam's surface) exist before the first shot. The warm-up copy covers the shaders.
const PRIME_FRAMES := 4
var _prime := 0


func _prime_step() -> void:
	_prime -= 1
	var cam := _camera()
	if cam == null:
		return
	var o := cam.global_position - cam.global_basis.z * 1.5
	for li in _layers.size():
		for m in MODES[li]:
			var i := (_layers[li] as _Layer).add(o, Vector3.ZERO, 0.0, 0.002, 0.002, Color(1, 1, 1, 0.01), 0.01, m)
			if i >= 0 and (li == STREAK or li == STRAND):
				(_layers[li] as _Layer).ax[i] = Vector3(0.002, 0, 0)
	_beams.append({"warm": true, "kind": 12, "t": 0.0, "a": o, "b": o + Vector3(0.002, 0, 0)})
	if _prime == 0:
		_beams = _beams.filter(func(b: Dictionary) -> bool: return not b.has("warm"))


## The warm-up copy: one of everything, at its own (parked) position.
func _warm_fill() -> void:
	var o := Vector3.ZERO
	for li in _layers.size():
		var l: _Layer = _layers[li]
		for m in MODES[li]:
			var p := o + Vector3((m - 1.5) * 0.4, (li - 2.5) * 0.3, 0)
			var i := l.add(p, Vector3.ZERO, 5.0, 0.3, 0.3, Color(1, 1, 1, 1), 1.0, m)
			if li == STREAK or li == STRAND:
				l.ax[i] = Vector3(0.3, 0.1, 0)
			l.age[i] = 1.0
		warmed[LAYER_NAMES[li]] = true
	_beams.append({"warm": true, "kind": 12, "t": 0.0, "a": o + Vector3(-1, -0.5, 0), "b": o + Vector3(1, 0.5, -1)})
	warmed["beam"] = true
	for k in 2:
		var d: Decal = _decals[0 if k == 0 else DECALS - 1].node
		d.emission_energy = 1.0
		d.position = o + Vector3(k * 0.6, -0.6, 0)
		d.size = Vector3(0.5, 0.5, 0.5)
		d.visible = true
	warmed["decal_scorch"] = true
	warmed["decal_splat"] = true
	_lights[0].visible = true
	_lights[0].light_energy = 1.0
	_lights[0].omni_range = 2.0
	warmed["light"] = true


# ------------------------------------------------------------------ per frame

func _process(delta: float) -> void:
	_time += delta
	if warm:
		for l: _Layer in _layers:
			for i in l.n:
				l.age[i] = minf(l.age[i] + 0.01, 4.0)
			l.write()
		_draw_beams()
		warm_count += 1
		return
	var classic := _host != null and bool(_host.get("classic_look"))
	if classic:
		if not _was_classic:
			clear()
		_was_classic = true
		return
	_was_classic = false
	for l: _Layer in _layers:
		l.step(delta)
	if _prime > 0:
		_prime_step()
	_step_tracked(delta)
	_draw_beams(delta)
	_step_lights(delta)
	_step_decals(delta)
	for l: _Layer in _layers:
		l.write()


## Drops everything (the classic look comes on).
func clear() -> void:
	for l: _Layer in _layers:
		l.clear()
	_tracked.clear()
	_beams.clear()
	_flashes.clear()
	_beam_mesh.clear_surfaces()
	for l in _lights:
		l.visible = false
	for d in _decals:
		(d.node as Decal).visible = false
		d.life = 0.0


## Live puffs per layer (tests, measuring).
func counts() -> Dictionary:
	var out := {}
	for l: _Layer in _layers:
		out[l.name] = l.n
	return out


func _camera() -> Camera3D:
	return get_viewport().get_camera_3d() if is_inside_tree() else null


# ------------------------------------------------------------------ emitters

func _add(layer: int, p: Vector3, v: Vector3, lf: float, a0: float, a1: float, c: Color, e: float, mode: int) -> int:
	used[LAYER_NAMES[layer]] = true
	return (_layers[layer] as _Layer).add(p, v, lf, a0, a1, c, e, mode)


## A one-frame glow.
func _glow(p: Vector3, size: float, c: Color, e: float, mode := 0) -> void:
	_add(GLOW, p, Vector3.ZERO, 0.0, size, size, c, e, mode)


## A streak from `a` (tail) to `b` (head); life 0 = this frame only.
func _streak(a: Vector3, b: Vector3, width: float, c: Color, e: float, mode := 0, lf := 0.0, layer := STREAK) -> void:
	var i := _add(layer, (a + b) * 0.5, Vector3.ZERO, lf, width, width, c, e, mode)
	if i >= 0:
		(_layers[layer] as _Layer).ax[i] = b - a


## Moving, stretched sparks (streaks along their velocity) sprayed around `n`.
func _sparks(at: Vector3, n: Vector3, count: int, c: Color, vmin: float, vmax: float, s: float, lf := 0.5, e := 5.0) -> void:
	var l: _Layer = _layers[STREAK]
	for k in count:
		var d := (n + _rnd() * 0.95).normalized() if n != Vector3.ZERO else _rnd().normalized()
		var i := _add(STREAK, at, d * randf_range(vmin, vmax) * s, lf * randf_range(0.5, 1.0), 0.022 * s, 0.012 * s, c, e, 0)
		if i >= 0:
			l.stretch[i] = 0.045
			l.grav[i] = -9.8 * s
			l.drag[i] = 0.8


func _puffs(layer: int, at: Vector3, n: Vector3, count: int, c: Color, e: float, mode: int, lf: float,
		a0: float, a1: float, speed: float, drag := 1.5, grav := 0.0, spin := 0.6) -> void:
	var l: _Layer = _layers[layer]
	for k in count:
		var d := (n * 0.8 + _rnd()).normalized() if n != Vector3.ZERO else _rnd().normalized()
		var i := _add(layer, at + _rnd() * a0 * 0.3, d * speed * randf_range(0.4, 1.0), lf * randf_range(0.7, 1.15),
			a0, a1 * randf_range(0.8, 1.2), c, e, mode)
		if i >= 0:
			l.drag[i] = drag
			l.grav[i] = grav
			l.spin[i] = randf_range(-spin, spin)


static func _rnd() -> Vector3:
	return Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))


## Points every `spacing` metres along this frame's path a -> b (channel `ch` of a tracked shot keeps the rest).
static func _along(e: Dictionary, ch: String, spacing: float, a: Vector3, b: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var seg := a.distance_to(b)
	var acc: float = float(e.acc.get(ch, spacing)) + seg
	var k := 0
	while acc >= spacing and k < 24:
		acc -= spacing
		out.append(b.lerp(a, clampf(acc / maxf(seg, 1e-5), 0.0, 1.0)))
		k += 1
	e.acc[ch] = acc if k < 24 else 0.0
	return out


# ------------------------------------------------------------------ tracked shots

## Follows a flying shot model `node` (a projectile, or a player shot's model: `overlay`, drawn close to the
## camera at its own scale) and draws its family's trail, head glow and light every frame until it is freed.
func track(node: Node3D, fam: String, overlay := false) -> void:
	if fam == "" or node == null or warm:
		return
	var box := PlayerShot._bounds(node)
	var c := box.get_center()
	var heads := [c]
	if fam == "turret":  # LAZER02R: two bolts side by side
		heads = [Vector3(box.position.x, c.y, c.z), Vector3(box.end.x, c.y, c.z)]
	_tracked.append({"node": node, "fam": fam, "heads": heads, "tail": Vector3(c.x, c.y, box.end.z),
		"lm": OVERLAY_LIFE if overlay else 1.0, "overlay": overlay, "acc": {}, "travel": 0.0, "hist": [],
		"arcs": [], "arc_f": -1, "woff": [_rnd() * 0.05, _rnd() * 0.05, _rnd() * 0.05]})
	stats.tracked += 1


## Muzzle flash where an NPC / turret shot leaves its gun.
func muzzle(at: Vector3, fam: String) -> void:
	if fam == "" or fam == "grenade":
		return
	var c: Color = COL.get(fam, Color.WHITE)
	_add(GLOW, at, Vector3.ZERO, 0.09, 0.55, 0.25, c, 4.0, 0)
	_add(GLOW, at, Vector3.ZERO, 0.07, 0.2, 0.1, Color(1, 0.95, 0.85), 5.0, 0)
	if fam in ["flame", "gas", "missile", "frost"]:
		_puffs(SMOKE, at, Vector3.UP, 2, Color(0.6, 0.6, 0.6, 0.35), 0.0, 0, 0.6, 0.1, 0.35, 0.4)
	flash(at, c, 2.5, 4.0, 0.1)


func _step_tracked(dt: float) -> void:
	var i := 0
	var cam := _camera()
	var lights: Array = []
	while i < _tracked.size():
		var e: Dictionary = _tracked[i]
		var node = e.node
		if not is_instance_valid(node) or not (node as Node3D).is_inside_tree() or not (node as Node3D).is_visible_in_tree():
			_tracked.remove_at(i)
			continue
		var lr = _track_one(e, node as Node3D, dt)
		if lr is Dictionary and cam:
			lr.prio = 1.0 / (1.0 + cam.global_position.distance_to(lr.pos))
			lights.append(lr)
		i += 1
	lights.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.prio > b.prio)
	for k in mini(lights.size(), SHOT_LIGHTS):
		_light_req.append(lights[k])


func _track_one(e: Dictionary, node: Node3D, dt: float):
	var xf := node.global_transform
	var s := xf.basis.get_scale().x
	var head: Vector3 = xf * (e.heads[0] as Vector3)
	var a: Vector3 = e.get("last", head)
	e.last = head
	var dir := -xf.basis.z.normalized()
	e.travel = float(e.travel) + a.distance_to(head)
	var lm: float = e.lm
	var fam: String = e.fam
	var c: Color = COL[fam]
	var hist: Array = e.hist
	if hist.is_empty() or (hist.back() as Vector3).distance_to(head) > 0.1 * s:
		hist.append(head)
		if hist.size() > 8:
			hist.pop_front()
	var light = null
	match fam:
		"plasma":
			_glow(head, s * 0.62, c, 3.2)
			_glow(head, s * 0.24, Color(1, 0.86, 0.6), 4.5)
			for p in _along(e, "t", 0.05 * s, a, head):
				var i := _add(GLOW, p + _rnd() * 0.02 * s, (-dir * 0.2 + _rnd() * 0.3) * s, 0.28 * lm, 0.34 * s, 0.04 * s, c, 2.2, 0)
				if i >= 0:
					(_layers[GLOW] as _Layer).drag[i] = 2.0
			for p in _along(e, "k", 0.3 * s, a, head):
				_sparks(p, -dir, 1, Color(1, 0.7, 0.35), 0.6, 1.6, s, 0.35 * lm, 6.0)
			light = {"pos": head, "col": c, "e": 1.6, "r": 4.5}
		"frost":
			_glow(head, s * 0.45, c, 1.6)
			var lg: _Layer = _layers[GLOW]
			for p in _along(e, "s", 0.06 * s, a, head):
				var i := _add(GLOW, p + _rnd() * 0.04 * s, _rnd() * 0.35 * s, 0.55 * lm, 0.11 * s, 0.05 * s, Color(0.75, 0.9, 1.0), 3.0, 1)
				if i >= 0:
					lg.grav[i] = -0.6 * s
					lg.drag[i] = 2.0
			var lsm: _Layer = _layers[SMOKE]
			for p in _along(e, "m", 0.09 * s, a, head):
				var i := _add(SMOKE, p, (-dir * 0.25 + _rnd() * 0.12 + Vector3(0, -0.12, 0)) * s, 1.0 * lm, 0.16 * s, 0.6 * s, Color(0.82, 0.9, 1.0, 0.32), 1.2, 2)
				if i >= 0:
					lsm.drag[i] = 1.5
					lsm.spin[i] = randf_range(-0.6, 0.6)
			light = {"pos": head, "col": c, "e": 1.0, "r": 3.5}
		"needle":
			var L := minf(0.9 * s, float(e.travel))
			if L > 0.02 * s:
				_streak(head - dir * L, head, 0.03 * s, Color(0.75, 0.95, 1.0), 3.0)
			_glow(head, s * 0.12, c, 2.0)
		"gas":
			_glow(head, s * 0.3, Color(0.6, 0.9, 0.3), 0.8)
			var lsm: _Layer = _layers[SMOKE]
			for p in _along(e, "g", 0.06 * s, a, head):
				var i := _add(SMOKE, p, (-dir * 0.35 + _rnd() * 0.3 + Vector3(0, 0.08, 0)) * s, 1.7 * lm, 0.12 * s, 0.85 * s, Color(0.6, 0.74, 0.22, 0.5), 0.6, 1)
				if i >= 0:
					lsm.drag[i] = 1.6
					lsm.spin[i] = randf_range(-0.5, 0.5)
			light = {"pos": head, "col": Color(0.6, 1.0, 0.35), "e": 0.5, "r": 3.0}
		"web":
			var silk := Color(0.93, 0.93, 0.88, 0.85)
			for k in [2, 4, 6]:
				if hist.size() > k:
					var anchor: Vector3 = hist[hist.size() - 1 - k] + (e.woff[k / 2 - 1] as Vector3) * s * k
					var mid := (head + anchor) * 0.5 + Vector3(0, -0.015 * s * k, 0)
					_streak(mid, head, 0.04 * s, silk, 1.0, 0, 0.0, STRAND)
					_streak(anchor, mid, 0.04 * s, silk, 1.0, 0, 0.0, STRAND)
			var lst: _Layer = _layers[STRAND]
			for p in _along(e, "w", 0.22 * s, a, head):
				var i := _add(STRAND, p, (-dir * 0.1 + Vector3(0, -0.3, 0)) * s, 0.7 * lm, 0.04 * s, 0.04 * s, silk, 1.0, 0)
				if i >= 0:
					lst.ax[i] = _rnd().normalized() * 0.12 * s
					lst.drag[i] = 1.0
		"electric":
			_glow(head, s * 0.55, c, 2.6 * (0.6 + 0.6 * randf()))
			var f := int(_time * 20.0)
			if f != int(e.arc_f):
				e.arc_f = f
				e.arcs = []
				for k in 4:
					e.arcs.append(_rnd().normalized() * randf_range(0.18, 0.35))
			for d: Vector3 in e.arcs:
				_streak(head, head + d * s, 0.12 * s, c, 4.0, 1)
			if hist.size() >= 4:
				_streak(hist[hist.size() - 4] + _rnd() * 0.03 * s, head, 0.14 * s, c, 3.0, 1)
			for p in _along(e, "k", 0.35 * s, a, head):
				_sparks(p, Vector3.ZERO, 1, Color(0.8, 0.9, 1.0), 0.5, 1.5, s, 0.2 * lm, 5.0)
			light = {"pos": head, "col": c, "e": 2.2 * (0.4 + 0.9 * randf()), "r": 4.0}
		"flame":
			_glow(head, s * 0.5, c, 2.6)
			var lf: _Layer = _layers[FIRE]
			for p in _along(e, "f", 0.04 * s, a, head):
				var i := _add(FIRE, p + _rnd() * 0.03 * s, (-dir * 0.6 + Vector3(0, 0.9, 0) + _rnd() * 0.3) * s, 0.5 * lm, 0.16 * s, 0.6 * s, Color(1, 1, 1, 1), 1.0, 0)
				if i >= 0:
					lf.drag[i] = 1.2
					lf.spin[i] = randf_range(-2.0, 2.0)
			var lg: _Layer = _layers[GLOW]
			for p in _along(e, "e", 0.12 * s, a, head):
				var i := _add(GLOW, p, (_rnd() * 0.8 + Vector3(0, 0.6, 0)) * s, 0.9 * lm, 0.035 * s, 0.03 * s, Color(1, 1, 1), 3.0, 2)
				if i >= 0:
					lg.grav[i] = -1.5 * s
					lg.drag[i] = 0.6
			for p in _along(e, "h", 0.18 * s, a, head):
				_add(HAZE, p + Vector3(0, 0.1, 0) * s, Vector3(0, 0.5, 0) * s, 0.6 * lm, 0.35 * s, 0.7 * s, Color(1, 1, 1, 0.7), 1.0, 0)
			light = {"pos": head, "col": Color(1, 0.55, 0.2), "e": 2.4 * (0.75 + 0.5 * randf()), "r": 5.0}
		"missile":
			var tail: Vector3 = xf * (e.tail as Vector3)
			var tb: Vector3 = e.get("tail_last", tail)
			e.tail_last = tail
			_glow(tail - dir * 0.08 * s, s * 0.34 * (0.85 + 0.3 * randf()), c, 4.0)
			_glow(tail - dir * 0.03 * s, s * 0.12, Color(1, 0.9, 0.7), 5.0)
			var lsm: _Layer = _layers[SMOKE]
			for p in _along(e, "m", 0.05 * s, tb, tail):
				var i := _add(SMOKE, p, (-dir * 0.6 + _rnd() * 0.12 + Vector3(0, 0.1, 0)) * s, 2.4 * lm, 0.1 * s, 0.95 * s, Color(0.78, 0.77, 0.75, 0.55), 0.0, 0)
				if i >= 0:
					lsm.drag[i] = 1.1
					lsm.spin[i] = randf_range(-0.4, 0.4)
			for p in _along(e, "x", 0.05 * s, tb, tail):
				_add(FIRE, p, -dir * 2.0 * s, 0.12 * lm, 0.12 * s, 0.22 * s, Color(1, 1, 1, 1), 1.0, 0)
			light = {"pos": tail, "col": c, "e": 2.0 * (0.85 + 0.3 * randf()), "r": 5.0}
		"grenade":
			var lsm: _Layer = _layers[SMOKE]
			for p in _along(e, "m", 0.1 * s, a, head):
				var i := _add(SMOKE, p, _rnd() * 0.1 * s, 0.9 * lm, 0.05 * s, 0.3 * s, Color(0.7, 0.7, 0.7, 0.35), 0.0, 0)
				if i >= 0:
					lsm.drag[i] = 1.0
			if fmod(_time, 0.4) < 0.15:
				_glow(head, 0.09 * s, c, 3.0)
		"turret":
			var L := minf(1.0 * s, float(e.travel))
			for h: Vector3 in e.heads:
				var hw: Vector3 = xf * h
				_glow(hw, 0.42 * s, c, 2.8)
				if L > 0.02 * s:
					_streak(hw - dir * L, hw, 0.07 * s, c, 3.5)
			for p in _along(e, "t", 0.08 * s, a, head):
				_add(GLOW, p, Vector3.ZERO, 0.12 * lm, 0.2 * s, 0.05 * s, c, 1.8, 0)
			light = {"pos": head, "col": c, "e": 1.8, "r": 4.0}
	return null if bool(e.overlay) else light


# ------------------------------------------------------------------ impacts

## The shot of family `fam` ends at `at` (Godot space). `n` = the surface normal (ZERO: unknown), `surface` =
## "wall" / "ground" (decal), "creature" (no decal), "air" (it faded out without hitting anything).
func impact(fam: String, at: Vector3, n := Vector3.ZERO, surface := "wall", s := 1.0) -> void:
	if fam == "" or warm:
		return
	stats.impacts += 1
	last_impact = _time
	var c: Color = COL.get(fam, Color.WHITE)
	var hard := surface == "wall" or surface == "ground"
	var air := surface == "air"
	var up := n if n != Vector3.ZERO else Vector3.UP
	# effects start off the surface: the art walls stand a little in front of the original (collision) plane
	var p := at + n * 0.22
	match fam:
		"plasma":
			if air:
				_add(GLOW, p, Vector3.ZERO, 0.2, 0.5 * s, 0.1 * s, c, 2.5, 0)
				return
			flash(p + n * 0.2, c, 5.0, 6.0, 0.22)
			_add(GLOW, p, Vector3.ZERO, 0.18, 1.0 * s, 0.4 * s, c, 4.0, 0)
			_add(GLOW, p, Vector3.ZERO, 0.25, 0.6 * s, 1.6 * s, c, 3.0, 3)
			_sparks(p, n, 16 if hard else 8, Color(1, 0.7, 0.35), 2.5, 6.5, s)
			if hard:
				_decal(at, n, 0.55 * s, 0, Color(1, 1, 1, 0.95), 3.0)
				_puffs(SMOKE, p, up, 3, Color(0.2, 0.19, 0.18, 0.45), 0.0, 0, 1.4, 0.15 * s, 0.6 * s, 0.6)
		"flame":
			if air:
				_puffs(FIRE, p, Vector3.UP, 3, Color(1, 1, 1, 1), 1.0, 0, 0.4, 0.2 * s, 0.5 * s, 0.6, 1.2, 0.0, 2.0)
				return
			flash(p + n * 0.3, c, 4.0, 6.0, 0.35)
			_puffs(FIRE, p, up, 10, Color(1, 1, 1, 1), 1.0, 0, 0.7, 0.3 * s, 0.9 * s, 1.6, 1.4, 0.8, 2.0)
			_puffs(GLOW, p, up, 14, Color(1, 1, 1), 3.0, 2, 1.0, 0.035 * s, 0.03 * s, 3.0, 0.6, -4.0, 0.0)
			_puffs(HAZE, p + Vector3(0, 0.2, 0), Vector3.UP, 2, Color(1, 1, 1, 0.7), 1.0, 0, 0.8, 0.5 * s, 0.9 * s, 0.4)
			if hard:
				_decal(at, n, 0.7 * s, 0, Color(1, 1, 1, 0.95), 2.5)
				_puffs(SMOKE, p, up, 4, Color(0.15, 0.14, 0.13, 0.5), 0.0, 0, 2.0, 0.2 * s, 0.9 * s, 0.6)
		"frost":
			_puffs(SMOKE, p, up, 4 if air else 9, Color(0.82, 0.9, 1.0, 0.4), 1.2, 2, 1.4, 0.3 * s, 1.0 * s, 0.8)
			if air:
				return
			flash(p + n * 0.2, c, 2.0, 4.0, 0.2)
			_sparks(p, n, 14, Color(0.8, 0.92, 1.0), 2.0, 5.0, s, 0.6, 4.0)
			_puffs(GLOW, p, up, 10, Color(0.75, 0.9, 1.0), 3.0, 1, 0.9, 0.12 * s, 0.06 * s, 1.0, 2.0, -0.5, 0.0)
			if hard:
				_decal(at, n, 0.75 * s, 1, Color(0.78, 0.9, 1.0, 0.9), 0.0)
		"needle":
			if air:
				return
			flash(p, c, 1.0, 2.0, 0.06)
			_sparks(p, n, 7, Color(1, 0.85, 0.6), 2.0, 4.0, s, 0.35)
			if hard:
				_puffs(SMOKE, p, up, 2, Color(0.55, 0.5, 0.42, 0.5), 0.0, 3, 0.8, 0.08 * s, 0.4 * s, 0.6)
				_decal(at, n, 0.14 * s, 0, Color(1, 1, 1, 0.9), 0.0)
		"gas":
			_puffs(SMOKE, p, up, 5 if air else 12, Color(0.6, 0.74, 0.22, 0.55), 0.6, 1, 2.6, 0.4 * s, 1.5 * s, 0.8, 1.2, 0.05)
			if not air:
				flash(p, Color(0.6, 1.0, 0.35), 0.8, 3.0, 0.3)
		"web":
			if air:
				return
			for k in 12:
				var d := (up + _rnd() * 1.2).normalized()
				var i := _add(STRAND, p + d * 0.15 * s, Vector3.ZERO, 1.6, 0.04 * s, 0.04 * s, Color(0.93, 0.93, 0.88, 0.9), 1.0, 0)
				if i >= 0:
					(_layers[STRAND] as _Layer).ax[i] = d * randf_range(0.25, 0.5) * s
			if hard:
				_decal(at, n, 0.7 * s, 1, Color(0.95, 0.95, 0.9, 0.95), 0.0)
		"electric":
			if air:
				_add(GLOW, p, Vector3.ZERO, 0.15, 0.4 * s, 0.1 * s, c, 2.0, 0)
				return
			flash(p + n * 0.2, c, 3.5, 5.0, 0.2)
			_add(GLOW, p, Vector3.ZERO, 0.15, 0.8 * s, 0.3 * s, c, 3.5, 0)
			for k in 7:
				var d := (up + _rnd() * 1.1).normalized()
				_streak(p, p + d * randf_range(0.3, 0.7) * s, 0.16 * s, c, 4.0, 1, 0.22)
			_sparks(p, n, 10, Color(0.8, 0.9, 1.0), 2.0, 5.0, s, 0.4)
			if hard:
				_decal(at, n, 0.3 * s, 0, Color(1, 1, 1, 0.8), 0.0)
		"missile":
			if not air and _host:
				ExplosionFX.blast(_host, at, 1.2)
		"turret":
			if air:
				return
			flash(p + n * 0.2, c, 3.0, 5.0, 0.15)
			_add(GLOW, p, Vector3.ZERO, 0.12, 0.6 * s, 0.2 * s, c, 3.5, 0)
			_sparks(p, n, 12, Color(1, 0.55, 0.3), 2.5, 6.0, s)
			if hard:
				_decal(at, n, 0.3 * s, 0, Color(1, 1, 1, 0.9), 3.0)
				_puffs(SMOKE, p, up, 2, Color(0.55, 0.5, 0.42, 0.5), 0.0, 3, 0.8, 0.1 * s, 0.5 * s, 0.6)
		"laser_white", "laser_grey", "laser_red", "laser_heavy":
			var heavy := fam == "laser_heavy"
			var sc := Color(1, 0.8, 0.5) if fam in ["laser_red", "laser_heavy"] else Color(0.9, 0.95, 1.0)
			flash(p + n * 0.25, c if fam != "laser_grey" else Color(0.8, 0.82, 0.9), 7.0 if heavy else 4.0, 7.0 if heavy else 5.0, 0.15)
			_add(GLOW, p, Vector3.ZERO, 0.12, (1.0 if heavy else 0.6) * s, 0.25 * s, c, 4.0, 0)
			_add(GLOW, p, Vector3.ZERO, 0.2, 0.3 * s, (1.4 if heavy else 0.9) * s, c, 2.5, 3)
			if air:
				return
			_sparks(p, n, 30 if heavy else 18, sc, 2.5, 7.0, s)
			_puffs(SMOKE, p, up, 2, Color(0.22, 0.21, 0.2, 0.45), 0.0, 0, 1.6, 0.1 * s, 0.6 * s, 0.5, 1.2, 0.3)
			_puffs(HAZE, p + up * 0.1, Vector3.UP, 2, Color(1, 1, 1, 0.7), 1.0, 0, 0.4, 0.3 * s, 0.6 * s, 0.4)
			if hard:
				_decal(at, n, (0.6 if heavy else 0.35) * s, 0, Color(1, 1, 1, 0.95), 4.0)
				_puffs(SMOKE, p, up, 2, Color(0.55, 0.5, 0.42, 0.5), 0.0, 3, 0.8, 0.1 * s, 0.5 * s, 0.7)


# ------------------------------------------------------------------ beams

## A player laser beam (weapon type 9, 10, 12 or 13) for BEAM_TIME: from both guns at the bottom corners of the
## view (`view`, PlayerShot.GUN_LEFT / GUN_RIGHT) to `target` (Godot space, the point under `aim`), five lines
## per gun for the heavy laser; muzzle flashes at the guns and, when something was hit, the impact.
func beam(kind: int, cam: Camera3D, view: Rect2, aim: Vector2, target: Vector3, hit: bool, n := Vector3.ZERO,
		surface := "wall") -> void:
	if cam == null or not BEAM_FAMILY.has(kind):
		return
	stats.beams += 1
	used["beam"] = true
	var fam: String = BEAM_FAMILY[kind]
	var c: Color = COL[fam]
	_beams.append({"kind": kind, "cam": cam, "view": view, "aim": aim, "target": target, "t": 0.0})
	var fwd := -cam.global_basis.z
	for g in [PlayerShot.GUN_LEFT, PlayerShot.GUN_RIGHT]:
		var gp := screen_point(cam, view.position + view.size * (g as Vector2), NEAR * 2.4)
		flash(gp + fwd * 0.8, c if fam != "laser_grey" else Color(0.85, 0.87, 0.95), 2.5, 5.0, 0.09)
	if hit:
		impact(fam, target, n, surface)


## World point `depth` metres in front of `cam` under screen point `s` (PlayerShot._unproject; works with the
## cockpits' off-axis frustum).
static func screen_point(cam: Camera3D, s: Vector2, depth: float) -> Vector3:
	var vp := cam.get_viewport().get_visible_rect().size
	var ndc := Vector2(s.x / vp.x * 2.0 - 1.0, 1.0 - s.y / vp.y * 2.0)
	var q: Vector4 = cam.get_camera_projection().inverse() * Vector4(ndc.x, ndc.y, -1.0, 1.0)
	var v := Vector3(q.x, q.y, q.z) / q.w
	return cam.global_transform * (v * (depth / -v.z))


## Metres per screen pixel at `depth` in front of `cam`.
static func pixel_size(cam: Camera3D, depth: float) -> float:
	var h := maxf(cam.get_viewport().get_visible_rect().size.y, 1.0)
	return 2.0 * depth * tan(deg_to_rad(cam.fov) * 0.5) / h


func _draw_beams(dt := 0.0) -> void:
	_beam_mesh.clear_surfaces()
	var i := 0
	var started := false
	while i < _beams.size():
		var b: Dictionary = _beams[i]
		b.t = float(b.t) + dt
		if not b.has("warm") and (float(b.t) >= BEAM_TIME or not is_instance_valid(b.cam)):
			_beams.remove_at(i)
			continue
		if not started:
			_beam_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat("beam"))
			started = true
		if b.has("warm"):
			_beam_quad(b.a, b.b, 0.1, 0.05, Vector3(0, 0, 10), Color(1, 0.2, 0.1))
		else:
			_beam_lines(b)
		i += 1
	if started:
		_beam_mesh.surface_end()
	_beam_mi.visible = started


func _beam_lines(b: Dictionary) -> void:
	var cam: Camera3D = b.cam
	var kind: int = b.kind
	var fam: String = BEAM_FAMILY[kind]
	var c: Color = COL[fam]
	var lines := 5 if kind == 13 else 1
	var view: Rect2 = b.view
	var px := view.size.x / 320.0  # one original pixel
	var cp := cam.global_position
	var target: Vector3 = b.target
	var depth := maxf((cam.global_transform.affine_inverse() * target).z * -1.0, NEAR)
	var right := cam.global_basis.x
	var pw_near := pixel_size(cam, NEAR)
	var pw_far := pixel_size(cam, depth)
	var wa := pw_near * 11.0
	var wb := maxf(pw_far * 7.0, 0.012)
	for g in [PlayerShot.GUN_LEFT, PlayerShot.GUN_RIGHT]:
		var from: Vector2 = view.position + view.size * (g as Vector2)
		for k in lines:
			var dx := (k - lines / 2) * px
			var a := screen_point(cam, from + Vector2(dx, 0), NEAR)
			var e := target + right * dx * pw_far
			_beam_quad(a, e, wa, wb, cp, c)
		var muzzle := screen_point(cam, from, NEAR)
		_glow(muzzle, pw_near * (70.0 if kind == 13 else 45.0), c if fam != "laser_grey" else Color(0.8, 0.82, 0.9), 4.0)
		# heat shimmer along the beam
		for f in [0.2, 0.4, 0.6, 0.8]:
			var p := muzzle.lerp(target, f)
			var d := maxf((cam.global_transform.affine_inverse() * p).z * -1.0, NEAR)
			_add(HAZE, p, Vector3.ZERO, 0.0, pixel_size(cam, d) * 40.0, 0.0, Color(1, 1, 1, 0.8), 1.0, 0)


func _beam_quad(a: Vector3, b: Vector3, wa: float, wb: float, cam_pos: Vector3, c: Color) -> void:
	var ax := b - a
	var sa := ax.cross(cam_pos - a)
	var sb := ax.cross(cam_pos - b)
	sa = sa.normalized() * wa * 0.5 if sa.length() > 1e-7 else Vector3.RIGHT * wa * 0.5
	sb = sb.normalized() * wb * 0.5 if sb.length() > 1e-7 else Vector3.RIGHT * wb * 0.5
	if sa.dot(sb) < 0.0:  # same side at both ends (no twisted quad)
		sb = -sb
	var verts := [a - sa, a + sa, b + sb, a - sa, b + sb, b - sb]
	var uvs := [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]
	for k in 6:
		_beam_mesh.surface_set_color(c)
		_beam_mesh.surface_set_uv(uvs[k])
		_beam_mesh.surface_add_vertex(verts[k])


# ------------------------------------------------------------------ lights

var _light_req: Array = []


## A short light flash (pooled; the strongest requests get the LIGHTS lights).
func flash(at: Vector3, c: Color, energy: float, rng: float, life: float) -> void:
	if warm:
		return
	stats.flashes += 1
	used["light"] = true
	_flashes.append({"pos": at, "col": c, "e": energy, "r": rng, "life": life, "t": 0.0})


func _step_lights(dt: float) -> void:
	var req: Array = _light_req
	_light_req = []
	var i := 0
	while i < _flashes.size():
		var f: Dictionary = _flashes[i]
		f.t = float(f.t) + dt
		var k := 1.0 - float(f.t) / float(f.life)
		if k <= 0.0:
			_flashes.remove_at(i)
			continue
		req.append({"pos": f.pos, "col": f.col, "e": float(f.e) * k * k, "r": f.r, "prio": 10.0 + float(f.e) * k})
		i += 1
	req.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.prio > b.prio)
	for j in _lights.size():
		var l := _lights[j]
		if j < req.size():
			var r: Dictionary = req[j]
			l.global_position = r.pos
			l.light_color = r.col
			l.light_energy = r.e
			l.omni_range = r.r
			l.visible = true
		elif l.visible:
			l.visible = false


## Lights in use (tests).
func lights_on() -> int:
	return _lights.filter(func(l: OmniLight3D) -> bool: return l.visible).size()


# ------------------------------------------------------------------ decals

## A mark on the surface at `at` facing `n`: texture 0 scorch (ExplosionPool's, `glow` = its embers' energy at
## first), 1 splat (frost / web). Pooled (the oldest is reused), fading over DECAL_LIFE.
func _decal(at: Vector3, n: Vector3, size: float, tex: int, tint: Color, glow: float) -> void:
	if n == Vector3.ZERO:
		return
	stats.decals += 1
	used["decal_scorch" if tex == 0 else "decal_splat"] = true
	# the oldest decal of that texture (each keeps its texture, see _init)
	var e: Dictionary = {}
	var best := -1.0
	for c: Dictionary in _decals:
		if int(c.tex) != tex:
			continue
		var age := 1e9 if float(c.life) <= 0.0 else float(c.t)  # a free one first, else the oldest
		if age > best:
			best = age
			e = c
	var d: Decal = e.node
	var y := n.normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	d.global_transform = Transform3D(Basis(y, randf() * TAU) * Basis(x, y, z), at)
	d.size = Vector3(size, 0.9, size)
	d.emission_energy = glow
	d.modulate = tint
	d.visible = true
	e.t = 0.0
	e.life = DECAL_LIFE
	e.a = tint.a
	e.glow = glow


func _step_decals(dt: float) -> void:
	for e: Dictionary in _decals:
		if float(e.life) <= 0.0:
			continue
		var d: Decal = e.node
		e.t = float(e.t) + dt
		var t: float = e.t
		if t >= float(e.life):
			e.life = 0.0
			d.visible = false
			continue
		d.modulate.a = float(e.a) * (1.0 - smoothstep(float(e.life) * 0.4, float(e.life), t))
		if float(e.glow) > 0.0:
			d.emission_energy = float(e.glow) * exp(-t * 2.0)


## Decals currently shown (tests).
func decals_on() -> int:
	return _decals.filter(func(e: Dictionary) -> bool: return (e.node as Decal).visible).size()


# ------------------------------------------------------------------ shared resources

static func _mat(key: String) -> Material:
	if not _shared.has("mat_" + key):
		var m: Material
		match key:
			"fire":
				m = ExplosionFX._mat("fire")  # the explosion's flame puffs (same pipeline, already warmed)
			"haze":
				var sm := ShaderMaterial.new()
				sm.shader = _SHIMMER
				sm.set_shader_parameter("strength", 0.018)
				sm.set_shader_parameter("tint", Color(1, 0.9, 0.8))
				sm.set_shader_parameter("tint_amount", 0.04)
				m = sm
			_:
				var sm := ShaderMaterial.new()
				sm.shader = {"glow": _GLOW, "smoke": _SMOKE, "streak": _STREAK, "strand": _STRAND, "beam": _BEAM}[key]
				m = sm
		_shared["mat_" + key] = m
	return _shared["mat_" + key]


static func _quad() -> QuadMesh:
	if not _shared.has("quad"):
		_shared["quad"] = QuadMesh.new()
	return _shared["quad"]


## Every material of the effect (the warm-up / tests).
static func materials() -> Array[Material]:
	var out: Array[Material] = []
	for k in LAYER_NAMES + ["beam"]:
		out.append(_mat(k))
	return out


## The splat decal (frost rime, web glue): a white blotch with ragged edges and droplets, tinted by the decal.
static func splat_texture() -> Texture2D:
	if not _shared.has("splat"):
		var n := 96
		var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
		var fn := FastNoiseLite.new()
		fn.seed = 11
		fn.frequency = 0.06
		fn.fractal_octaves = 4
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var drops := []
		for k in 14:
			var a := rng.randf() * TAU
			drops.append([Vector2(cos(a), sin(a)) * rng.randf_range(0.55, 0.9), rng.randf_range(0.04, 0.1)])
		var half := n * 0.5
		for y in n:
			for x in n:
				var p := Vector2(x - half + 0.5, y - half + 0.5) / half
				var nz := fn.get_noise_2d(x, y)
				var al := 1.0 - smoothstep(0.35, 0.6, p.length() + nz * 0.25)
				for dr in drops:
					al = maxf(al, 1.0 - smoothstep((dr[1] as float) * 0.6, dr[1] as float, p.distance_to(dr[0])))
				var streak := 0.75 + 0.25 * fn.get_noise_2d(x * 3.0 + 200.0, y * 3.0)
				img.set_pixel(x, y, Color(streak, streak, streak, clampf(al, 0.0, 1.0) * 0.95))
		img.generate_mipmaps()
		_shared["splat"] = ImageTexture.create_from_image(img)
	return _shared["splat"]
