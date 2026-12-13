extends RefCounted
## Distant horizon for the remake looks (replaces the old single hill ring): layered ranges at several depths
## around the playable area, all far outside it, drawn only (no collision, no WorldObj: radar, picking and the
## game never see them), hidden in the classic look (main.gd `_remake_overlays`, via d.backdrop_node).
##
##   var root := HorizonArt.build(planet, center, radius, d)   # d = EnvironmentArt.build() dictionary
##
## Depth layers (distances in units of the play radius R, heights as elevation angles seen from the centre, so
## they look alike on every planet size):
##   A  badlands   1.22..2.1 R   low eroded hummocks and terraced knolls; the first rows sit just under the
##                                 ground plane (it ends at 1.35 R) so the floor runs on without a seam
##   B  mesas      2.0..3.1 R    flat-topped mesas, stepped cliffs with jagged eroded edges, talus aprons
##   C  mountains  3.0..4.7 R    ridged range with peaks and saddles, coarser mesh (its LOD)
##   D  far range  (sky)          the farthest range is an impostor painted by the sky shader (alien_sky)
## Each band is a polar height field split into angular sectors (frustum culling keeps ~1/3 of them), with a
## resolution that drops with distance. Structures (ruins, masts with blinking beacons, city towers on planet 2)
## stand on the bands. One shader (horizon_terrain) for all: strata rock, dusty ledges, cliff streaks, and the
## aerial perspective into the sky's haze colour (SkyArt), capped so silhouettes stay readable.

const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const TextureBaker := preload("res://scripts/art/texture_baker.gd")
const SkyArt := preload("res://scripts/art/sky_art.gd")
const SHADER := preload("res://shaders/horizon_terrain.gdshader")

const SECTORS := 12
## [name, inner u, outer u, angular segments, radial rows]
const BANDS := [["A", 1.22, 2.1, 640, 16], ["B", 2.0, 3.1, 448, 16], ["C", 3.0, 4.7, 448, 14]]

const PRESETS := {
	1: {"rock_a": Color(0.6, 0.45, 0.32), "rock_b": Color(0.4, 0.29, 0.21), "rock_dark": Color(0.17, 0.12, 0.1),
		"dust": Color(0.66, 0.54, 0.4), "moss": Color(0.3, 0.28, 0.2), "moss_amount": 0.0, "strata": 0.3,
		"bad": 0.03, "mesa": 0.075, "mtn": 0.2, "mesa_cover": 0.55, "terrace": 5.0, "haze_k": 0.2, "haze_max": 0.7,
		"structures": "outpost"},
	2: {"rock_a": Color(0.56, 0.36, 0.3), "rock_b": Color(0.38, 0.24, 0.21), "rock_dark": Color(0.16, 0.1, 0.1),
		"dust": Color(0.6, 0.43, 0.36), "moss": Color(0.3, 0.22, 0.2), "moss_amount": 0.0, "strata": 0.45,
		"bad": 0.025, "mesa": 0.06, "mtn": 0.17, "mesa_cover": 0.45, "terrace": 4.0, "haze_k": 0.15, "haze_max": 0.62,
		"structures": "city"},
	4: {"rock_a": Color(0.36, 0.38, 0.33), "rock_b": Color(0.22, 0.24, 0.21), "rock_dark": Color(0.09, 0.1, 0.09),
		"dust": Color(0.3, 0.33, 0.22), "moss": Color(0.18, 0.26, 0.13), "moss_amount": 0.8, "strata": 0.25,
		"bad": 0.035, "mesa": 0.07, "mtn": 0.21, "mesa_cover": 0.4, "terrace": 3.0, "haze_k": 0.2, "haze_max": 0.7,
		"structures": "ruins"},
}


## Presets other games register under their own ids (AGE levels: AgeEnvArt, ids >= 100; same keys).
static var EXTRA := {}


static func preset(planet: int) -> Dictionary:
	return PRESETS.get(planet, EXTRA.get(planet, PRESETS[1]))


