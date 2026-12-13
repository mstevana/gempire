class_name HazardFX
extends Node3D
## Remake addition: a visual effect on every object whose "player near" trigger (ACTION 97, fired every tick
## while the player is inside the box |dx|, |dz| < model radius + NEAR_MARGIN, main.gd `_game_tick`) harms
## the player, so the hazard can be seen before it hurts (the original shows nothing until it does).
##
## The set comes from the trigger data (not a hard-coded list): an ACTION trigger with param 97, keyed by an
## object index (key < 0) or an object id (key > 0), whose whole script segment (hidden branches included)
## changes a stat for the worse and never refills or asks (no STAT_SET, no yes/no prompt, no STAT_ADD on
## shield / oxygen / life / charge). The first harmful stat op picks the look:
##   STAT_SUB life / shield / charge -> "electric": lightning crackling across the object's top and arcing up
##                                       from it (the floor plates), a few stray arcs reach out to the edge of
##                                       the damage box, and a flickering blue-white light;
##   STAT_SUB oxygen                  -> "gas":  drifting sickly yellow-green haze in the damage box;
##   STAT_ADD temperature             -> "heat": rising orange glow and a heat shimmer (screen distortion);
##   STAT_SUB temperature             -> "cold": sinking pale blue frost mist.
## A warning message alone (planet 1 OBELISQU: "ZONE INTERDITE" and a sound, no stat change) is not a hazard.
##
## One effect node per object, shared materials per look. An effect shows while its object is present (not
## hidden, not in the store) and its trigger can still fire (an id-keyed trigger needs the object to still
## carry that id); it follows the object's position. Polled every frame (a handful of objects).
##
## Hook: main.gd `HazardFX.build(loader, GameState.world_data)` after the world is dressed.

## "player near" box margin, params +0x14 (1B7D:1D50..1E10); main.gd uses the same constant.
const NEAR_MARGIN := 50.0
const LIFE := 3
const SHIELD := 0
const OXYGEN := 2
const TEMPERATURE := 1
const CHARGE := 5
const HAZE_COLOR := {
	"gas": Color(0.56, 0.7, 0.2), "heat": Color(1.0, 0.42, 0.1), "cold": Color(0.7, 0.88, 1.0)}
const LIGHT_COLOR := {
	"electric": Color(0.6, 0.78, 1.0), "gas": Color(0.6, 0.9, 0.2), "heat": Color(1.0, 0.45, 0.15),
	"cold": Color(0.6, 0.8, 1.0)}

static var _materials := {}

## One entry per object: {obj: WorldObj, key: int, kind: String, node: Node3D, light: OmniLight3D,
## particles: Array[GPUParticles3D], half: float (box half size, metres)}
var effects: Array[Dictionary] = []
var _flicker := 0.0


## Builds the effects of a loaded world under `loader` and returns the node (null if there are none).
static func build(loader: WorldLoader, entities: Dictionary) -> HazardFX:
	var found := hazards(entities)
	if found.is_empty():
		return null
	var node := HazardFX.new()
	node.name = "HazardFX"
	loader.add_child(node)
	for key: int in found:
		for wo in loader.resolve(key):
			node._add(wo, key, String(found[key]))
	return node


## Box half size of the "player near" test in original units (main.gd `_game_tick`): the model radius
## (.3D header word 5, model+0x12) + params 0x14 (1B7D:1DB7..1DC3). PLATER / PLATEF / OBELISQU / NULOS: 1 + 50.
static func near_half(wo: WorldObj) -> float:
	return radius(wo) + float(GameState.params.get("collision_margin", NEAR_MARGIN))


## The original's model radius (Model3D.radius, header word 5) in original units; 0 without a model.
static func radius(wo: WorldObj) -> float:
	return float(wo.model.radius()) if wo.model else 0.0


## Visual half size in original units: the larger horizontal extent / 2 (the drawn plate, for the looks only).
static func half_size(wo: WorldObj) -> float:
	if wo.model == null or wo.model.vertices.is_empty():
		return 0.0
	var box := wo.model.aabb()
	return maxf(box.size.x, box.size.z) / Model3D.unit_scale / 2.0


