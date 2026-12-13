extends Node3D
## AGE street lamps (user request 2026-10-11: "at night the road is hardly visible"): in the remake look the
## segment repeaters that line the roads (M1_00's GROPOTO coral trees, M2_00's GROPOTO2 seed pods; AgeMain
## .build_repeaters) are drawn as tall, worn sodium street lamps in the rust-glow style, and light the road at
## dusk / night. Only with the rust-glow city (user decision 2026-10-11): built where AgeCityArt is (M1_00; M2_00's
## seed pods have no city and stay plants), shown while Display.rust_glow_city is on (F3 swaps trees <-> lamps
## live; off = the remade trees as before). Attached by AgeEnvArt after the city; `grade()` from AgeEnvArt.update
## (also notices the city toggle), `refresh()` from AgeEnvArt.set_classic.
## Rules: visuals only. The repeater nodes stay (same objects, positions, count; they never collide: the original
## places them as scenery, README "Segments are not walls"); only their art scene's "Detail" model is hidden
## (meta "art_suppressed", age_g3_driver.gd). F2 (classic) draws the original pool of sprites exactly as before
## (the host shows RepeaterPool, hides Repeaters) and none of this.
## Drawing (cheap for ~630 lamps): per 48 m chunk MultiMeshes of the full lamp (3 variants, to NEAR_RANGE), of a
## low lamp beyond (to FAR_RANGE) and of the low lamp as the shadow caster; per 64 m chunk camera-facing halos
## (age_lamp_halo.gdshader); the lens (age_lamp.gdshader) lit from dusk. The light on the ground and the lower
## facades is a baked field (`field`: each steadily lit lamp's falloff under its head, screen-summed, 1.5 m
## texels) read by age_ground.gdshader / age_city.gdshader
## (lamp_field / lamp_rect / lamp_light), plus LIGHTS real OmniLights (no shadows) on the lamps nearest the camera
## for everything else (objects, creatures, the lamps themselves); those skip the ground and the city (they carry
## the field: GROUND_LAYER). A few lamps are dead (DEAD), a few failing (FLICKER; lamp_state in age_lamp.gdshader).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Mats := preload("res://scripts/art/materials.gd")
const LENS_SHADER := preload("res://games/age/shaders/age_lamp.gdshader")
const HALO_SHADER := preload("res://games/age/shaders/age_lamp_halo.gdshader")

## The repeated models drawn as lamps (the level's road-lining repeaters).
const LAMP_MODELS := ["GROPOTO", "GROPOTO2"]
const HEIGHT := 8.1           # lantern height (m)
const ARM := 2.5              # reach of the arm over the road (m)
const CHUNK := 64.0
const NEAR_RANGE := 120.0
const NEAR_CHUNK := 48.0
const FAR_RANGE := 950.0
const TEXEL := 1.5            # light field texel (m)
const FIELD_R := 21.0         # light falloff radius (m)
const POOL_H := 6.5           # falloff shape: a point light this high over the ground
const DEAD := 0.04
const FLICKER := 0.05
const LIGHTS := 4
const LIGHT_RANGE := 13.0
## Render layer of the ground and the city while the lamps are on: lit by the field, not by the real lights.
const GROUND_LAYER := 1 << 19
const SODIUM := Color(1.0, 0.6, 0.27)
## Light on the ground / facades at full night (x the field, 0..~0.9).
const ENERGY := 1.6

var env: Node
var host: Node
## [{pos: Vector3 (foot), dir: Vector3 (arm, unit, xz), k: float (0 dead), flicker: bool, seed: float, variant: int,
##   node: Node3D (the repeater)}]
var lamps: Array = []
var enabled := true
var active := false
## 0 day .. 1 night: how lit the lamps are (from AgeEnvArt's palette night and sun height).
var on_k := 0.0
var field: ImageTexture
var field_image: Image   # the field's pixels (RH; tests: field_at)
var field_rect := Vector4(0, 0, 0.001, 0.001)
var lens_mat: ShaderMaterial
var halo_mat: ShaderMaterial
var lights: Array[OmniLight3D] = []
var stats := {}
var build_ms := 0.0
var _mesh_full: Array[ArrayMesh] = []
var _mesh_low: ArrayMesh
var _cam_at := Vector3(INF, INF, INF)
var _cam_t := 0
var _layered: Array = []   # [GeometryInstance3D, its own layers]


## True when the host's level has repeaters of a lamp model.
## (User decision 2026-10-11: the lamps belong to the rust-glow city: only where AgeCityArt is built, and shown
## only while Display.rust_glow_city is on; off: the remade trees as before.)
static func wants(p_env: Node) -> bool:
	if p_env.get("city") == null:
		return false
	var p_host: Node = p_env.get("host")
	var r: Node = p_host.get("repeaters")
	if r == null:
		return false
	for n in r.get_children():
		if _is_lamp_node(n):
			return true
	return false


static func _is_lamp_node(n: Node) -> bool:
	return String(n.get_meta("model", n.name)).to_upper() in LAMP_MODELS