## Builds the horizon root (a Node3D at `center`, y = 0) for a play area of radius `radius` (metres).
static func build(planet: int, center: Vector3, radius: float, d := {}) -> Node3D:
	var p := preset(planet)
	var t0 := Time.get_ticks_usec()
	var root := Node3D.new()
	root.name = "Horizon"
	root.position = Vector3(center.x, 0.0, center.z)
	var mat := material(planet, radius, d)
	var hf := HeightField.new(planet, radius, p)
	for band: Array in BANDS:
		_build_band(root, hf, band, mat)
	var st := _structures(planet, hf, p)
	if st:
		var mi := MeshInstance3D.new()
		mi.name = "Structures"
		mi.mesh = st
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	root.set_meta("build_ms", (Time.get_ticks_usec() - t0) / 1000.0)
	# nearest geometry from the centre: the first band's front row (structures stand from 1.6 R out)
	root.set_meta("inner_radius", radius * float(BANDS[0][1]))
	d["horizon_material"] = mat
	return root


## The shared material (one pipeline for terrain and structures).
static func material(planet: int, radius: float, d := {}) -> ShaderMaterial:
	var p := preset(planet)
	var sp := SkyArt.preset(planet)
	TextureBaker.bake_all()
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("noise_tex", load(TextureBaker.NOISE_PATH))
	m.set_shader_parameter("normal_tex", load(TextureBaker.NORMAL_PATH))
	m.set_shader_parameter("rock_a", p.rock_a)
	m.set_shader_parameter("rock_b", p.rock_b)
	m.set_shader_parameter("rock_dark", p.rock_dark)
	m.set_shader_parameter("dust_color", p.dust)
	m.set_shader_parameter("moss_color", p.moss)
	m.set_shader_parameter("moss_amount", p.moss_amount)
	m.set_shader_parameter("strata_freq", p.strata)
	m.set_shader_parameter("haze_color", d.get("haze_color", sp.haze))
	m.set_shader_parameter("mie_color", sp.mie)
	# haze_k per play radius, but near the scene fog's density (the ground plane's fog meets the first band)
	var env: Environment = d.get("environment")
	var fog := env.fog_density if env else 0.0
	m.set_shader_parameter("haze_density", maxf(fog * 0.6, p.haze_k / maxf(radius, 1.0)))
	m.set_shader_parameter("haze_max", p.haze_max)
	var sun: DirectionalLight3D = d.get("sun")
	if sun:
		m.set_shader_parameter("sun_dir", Basis.from_euler(sun.rotation).z)
	m.set_shader_parameter("window_amount", 0.12 if p.structures == "city" else 0.0)
	return m


# ------------------------------------------------------------------ height field

## Terrain height (metres, centre-relative x / z) of the horizon bands: elevation-angle profiles times distance.
class HeightField:
	var R: float
	var p: Dictionary
	var n_bad := FastNoiseLite.new()
	var n_mesa := FastNoiseLite.new()
	var n_edge := FastNoiseLite.new()
	var n_mtn := FastNoiseLite.new()
	var n_det := FastNoiseLite.new()

	func _init(planet: int, radius: float, preset_: Dictionary) -> void:
		R = radius
		p = preset_
		for k in 5:
			var n: FastNoiseLite = [n_bad, n_mesa, n_edge, n_mtn, n_det][k]
			n.seed = planet * 101 + k * 17
			n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			n.frequency = 1.0
			n.fractal_type = FastNoiseLite.FRACTAL_FBM
			n.fractal_octaves = 4
		n_mtn.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		n_mtn.fractal_octaves = 5
		n_edge.fractal_octaves = 3
		n_det.fractal_octaves = 3

	static func win(u: float, a: float, b: float, c: float, e: float) -> float:
		return smoothstep(a, b, u) * (1.0 - smoothstep(c, e, u))

	static func terrace(v: float, steps: float) -> float:
		var s := v * steps
		var f := s - floorf(s)
		return (floorf(s) + smoothstep(0.55, 0.95, f)) / steps

	func height(x: float, z: float) -> float:
		var r := sqrt(x * x + z * z)
		var u := r / R
		var px := x / R
		var pz := z / R
		var e := 0.0
		# A: badlands (terraced hummocks)
		var wa := win(u, 1.3, 1.45, 1.85, 2.1)
		if wa > 0.0:
			var b := clampf(n_bad.get_noise_2d(px * 5.0, pz * 5.0) * 0.8 + 0.45, 0.0, 1.0)
			e = maxf(e, p.bad * terrace(b * b, 3.0) * wa)
		# B: mesas: a threshold on low noise roughened by an edge noise -> flat tops, stepped cliffs
		var wb := win(u, 1.85, 2.15, 2.85, 3.1)
		if wb > 0.0:
			var m := n_mesa.get_noise_2d(px * 2.2, pz * 2.2) + n_edge.get_noise_2d(px * 11.0, pz * 11.0) * 0.18
			var th: float = 0.5 - p.mesa_cover
			var top := smoothstep(th - 0.02, th + 0.06, m)
			var apron := smoothstep(th - 0.3, th + 0.02, m) * 0.25
			var lvl := 0.75 + 0.25 * terrace(clampf(m - th + 0.5, 0.0, 1.0), p.terrace / 2.0)
			e = maxf(e, p.mesa * maxf(top * lvl, apron) * wb)
		# C: mountains: massifs (low-frequency mass) carved by ridges and gullies, jagged crests, a few ledges
		var wc := win(u, 2.85, 3.3, 4.2, 4.7)
		if wc > 0.0:
			var mass := clampf(n_bad.get_noise_2d(px * 0.45 + 50.0, pz * 0.45) * 0.75 + 0.5, 0.0, 1.0)
			var ridge := clampf(n_mtn.get_noise_2d(px * 0.9, pz * 0.9) * 0.5 + 0.5, 0.0, 1.0)
			var det := n_det.get_noise_2d(px * 7.0, pz * 7.0) * 0.5 + 0.5
			var m := (0.2 + pow(mass, 1.3)) * (0.3 + 0.7 * ridge) + 0.1 * det
			m = lerpf(m, terrace(m, 7.0), 0.3)
			e = maxf(e, p.mtn * m * wc)
		# the floor: under the ground plane (a square, 2.7 R wide) out to its corners, then gently rolling
		var fl := -0.35 + n_det.get_noise_2d(px * 3.0, pz * 3.0) * 0.006 * r * smoothstep(1.95, 2.3, u)
		return fl + e * r