## Harmful "player near" triggers of a world: trigger key (object index < 0 / object id > 0) -> look.
## `entities` = MONDE{n}{B,E}_entities.json.
static func hazards(entities: Dictionary) -> Dictionary:
	var code: PackedByteArray = String(entities.get("script_code_hex", "")).hex_decode()
	var triggers: Array = entities.get("triggers", [])
	var offsets: Array[int] = []
	for t in triggers:
		offsets.append(int(t.script_offset))
	offsets.sort()
	var out := {}
	for t in triggers:
		var key := int(t.key)
		if int(t.event_code) != EventVM.Ev.ACTION or int(t.param) != 97 or key == 0 or key == EventVM.WORLD_KEY:
			continue
		var start := int(t.script_offset)
		var stop := code.size()
		for o in offsets:
			if o > start:
				stop = o
				break
		var kind := _segment_kind(code, start, stop)
		if kind != "":
			out[key] = kind
	return out


static func _segment_kind(code: PackedByteArray, pc: int, stop: int) -> String:
	var kind := ""
	while pc < stop and pc < code.size():
		var op := code[pc]
		if not EventVM.OPLEN.has(op):
			break
		var a := pc + 1
		match op:
			0x0B, 0x26:
				return ""  # STAT_SET / yes-no prompt: a refill or a choice, not a hazard
			0x09:
				var s := code[a]
				if s == TEMPERATURE:
					kind = "heat" if kind == "" else kind
				elif s in [SHIELD, OXYGEN, LIFE, CHARGE]:
					return ""  # a refill
			0x0A:
				var s := code[a]
				if kind == "":
					if s in [LIFE, SHIELD, CHARGE]:
						kind = "electric"
					elif s == OXYGEN:
						kind = "gas"
					elif s == TEMPERATURE:
						kind = "cold"
		pc = a + int(EventVM.OPLEN[op])
	return kind


## Keys of the objects whose effect is showing (tests): object indices.
func shown() -> Array[int]:
	var out: Array[int] = []
	for e in effects:
		if e.node.visible:
			out.append(int(e.obj.index))
	return out


func _process(delta: float) -> void:
	_flicker -= delta
	var strike := _flicker <= 0.0
	if strike:
		_flicker = 0.05 + randf() * 0.04
	for e in effects:
		var wo: WorldObj = e.obj
		var on := not wo.hidden and not wo.in_store and (int(e.key) < 0 or wo.id == int(e.key))
		var n: Node3D = e.node
		if n.visible != on:
			n.visible = on
			for p: GPUParticles3D in e.particles:
				p.emitting = on
		if not on:
			continue
		var at := WorldLoader.to_godot(wo.pos)
		if not n.position.is_equal_approx(at):
			n.position = at
		var l: OmniLight3D = e.light
		if l and e.kind == "electric" and strike:
			l.light_energy = 0.15 if randf() < 0.3 else randf_range(0.8, 2.6)


func _add(wo: WorldObj, key: int, kind: String) -> void:
	var s := Model3D.unit_scale
	var half := near_half(wo) * s
	var n := Node3D.new()
	n.name = "Hazard_%d" % wo.index
	n.position = WorldLoader.to_godot(wo.pos)
	add_child(n)
	var e := {"obj": wo, "key": key, "kind": kind, "node": n, "light": null, "particles": [], "half": half}
	var top := 0.0
	if wo.model and not wo.model.vertices.is_empty():
		top = wo.model.aabb().end.y
	var light := OmniLight3D.new()
	light.light_color = LIGHT_COLOR[kind]
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 45.0
	light.distance_fade_length = 10.0
	match kind:
		"electric":
			var mi := MeshInstance3D.new()
			mi.name = "Bolts"
			# the bolts cover the drawn plate, the stray arcs reach the real box edge (radius 1 + 50: about
			# the plate's own edge for PLATER, twice the plate for PLATEF)
			mi.mesh = electric_mesh(minf(half_size(wo) * s, half), half, maxf(top, 0.06) + 0.025, float(wo.index))
			mi.material_override = material("electric")
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(mi)
			light.position.y = 0.6
			light.omni_range = half * 1.3
			light.light_energy = 1.5
		_:
			for p in haze(kind, half, float(wo.index), _enclosure_top(wo)):
				n.add_child(p)
				e.particles.append(p)
			light.position.y = 1.6
			light.omni_range = half * 1.4
			light.light_energy = {"gas": 0.25, "heat": 1.0, "cold": 0.4}[kind]
	n.add_child(light)
	e.light = light
	effects.append(e)