static func attach(p_env: Node) -> Node3D:
	var t0 := Time.get_ticks_usec()
	var l: Node3D = load("res://games/age/scripts/art/age_street_lamps.gd").new()
	l.name = "StreetLamps"
	l.env = p_env
	l.host = p_env.get("host")
	p_env.add_child(l)
	l._build()
	l.build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	l.stats["build_ms"] = snappedf(l.build_ms, 0.1)
	print_verbose("AgeStreetLamps: %s" % l.stats)
	return l


# ------------------------------------------------------------------ build

func _build() -> void:
	var t := Time.get_ticks_usec()
	_collect()
	stats["collect_ms"] = snappedf((Time.get_ticks_usec() - t) / 1000.0, 0.1)
	var over := 0
	for l in lamps:
		over += 1 if road_at(_xf(l) * Vector3(ARM, 0, 0)) > 0.5 or road_at(_xf(l) * Vector3(ARM + 2.0, 0, 0)) > 0.5 else 0
	stats["heads_over_road"] = over
	t = Time.get_ticks_usec()
	lens_mat = ShaderMaterial.new()
	lens_mat.shader = LENS_SHADER
	halo_mat = ShaderMaterial.new()
	halo_mat.shader = HALO_SHADER
	halo_mat.render_priority = 1
	_make_meshes()
	stats["mesh_ms"] = snappedf((Time.get_ticks_usec() - t) / 1000.0, 0.1)
	t = Time.get_ticks_usec()
	_build_chunks()
	stats["chunks_ms"] = snappedf((Time.get_ticks_usec() - t) / 1000.0, 0.1)
	t = Time.get_ticks_usec()
	_bake_field()
	stats["field_ms"] = snappedf((Time.get_ticks_usec() - t) / 1000.0, 0.1)
	for i in LIGHTS:
		var o := OmniLight3D.new()
		o.name = "LampLight%d" % i
		o.light_color = SODIUM
		o.omni_range = LIGHT_RANGE
		o.omni_attenuation = 1.4
		o.shadow_enabled = false
		o.light_specular = 0.6
		o.light_cull_mask = 0xFFFFF & ~GROUND_LAYER
		o.visible = false
		add_child(o)
		lights.append(o)
	var nd := 0
	var nf := 0
	for l in lamps:
		nd += 1 if l.k == 0.0 else 0
		nf += 1 if l.flicker else 0
	stats.merge({"lamps": lamps.size(), "dead": nd, "flicker": nf, "field": field.get_size() if field else Vector2.ZERO})


## The lamps: every repeater of a lamp model; the arm toward the road: the side where the ground's drawn road
## mask (GroundDetail.lane, what the ground shader paints as road) has more road within 9 m.
func _collect() -> void:
	var rep: Node = host.get("repeaters")
	var nodes: Array = []
	for n in rep.get_children():
		if _is_lamp_node(n):
			nodes.append(n)
	_load_road_mask()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7301
	var grid := {}
	for i in nodes.size():
		var p: Vector3 = (nodes[i] as Node3D).position
		var key := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))
		if not grid.has(key):
			grid[key] = []
		grid[key].append(i)
	for i in nodes.size():
		var p: Vector3 = (nodes[i] as Node3D).position
		# the line: toward the nearest other repeater (they stand every 100 / 150 units = 6.25 / 9.4 m)
		var best := INF
		var along := Vector3.ZERO
		var c := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				for j in grid.get(c + Vector2i(dx, dy), []):
					if j == i:
						continue
					var q: Vector3 = (nodes[j] as Node3D).position
					var d := Vector2(q.x - p.x, q.z - p.z).length_squared()
					if d < best:
						best = d
						along = Vector3(q.x - p.x, 0, q.z - p.z)
		# segments run along x or z: snap (a corner lamp's nearest neighbour can stand on the crossing line)
		along = Vector3(signf(along.x), 0, 0) if absf(along.x) >= absf(along.z) else Vector3(0, 0, signf(along.z))
		if along == Vector3.ZERO:
			along = Vector3.FORWARD
		var side := along.cross(Vector3.UP).normalized()
		var dir := side if _road_score(p, side) >= _road_score(p, -side) else -side
		if _road_score(p, dir) < 0.5 and maxf(_road_score(p, along), _road_score(p, -along)) > 1.0:
			dir = along if _road_score(p, along) >= _road_score(p, -along) else -along   # the line ends at a road
		var r := rng.randf()
		var k := 0.0 if r < DEAD else rng.randf_range(0.82, 1.08)
		var fl := r >= DEAD and r < DEAD + FLICKER
		var v := rng.randf()
		lamps.append({"pos": Vector3(p.x, 0.0, p.z), "dir": dir, "k": k, "flicker": fl, "seed": rng.randf(),
			"variant": 0 if v < 0.68 else (1 if v < 0.9 else 2), "node": nodes[i]})


var _lane := PackedByteArray()
var _road_org := Vector2.ZERO
var _road_w := 0
var _road_h := 0
var _road_tx := 0.5