static func _build_band(root: Node3D, hf: HeightField, band: Array, mat: Material) -> void:
	var segs: int = band[3]
	var rows: int = band[4]
	var u0: float = band[1]
	var u1: float = band[2]
	# rows closer together at the front, where the band is seen at a lower angle
	var radii := PackedFloat32Array()
	for i in rows + 1:
		var t := float(i) / rows
		radii.append(hf.R * lerpf(u0, u1, t * (0.6 + 0.4 * t)))
	var pts := PackedVector3Array()
	pts.resize((rows + 1) * segs)
	for i in rows + 1:
		for j in segs:
			var a := TAU * j / segs
			var x := cos(a) * radii[i]
			var z := sin(a) * radii[i]
			pts[i * segs + j] = Vector3(x, hf.height(x, z), z)
	# grid normals (central differences, wrapping around the ring)
	var nrm := PackedVector3Array()
	nrm.resize(pts.size())
	for i in rows + 1:
		for j in segs:
			var jl := (j - 1 + segs) % segs
			var jr := (j + 1) % segs
			var il := maxi(i - 1, 0)
			var ir := mini(i + 1, rows)
			var ta := pts[i * segs + jr] - pts[i * segs + jl]
			var tr := pts[ir * segs + j] - pts[il * segs + j]
			var n := tr.cross(ta).normalized()
			if n.y < 0.0:
				n = -n
			nrm[i * segs + j] = n
	var per := segs / SECTORS
	for s in SECTORS:
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var cols := PackedColorArray()
		var idx := PackedInt32Array()
		var w := per + 1
		for i in rows + 1:
			for k in w:
				var j := (s * per + k) % segs
				verts.append(pts[i * segs + j])
				norms.append(nrm[i * segs + j])
				cols.append(Color(0, 0, 0, 0))
		for i in rows:
			for k in per:
				var a := i * w + k
				var b := a + 1
				var c := a + w + 1
				var e := a + w
				# clockwise seen from above = front faces up (Godot's winding)
				idx.append_array(PackedInt32Array([a, c, b, a, e, c]))
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_COLOR] = cols
		arr[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.name = "%s%d" % [band[0], s]
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		root.add_child(mi)


# ------------------------------------------------------------------ structures

const PAINT := {"concrete": Color(0.5, 0.48, 0.45), "rust": Color(0.42, 0.25, 0.17), "metal": Color(0.33, 0.34, 0.35),
	"dark": Color(0.18, 0.17, 0.17), "stone": Color(0.52, 0.44, 0.36), "green_roof": Color(0.32, 0.4, 0.33),
	"beacon": Color(1.0, 0.18, 0.08)}


static func _structures(planet: int, hf: HeightField, p: Dictionary) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = planet * 4409 + 7
	var R := hf.R
	match p.structures:
		"outpost":
			# planet 1: antenna masts and a dish array on the mesas, ruined towers, a wrecked hull in the badlands
			for k in 4:
				_mast(st, hf, rng, TAU * (0.08 + k * 0.23) + rng.randf_range(-0.2, 0.2), R * rng.randf_range(2.2, 2.7), R * 0.11)
			for k in 3:
				_dish(st, hf, TAU * (0.3 + k * 0.05), R * 2.45, R * 0.035)
			for k in 5:
				_ruin_tower(st, hf, rng, TAU * rng.randf(), R * rng.randf_range(1.7, 2.6), R * rng.randf_range(0.05, 0.1))
			_wreck(st, hf, TAU * 0.62, R * 1.75, R * 0.12)
		"city":
			# planet 2, Tiph-Ether: the rest of the city beyond the walls: towers with setbacks, pyramids (the
			# local roofs), domes, spires with beacons, clustered in two districts
			for district: float in [0.15, 0.58]:
				for k in 9:
					var a := TAU * (district + rng.randf_range(-0.07, 0.07))
					var r := R * rng.randf_range(2.1, 2.9)
					match k % 4:
						0, 1:
							_tower(st, hf, rng, a, r, R * rng.randf_range(0.16, 0.36))
						2:
							_pyramid(st, hf, a, r, R * rng.randf_range(0.09, 0.15))
						3:
							_dome(st, hf, a, r, R * rng.randf_range(0.06, 0.1))
				for k in 2:
					_mast(st, hf, rng, TAU * (district + rng.randf_range(-0.05, 0.05)), R * rng.randf_range(2.2, 2.7), R * 0.24)
			for k in 4:
				_ruin_tower(st, hf, rng, TAU * rng.randf(), R * rng.randf_range(1.7, 2.4), R * rng.randf_range(0.04, 0.08))
		"ruins":
			# planet 4: overgrown ruins, broken arches and a lone relay mast in the wild
			for k in 7:
				_ruin_tower(st, hf, rng, TAU * rng.randf(), R * rng.randf_range(1.6, 2.6), R * rng.randf_range(0.05, 0.1))
			for k in 3:
				_arch(st, hf, rng, TAU * rng.randf(), R * rng.randf_range(1.7, 2.3), R * 0.06)
			_mast(st, hf, rng, TAU * 0.4, R * 2.5, R * 0.12)
	st.generate_normals()
	return st.commit()


## Ground height under a footprint (the lowest of its centre and corners, so it never floats).
static func _ground(hf: HeightField, c: Vector2, half: float) -> float:
	var h := hf.height(c.x, c.y)
	for o in [Vector2(half, half), Vector2(-half, half), Vector2(half, -half), Vector2(-half, -half)]:
		h = minf(h, hf.height(c.x + o.x, c.y + o.y))
	return h


static func _polar(a: float, r: float) -> Vector2:
	return Vector2(cos(a) * r, sin(a) * r)


## An axis-aligned box rotated by `yaw` around its centre column; `kind` = vertex alpha (0.5 structure, 1 beacon).
static func _box(st: SurfaceTool, c: Vector3, size: Vector3, yaw: float, col: Color, kind := 0.5) -> void:
	var b := Basis(Vector3.UP, yaw)
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var corners := []
	for y in [0.0, size.y]:
		for v in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz)]:
			corners.append(c + b * Vector3(v.x, y, v.y))
	var faces := [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7]]
	_quads(st, corners, faces, col, kind)