## Height (metres, above the object's origin) of the tallest other object standing on it (within 5 units):
## the house around a NULOS hazard marker. 0 when there is none.
func _enclosure_top(wo: WorldObj) -> float:
	var top := 0.0
	var loader := get_parent() as WorldLoader
	if loader == null:
		return 0.0
	for o in loader.objects:
		if o == wo or o.model == null or o.model.vertices.is_empty() or o.in_store:
			continue
		if absf(o.pos.x - wo.pos.x) < 5.0 and absf(o.pos.z - wo.pos.z) < 5.0:
			top = maxf(top, o.model.aabb().end.y + (wo.pos.y - o.pos.y) * Model3D.unit_scale)
	return top


## The shared material of a look ("electric", "gas", "heat", "cold", "shimmer"; "gas_out" etc.: the outside layers).
static func material(kind: String) -> ShaderMaterial:
	if not _materials.has(kind):
		var m := ShaderMaterial.new()
		match kind:
			"electric":
				m.shader = load("res://shaders/hazard_electric.gdshader")
			"shimmer":
				m.shader = load("res://shaders/hazard_shimmer.gdshader")
			_:
				m.shader = load("res://shaders/hazard_haze.gdshader")
				# "<look>_out": the seep / vent layers seen outside in daylight, denser than the fill
				var base := kind.trim_suffix("_out")
				var out := 1.9 if kind.ends_with("_out") else 1.0
				m.set_shader_parameter("haze_color", HAZE_COLOR[base])
				m.set_shader_parameter("density", {"gas": 0.4, "heat": 0.3, "cold": 0.4}[base] * out)
				m.set_shader_parameter("glow", {"gas": 0.15, "heat": 1.2, "cold": 0.25}[base])
		_materials[kind] = m
	return _materials[kind]


## Lightning mesh for a plate of half size `plate` inside a damage box of half size `box` (metres), `y` above
## the object's origin: one horizontal quad over the whole box (bolts across the plate, stray arcs out to the
## box edge) and three crossed vertical quads through the centre (arcs jumping up from the plate).
## UV = metres (x, z) on the quad / (along, height) on the arcs; COLOR = (plate/8, box/8, seed, mode).
static func electric_mesh(plate: float, box: float, y: float, seed: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sd := fposmod(seed * 0.618034, 1.0)
	var col := Color(plate / 8.0, box / 8.0, sd, 1.0)
	st.set_normal(Vector3.UP)
	st.set_color(col)
	var c := [Vector2(-box, -box), Vector2(box, -box), Vector2(box, box), Vector2(-box, box)]
	for k in [0, 1, 2, 0, 2, 3]:
		var p: Vector2 = c[k]
		st.set_uv(p)
		st.add_vertex(Vector3(p.x, y, p.y))
	var h := clampf(plate * 0.45, 0.6, 1.6)
	for i in 3:
		var a := PI * i / 3.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a)) * plate * 0.95
		col = Color(plate / 8.0, box / 8.0, fposmod(sd + 0.31 * (i + 1), 1.0), 0.0)
		st.set_color(col)
		st.set_normal(Vector3(-d.z, 0, d.x).normalized())
		var q := [[-d, Vector2(-plate * 0.95, 0)], [d, Vector2(plate * 0.95, 0)],
			[d + Vector3(0, h, 0), Vector2(plate * 0.95, h)], [-d + Vector3(0, h, 0), Vector2(-plate * 0.95, h)]]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_uv(q[k][1])
			st.add_vertex(q[k][0] + Vector3(0, y, 0))
	return st.commit()