## The ground detail's lane mask (GroundDetail.lane: the roads the ground shader paints, road where > 0.5).
func _load_road_mask() -> void:
	var gd: Node = env.get("ground_detail")
	if gd == null:
		return
	_lane = gd.get("lane")
	_road_org = gd.get("origin")
	_road_w = int(gd.get("gw"))
	_road_h = int(gd.get("gh"))
	_road_tx = GroundDetail.TEXEL


## Road (0..1) of the ground's lane mask at a world point.
func road_at(p: Vector3) -> float:
	var x := int(floorf((p.x - _road_org.x) / _road_tx))
	var y := int(floorf((p.z - _road_org.y) / _road_tx))
	if x < 0 or y < 0 or x >= _road_w or y >= _road_h or _lane.size() < _road_w * _road_h:
		return 0.0
	return _lane[y * _road_w + x] / 255.0


func _road_score(p: Vector3, side: Vector3) -> float:
	var s := 0.0
	for d in [1.5, 3.0, 4.5, 6.0, 9.0]:
		s += road_at(p + side * d)
	return s


## Ground-plane transform of a lamp: local +x = the arm.
func _xf(l: Dictionary) -> Transform3D:
	var x: Vector3 = l.dir
	var z := x.cross(Vector3.UP).normalized()
	return Transform3D(Basis(x, Vector3.UP, -z).orthonormalized(), l.pos)


func _build_chunks() -> void:
	var nch := 0
	# near / far / shadow per 48 m chunk (the visibility ranges measure to the chunk's centre), halos per 64 m
	var groups := _group(NEAR_CHUNK)
	for key in groups:
		var idx: Array = groups[key]
		var c := Vector3((key.x + 0.5) * NEAR_CHUNK, 0, (key.y + 0.5) * NEAR_CHUNK)
		for v in 3:
			var sel := idx.filter(func(i: int) -> bool: return int(lamps[i].variant) == v)
			if sel.is_empty():
				continue
			_mmi("Lamps_%d_%d_v%d" % [key.x, key.y, v], _mesh_full[v], sel, c, 0.0, NEAR_RANGE, 0, null)
		_mmi("LampsFar_%d_%d" % [key.x, key.y], _mesh_low, idx, c, NEAR_RANGE, FAR_RANGE, 0, null)
		# sun / moon shadows from the low lamp (the shadow pass would draw every full lamp twice per split)
		_mmi("LampsShadow_%d_%d" % [key.x, key.y], _mesh_low, idx, c, 0.0, NEAR_RANGE, 2, null)
		nch += 1
	groups = _group(CHUNK)
	for key in groups:
		var c := Vector3((key.x + 0.5) * CHUNK, 0, (key.y + 0.5) * CHUNK)
		var lit: Array = groups[key].filter(func(i: int) -> bool: return float(lamps[i].k) > 0.0)
		if not lit.is_empty():
			var q := QuadMesh.new()
			q.size = Vector2.ONE
			var h := _mmi("LampHalos_%d_%d" % [key.x, key.y], q, lit, c, 0.0, FAR_RANGE, 0, halo_mat, true)
			h.extra_cull_margin = 24.0
	stats["chunks"] = nch


func _group(size: float) -> Dictionary:
	var groups := {}
	for i in lamps.size():
		var l: Dictionary = lamps[i]
		var key := Vector2i(floori(l.pos.x / size), floori(l.pos.z / size))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(i)
	return groups