static func _quads(st: SurfaceTool, v: Array, faces: Array, col: Color, kind: float) -> void:
	var cc := Color(col.r, col.g, col.b, kind)
	for f: Array in faces:
		for t in [[f[0], f[2], f[1]], [f[0], f[3], f[2]]]:
			for i: int in t:
				st.set_color(cc)
				st.add_vertex(v[i])


## A tapered prism / cylinder: `n` sides, bottom radius r0, top radius r1, optional jagged (broken) top.
static func _prism(st: SurfaceTool, c: Vector3, n: int, r0: float, r1: float, h: float, col: Color,
		jag := 0.0, rng: RandomNumberGenerator = null, cap := true) -> void:
	var v := []
	for k in n:
		var a := TAU * k / n
		v.append(c + Vector3(cos(a) * r0, 0.0, sin(a) * r0))
	for k in n:
		var a := TAU * k / n
		var hh := h - (rng.randf() * jag * h if rng and jag > 0.0 else 0.0)
		v.append(c + Vector3(cos(a) * r1, hh, sin(a) * r1))
	var faces := []
	for k in n:
		var k2 := (k + 1) % n
		faces.append([k, n + k, n + k2, k2])
	_quads(st, v, faces, col, 0.5)
	if cap:
		var top := c + Vector3(0, h - jag * h * 0.5, 0)
		var cc := Color(col.r, col.g, col.b, 0.5)
		for k in n:
			var k2 := (k + 1) % n
			for p in [top, v[n + k2], v[n + k]]:
				st.set_color(cc)
				st.add_vertex(p)