## Particle haze for a damage box of half size `box` (metres) around the object's origin, `top` = height of
## whatever encloses it (the house over a NULOS marker; 0 = nothing). Layers, all with the look's material:
##   "fill": puffs filling the damage box (plus a heat shimmer layer for heat);
##   "seep": low puffs seeping out along the ground in a ring just past the box edge (seen from outside);
##   "vent": a plume rising from the top of the enclosing object (seen from afar), shimmer only for heat.
static func haze(kind: String, box: float, seed: float, top := 0.0) -> Array[GPUParticles3D]:
	var cold := kind == "cold"
	var rise := {"gas": 0.03, "heat": 0.35, "cold": -0.04}[kind] as float
	var hy := 0.35 if cold else 1.2
	var specs: Array[Dictionary] = [
		{"name": "fill", "mat": kind, "ext": Vector3(box * 0.8, hy, box * 0.8), "y": hy, "n": 36, "life": 6.0,
			"g": rise, "s": Vector2(1.6, 2.8)},
		{"name": "seep", "mat": kind + "_out", "ext": Vector3(box + 1.6, 0.2, box + 1.6), "ring": box + 0.3, "y": 0.25, "n": 56, "life": 5.0,
			"g": rise * 0.3, "s": Vector2(1.0, 2.0), "flat": true},
	]
	if kind == "heat":
		specs.append({"name": "fill_shimmer", "mat": "shimmer", "ext": Vector3(box * 0.8, hy, box * 0.8), "y": hy,
			"n": 18, "life": 2.2, "g": 0.5, "s": Vector2(1.0, 1.8)})
	if top > 1.0:
		specs.append({"name": "vent", "mat": kind + "_out", "ext": Vector3(0.25, 0.1, 0.25),
			"y": top, "n": 28, "life": 5.0, "g": 0.25 if cold else 0.5, "s": Vector2(1.6, 3.0), "grow": true})
		if kind == "heat":
			specs.append({"name": "vent_shimmer", "mat": "shimmer", "ext": Vector3(0.4, 0.2, 0.4),
				"y": top + 0.5, "n": 14, "life": 2.5, "g": 0.6, "s": Vector2(1.0, 2.0), "grow": true})
	var out: Array[GPUParticles3D] = []
	for i in specs.size():
		var sp: Dictionary = specs[i]
		var p := GPUParticles3D.new()
		p.name = "Haze_" + String(sp.name)
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = sp.ext
		if sp.has("ring"):  # only outside the box (not inside the house)
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
			pm.emission_ring_axis = Vector3.UP
			pm.emission_ring_height = sp.ext.y * 2.0
			pm.emission_ring_radius = sp.ext.x
			pm.emission_ring_inner_radius = float(sp.ring)
		pm.direction = Vector3(0, 1, 0)
		pm.spread = 180.0
		if sp.get("flat", false):
			pm.direction = Vector3(1, 0, 0)
			pm.flatness = 1.0
		pm.initial_velocity_min = 0.03
		pm.initial_velocity_max = 0.2
		pm.gravity = Vector3(0, float(sp.g), 0)
		pm.damping_min = 0.05
		pm.damping_max = 0.15
		pm.angle_min = -180.0
		pm.angle_max = 180.0
		pm.angular_velocity_min = -8.0
		pm.angular_velocity_max = 8.0
		pm.scale_min = sp.s.x
		pm.scale_max = sp.s.y
		if sp.get("grow", false):
			var c := Curve.new()
			c.add_point(Vector2(0, 0.4))
			c.add_point(Vector2(1, 2.0))
			var ct := CurveTexture.new()
			ct.curve = c
			pm.scale_curve = ct
		pm.color_ramp = _fade_ramp()
		p.process_material = pm
		p.amount = int(sp.n)
		p.lifetime = float(sp.life)
		p.preprocess = p.lifetime
		p.randomness = 0.5
		p.fixed_fps = 30
		p.seed = int(seed) * 7 + i
		p.use_fixed_seed = true
		p.position.y = float(sp.y)
		var e: Vector3 = sp.ext
		p.visibility_aabb = AABB(-e - Vector3(2, 1, 2), e * 2 + Vector3(4, 8, 4))
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var q := QuadMesh.new()
		q.material = material(String(sp.mat))
		p.draw_pass_1 = q
		out.append(p)
	return out


static var _ramp: GradientTexture1D


## Puffs fade in, hold, fade out.
static func _fade_ramp() -> GradientTexture1D:
	if _ramp == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.3, Color(1, 1, 1, 1))
		g.add_point(0.7, Color(1, 1, 1, 0.8))
		_ramp = GradientTexture1D.new()
		_ramp.gradient = g
	return _ramp