## shadow: 0 off, 2 shadows only.
func _mmi(nm: String, mesh: Mesh, idx: Array, c: Vector3, r0: float, r1: float, shadow: int, mat: Material,
		halo := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = idx.size()
	for j in idx.size():
		var l: Dictionary = lamps[idx[j]]
		var xf := _xf(l)
		if halo:
			xf = Transform3D(Basis.IDENTITY, xf * Vector3(ARM, HEIGHT - 0.12, 0) - c)
		else:
			xf.origin -= c
		mm.set_instance_transform(j, xf)
		mm.set_instance_custom_data(j, Color(float(l.k), 1.0 if l.flicker else 0.0, float(l.seed), 0.0))
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	mi.position = c
	if mat:
		mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_begin = r0
	mi.visibility_range_end = r1
	if r0 > 0.0:
		mi.visibility_range_begin_margin = 8.0
	mi.visibility_range_end_margin = 8.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	add_child(mi)
	return mi


## The light field: each lit lamp's ground falloff under its head (a point light POOL_H up, cut at FIELD_R),
## blended "screen"-wise (1 - (1 - a)(1 - b): overlapping pools add up and saturate below 1) by Image.blend_rect.
func _bake_field() -> void:
	var lo := Vector2(INF, INF)
	var hi := -lo
	var heads: Array = []
	for l in lamps:
		if float(l.k) <= 0.0 or l.flicker:
			continue   # dead: no light; failing: only its own lens / halo / real light flicker (no steady pool)
		var h := _xf(l) * Vector3(ARM, 0, 0)
		heads.append([Vector2(h.x, h.z), float(l.k)])
		lo = Vector2(minf(lo.x, h.x), minf(lo.y, h.z))
		hi = Vector2(maxf(hi.x, h.x), maxf(hi.y, h.z))
	if heads.is_empty():
		return
	lo -= Vector2.ONE * (FIELD_R + TEXEL * 2.0)
	hi += Vector2.ONE * (FIELD_R + TEXEL * 2.0)
	var w := int(ceil((hi.x - lo.x) / TEXEL))
	var h := int(ceil((hi.y - lo.y) / TEXEL))
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBAH)
	img.fill(Color(0, 0, 0, 1))
	var kr := int(ceil(FIELD_R / TEXEL))
	var ks := kr * 2 + 1
	# three kernels (lamp brightness bands), peak ~0.5: neighbours 6 m apart add up toward ~0.9 under the line
	var kernels: Array[Image] = []
	for b in 3:
		var peak: float = [0.42, 0.5, 0.57][b]
		var k := Image.create_empty(ks, ks, false, Image.FORMAT_RGBAH)
		for y in ks:
			for x in ks:
				var d := Vector2(x - kr, y - kr).length() * TEXEL
				var e := pow(POOL_H * POOL_H / (POOL_H * POOL_H + d * d), 1.5) * (1.0 - smoothstep(FIELD_R * 0.6, FIELD_R, d))
				k.set_pixel(x, y, Color(1, 1, 1, clampf(e * peak, 0.0, 1.0)))
		kernels.append(k)
	var full := Rect2i(0, 0, ks, ks)
	for e in heads:
		var p: Vector2 = e[0]
		var b := clampi(int((float(e[1]) - 0.82) / 0.26 * 3.0), 0, 2)
		var at := Vector2i(roundi((p.x - lo.x) / TEXEL) - kr, roundi((p.y - lo.y) / TEXEL) - kr)
		img.blend_rect(kernels[b], full, at)
	img.convert(Image.FORMAT_RH)
	field_image = img
	field = ImageTexture.create_from_image(img)
	field_rect = Vector4(lo.x, lo.y, 1.0 / (w * TEXEL), 1.0 / (h * TEXEL))


## Field value (0..1) at a world point (tests).
func field_at(p: Vector3) -> float:
	if field_image == null:
		return 0.0
	var img := field_image
	var u := (p.x - field_rect.x) * field_rect.z
	var v := (p.z - field_rect.y) * field_rect.w
	if u <= 0.0 or v <= 0.0 or u >= 1.0 or v >= 1.0:
		return 0.0
	return img.get_pixel(int(u * img.get_width()), int(v * img.get_height())).r


## The side of the road from a lamp's foot (its arm's direction); for tools.
func road_side_at(p: Vector3) -> Vector3:
	var best := INF
	var dir := Vector3.RIGHT
	for l in lamps:
		var d := (l.pos as Vector3).distance_squared_to(Vector3(p.x, 0, p.z))
		if d < best:
			best = d
			dir = l.dir
	return dir


# ------------------------------------------------------------------ meshes

## The lamp meshes: loaded from MESH_DIR (saved by `save_meshes()`, tests/age_lamps_shot.tscn --build) when their
## generation matches MESH_GEN, else built here (~60 ms); the lens surface takes this level's lens material.
const MESH_DIR := "res://games/age/art/meshes/"
const MESH_GEN := 1


func _make_meshes() -> void:
	var names := ["street_lamp_0", "street_lamp_1", "street_lamp_2", "street_lamp_low"]
	var got: Array[ArrayMesh] = []
	for nm in names:
		var path: String = MESH_DIR + nm + ".res"
		var m: ArrayMesh = load(path) as ArrayMesh if ResourceLoader.exists(path) else null
		if m == null or int(m.get_meta("gen", 0)) != MESH_GEN:
			got.clear()
			break
		got.append(m)
	if got.is_empty():
		got = build_meshes()
		stats["meshes"] = "built"
	else:
		stats["meshes"] = "loaded"
	for m in got:
		for i in m.get_surface_count():
			if m.surface_get_name(i) == "lens":
				m.surface_set_material(i, lens_mat)
	_mesh_full = [got[0], got[1], got[2]]
	_mesh_low = got[3]


## Builds the three full lamps and the far lamp (lens surface without a material).
static func build_meshes() -> Array[ArrayMesh]:
	var mats := {"lens": null}
	for key in ["grime_paint", "rust", "grime_steel", "grime_concrete", "rubber", "paint"]:
		mats[key] = Mats.get_mat(key)
	var out: Array[ArrayMesh] = []
	for v in 4:
		var k := MeshKit.new()
		if v < 3:
			_lamp(k, v)
		else:
			_lamp_low(k)
		var m := k.commit(mats)
		m.set_meta("gen", MESH_GEN)
		out.append(m)
	return out


## Writes the lamp meshes to MESH_DIR (run after changing `_lamp` / `_lamp_low`, with MESH_GEN raised).
static func save_meshes() -> void:
	var names := ["street_lamp_0", "street_lamp_1", "street_lamp_2", "street_lamp_low"]
	var ms := build_meshes()
	for i in ms.size():
		ResourceSaver.save(ms[i], MESH_DIR + names[i] + ".res", ResourceSaver.FLAG_COMPRESS)