static func _mast(st: SurfaceTool, hf: HeightField, rng: RandomNumberGenerator, a: float, r: float, h: float) -> void:
	var c2 := _polar(a, r)
	var w := h * 0.035
	var base := Vector3(c2.x, _ground(hf, c2, w * 2.0) - 0.5, c2.y)
	_prism(st, base, 4, w * 1.6, w * 0.4, h, PAINT.rust)
	for k in 4:  # cross arms
		var y := h * (0.35 + 0.15 * k)
		_box(st, base + Vector3(0, y, 0), Vector3(w * (6.0 - k), w * 0.4, w * 0.4), a + rng.randf() * 0.4, PAINT.metal)
	_box(st, base + Vector3(0, h, 0), Vector3(w * 1.4, w * 1.4, w * 1.4), 0.0, PAINT.beacon, 1.0)
	_box(st, base + Vector3(0, h * 0.62, 0), Vector3(w * 1.1, w * 1.1, w * 1.1), 0.0, PAINT.beacon, 1.0)


static func _dish(st: SurfaceTool, hf: HeightField, a: float, r: float, s: float) -> void:
	var c2 := _polar(a, r)
	var base := Vector3(c2.x, _ground(hf, c2, s) - 0.3, c2.y)
	_prism(st, base, 6, s * 0.25, s * 0.15, s * 1.2, PAINT.metal)
	# the dish: an inverted cone tilted towards the centre's sky
	var tilt := Basis(Vector3(-sin(a), 0, cos(a)), 0.7)
	var top := base + Vector3(0, s * 1.2, 0)
	var n := 10
	var cc := Color(PAINT.concrete.r, PAINT.concrete.g, PAINT.concrete.b, 0.5)
	for k in n:
		var a0 := TAU * k / n
		var a1 := TAU * (k + 1) / n
		var p0 := top + tilt * Vector3(cos(a0) * s, s * 0.35, sin(a0) * s)
		var p1 := top + tilt * Vector3(cos(a1) * s, s * 0.35, sin(a1) * s)
		for p in [top, p0, p1, top, p1, p0]:
			st.set_color(cc)
			st.add_vertex(p)


static func _ruin_tower(st: SurfaceTool, hf: HeightField, rng: RandomNumberGenerator, a: float, r: float, h: float) -> void:
	var c2 := _polar(a, r)
	var w := h * rng.randf_range(0.18, 0.3)
	var base := Vector3(c2.x, _ground(hf, c2, w) - 0.5, c2.y)
	var col: Color = PAINT.stone if rng.randf() < 0.6 else PAINT.concrete
	_prism(st, base, 6, w, w * 0.8, h, col, 0.45, rng, false)
	# a broken wall stub beside it
	_box(st, base + Vector3(w * 1.5, 0, 0).rotated(Vector3.UP, rng.randf() * TAU), Vector3(w * 2.5, h * 0.3, w * 0.35), rng.randf() * TAU, col)


static func _wreck(st: SurfaceTool, hf: HeightField, a: float, r: float, l: float) -> void:
	var c2 := _polar(a, r)
	var base := Vector3(c2.x, _ground(hf, c2, l * 0.3) - l * 0.08, c2.y)
	var b := Basis(Vector3.UP, a + 0.8) * Basis(Vector3.BACK, 0.22)
	# a long wedge hull nosed into the ground, a broken fin
	var v := [Vector3(-l * 0.5, 0, -l * 0.12), Vector3(l * 0.5, 0, 0), Vector3(-l * 0.5, 0, l * 0.12),
		Vector3(-l * 0.5, l * 0.16, 0), Vector3(l * 0.1, l * 0.05, 0)]
	for i in v.size():
		v[i] = base + b * v[i]
	_quads(st, v, [[0, 3, 4, 1], [1, 4, 3, 2], [2, 3, 0, 0]], PAINT.dark, 0.5)
	_box(st, base + b * Vector3(-l * 0.35, l * 0.14, 0), Vector3(l * 0.15, l * 0.18, l * 0.02), a + 0.8, PAINT.rust)


static func _tower(st: SurfaceTool, hf: HeightField, rng: RandomNumberGenerator, a: float, r: float, h: float) -> void:
	var c2 := _polar(a, r)
	var w := h * rng.randf_range(0.18, 0.28)
	var y := _ground(hf, c2, w) - 0.5
	var yaw := rng.randf() * TAU
	var col: Color = [PAINT.concrete, PAINT.stone, PAINT.metal][rng.randi() % 3]
	var hh := h
	for k in 3:  # setbacks
		var seg := hh * (0.55 if k < 2 else 1.0)
		_box(st, Vector3(c2.x, y, c2.y), Vector3(w, seg, w * 0.85), yaw, col)
		y += seg
		hh -= seg
		w *= 0.7
		if hh <= 0.5:
			break
	_prism(st, Vector3(c2.x, y, c2.y), 4, w * 0.3, w * 0.05, h * 0.18, PAINT.metal)
	_box(st, Vector3(c2.x, y + h * 0.18, c2.y), Vector3(w * 0.12, w * 0.12, w * 0.12), 0.0, PAINT.beacon, 1.0)


static func _pyramid(st: SurfaceTool, hf: HeightField, a: float, r: float, s: float) -> void:
	var c2 := _polar(a, r)
	var base := Vector3(c2.x, _ground(hf, c2, s) - 0.5, c2.y)
	_box(st, base, Vector3(s * 1.2, s * 0.45, s * 1.2), a, PAINT.stone)
	_prism(st, base + Vector3(0, s * 0.45, 0), 4, s * 0.95, 0.05, s * 1.1, PAINT.green_roof)


static func _dome(st: SurfaceTool, hf: HeightField, a: float, r: float, s: float) -> void:
	var c2 := _polar(a, r)
	var base := Vector3(c2.x, _ground(hf, c2, s) - 0.5, c2.y)
	var rings := 4
	var y := 0.0
	var rad := s
	for k in rings:
		var t1 := float(k + 1) / rings
		var r1 := s * cos(t1 * PI * 0.5)
		var y1 := s * 0.8 * sin(t1 * PI * 0.5)
		_prism(st, base + Vector3(0, y, 0), 10, rad, maxf(r1, 0.01), y1 - y, PAINT.concrete, 0.0, null, k == rings - 1)
		y = y1
		rad = r1


static func _arch(st: SurfaceTool, hf: HeightField, rng: RandomNumberGenerator, a: float, r: float, s: float) -> void:
	var c2 := _polar(a, r)
	var base := Vector3(c2.x, _ground(hf, c2, s) - 0.5, c2.y)
	var yaw := rng.randf() * TAU
	var off := Basis(Vector3.UP, yaw) * Vector3(s * 0.6, 0, 0)
	_box(st, base - off, Vector3(s * 0.25, s * 1.3, s * 0.25), yaw, PAINT.stone)
	_box(st, base + off, Vector3(s * 0.25, s * 0.8, s * 0.25), yaw, PAINT.stone)  # the broken pier
	_box(st, base - off * 0.4 + Vector3(0, s * 1.2, 0), Vector3(s * 0.9, s * 0.2, s * 0.25), yaw, PAINT.stone)


# ------------------------------------------------------------------ shader warm-up

## Shader warm-up (ShaderWarmup): one band sector with the horizon material, placed in the warm-up's world
## viewport (`place` = its grid placer), so the pipeline is compiled even when the game starts in the classic look.
static func add_warmup(host: Node, place: Callable, slot: int) -> MeshInstance3D:
	var env: Dictionary = host.get("_env_art") if host.get("_env_art") is Dictionary else {}
	var mat: Material = env.get("horizon_material")
	var node: Node3D = env.get("backdrop_node")
	if mat == null or node == null:
		return null
	var src := node.get_node_or_null("A0") as MeshInstance3D
	if src == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "HorizonWarmup"
	mi.mesh = src.mesh
	mi.material_override = mat
	mi.scale = Vector3.ONE * 0.01
	place.call(mi, slot)
	return mi