## Triangles of a mesh (tools; reads the arrays back: slow).
static func tris(m: ArrayMesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		n += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


const MUSTARD := Color(0.6, 0.44, 0.16)
const OCHRE := Color(0.52, 0.32, 0.14)
const RUST_RED := Color(0.42, 0.17, 0.09)
const SOOT := Color(0.16, 0.14, 0.12)


## The full lamp (local +x = the arm over the road, foot at the origin). Variants: 0 the standard mustard pole with
## a box lantern; 1 rust-red, a second short arm behind with a stencilled district board; 2 an older riveted
## gunmetal pole with a round cowl lantern.
static func _lamp(k, v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7310 + v
	var paint: Color = [MUSTARD, RUST_RED, Color(0.3, 0.3, 0.29)][v]
	var r0 := 0.15
	var r1 := 0.09
	# footing: a chipped concrete plinth, a steel base plate with four nuts, a little sand drifted at its foot
	k.push_tint(Color(0.5, 0.47, 0.42))
	k.box("grime_concrete", Vector3(0, 0.17, 0), Vector3(0.62, 0.34, 0.62), 0.04)
	k.pop_tint()
	k.push_tint(Color(0.3, 0.28, 0.26))
	k.box("grime_steel", Vector3(0, 0.36, 0), Vector3(0.4, 0.04, 0.4), 0.01)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		k.cyl("grime_steel", Vector3(cos(a) * 0.15, 0.38, sin(a) * 0.15), 0.025, 0.025, 0.035, 6)
	k.pop_tint()
	# pole: tapered octagon in two sections with a collar; hazard bands at the bottom; paint worn to rust higher up
	k.push_tint(paint)
	k.cyl("grime_paint", Vector3(0, 0.38, 0), r0, lerpf(r0, r1, 0.45), 3.4, 8, false, false)
	k.cyl("grime_paint", Vector3(0, 3.78, 0), lerpf(r0, r1, 0.45) - 0.008, r1, HEIGHT - 3.78 - 0.05, 8, false, false)
	k.pop_tint()
	k.push_tint(paint.darkened(0.25))
	k.cyl("grime_paint", Vector3(0, 3.7, 0), lerpf(r0, r1, 0.45) + 0.02, lerpf(r0, r1, 0.45) + 0.02, 0.12, 8)
	k.pop_tint()
	for i in 5:   # hazard bands (worn): black / yellow
		k.push_tint(Color(0.07, 0.065, 0.06) if i % 2 == 0 else Color(0.8, 0.6, 0.08))
		k.cyl("grime_paint", Vector3(0, 0.42 + i * 0.13, 0), r0 + 0.004, r0 + 0.003, 0.13, 8, false, false)
		k.pop_tint()
	# rust bloom over the lower pole and a long run-off streak
	k.push_tint(RUST_RED.darkened(0.1))
	k.cyl("rust", Vector3(0, 1.1, 0), r0 + 0.002, r0 - 0.004, 0.45, 8, false, false)
	k.pop_tint()
	# access hatch with bolts, a stencilled number plate
	k.push(Transform3D(Basis.IDENTITY, Vector3(-r0 - 0.005, 1.35, 0)))
	k.push_tint(paint.darkened(0.15))
	k.box("grime_paint", Vector3(0, 0, 0), Vector3(0.03, 0.34, 0.14), 0.005)
	k.pop_tint()
	k.push_tint(Color(0.25, 0.23, 0.2))
	for y in [-0.15, 0.15]:
		k.box("grime_steel", Vector3(-0.018, y, 0), Vector3(0.012, 0.02, 0.02))
	k.pop_tint()
	k.pop()
	k.push(Transform3D(Basis.IDENTITY, Vector3(0, 2.2, -0.13)))
	k.push_tint(Color(0.78, 0.72, 0.58))
	k.box("paint", Vector3.ZERO, Vector3(0.16, 0.24, 0.012), 0.004)
	k.pop_tint()
	k.push_tint(Color(0.1, 0.09, 0.08))
	for i in 3:   # stencil digits (invented: broken bars)
		k.box("paint", Vector3(-0.045 + i * 0.045, 0.03, -0.008), Vector3(0.022, 0.09, 0.004))
		k.box("paint", Vector3(-0.045 + i * 0.045, -0.07, -0.008), Vector3(0.03, 0.018, 0.004))
	k.pop_tint()
	k.pop()
	# cable run: a conduit from the ground up the back of the pole to a junction box, clamped; a cable on up
	var cx := -r0 - 0.04
	k.push_tint(Color(0.26, 0.25, 0.23))
	k.rod("grime_steel", Vector3(cx, 0.0, 0.07), Vector3(cx, 2.55, 0.07), 0.028, 6)
	for i in 4:
		k.box("grime_steel", Vector3(cx + 0.02, 0.6 + i * 0.55, 0.07), Vector3(0.07, 0.035, 0.08))
	k.pop_tint()
	k.push_tint(Color(0.34, 0.3, 0.26))
	k.box("grime_steel", Vector3(cx - 0.06, 2.85, 0.04), Vector3(0.16, 0.38, 0.28), 0.015)
	k.pop_tint()
	k.push_tint(RUST_RED)
	k.box("rust", Vector3(cx - 0.142, 2.7, 0.04), Vector3(0.008, 0.1, 0.2))
	k.pop_tint()
	k.push_tint(Color(0.07, 0.07, 0.07))
	var cab := []
	var rad := []
	for i in 9:
		var t := float(i) / 8.0
		var y := lerpf(3.05, HEIGHT - 0.25, t)
		var rr := lerpf(r0, r1, (y - 0.38) / (HEIGHT - 0.38))
		cab.append(Vector3(-rr - 0.02 - sin(t * 9.0) * 0.008, y, 0.05 + sin(t * 5.0) * 0.012))
		rad.append(0.014)
	k.tube("rubber", cab, rad, 5)
	for i in 4:   # cable ties
		k.box("rubber", cab[1 + i * 2], Vector3(0.05, 0.015, 0.05))
	k.pop_tint()
	# top: cap, elbow, the arm reaching over the road with a brace, a hanging cable loop
	k.push_tint(paint.darkened(0.1))
	k.cyl("grime_paint", Vector3(0, HEIGHT - 0.05, 0), r1 + 0.02, r1 + 0.01, 0.12, 8)
	var arm := [Vector3(0, HEIGHT - 0.35, 0), Vector3(0.05, HEIGHT + 0.02, 0), Vector3(0.45, HEIGHT + 0.16, 0),
		Vector3(ARM - 0.35, HEIGHT + 0.12, 0), Vector3(ARM - 0.05, HEIGHT + 0.06, 0)]
	k.tube("grime_paint", arm, [0.075, 0.07, 0.065, 0.06, 0.06], 8)
	k.rod("grime_paint", Vector3(0.0, HEIGHT - 1.25, 0), Vector3(1.2, HEIGHT + 0.12, 0), 0.03, 6)
	k.rod("grime_paint", Vector3(0.45, HEIGHT - 0.85, 0), Vector3(0.45, HEIGHT + 0.14, 0), 0.02, 5)
	k.pop_tint()
	k.push_tint(Color(0.06, 0.06, 0.06))
	var loop := []
	for i in 7:
		var t := float(i) / 6.0
		loop.append(Vector3(lerpf(0.2, ARM - 0.5, t), HEIGHT + 0.08 - sin(t * PI) * 0.35, 0.07))
	k.tube("rubber", loop, [0.012, 0.012, 0.012, 0.012, 0.012, 0.012, 0.012], 4)
	k.pop_tint()
	# lantern
	var hc := Vector3(ARM, HEIGHT, 0)
	if v == 2:
		# round cowl: a shallow riveted dome, the lens a disc under it
		k.push_tint(Color(0.24, 0.24, 0.23))
		k.push(Transform3D(Basis.IDENTITY, hc))
		k.lathe("grime_steel", [Vector2(0.36, -0.06), Vector2(0.34, 0.04), Vector2(0.24, 0.16), Vector2(0.06, 0.22), Vector2(0.0, 0.23)], 12, true)
		k.pop()
		k.pop_tint()
		k.push_tint(RUST_RED)
		k.cyl("rust", hc + Vector3(0, -0.09, 0), 0.37, 0.37, 0.04, 12, false)
		k.pop_tint()
		k.tint(Color(1, 1, 1), 1.0)
		k.push(Transform3D(Basis.IDENTITY, hc + Vector3(0, -0.1, 0)))
		k.lathe("lens", [Vector2(0.0, -0.08), Vector2(0.2, -0.06), Vector2(0.3, 0.0)], 12, true)
		k.pop()
		k.tint(Color(1, 1, 1), 0.0)
	else:
		# box lantern: a slanted hood, heat fins, a gasketed lens frame and the lens under it
		var lw := 0.86
		var ld := 0.36
		k.push_tint(paint.darkened(0.2) if v == 0 else Color(0.28, 0.27, 0.25))
		k.box("grime_paint", hc + Vector3(0, 0.02, 0), Vector3(lw, 0.16, ld), 0.02)
		k.prism("grime_paint", [Vector2(-lw * 0.5, -ld * 0.5), Vector2(lw * 0.5, -ld * 0.42), Vector2(lw * 0.5, ld * 0.42), Vector2(-lw * 0.5, ld * 0.5)].map(func(q: Vector2) -> Vector2: return q + Vector2(hc.x, hc.z)), hc.y + 0.1, hc.y + 0.17, true)
		k.pop_tint()
		k.push_tint(Color(0.22, 0.21, 0.2))
		for i in 4:
			k.box("grime_steel", hc + Vector3(-0.27 + i * 0.18, 0.2, 0), Vector3(0.025, 0.06, ld * 0.8))
		k.box("grime_steel", hc + Vector3(0, -0.07, 0), Vector3(lw - 0.04, 0.03, ld - 0.04))
		k.pop_tint()
		k.push_tint(SOOT)
		k.box("rust", hc + Vector3(lw * 0.5 - 0.02, 0.0, 0), Vector3(0.02, 0.14, ld * 0.9))
		k.pop_tint()
		k.tint(Color(1, 1, 1), 1.0)
		k.box("lens", hc + Vector3(0, -0.095, 0), Vector3(lw - 0.12, 0.03, ld - 0.1))
		k.tint(Color(0.8, 0.8, 0.8), 0.0)
		k.box("lens", hc + Vector3(0, -0.09, 0), Vector3(lw - 0.08, 0.02, ld - 0.07))
		k.tint(Color(1, 1, 1), 0.0)
	if v == 1:
		# a second short arm behind with a district board (invented stencil glyphs), a bird spike
		k.push_tint(paint)
		k.tube("grime_paint", [Vector3(0, HEIGHT - 1.6, 0), Vector3(-0.6, HEIGHT - 1.45, 0)], [0.04, 0.035], 6)
		k.pop_tint()
		k.push(Transform3D(Basis.IDENTITY, Vector3(-0.62, HEIGHT - 2.05, 0)))
		k.push_tint(Color(0.66, 0.5, 0.16))
		k.box("grime_paint", Vector3.ZERO, Vector3(0.04, 0.8, 0.5), 0.01)
		k.pop_tint()
		k.push_tint(Color(0.12, 0.1, 0.08))
		for i in 4:
			var y := 0.25 - i * 0.16
			k.box("paint", Vector3(0.024, y, -0.12 + (i % 2) * 0.05), Vector3(0.006, 0.07, 0.18 - (i % 3) * 0.04))
			k.box("paint", Vector3(-0.024, y, 0.08 - (i % 2) * 0.05), Vector3(0.006, 0.07, 0.14))
		k.pop_tint()
		k.push_tint(RUST_RED)
		k.box("rust", Vector3(0, -0.36, 0), Vector3(0.05, 0.06, 0.52))
		k.pop_tint()
		k.pop()
		k.push_tint(Color(0.3, 0.3, 0.3))
		for i in 5:
			k.rod("grime_steel", Vector3(0, HEIGHT + 0.07, 0), Vector3(cos(i * 1.25) * 0.08, HEIGHT + 0.2, sin(i * 1.25) * 0.08), 0.004, 3, false)
		k.pop_tint()
	# a sticker / poster scrap and a scorch on the pole, a tilted (repaired) section seam
	k.push_tint(Color(0.7, 0.62, 0.48))
	k.box("paint", Vector3(0, 1.8, r0 - 0.005), Vector3(0.13, 0.2, 0.012))
	k.pop_tint()
	k.push_tint(SOOT)
	k.cyl("rust", Vector3(0, 5.2, 0), lerpf(r0, r1, 0.62) + 0.003, lerpf(r0, r1, 0.66) + 0.003, 0.3, 8, false, false)
	k.pop_tint()


## The far lamp: a plain pole, arm and lantern (~70 triangles).
static func _lamp_low(k) -> void:
	k.push_tint(MUSTARD)
	k.cyl("grime_paint", Vector3(0, 0, 0), 0.16, 0.09, HEIGHT, 5, false, false)
	k.beam("grime_paint", Vector3(0, HEIGHT, 0), Vector3(ARM, HEIGHT + 0.08, 0), 0.12, 0.12)
	k.pop_tint()
	k.push_tint(Color(0.3, 0.24, 0.16))
	k.box("grime_paint", Vector3(ARM, HEIGHT + 0.05, 0), Vector3(0.86, 0.2, 0.36))
	k.pop_tint()
	k.tint(Color(1, 1, 1), 1.0)
	k.box("lens", Vector3(ARM, HEIGHT - 0.07, 0), Vector3(0.74, 0.03, 0.28))
	k.tint(Color(1, 1, 1), 0.0)


# ------------------------------------------------------------------ look, grade, lights

func set_enabled(on: bool) -> void:
	enabled = on
	refresh()


## Shows the lamps in the remake look (hides the repeaters' own art), the original art otherwise.
func refresh() -> void:
	active = _wanted()
	visible = active
	var cls := bool(env.get("classic"))
	for l in lamps:
		var n: Node = l.node
		if not is_instance_valid(n):
			continue
		n.set_meta("art_suppressed", active)
		var d := n.get_node_or_null("Detail") as Node3D
		if d:
			d.visible = not cls and not active
	_set_layers(active)
	grade()
	set_process(active)


## Shown: enabled (tools), the remake look and the rust-glow city on (F3 / Options; AgeCityArt.active).
func _wanted() -> bool:
	var city: Node = env.get("city")
	return enabled and not bool(env.get("classic")) and city != null and bool(city.get("active"))


## The ground and the city leave the real lights' layer while the lamps are on (they carry the field instead).
func _set_layers(on: bool) -> void:
	if on and _layered.is_empty():
		var list: Array[Node] = []
		var loader: Node = host.get("loader")
		var ground := loader.get_node_or_null("Ground") if loader else null
		if ground:
			list.append_array(ground.get_children())
		var gd: Node = env.get("ground_detail")
		if gd and gd.get("patch"):
			list.append(gd.get("patch"))
		var city: Node = env.get("city")
		if city:
			list.append_array(city.find_children("*", "GeometryInstance3D", true, false))
		for n in list:
			if n is GeometryInstance3D:
				_layered.append([n, (n as GeometryInstance3D).layers])
				(n as GeometryInstance3D).layers = GROUND_LAYER
	elif not on and not _layered.is_empty():
		for e in _layered:
			if is_instance_valid(e[0]):
				(e[0] as GeometryInstance3D).layers = int(e[1])
		_layered.clear()


## Lamp brightness for the clock (called at the end of AgeEnvArt.update): on from dusk, full at night, off by day.
func grade() -> void:
	if _wanted() != active:
		refresh()   # the city toggled (F3: AgeCityArt.refresh -> AgeEnvArt.update): swap trees <-> lamps live
		return
	var pal: Object = host.get("palette")
	var night := float(pal.get("weight")) / 32.0 if pal else 0.0
	var se := sin(deg_to_rad(float(env.get("sun_elevation"))))
	on_k = clampf(maxf(smoothstep(0.1, 0.45, night), (1.0 - smoothstep(0.0, 0.22, se)) * 0.85), 0.0, 1.0)
	var k := on_k if active else 0.0
	lens_mat.set_shader_parameter("lamp_on", k)
	halo_mat.set_shader_parameter("lamp_on", k)
	var e: Environment = env.get("environment")
	if e:
		halo_mat.set_shader_parameter("fog_k", e.fog_density * 0.6)
	var light := Color(SODIUM.r, SODIUM.g, SODIUM.b) * ENERGY * k
	var mats: Array = [env.get("ground_material")]
	var gd: Node = env.get("ground_detail")
	if gd and gd.get("ground_patch"):
		mats.append(gd.get("ground_patch"))
	var city: Node = env.get("city")
	if city and city.get("material"):
		mats.append(city.get("material"))
	for m in mats:
		if m == null:
			continue
		(m as ShaderMaterial).set_shader_parameter("lamp_field", field)
		(m as ShaderMaterial).set_shader_parameter("lamp_rect", field_rect)
		(m as ShaderMaterial).set_shader_parameter("lamp_light", Vector3(light.r, light.g, light.b))
	for o in lights:
		o.visible = active and k > 0.02
	_cam_at = Vector3(INF, INF, INF)


## A lamp's light (0..~1.1) like the lamp shaders' lamp_state (the real lights follow the lens).
static func lamp_state(k: float, flicker: bool, seed: float, t: float) -> float:
	if not flicker:
		return k
	var tt := t + seed * 97.0
	var burst := 1.0 if _hash(floorf(tt * 0.7)) >= 0.62 else 0.0
	var drop := 1.0 if _hash(floorf(tt * 13.0) + seed * 17.0) >= 0.45 else 0.0
	var off := 1.0 if _hash(floorf(tt * 0.35) + 5.0) >= 0.9 else 0.0
	var buzz := 0.9 + 0.1 * sin(tt * 120.0)
	return k * lerpf(buzz, lerpf(0.12, 1.0, drop), burst) * (1.0 - off * 0.88)


static func _hash(n: float) -> float:
	var v := sin(n * 127.1 + 311.7) * 43758.5453
	return v - floorf(v)


var _light_lamps: Array = []


func _process(_delta: float) -> void:
	if not active or on_k <= 0.02:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	_cam_t += 1
	if cp.distance_squared_to(_cam_at) > 4.0 or _cam_t > 30:
		_cam_t = 0
		_cam_at = cp
		# the lit lamps nearest the camera (a linear pass over ~800 lamps: ~0.1 ms, only when the camera moved 2 m)
		var best: Array = []
		for l in lamps:
			if float(l.k) <= 0.0:
				continue
			var d := (l.pos as Vector3).distance_squared_to(Vector3(cp.x, 0, cp.z))
			if best.size() < LIGHTS or d < best[-1][0]:
				best.append([d, l])
				best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
				if best.size() > LIGHTS:
					best.resize(LIGHTS)
		_light_lamps = best.map(func(e: Array) -> Dictionary: return e[1])
		for i in lights.size():
			if i < _light_lamps.size():
				lights[i].global_position = _xf(_light_lamps[i]) * Vector3(ARM, HEIGHT - 0.35, 0)
	var t := Time.get_ticks_msec() / 1000.0
	for i in lights.size():
		if i < _light_lamps.size():
			var l: Dictionary = _light_lamps[i]
			lights[i].light_energy = 2.2 * on_k * lamp_state(float(l.k), bool(l.flicker), float(l.seed), t)
			lights[i].visible = true
		else:
			lights[i].visible = false


## Shader warm-up (AgeEnvArt._warm_up): one full lamp, a low one and a halo with this level's materials.
func warmup_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for m in [_mesh_full[0], _mesh_low]:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.scale = Vector3.ONE * 0.1
		out.append(mi)
	var q := MeshInstance3D.new()
	q.mesh = QuadMesh.new()
	q.material_override = halo_mat
	out.append(q)
	return out
