class_name AgeCityArt
extends Node3D
## The "rust-glow city" (user request 2026-10-08): AGE's capital (M1_00, and the far layers + grade on M3_00, the
## arrival flight over it) dressed after the setting bible art/reference/rust_glow_setting.md: a lived-in
## vertical megacity at golden hour, used-future 1970s industrial, warm palette, thick aerial perspective.
## Scenery only, no gameplay change:
##   * nothing here has collision (MeshInstance3D / MultiMeshInstance3D only, no bodies, no shapes);
##   * solid-looking pieces stand only where the player can't drive: off the original road grid (AgeCollision's
##     carved cells) by SETBACK, clear of every object's footprint (CLEAR), of the event zones and of the segment
##     repeaters' lines (SEG_CLEAR), and beyond the map; over drivable cells only pieces above CLEARANCE (cables,
##     pipes, lantern strings, the rail loop, sky-bridges) and the wet film painted by the ground shader;
##   * the level data, objects, zones, roads, collision, movement, fog density and the clock are untouched; the
##     grade only recolours the existing day / night (AgeEnvArt.update -> grade()).
## Layers: near blocks (roadside facades: window grids, balconies, pipes, awnings, lanterns, neon, stencils, roof
## clutter, rooftop gardens and palms, haulers in yards), tall interior towers with crowns, sky-bridges, a rust-red
## elevated rail loop with a train, overhead cables / pipes across the streets, steam; far megastructures
## (cylinders, stacked discs, tiered and leaning slabs, stone-block giants), hazy silhouettes, domes and spires,
## floating mustard spheres and a ring-city on the horizon. Aerial perspective is in the material
## (age_city.gdshader), not in the scene fog.
## Close-up (2026-10-11): the front row's road faces carry real geometry within CLOSE_RANGE (instanced kits, one
## MultiMesh per kit and chunk): window surrounds with sills and hoods, bars and AC units, roller shutters,
## balconies with railings and brackets, fire escapes, pipe clamps, riveted repair plates; plus profiled cornices,
## floor ledges, parapets, sagging awnings on arms and sign brackets in the chunk meshes. Distant craft (red darting
## craft, capsule airships, haulers, a galleon, a colossal carrier, specks) cross the sky high up, moved in the
## vertex shader (no CPU cost, no gameplay, not on the radar).
## Cache: the built nodes are saved to CACHE_DIR keyed by the level data + GEN_VERSION + this script's source and
## loaded instead of rebuilding; a stale key rebuilds and overwrites.
## Toggle: Display.rust_glow_city (Options -> Display "Rust-glow city", default on; F3 in play), live; F2 (the
## classic look) never shows any of it.

const SHADER := preload("res://games/age/shaders/age_city.gdshader")
const TextureBaker := preload("res://scripts/art/texture_baker.gd")
## Levels: "full" = everything, "far" = far layers, spheres, ring-city and the grade only.
const LEVELS := {"M1_00": "full", "M3_00": "far"}
const TOGGLE_KEY := KEY_F3
const SETBACK := 2.5      # m between the road grid's free cells and any standing piece
const CLEAR := 3.5        # m around every object's footprint
const SEG_CLEAR := 1.6    # m around the segment-repeater lines (street plants / posts)
const CLEARANCE := 6.0    # m: the lowest point of anything over drivable ground
const TEX := 2.0          # placement mask texel (m)
const NEAR_EXT := 110.0   # m: the near blocks reach this far beyond the road grid
const CHUNK := 96.0       # m: near blocks are grouped in chunks this big (culling)
const DETAIL_RANGE := 260.0   # m: roof clutter, balconies' plants, lanterns fade out beyond this
const CLOSE_RANGE := 130.0    # m: the front row's close-up geometry (kits, clamps, ledges) is drawn within this
## Bump when the generator changes in a way the source hash can't see (exported builds have no source).
const GEN_VERSION := 2
const CACHE_DIR := "user://cache/age_city/"
const CACHE_KEEP := 4   # cache files kept per level
## Kits drawn with shadows (the others are too small to matter).
const KIT_SHADOW := ["win", "winb", "wina", "shop", "shopo", "balc", "escl", "escf", "escg"]

const PAINT := [
	[Color(0.6, 0.45, 0.17), 3.0],   # mustard
	[Color(0.56, 0.39, 0.2), 3.0],   # ochre
	[Color(0.7, 0.64, 0.52), 2.5],   # cream
	[Color(0.64, 0.56, 0.42), 2.5],   # sand
	[Color(0.46, 0.21, 0.12), 2.0],   # rust red
	[Color(0.5, 0.29, 0.19), 1.5],   # brick
	[Color(0.3, 0.24, 0.18), 1.5],   # soot brown
	[Color(0.29, 0.29, 0.28), 1.0],   # gunmetal
	[Color(0.62, 0.6, 0.53), 1.0],   # bone
]
const AWNING := [Color(0.62, 0.16, 0.08), Color(0.8, 0.36, 0.1), Color(0.78, 0.6, 0.16), Color(0.55, 0.42, 0.2),
	Color(0.5, 0.12, 0.08)]
const NEON := [Color(1.0, 0.18, 0.08), Color(1.0, 0.42, 0.08), Color(1.0, 0.7, 0.35), Color(1.0, 0.3, 0.12),
	Color(0.95, 0.55, 0.15)]
const RUST_RED := Color(0.47, 0.16, 0.09)
const GUNMETAL := Color(0.25, 0.24, 0.23)

## false: always build, never read or write the cache (tools measuring the build).
static var cache_enabled := true

var env: Node        # AgeEnvArt
var host: Node       # AgeMain
var mode := ""
var material: ShaderMaterial
var steam_material: ShaderMaterial
var active := false
var build_ms := 0.0
var stats := {}
## Godot-xz rectangles of the road grid's free cells (exact cell bounds) and of the objects' footprints (tests).
var drive_rects: Array[Rect2] = []
var footprints: Array[Rect2] = []
var _foot_top: Array[float] = []
var _rng := RandomNumberGenerator.new()
# placement mask (TEX texels): 1 = no standing piece allowed
var _org := Vector2.ZERO
var _w := 0
var _h := 0
var _mask := PackedByteArray()
var _sat := PackedInt32Array()
var _road_d := PackedFloat32Array()   # metres to the nearest drivable cell
var _occ := PackedFloat32Array()      # roof height of the placed piece per texel
var _near_rect := Rect2()
var _chunks := {}      # Vector2i -> [MB main, MB detail]
var _far: MB
var _sky: MB
var _rail: PackedVector3Array = PackedVector3Array()
var _rail_len := PackedFloat32Array()
var _train: Array[MeshInstance3D] = []
var _train_s := 0.0
var _train_f := 0.0
var _steam: Array[Transform3D] = []
var _towers: Array = []   # [Vector3 top centre, radius, height]
var _rd := RandomNumberGenerator.new()   # close-up detail: its own stream, so the layout is the same as before
var _kits := {}           # kit name -> ArrayMesh
var _close := {}          # chunk Vector2i -> {kit name: [Transform3D, Color, Transform3D, Color, ...]}
var _zone_rects: Array[Rect2] = []
var _segs: Array = []     # [Vector2 a, Vector2 b]: the segment-repeater lines (Godot xz)
var level := ""
var cache_hit := false
var cache_ms := 0.0       # cache load (hit) or save (miss) time
var cache_file := ""


static func wants(level: String) -> bool:
	return LEVELS.has(level)


## Builds the city for AgeEnvArt `p_env` (after its ground, sky and horizon) and adds it to the world.
static func attach(p_env: Node) -> AgeCityArt:
	var lv := String(p_env.get("level"))
	if not wants(lv):
		return null
	var t0 := Time.get_ticks_usec()
	var c := AgeCityArt.new()
	c.name = "AgeCityArt"
	c.level = lv
	c.env = p_env
	c.host = p_env.get("host")
	c.mode = LEVELS[lv]
	p_env.add_child(c)   # not under the loader: its children are the level's objects
	c._build()
	c.build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	print_verbose("AgeCityArt %s: %.0f ms (cache %s, %.0f ms) %s" % [lv, c.build_ms, "hit" if c.cache_hit else "miss",
		c.cache_ms, c.stats])
	return c


# ------------------------------------------------------------------ mesh builder

## Appends quads / boxes / prisms / tubes to packed arrays (one surface, the city material).
class MB:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var t := PackedVector2Array()
	var t2 := PackedVector2Array()
	var i := PackedInt32Array()

	## Quad a-b-c-d (any winding) facing `nrm`; uvs per corner.
	func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, nrm: Vector3, col: Color, ua: Vector2, ub: Vector2,
			uc: Vector2, ud: Vector2, k: float, s: float) -> void:
		var o := v.size()
		if (b - a).cross(d - a).dot(nrm) > 0.0:   # Godot: clockwise = front
			v.append_array([a, d, cc, b])
			t.append_array([ua, ud, uc, ub])
		else:
			v.append_array([a, b, cc, d])
			t.append_array([ua, ub, uc, ud])
		for _j in 4:
			n.append(nrm)
			c.append(col)
			t2.append(Vector2(k, s))
		i.append_array([o, o + 1, o + 2, o, o + 2, o + 3])

	func tri(a: Vector3, b: Vector3, cc: Vector3, nrm: Vector3, col: Color, k: float, s: float) -> void:
		var o := v.size()
		if (b - a).cross(cc - a).dot(nrm) > 0.0:
			v.append_array([a, cc, b])
		else:
			v.append_array([a, b, cc])
		for p in [a, b, cc]:
			n.append(nrm)
			c.append(col)
			t.append(Vector2(p.x + p.z, p.y))
			t2.append(Vector2(k, s))
		i.append_array([o, o + 1, o + 2])

	## Box standing on `p` (bottom centre), yaw about +Y; side kind `ks`, top kind `kt` (-1 = no top);
	## `skew` shifts the top (leaning slabs). Side uvs: metres along the face, world height.
	func box(p: Vector3, sx: float, sy: float, sz: float, yaw: float, col: Color, ks: float, kt: float, s: float,
			skew := Vector3.ZERO, bottom := false) -> void:
		var ex := Vector3(cos(yaw), 0.0, -sin(yaw)) * sx * 0.5
		var ez := Vector3(sin(yaw), 0.0, cos(yaw)) * sz * 0.5
		var b := [p - ex - ez, p + ex - ez, p + ex + ez, p - ex + ez]
		var up := Vector3(0.0, sy, 0.0) + skew
		var u := 0.0
		for j in 4:
			var b0: Vector3 = b[j]
			var b1: Vector3 = b[(j + 1) % 4]
			var l := b0.distance_to(b1)
			var nrm := (b1 - b0).cross(Vector3.UP).normalized()
			if nrm.dot((b0 + b1) * 0.5 - p) < 0.0:
				nrm = -nrm
			quad(b0, b1, b1 + up, b0 + up, nrm, col, Vector2(u, p.y), Vector2(u + l, p.y), Vector2(u + l, p.y + sy),
				Vector2(u, p.y + sy), ks, s)
			u += l
		if kt >= 0.0:
			var tp := [b[0] + up, b[1] + up, b[2] + up, b[3] + up]
			quad(tp[0], tp[1], tp[2], tp[3], Vector3.UP, col, Vector2(tp[0].x, tp[0].z), Vector2(tp[1].x, tp[1].z),
				Vector2(tp[2].x, tp[2].z), Vector2(tp[3].x, tp[3].z), kt, s)
		if bottom:
			quad(b[0], b[1], b[2], b[3], Vector3.DOWN, col, Vector2(b[0].x, b[0].z), Vector2(b[1].x, b[1].z),
				Vector2(b[2].x, b[2].z), Vector2(b[3].x, b[3].z), ks, s)

	## Prism / cylinder / cone: `sides` sides, radius r0 at the bottom, r1 at the top; a top cap unless r1 ~ 0.
	func prism(p: Vector3, sides: int, r0: float, r1: float, h: float, col: Color, ks: float, kt: float, s: float,
			phase := 0.0, bottom := false) -> void:
		var circ := TAU * maxf(r0, 0.1)
		for j in sides:
			var a0 := phase + TAU * j / sides
			var a1 := phase + TAU * (j + 1) / sides
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			var nrm := (d0 + d1).normalized()
			nrm = (nrm * h + Vector3(0.0, r0 - r1, 0.0)).normalized()
			var u0 := circ * j / sides
			var u1 := circ * (j + 1) / sides
			quad(p + d0 * r0, p + d1 * r0, p + d1 * r1 + Vector3(0.0, h, 0.0), p + d0 * r1 + Vector3(0.0, h, 0.0), nrm,
				col, Vector2(u0, p.y), Vector2(u1, p.y), Vector2(u1, p.y + h), Vector2(u0, p.y + h), ks, s)
			if kt >= 0.0 and r1 > 0.05:
				tri(p + Vector3(0.0, h, 0.0), p + d0 * r1 + Vector3(0.0, h, 0.0), p + d1 * r1 + Vector3(0.0, h, 0.0),
					Vector3.UP, col, kt, s)
			if bottom:
				tri(p, p + d0 * r0, p + d1 * r0, Vector3.DOWN, col, ks, s)

	## A tube from a to b (cables, pipes, truss members, masts, wheels); `caps` closes both ends.
	func tube(a: Vector3, b: Vector3, r: float, col: Color, k: float, s: float, sides := 4, caps := false) -> void:
		var ax := b - a
		var l := ax.length()
		if l < 0.001:
			return
		var dz := ax / l
		var ref := Vector3.UP if absf(dz.y) < 0.9 else Vector3.RIGHT
		var dx := dz.cross(ref).normalized()
		var dy := dx.cross(dz)
		var circ := TAU * r
		for j in sides:
			var a0 := TAU * j / sides
			var a1 := TAU * (j + 1) / sides
			var o0 := (dx * cos(a0) + dy * sin(a0)) * r
			var o1 := (dx * cos(a1) + dy * sin(a1)) * r
			var nrm := (o0 + o1).normalized()
			quad(a + o0, a + o1, b + o1, b + o0, nrm, col, Vector2(circ * j / sides, 0.0),
				Vector2(circ * (j + 1) / sides, 0.0), Vector2(circ * (j + 1) / sides, l), Vector2(circ * j / sides, l), k, s)
			if caps:
				tri(a, a + o0, a + o1, -dz, col, k, s)
				tri(b, b + o0, b + o1, dz, col, k, s)

	## A capped truncated cone from a (radius r0) to b (radius r1): craft hulls, noses, engine pods.
	func frustum(a: Vector3, b: Vector3, r0: float, r1: float, col: Color, k: float, s: float, sides := 8) -> void:
		var ax := b - a
		var l := ax.length()
		if l < 0.001:
			return
		var dz := ax / l
		var ref := Vector3.UP if absf(dz.y) < 0.9 else Vector3.RIGHT
		var dx := dz.cross(ref).normalized()
		var dy := dx.cross(dz)
		for j in sides:
			var a0 := TAU * j / sides
			var a1 := TAU * (j + 1) / sides
			var e0 := dx * cos(a0) + dy * sin(a0)
			var e1 := dx * cos(a1) + dy * sin(a1)
			var nrm := ((e0 + e1).normalized() * l + dz * (r0 - r1)).normalized()
			quad(a + e0 * r0, a + e1 * r0, b + e1 * r1, b + e0 * r1, nrm, col, Vector2(r0 * a0, 0.0), Vector2(r0 * a1, 0.0),
				Vector2(r1 * a1, l), Vector2(r1 * a0, l), k, s)
			if r0 > 0.02:
				tri(a, a + e0 * r0, a + e1 * r0, -dz, col, k, s)
			if r1 > 0.02:
				tri(b, b + e0 * r1, b + e1 * r1, dz, col, k, s)

	## A UV sphere (the floating spheres): rows x cols quads; uv in metres (around, up).
	func sphere(p: Vector3, r: float, rows: int, cols: int, col: Color, k: float, s: float) -> void:
		for y in rows:
			var t0 := PI * y / rows - PI * 0.5
			var t1 := PI * (y + 1) / rows - PI * 0.5
			for x in cols:
				var p0 := TAU * x / cols
				var p1 := TAU * (x + 1) / cols
				var q := [Vector3(cos(t0) * cos(p0), sin(t0), cos(t0) * sin(p0)), Vector3(cos(t0) * cos(p1), sin(t0), cos(t0) * sin(p1)),
					Vector3(cos(t1) * cos(p1), sin(t1), cos(t1) * sin(p1)), Vector3(cos(t1) * cos(p0), sin(t1), cos(t1) * sin(p0))]
				var nrm: Vector3 = (q[0] + q[1] + q[2] + q[3]).normalized()
				var uu := TAU * r
				quad(p + q[0] * r, p + q[1] * r, p + q[2] * r, p + q[3] * r, nrm, col,
					Vector2(uu * x / cols, r * t0), Vector2(uu * (x + 1) / cols, r * t0),
					Vector2(uu * (x + 1) / cols, r * t1), Vector2(uu * x / cols, r * t1), k, s)

	func vertex_count() -> int:
		return v.size()

	func commit() -> ArrayMesh:
		var m := ArrayMesh.new()
		if v.is_empty():
			return m
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = t
		arr[Mesh.ARRAY_TEX_UV2] = t2
		arr[Mesh.ARRAY_INDEX] = i
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m


# ------------------------------------------------------------------ build

func _build() -> void:
	_rng.seed = 7101
	_rd.seed = 7102
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("noise_tex", load(TextureBaker.NOISE_PATH))
	steam_material = _make_steam_material()
	_far = MB.new()
	_sky = MB.new()
	var center: Vector3 = env.get("center")
	var radius: float = env.get("radius")
	if mode == "full":
		_collect_level()
	var key := _cache_key(center, radius)
	cache_hit = _load_cache(key)
	if not cache_hit:
		if mode == "full":
			_setup_mask()
			_make_kits()
			_place_blocks()
			_sky_bridges()
			_street_overhead()
			_rail_loop(center)
		_far_ring(center, radius)
		_silhouettes(center, radius)
		_floating(center, radius)
		_emit_meshes()
		_build_steam()
		_save_cache(key)
	if mode == "full":
		_build_train()
		_aircraft(center, radius)
	if not Display.rust_glow_city_changed.is_connected(_on_toggle):
		Display.rust_glow_city_changed.connect(_on_toggle)
	refresh()


## Godot xz rectangle of an original-unit rectangle.
static func _g_rect(x0: float, z0: float, x1: float, z1: float) -> Rect2:
	var s := Model3D.unit_scale
	return Rect2(Vector2(minf(x0, x1) * s, minf(-z0, -z1) * s), Vector2(absf(x1 - x0) * s, absf(z1 - z0) * s))


## The exact original-unit span of grid cells c0..c1 (AgeCollision.cell truncates toward zero: cell 0 is -8..8).
static func _cell_span(c0: int, c1: int) -> Vector2:
	var lo := 8.0 * c0 - 8.0 if c0 <= 0 else 8.0 * c0
	var hi := 8.0 * c1 + 8.0 if c1 >= 0 else 8.0 * c1
	return Vector2(lo, hi)


## The level data the city is placed around (cheap; it is also the cache key): the road grid's cells, the
## objects' drawn footprints with their tops, the event zones and the segment-repeater lines.
func _collect_level() -> void:
	var col: AgeCollision = host.get("collision")
	var loader: WorldLoader = host.get("loader")
	var all := Rect2()
	for r in col.cells:
		var sx := _cell_span(r.position.x, r.end.x)
		var sz := _cell_span(r.position.y, r.end.y)
		var g := _g_rect(sx.x, sz.x, sx.y, sz.y)
		drive_rects.append(g)
		all = g if all.size == Vector2.ZERO else all.merge(g)
	_near_rect = all.grow(NEAR_EXT)
	# objects (everything placed in the level, NPCs and markers included)
	for wo in loader.objects:
		if wo == null or wo.in_store or wo.root == null:
			continue
		var fr := _obj_rect(wo)
		if fr.size.x > 250.0 or fr.size.y > 250.0:
			_foot_top.pop_back()
			continue
		footprints.append(fr)
	for z in loader.zones:
		var zr := _g_rect(float(z.x1), float(z.z1), float(z.x2), float(z.z2))
		if zr.size.x < 150.0 and zr.size.y < 150.0:
			_zone_rects.append(zr)
	for sg in col.segments:
		_segs.append([Vector2(sg[0].x, -sg[0].y) * Model3D.unit_scale, Vector2(sg[1].x, -sg[1].y) * Model3D.unit_scale])


func _setup_mask() -> void:
	_org = _near_rect.position
	_w = int(ceil(_near_rect.size.x / TEX))
	_h = int(ceil(_near_rect.size.y / TEX))
	var road := Image.create(_w, _h, false, Image.FORMAT_L8)
	var im := Image.create(_w, _h, false, Image.FORMAT_L8)
	for g in drive_rects:
		road.fill_rect(_tex_rect(g), Color.WHITE)
		im.fill_rect(_tex_rect(g.grow(SETBACK)), Color.WHITE)
	# object footprints, zones, segment lines
	for fr in footprints:
		im.fill_rect(_tex_rect(fr.grow(CLEAR)), Color.WHITE)
	for zr in _zone_rects:
		im.fill_rect(_tex_rect(zr.grow(1.0)), Color.WHITE)
	for sg in _segs:
		var a: Vector2 = sg[0]
		var b: Vector2 = sg[1]
		var steps := maxi(1, int(a.distance_to(b) / 1.0))
		for k in steps + 1:
			var p := a.lerp(b, float(k) / steps)
			im.fill_rect(_tex_rect(Rect2(p, Vector2.ZERO).grow(SEG_CLEAR)), Color.WHITE)
	_mask = im.get_data()
	# summed-area table of the mask
	_sat.resize((_w + 1) * (_h + 1))
	_sat.fill(0)
	for y in _h:
		var run := 0
		for x in _w:
			run += 1 if _mask[y * _w + x] > 0 else 0
			_sat[(y + 1) * (_w + 1) + x + 1] = _sat[y * (_w + 1) + x + 1] + run
	# metres to the nearest drivable cell (3-4 chamfer)
	var rd := road.get_data()
	_road_d.resize(_w * _h)
	for k in _w * _h:
		_road_d[k] = 0.0 if rd[k] > 0 else 1e9
	for y in _h:
		for x in _w:
			var k := y * _w + x
			var d := _road_d[k]
			if x > 0: d = minf(d, _road_d[k - 1] + 1.0)
			if y > 0:
				d = minf(d, _road_d[k - _w] + 1.0)
				if x > 0: d = minf(d, _road_d[k - _w - 1] + 1.414)
				if x < _w - 1: d = minf(d, _road_d[k - _w + 1] + 1.414)
			_road_d[k] = d
	for y in range(_h - 1, -1, -1):
		for x in range(_w - 1, -1, -1):
			var k := y * _w + x
			var d := _road_d[k]
			if x < _w - 1: d = minf(d, _road_d[k + 1] + 1.0)
			if y < _h - 1:
				d = minf(d, _road_d[k + _w] + 1.0)
				if x < _w - 1: d = minf(d, _road_d[k + _w + 1] + 1.414)
				if x > 0: d = minf(d, _road_d[k + _w - 1] + 1.414)
			_road_d[k] = d
	for k in _w * _h:
		_road_d[k] *= TEX
	_occ.resize(_w * _h)
	_occ.fill(0.0)


## The union of an object's drawn parts (its node and all its art), Godot xz.
func _obj_rect(wo: WorldObj) -> Rect2:
	var p := wo.root.global_position
	var r := Rect2(Vector2(p.x, p.z), Vector2.ZERO)
	var top := p.y
	for vi in wo.root.find_children("*", "VisualInstance3D", true, false):
		var bb: AABB = (vi as VisualInstance3D).global_transform * (vi as VisualInstance3D).get_aabb()
		r = r.merge(Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z))
		top = maxf(top, bb.end.y)
	_foot_top.append(top)
	return r.grow(0.3)


func _tex_rect(g: Rect2) -> Rect2i:
	var a := Vector2i(floori((g.position.x - _org.x) / TEX), floori((g.position.y - _org.y) / TEX))
	var b := Vector2i(ceili((g.end.x - _org.x) / TEX), ceili((g.end.y - _org.y) / TEX))
	return Rect2i(a, b - a)


## Blocked texels inside texel rect [x0, x1) x [y0, y1) (out of the mask counts as blocked).
func _blocked(x0: int, y0: int, x1: int, y1: int) -> int:
	if x0 < 0 or y0 < 0 or x1 > _w or y1 > _h:
		return 1
	var W := _w + 1
	return _sat[y1 * W + x1] - _sat[y0 * W + x1] - _sat[y1 * W + x0] + _sat[y0 * W + x0]


func _road_dist(p: Vector2) -> float:
	var x := clampi(int((p.x - _org.x) / TEX), 0, _w - 1)
	var y := clampi(int((p.y - _org.y) / TEX), 0, _h - 1)
	return _road_d[y * _w + x]


func _occ_at(p: Vector2) -> float:
	var x := int((p.x - _org.x) / TEX)
	var y := int((p.y - _org.y) / TEX)
	if x < 0 or y < 0 or x >= _w or y >= _h:
		return 0.0
	return _occ[y * _w + x]


func _mark_occ(r: Rect2, h: float) -> void:
	var tr := _tex_rect(r)
	for y in range(maxi(tr.position.y, 0), mini(tr.end.y, _h)):
		for x in range(maxi(tr.position.x, 0), mini(tr.end.x, _w)):
			_occ[y * _w + x] = maxf(_occ[y * _w + x], h)


func _chunk(p: Vector2) -> Array:
	var key := Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))
	if not _chunks.has(key):
		_chunks[key] = [MB.new(), MB.new(), MB.new()]   # main, detail (DETAIL_RANGE), close-up (CLOSE_RANGE)
	return _chunks[key]


## A close-up kit instance (one MultiMesh per kit and chunk); `col` = paint (rgb) and wear (a).
func _kit(kit: String, xf: Transform3D, col: Color) -> void:
	var key := Vector2i(floori(xf.origin.x / CHUNK), floori(xf.origin.z / CHUNK))
	if not _close.has(key):
		_close[key] = {}
	var d: Dictionary = _close[key]
	if not d.has(kit):
		d[kit] = []
	d[kit].append(xf)
	d[kit].append(col)


## Kit basis on a wall with outward normal `n` (xz): x along the wall, y up, z out; scaled.
static func _kb(n: Vector3, sx: float, sy: float, sz: float) -> Basis:
	return Basis(Vector3(n.z, 0.0, -n.x) * sx, Vector3(0.0, sy, 0.0), n * sz)


func _paint() -> Color:
	var tot := 0.0
	for p in PAINT:
		tot += float(p[1])
	var r := _rng.randf() * tot
	for p in PAINT:
		r -= float(p[1])
		if r <= 0.0:
			return p[0]
	return PAINT[0][0]


# ------------------------------------------------------------------ near blocks

## Lots on a 12 m grid over the free mask (quarter lots where a full one doesn't fit, 2 x 2 lots for towers
## deep in the blocks), each with a building, a tower or a hauler yard.
func _place_blocks() -> void:
	var cell := 12.0
	var ct := int(cell / TEX)
	var nx := _w / ct
	var ny := _h / ct
	var used := PackedByteArray()
	used.resize(nx * ny)
	used.fill(0)
	var n_build := 0
	var n_tower := 0
	var n_yard := 0
	for gy in ny:
		for gx in nx:
			if used[gy * nx + gx]:
				continue
			var x0 := gx * ct
			var y0 := gy * ct
			var lot := Rect2(_org + Vector2(x0, y0) * TEX, Vector2(cell, cell))
			var rd := _road_dist(lot.get_center())
			# 2 x 2 lots for towers away from the roads
			if rd > 22.0 and gx < nx - 1 and gy < ny - 1 and not used[gy * nx + gx + 1] and not used[(gy + 1) * nx + gx] \
					and not used[(gy + 1) * nx + gx + 1] and _blocked(x0, y0, x0 + 2 * ct, y0 + 2 * ct) == 0 and _rng.randf() < 0.35:
				used[gy * nx + gx + 1] = 1
				used[(gy + 1) * nx + gx] = 1
				used[(gy + 1) * nx + gx + 1] = 1
				var big := Rect2(lot.position, Vector2(cell * 2.0, cell * 2.0)).grow(-1.2)
				_tower(big, rd)
				n_tower += 1
				continue
			if _blocked(x0, y0, x0 + ct, y0 + ct) == 0:
				if rd > 18.0 and _rng.randf() < 0.07:
					_yard(lot.grow(-0.8))
					n_yard += 1
				else:
					_building(lot.grow(-_rng.randf_range(0.6, 1.4)), rd)
					n_build += 1
				continue
			# quarter lots (kiosks, narrow blocks) along tight corners
			var h2 := ct / 2
			for q in 4:
				var qx := x0 + (q % 2) * h2
				var qy := y0 + (q / 2) * h2
				if _blocked(qx, qy, qx + h2, qy + h2) == 0:
					var ql := Rect2(_org + Vector2(qx, qy) * TEX, Vector2(cell * 0.5, cell * 0.5)).grow(-0.4)
					_building(ql, _road_dist(ql.get_center()), true)
					n_build += 1
	stats["buildings"] = n_build
	stats["towers"] = n_tower
	stats["yards"] = n_yard


## The side of `lot` facing the nearest road: its outward normal (axis-aligned, xz).
func _front(lot: Rect2) -> Vector2:
	var c := lot.get_center()
	var best := Vector2(0, 1)
	var bd := INF
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var half := lot.size.x * 0.5 if d.x != 0.0 else lot.size.y * 0.5
		var rd := _road_dist(c + d * (half + 2.0))
		if rd < bd:
			bd = rd
			best = d
	return best


func _building(lot: Rect2, rd: float, small := false) -> void:
	var ch := _chunk(lot.get_center())
	var mb: MB = ch[0]
	var md: MB = ch[1]
	var col := _paint()
	col.a = _rng.randf_range(0.3, 1.0)
	var seed := _rng.randf()
	var front := _front(lot)
	var f3 := Vector3(front.x, 0.0, front.y)
	var near := rd < 14.0
	var outer := not drive_rects.is_empty() and rd > 60.0
	# height: low shopfront blocks along the roads, taller further in, big blocks beyond the map
	var h: float
	if small:
		h = _rng.randf_range(4.0, 9.0)
	elif near:
		h = _rng.randf_range(8.0, 24.0)
	elif rd < 40.0:
		h = _rng.randf_range(14.0, 46.0)
	else:
		h = _rng.randf_range(24.0, 80.0) * (1.4 if outer and _rng.randf() < 0.3 else 1.0)
	# the facade stands back from the lot's road side: a pavement strip for awnings and kerb clutter
	var body := lot
	if near and not small:
		var cut := 1.6
		if front.x > 0: body.size.x -= cut
		elif front.x < 0: body = Rect2(body.position + Vector2(cut, 0), body.size - Vector2(cut, 0))
		elif front.y > 0: body.size.y -= cut
		else: body = Rect2(body.position + Vector2(0, cut), body.size - Vector2(0, cut))
	var c := body.get_center()
	var w := body.size.x
	var d := body.size.y
	var tiers := 1 if h < 20.0 or small else 1 + _rng.randi() % 3
	var y := 0.0
	var top := h
	var th0 := h
	var street := near and not small
	for tt in tiers:
		var th := h if tiers == 1 else (h * _rng.randf_range(0.45, 0.62) if tt == 0 else (h - y) / (tiers - tt))
		var p := Vector3(c.x, y, c.y)
		var lean := Vector3.ZERO
		if outer and tt == tiers - 1 and _rng.randf() < 0.15:
			lean = Vector3(-front.x, 0.0, -front.y) * minf(th * 0.06, 2.0)   # leaning slab: away from the road
		mb.box(p, w, th, d, 0.0, col, 0.0, 7.0, seed, lean)
		if tt == 0:
			th0 = th
		# cornice (profiled on the front row: corbel band, fascia, coping) and a painted stripe band
		if street:
			_cornice(mb, Vector3(c.x, y + th, c.y), w, d, col, seed)
		else:
			mb.box(Vector3(c.x, y + th - 0.35, c.y) + lean, w + 0.5, 0.35, d + 0.5, 0.0, GUNMETAL, 1.0, 7.0, seed)
		if _rng.randf() < 0.5 and th > 8.0:
			var sy := y + 3.3 * _rng.randi_range(1, maxi(1, int(th / 3.3) - 1))
			var sc: Color = [RUST_RED, Color(0.62, 0.46, 0.15), Color(0.72, 0.66, 0.54)][_rng.randi() % 3]
			mb.box(Vector3(c.x, sy, c.y), w + 0.12, 0.45, d + 0.12, 0.0, sc, 1.0, -1.0, seed)
		y += th
		top = y
		if tt < tiers - 1:
			var inset := _rng.randf_range(1.0, 3.0)
			if w - inset * 2.0 < 5.0 or d - inset * 2.0 < 5.0:
				break
			w -= inset * 2.0
			d -= inset * 2.0
	_mark_occ(body, top)
	_roof(md, Vector3(c.x, top, c.y), w, d, seed, top)
	# the face toward the road: pipes, balconies, neon, awnings and lanterns, kerb clutter
	var fw := body.size.y if front.x != 0.0 else body.size.x
	var half := (body.size.x if front.x != 0.0 else body.size.y) * 0.5
	var fc := Vector3(body.get_center().x, 0.0, body.get_center().y) + f3 * half
	var tang := Vector3(-f3.z, 0.0, f3.x)
	var face_h := minf(h if tiers == 1 else h * 0.45, h)
	_facade(mb, md, fc, f3, tang, fw, face_h, near and not small, seed)
	if street:
		_parapet(mb, Vector3(c.x, top, c.y), w, d, seed)
		_front_kits(body, front, th0, face_h, seed, col)
		# floor ledges (string courses) across the road face
		if _rd.randf() < 0.5:
			var lc := GUNMETAL.lerp(col, 0.35)
			var fy := 3.3
			while fy < minf(th0, face_h) - 1.0:
				var lp := fc + f3 * 0.07 + Vector3(0, fy - 0.06, 0)
				if front.x != 0.0:
					mb.box(lp, 0.14, 0.14, fw + 0.1, 0.0, lc, 1.0, 1.0, seed, Vector3.ZERO, true)
				else:
					mb.box(lp, fw + 0.1, 0.14, 0.14, 0.0, lc, 1.0, 1.0, seed, Vector3.ZERO, true)
				fy += 3.3 * (1 + _rd.randi() % 2)
	# side faces get pipes too
	if not small and _rng.randf() < 0.6:
		var sd := Vector3(tang.x, 0.0, tang.z)
		var sh := (body.size.x if front.x == 0.0 else body.size.y) * 0.5
		var sfc := Vector3(body.get_center().x, 0.0, body.get_center().y) + sd * (fw * 0.5)
		mb.tube(sfc + sd * 0.3 + Vector3(0, 0.0, 0), sfc + sd * 0.3 + Vector3(0, face_h, 0), 0.2, GUNMETAL, 1.0, seed, 5)
		if sh > 0.0 and _rng.randf() < 0.5:
			mb.box(sfc + sd * 0.4 + Vector3(0, _rng.randf_range(4.0, face_h * 0.8), 0), 1.0, 0.8, 0.7, 0.0, GUNMETAL, 1.0, 1.0, seed)
	if top > 30.0 and not small:
		_towers.append([Vector3(c.x, top, c.y), minf(w, d) * 0.5, top])


## A profiled cornice on top of a front-row block's tier (top at `p`): corbel band, fascia, overhanging coping.
func _cornice(mb: MB, p: Vector3, w: float, d: float, col: Color, seed: float) -> void:
	mb.box(p - Vector3(0, 0.62, 0), w + 0.22, 0.24, d + 0.22, 0.0, GUNMETAL.lerp(col, 0.45), 1.0, 7.0, seed, Vector3.ZERO, true)
	mb.box(p - Vector3(0, 0.4, 0), w + 0.46, 0.3, d + 0.46, 0.0, GUNMETAL, 1.0, 7.0, seed, Vector3.ZERO, true)
	mb.box(p - Vector3(0, 0.1, 0), w + 0.62, 0.1, d + 0.62, 0.0, Color(0.36, 0.33, 0.3, 0.8), 1.0, 7.0, seed, Vector3.ZERO, true)


## A parapet with a coping around a front-row roof (top at `p`), sometimes a guard rail on it.
func _parapet(mb: MB, p: Vector3, w: float, d: float, seed: float) -> void:
	var ph := _rd.randf_range(0.6, 1.0)
	var pc := Color(0.4, 0.36, 0.31, 0.9)
	var t := 0.22
	for s in [-1.0, 1.0]:
		mb.box(p + Vector3(0, 0, s * (d * 0.5 - t * 0.5)), w, ph, t, 0.0, pc, 0.0, 7.0, seed)
		mb.box(p + Vector3(s * (w * 0.5 - t * 0.5), 0, 0), t, ph, d - t * 2.0, 0.0, pc, 0.0, 7.0, seed)
	if _rd.randf() < 0.35:
		var y := p.y + ph + 0.9
		var cs := [Vector3(-w, 0, -d) * 0.5, Vector3(w, 0, -d) * 0.5, Vector3(w, 0, d) * 0.5, Vector3(-w, 0, d) * 0.5]
		for k in 4:
			var a: Vector3 = cs[k]
			var b: Vector3 = cs[(k + 1) % 4]
			a = Vector3(p.x + a.x * 0.97, y, p.z + a.z * 0.97)
			b = Vector3(p.x + b.x * 0.97, y, p.z + b.z * 0.97)
			mb.tube(a, b, 0.035, RUST_RED.lerp(GUNMETAL, 0.4), 1.0, seed, 3)
			var n := int(a.distance_to(b) / 2.0)
			for j in n + 1:
				var q := a.lerp(b, float(j) / maxf(n, 1))
				mb.tube(q - Vector3(0, 0.9, 0), q, 0.03, GUNMETAL, 1.0, seed, 3)


## The front row's road face, close up (instanced kits within CLOSE_RANGE): a surround (jambs, hood, sill,
## mullion, transom) on every window the facade shader draws above the ground floor (same grid: the face's u
## from the box's corner, cell 2.6 + fract(seed * 13) * 0.8 m by 3.3 m), some with bars or an AC unit; roller
## shutters (some half open) on the ground floor; riveted repair plates.
func _front_kits(body: Rect2, front: Vector2, th0: float, fh: float, seed: float, col: Color) -> void:
	var w := body.size.x
	var d := body.size.y
	var c := body.get_center()
	var j := 0 if front.y < 0.0 else (1 if front.x > 0.0 else (2 if front.y > 0.0 else 3))
	var corners := [c + Vector2(-w, -d) * 0.5, c + Vector2(w, -d) * 0.5, c + Vector2(w, d) * 0.5, c + Vector2(-w, d) * 0.5]
	var dirs := [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]
	var u0: float = [0.0, w, w + d, 2.0 * w + d][j]
	var flen := w if j % 2 == 0 else d
	var st: Vector2 = corners[j]
	var dir: Vector2 = dirs[j]
	var n3 := Vector3(front.x, 0.0, front.y)
	var cx := 2.6 + fposmod(seed * 13.0, 1.0) * 0.8
	var ww := 0.68 * cx
	var top := minf(th0 - 0.5, fh)
	var frame: Color = [GUNMETAL, Color(0.62, 0.58, 0.48), RUST_RED, Color(0.5, 0.36, 0.16), Color(0.2, 0.17, 0.14),
		col.lerp(GUNMETAL, 0.6)][_rd.randi() % 6]
	frame.a = _rd.randf_range(0.4, 1.0)
	var shut := [RUST_RED, Color(0.55, 0.42, 0.18), GUNMETAL, Color(0.6, 0.56, 0.47), Color(0.32, 0.4, 0.4), Color(0.45, 0.2, 0.12)]
	for id in range(int(ceil(u0 / cx)) - 1, int(floor((u0 + flen) / cx)) + 1):
		if (id + 0.16) * cx < u0 + 0.35 or (id + 0.84) * cx > u0 + flen - 0.35:
			continue
		var p2 := st + dir * ((id + 0.5) * cx - u0)
		var row := 0
		while (row + 0.82) * 3.3 + 0.2 < top:
			if row == 0:
				var sc: Color = shut[_rd.randi() % shut.size()]
				sc.a = _rd.randf_range(0.5, 1.0)
				_kit("shop" if _rd.randf() < 0.6 else "shopo", Transform3D(_kb(n3, cx * 0.8, 1.0, 1.0), Vector3(p2.x, 0.0, p2.y)), sc)
			else:
				var r := _rd.randf()
				var kit := "winb" if r < 0.1 + (0.1 if row == 1 else 0.0) else ("wina" if r > 0.88 else "win")
				_kit(kit, Transform3D(_kb(n3, ww, 1.0, 1.0), Vector3(p2.x, (row + 0.24) * 3.3, p2.y)), frame)
			row += 1
	# riveted repair plates, some over a window (boarded)
	for _k in _rd.randi_range(1, 3):
		var pw := _rd.randf_range(0.6, 1.8)
		var ph := _rd.randf_range(0.6, 2.4)
		if flen < pw + 1.0 or top < ph + 1.0:
			continue
		var p2 := st + dir * _rd.randf_range(pw * 0.5 + 0.3, flen - pw * 0.5 - 0.3)
		var pc: Color = [GUNMETAL, RUST_RED, Color(0.55, 0.42, 0.18), Color(0.62, 0.58, 0.48), col * 0.8][_rd.randi() % 5]
		pc.a = _rd.randf_range(0.5, 1.0)
		_kit("plate", Transform3D(_kb(n3, pw, ph, 1.0), Vector3(p2.x, _rd.randf_range(0.3, top - ph), p2.y)), pc)


## Facade dressing on the face at `fc` (ground level) with outward normal `nf`, tangent `tg`, width `fw`.
func _facade(mb: MB, md: MB, fc: Vector3, nf: Vector3, tg: Vector3, fw: float, fh: float, street: bool, seed: float) -> void:
	var hw := fw * 0.5 - 0.3
	if hw < 1.0:
		return
	var mc: MB = _chunk(Vector2(fc.x, fc.z))[2]
	# a fire escape on some front-row faces (landings, flights, a drop ladder): balconies and boards keep clear
	var esc := INF
	if street and fh >= 9.9 and hw >= 2.6 and _rd.randf() < 0.4:
		esc = _rd.randf_range(-hw + 2.1, hw - 2.1)
		var n := 0
		while (n + 1) * 3.3 + 1.1 < fh:
			n += 1
		var ec := RUST_RED.lerp(GUNMETAL, _rd.randf_range(0.0, 0.7))
		ec.a = _rd.randf_range(0.5, 1.0)
		if n >= 2:
			for k in range(1, n + 1):
				var o := fc + tg * esc + Vector3(0, k * 3.3, 0)
				_kit("escl", Transform3D(_kb(nf, 1.0, 1.0, 1.0), o), ec)
				if k < n:
					_kit("escf" if k % 2 else "escg", Transform3D(_kb(nf, 1.0, 1.0, 1.0), o), ec)
			# the drop ladder under the first landing (its foot stays 2.3 m up)
			var lx := Vector3(nf.z, 0, -nf.x)
			for s in [-0.2, 0.2]:
				var lb: Vector3 = fc + tg * esc + lx * (-1.2 + s) + nf * 0.8 + Vector3(0, 2.3, 0)
				mc.tube(lb, lb + Vector3(0, 1.0, 0), 0.025, ec, 1.0, seed, 3)
			for k in 4:
				var lb := fc + tg * esc + lx * -1.2 + nf * 0.8 + Vector3(0, 2.4 + k * 0.28, 0)
				mc.tube(lb - lx * 0.2, lb + lx * 0.2, 0.015, ec, 1.0, seed, 3)
		else:
			esc = INF
	# vertical pipes (clamped to the wall on the front row, a hopper head and a shoe) and a horizontal run
	for _j in _rng.randi_range(1, 3):
		var u := _rng.randf_range(-hw, hw)
		var r := _rng.randf_range(0.1, 0.24)
		var pcol := GUNMETAL.lerp(RUST_RED, _rng.randf() * 0.5)
		mb.tube(fc + tg * u + nf * (r + 0.05), fc + tg * u + nf * (r + 0.05) + Vector3(0, fh, 0), r, pcol, 1.0, seed, 5)
		if street:
			var pb := fc + tg * u + nf * (r + 0.05)
			var y := _rd.randf_range(0.9, 1.6)
			while y < fh - 0.3:
				_kit("clamp", Transform3D(_kb(nf, r * 2.0 + 0.05, 1.0, r * 2.0 + 0.05), pb + Vector3(0, y, 0)), pcol.lerp(GUNMETAL, 0.5))
				y += _rd.randf_range(1.6, 2.4)
			mc.box(pb + Vector3(0, fh - 0.1, 0) + nf * 0.05, r * 2.0 + 0.3, 0.45, r * 2.0 + 0.3, atan2(nf.x, nf.z), pcol, 1.0, 1.0, seed)
			mc.tube(pb + Vector3(0, 0.35, 0), pb + nf * 0.3 + Vector3(0, 0.05, 0), r, pcol, 1.0, seed, 5)
	if fh > 9.0 and _rng.randf() < 0.6:
		var py := _rng.randf_range(4.0, fh - 1.0)
		mb.tube(fc - tg * hw + nf * 0.3 + Vector3(0, py, 0), fc + tg * hw + nf * 0.3 + Vector3(0, py, 0), 0.16, GUNMETAL, 1.0, seed, 4)
	# balconies with railings, some with planters (balcony gardens); the front row's are kits (slab, lip, posts,
	# rails, brackets)
	var nb := 0
	var fy := 6.6
	var rail_c := RUST_RED.lerp(GUNMETAL, 0.5)
	rail_c.a = 0.7
	while fy < fh - 2.5 and nb < 10:
		if _rng.randf() < 0.45:
			var bw := _rng.randf_range(1.8, 3.0)
			var u := _rng.randf_range(-hw + bw * 0.5, hw - bw * 0.5)
			var bp := fc + tg * u + nf * 0.5 + Vector3(0, fy, 0)
			var yaw := atan2(nf.x, nf.z)
			var clear := absf(u - esc) > bw * 0.5 + 1.7
			if street and clear:
				_kit("balc", Transform3D(_kb(nf, bw / 2.4, 1.0, 1.0), bp - nf * 0.5 + Vector3(0, 0.15, 0)), rail_c)
			elif clear:
				mb.box(bp, bw, 0.15, 1.0, yaw, GUNMETAL, 1.0, 1.0, seed)
				mb.box(bp + nf * 0.48 + Vector3(0, 0.15, 0), bw, 0.85, 0.05, yaw, RUST_RED.lerp(GUNMETAL, 0.5), 1.0, 1.0, seed)
			if _rng.randf() < 0.45 and clear:
				md.box(bp + Vector3(0, 0.15, 0) + nf * 0.2, bw * 0.8, 0.35, 0.35, yaw, Color(0.4, 0.2, 0.12), 1.0, -1.0, seed)
				md.box(bp + Vector3(0, 0.5, 0) + nf * 0.2, bw * 0.75, 0.45, 0.45, yaw, Color(0.3, 0.42, 0.18), 4.0, 4.0, seed)
			nb += 1
		fy += 3.3
	# neon: a blade sign at a corner, flat boards stacked up the face
	if _rng.randf() < (0.75 if street else 0.35) and fh > 7.0:
		var nc: Color = NEON[_rng.randi() % NEON.size()]
		var sh := _rng.randf_range(3.0, minf(10.0, fh - 4.0))
		var u := (hw - 0.4) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var bp := fc + tg * u + nf * 0.65 + Vector3(0, _rng.randf_range(3.6, maxf(3.7, fh - sh - 0.5)), 0)
		mb.box(bp, 0.14, sh, 1.1, atan2(nf.x, nf.z) + PI * 0.5, nc, 2.0, 2.0, _rng.randf())
		if street:
			# a steel frame round the blade sign, two arms to the wall and a stay wire
			mb.box(bp - Vector3(0, 0.12, 0), 0.1, sh + 0.24, 1.26, atan2(nf.x, nf.z) + PI * 0.5, GUNMETAL, 1.0, 1.0, seed)
			for ay in [0.25, sh - 0.25]:
				mb.tube(fc + tg * u + Vector3(0, bp.y + ay, 0), fc + tg * u + nf * 0.1 + Vector3(0, bp.y + ay, 0), 0.05, GUNMETAL, 1.0, seed, 4)
			mb.tube(fc + tg * u + Vector3(0, bp.y + sh + 1.2, 0), bp + nf * 0.5 + Vector3(0, sh, 0), 0.02, Color(0.1, 0.09, 0.08), 1.0, seed, 3)
	for _j in _rng.randi_range(0, 2 if street else 1):
		var bw := _rng.randf_range(2.0, minf(5.0, hw * 1.8))
		var bh := _rng.randf_range(0.7, 1.3)
		var u := _rng.randf_range(-hw + bw * 0.5, hw - bw * 0.5)
		var by := _rng.randf_range(3.6, maxf(3.7, fh - 1.5))
		var nc: Color = NEON[_rng.randi() % NEON.size()]
		if _rng.randf() < 0.05:
			nc = Color(0.3, 0.85, 1.0)   # the rare cyan screen
		var o := fc + tg * u + nf * (0.215 if street else 0.06) + Vector3(0, by, 0)
		var bs := _rng.randf()
		if street and absf(u - esc) < bw * 0.5 + 1.7 and by > 2.5:
			continue
		mb.quad(o - tg * bw * 0.5, o + tg * bw * 0.5, o + tg * bw * 0.5 + Vector3(0, bh, 0), o - tg * bw * 0.5 + Vector3(0, bh, 0),
			nf, nc, Vector2(0, 0), Vector2(bw, 0), Vector2(bw, bh), Vector2(0, bh), 2.0, bs)
		if street:
			# the board's box (a sign case standing off the wall)
			mb.box(fc + tg * u + nf * 0.11 + Vector3(0, by - 0.06, 0), bw + 0.12, bh + 0.12, 0.2, atan2(nf.x, nf.z),
				Color(0.12, 0.11, 0.1, 0.8), 1.0, 1.0, seed)
	# street level: awnings (canvas, sloping out over the pavement strip), lanterns under them, kerb clutter
	if street:
		var u := -hw
		while u < hw - 1.5:
			var aw := minf(_rng.randf_range(2.5, 5.0), hw - u)
			if _rng.randf() < 0.75:
				var y0 := _rng.randf_range(2.7, 3.2)
				var depth := _rng.randf_range(1.1, 1.45)
				var ac: Color = AWNING[_rng.randi() % AWNING.size()]
				ac.a = 0.7
				var s := _rng.randf()
				var a0 := fc + tg * u + Vector3(0, y0, 0)
				var a1 := fc + tg * (u + aw) + Vector3(0, y0, 0)
				var b0 := a0 + nf * depth - Vector3(0, 0.55, 0)
				var b1 := a1 + nf * depth - Vector3(0, 0.55, 0)
				_awning(mb, a0, a1, nf, depth, aw, ac, s, seed)
				var nl := int(aw / 1.2)
				for k in nl:
					var lp := b0.lerp(b1, (k + 0.5) / nl) - nf * 0.15 - Vector3(0, 0.55, 0)
					md.box(lp, 0.18, 0.22, 0.18, 0.0, Color(1.0, 0.62, 0.28) if k % 3 else Color(1.0, 0.3, 0.12), 8.0, 8.0, s)
			u += aw + _rng.randf_range(0.0, 0.6)
		# kerb clutter on the pavement strip: crates, barrels, cable spools, planters
		for _j in _rng.randi_range(1, 4):
			var cp := fc + tg * _rng.randf_range(-hw, hw) + nf * _rng.randf_range(0.35, 1.0)
			match _rng.randi() % 4:
				0: md.box(cp, 0.7, 0.6, 0.7, _rng.randf() * TAU, Color(0.45, 0.33, 0.2), 1.0, 1.0, seed)
				1: md.prism(cp, 7, 0.3, 0.3, 0.9, [RUST_RED, Color(0.55, 0.42, 0.16), GUNMETAL][_rng.randi() % 3], 1.0, 1.0, seed)
				2: md.prism(cp, 8, 0.45, 0.45, 0.5, Color(0.4, 0.3, 0.2), 1.0, 1.0, seed)
				_:
					md.box(cp, 0.9, 0.5, 0.5, atan2(nf.x, nf.z), Color(0.38, 0.2, 0.12), 1.0, -1.0, seed)
					md.box(cp + Vector3(0, 0.5, 0), 0.8, 0.5, 0.45, atan2(nf.x, nf.z), Color(0.3, 0.42, 0.18), 4.0, 4.0, seed)
		if _rng.randf() < 0.3:
			_steam.append(Transform3D(Basis.from_scale(Vector3.ONE * _rng.randf_range(1.5, 3.0)), fc + nf * 0.6 + tg * _rng.randf_range(-hw, hw)))


## A canvas awning from the wall line a0..a1 out `depth` over the pavement: the canvas sags between its two arms
## (and droops mid-depth), a scalloped valance hangs at the front, a roller box on the wall, diagonal arms.
func _awning(mb: MB, a0: Vector3, a1: Vector3, nf: Vector3, depth: float, aw: float, ac: Color, s: float, seed: float) -> void:
	var up := Vector3.UP
	var sag := _rd.randf_range(0.08, 0.2)
	var segs := 4
	var rows := [0.0, 0.5, 1.0]
	var pts := []   # [row][seg + 1]
	for rr in rows:
		var line := []
		for k in segs + 1:
			var t := float(k) / segs
			var wall := a0.lerp(a1, t)
			var drop: float = 0.55 * rr + sag * 4.0 * t * (1.0 - t) * rr + (0.07 if rr == 0.5 else 0.0)
			line.append(wall + nf * depth * rr - up * drop)
		pts.append(line)
	for ri in 2:
		for k in segs:
			var p0: Vector3 = pts[ri][k]
			var p1: Vector3 = pts[ri][k + 1]
			var p2: Vector3 = pts[ri + 1][k + 1]
			var p3: Vector3 = pts[ri + 1][k]
			var nrm := (p1 - p0).cross(p3 - p0).normalized()
			if nrm.y < 0.0:
				nrm = -nrm
			var ua := aw * k / segs
			var ub := aw * (k + 1) / segs
			var va := depth * ri * 0.5
			var vb := depth * (ri + 1) * 0.5
			mb.quad(p0, p1, p2, p3, nrm, ac, Vector2(ua, va), Vector2(ub, va), Vector2(ub, vb), Vector2(ua, vb), 3.0, s)
			mb.quad(p0, p1, p2, p3, -nrm, ac * 0.6, Vector2(ua, va), Vector2(ub, va), Vector2(ub, vb), Vector2(ua, vb), 3.0, s)
	# scalloped valance
	var front: Array = pts[2]
	var nt := maxi(2, int(aw / 0.42))
	for k in nt:
		var t0 := float(k) / nt
		var t1 := float(k + 1) / nt
		var e0 := _poly_at(front, t0)
		var e1 := _poly_at(front, t1)
		var h0 := Vector3(0, 0.2, 0)
		mb.quad(e0, e1, e1 - h0, e0 - h0, nf, ac, Vector2(aw * t0, 0), Vector2(aw * t1, 0), Vector2(aw * t1, 0.2), Vector2(aw * t0, 0.2), 3.0, s)
		mb.quad(e0, e1, e1 - h0, e0 - h0, -nf, ac * 0.6, Vector2(aw * t0, 0), Vector2(aw * t1, 0), Vector2(aw * t1, 0.2), Vector2(aw * t0, 0.2), 3.0, s)
		var tip := (e0 + e1) * 0.5 - Vector3(0, 0.32, 0)
		mb.tri(e0 - h0, e1 - h0, tip, nf, ac, 3.0, s)
		mb.tri(e0 - h0, e1 - h0, tip, -nf, ac * 0.6, 3.0, s)
	# roller box on the wall and the two arms
	var yaw := atan2(nf.x, nf.z)
	mb.box((a0 + a1) * 0.5 + nf * 0.1 - Vector3(0, 0.05, 0), aw + 0.1, 0.2, 0.2, yaw, GUNMETAL, 1.0, 1.0, seed)
	for t in [0.02, 0.98]:
		var wall := a0.lerp(a1, t) - up * 0.95
		mb.tube(wall, _poly_at(front, t) - up * 0.04, 0.03, GUNMETAL, 1.0, seed, 3)


## Point at t (0..1) along a polyline of equally spaced points.
static func _poly_at(pts: Array, t: float) -> Vector3:
	var f := clampf(t, 0.0, 1.0) * (pts.size() - 1)
	var k := mini(int(f), pts.size() - 2)
	return (pts[k] as Vector3).lerp(pts[k + 1], f - k)


## Roof clutter: AC units, water tanks on legs, antenna masts, rooftop gardens with palms, the odd crane.
func _roof(md: MB, p: Vector3, w: float, d: float, seed: float, h: float) -> void:
	var hw := w * 0.5 - 0.8
	var hd := d * 0.5 - 0.8
	if hw < 0.6 or hd < 0.6:
		return
	for _j in _rng.randi_range(1, 4):
		md.box(p + Vector3(_rng.randf_range(-hw, hw), 0, _rng.randf_range(-hd, hd)), _rng.randf_range(0.8, 1.8), _rng.randf_range(0.6, 1.2),
			_rng.randf_range(0.8, 1.6), 0.0, GUNMETAL.lerp(Color(0.5, 0.45, 0.38), _rng.randf()), 1.0, 1.0, seed)
	if _rng.randf() < 0.4:
		var tp := p + Vector3(_rng.randf_range(-hw, hw) * 0.6, 0, _rng.randf_range(-hd, hd) * 0.6)
		for k in 4:
			var o := Vector3(0.9 if k % 2 else -0.9, 0, 0.9 if k / 2 else -0.9)
			md.tube(tp + o, tp + o + Vector3(0, 1.6, 0), 0.07, GUNMETAL, 1.0, seed, 3)
		md.prism(tp + Vector3(0, 1.6, 0), 9, 1.2, 1.2, 2.2, Color(0.5, 0.36, 0.22), 1.0, 1.0, seed)
		md.prism(tp + Vector3(0, 3.8, 0), 9, 1.2, 0.1, 0.6, Color(0.4, 0.3, 0.2), 1.0, 1.0, seed)
	if _rng.randf() < 0.45:
		var mp := p + Vector3(_rng.randf_range(-hw, hw), 0, _rng.randf_range(-hd, hd))
		var mh := _rng.randf_range(4.0, 14.0)
		md.tube(mp, mp + Vector3(0, mh, 0), 0.09, GUNMETAL, 1.0, seed, 3)
		for k in int(mh / 3.0):
			var yy := 2.0 + k * 3.0
			md.tube(mp + Vector3(-0.7, yy, 0), mp + Vector3(0.7, yy, 0), 0.04, GUNMETAL, 1.0, seed, 3)
		md.box(mp + Vector3(0, mh, 0), 0.25, 0.25, 0.25, 0.0, Color(1.0, 0.2, 0.1), 8.0, 8.0, seed)
	if _rng.randf() < 0.3:
		# rooftop garden: rusty planter boxes overflowing, a palm or two
		var n := _rng.randi_range(2, 5)
		for _k in n:
			var gp := p + Vector3(_rng.randf_range(-hw, hw), 0, _rng.randf_range(-hd, hd))
			md.box(gp, 1.6, 0.5, 0.7, 0.0, Color(0.42, 0.22, 0.12), 1.0, -1.0, seed)
			md.box(gp + Vector3(0, 0.5, 0), 1.5, _rng.randf_range(0.3, 0.8), 0.65, 0.0, Color(0.28, 0.4, 0.16).lerp(Color(0.42, 0.42, 0.18), _rng.randf()), 4.0, 4.0, seed)
		if _rng.randf() < 0.7:
			_palm(md, p + Vector3(_rng.randf_range(-hw, hw), 0, _rng.randf_range(-hd, hd)), _rng.randf_range(3.0, 6.0), seed)
	if h > 30.0 and _rng.randf() < 0.25:
		_crane(md, p + Vector3(_rng.randf_range(-hw, hw) * 0.5, 0, _rng.randf_range(-hd, hd) * 0.5), _rng.randf_range(8.0, 18.0), seed)
	if _rng.randf() < 0.25:
		_steam.append(Transform3D(Basis.from_scale(Vector3.ONE * _rng.randf_range(2.0, 4.5)), p + Vector3(_rng.randf_range(-hw, hw), 0.3, _rng.randf_range(-hd, hd))))


func _palm(mb: MB, p: Vector3, h: float, seed: float) -> void:
	var lean := Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6))
	var top := p + Vector3(0, h, 0) + lean
	mb.tube(p, top, 0.16, Color(0.42, 0.34, 0.24), 1.0, seed, 5)
	for k in 7:
		var a := TAU * k / 7.0 + _rng.randf() * 0.4
		var dir := Vector3(cos(a), 0, sin(a))
		var tip := top + dir * _rng.randf_range(1.6, 2.4) - Vector3(0, _rng.randf_range(0.6, 1.2), 0)
		var side := dir.cross(Vector3.UP) * 0.35
		var mid := top.lerp(tip, 0.5) + Vector3(0, 0.35, 0)
		var fc := Color(0.33, 0.42, 0.18).lerp(Color(0.5, 0.45, 0.2), _rng.randf())
		mb.quad(top, mid + side, tip, mid - side, Vector3.UP, fc, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), 4.0, seed)
		mb.quad(top, mid + side, tip, mid - side, Vector3.DOWN, fc * 0.7, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), 4.0, seed)


func _crane(mb: MB, p: Vector3, h: float, seed: float) -> void:
	var y := Color(0.66, 0.5, 0.16)
	mb.box(p, 0.8, h, 0.8, 0.0, y, 1.0, 1.0, seed)
	var a := _rng.randf() * TAU
	var dir := Vector3(cos(a), 0, sin(a))
	var jl := h * _rng.randf_range(0.6, 1.0)
	mb.tube(p + Vector3(0, h, 0) - dir * jl * 0.3, p + Vector3(0, h, 0) + dir * jl, 0.3, y, 1.0, seed, 4)
	mb.tube(p + Vector3(0, h + 2.5, 0), p + Vector3(0, h, 0) + dir * jl, 0.05, GUNMETAL, 1.0, seed, 3)
	mb.tube(p + Vector3(0, h, 0) + dir * jl * 0.8, p + Vector3(0, h * 0.55, 0) + dir * jl * 0.8, 0.03, GUNMETAL, 1.0, seed, 3)
	mb.box(p + Vector3(0, h * 0.55 - 0.8, 0) + dir * jl * 0.8, 1.0, 0.8, 1.0, a, Color(0.4, 0.3, 0.2), 1.0, 1.0, seed)


## A tall tower on a 2 x 2 lot: a cylinder with stacked disc rings or a tiered block, crowned with antennas,
## gantries and a crane.
func _tower(lot: Rect2, rd: float) -> void:
	var ch := _chunk(lot.get_center())
	var mb: MB = ch[0]
	var md: MB = ch[1]
	var c := lot.get_center()
	var p := Vector3(c.x, 0, c.y)
	var col := _paint()
	col.a = _rng.randf_range(0.3, 1.0)
	var seed := _rng.randf()
	var r := minf(lot.size.x, lot.size.y) * 0.5
	var h := _rng.randf_range(45.0, 110.0) * (1.25 if rd > 50.0 else 1.0)
	if _rng.randf() < 0.55:
		var rr := r - 1.2
		mb.prism(p, 14, rr, rr * _rng.randf_range(0.8, 1.0), h, col, 0.0, 7.0, seed)
		var y := _rng.randf_range(8.0, 14.0)
		while y < h - 3.0:
			mb.prism(p + Vector3(0, y, 0), 14, rr + 1.1, rr + 1.1, 0.8, GUNMETAL.lerp(col, 0.4), 1.0, 1.0, seed, 0.0, true)
			y += _rng.randf_range(9.0, 16.0)
		mb.prism(p + Vector3(0, h, 0), 14, rr * 0.9, rr * 0.5, 3.0, GUNMETAL, 1.0, 7.0, seed)
		h += 3.0
	else:
		var w := lot.size.x - 1.0
		var d := lot.size.y - 1.0
		var y := 0.0
		for k in 3:
			var th: float = h * [0.5, 0.3, 0.2][k]
			mb.box(Vector3(c.x, y, c.y), w, th, d, 0.0, col, 0.0, 7.0, seed)
			mb.box(Vector3(c.x, y + th - 0.4, c.y), w + 0.8, 0.4, d + 0.8, 0.0, GUNMETAL, 1.0, 7.0, seed)
			y += th
			w *= 0.72
			d *= 0.72
		var f3 := Vector3(1, 0, 0)
		_facade(mb, md, p + f3 * (lot.size.x - 1.0) * 0.5, f3, Vector3(0, 0, 1), lot.size.y - 1.0, h * 0.5, false, seed)
	_mark_occ(lot, h)
	# crown: antennas, gantry, crane, an aircraft beacon
	for _k in _rng.randi_range(2, 5):
		var a := _rng.randf() * TAU
		var mp := p + Vector3(cos(a), 0, sin(a)) * r * 0.4 + Vector3(0, h, 0)
		var mh := _rng.randf_range(6.0, 22.0)
		md.tube(mp, mp + Vector3(0, mh, 0), 0.15, GUNMETAL, 1.0, seed, 3)
		md.box(mp + Vector3(0, mh, 0), 0.4, 0.4, 0.4, 0.0, Color(1.0, 0.18, 0.08), 8.0, 8.0, seed)
	if _rng.randf() < 0.5:
		_crane(md, p + Vector3(0, h, 0), _rng.randf_range(8.0, 16.0), seed)
	_towers.append([p + Vector3(0, h, 0), r, h])


## A hauler yard: a dusty pad with a parked mustard hauler (boxy cab, knobbly wheels) and crates.
func _yard(lot: Rect2) -> void:
	var ch := _chunk(lot.get_center())
	var mb: MB = ch[0]
	var md: MB = ch[1]
	var c := lot.get_center()
	var seed := _rng.randf()
	mb.box(Vector3(c.x, 0, c.y), lot.size.x, 0.06, lot.size.y, 0.0, Color(0.5, 0.42, 0.3), 7.0, 7.0, seed)
	var yaw := _rng.randf() * TAU
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	var hp := Vector3(c.x, 0.9, c.y)
	var body := Color(0.62, 0.46, 0.16)
	body.a = 0.9
	mb.box(hp - fwd * 1.0, 3.0, 2.8, 6.0, yaw, body, 1.0, 1.0, seed)
	mb.box(hp + fwd * 3.0, 2.8, 2.4, 2.2, yaw, body, 1.0, 1.0, seed)
	mb.box(hp + fwd * 3.0 + Vector3(0, 1.4, 0), 2.6, 0.5, 2.0, yaw, Color(0.2, 0.2, 0.2), 0.0, 1.0, seed)
	mb.box(hp - fwd * 1.0 + Vector3(0, 1.0, 0), 3.05, 0.45, 6.05, yaw, RUST_RED, 1.0, -1.0, seed)
	for k in 3:
		for sgn in [-1.0, 1.0]:
			var wp: Vector3 = hp + fwd * (3.0 - k * 2.6) + side * sgn * 1.55 - Vector3(0, 0.1, 0)
			mb.tube(wp, wp + side * sgn * 0.7, 0.85, Color(0.12, 0.11, 0.1), 1.0, seed, 8, true)
	for _k in _rng.randi_range(2, 5):
		md.box(Vector3(c.x + _rng.randf_range(-4, 4), 0, c.y + _rng.randf_range(-4, 4)), 1.2, 1.0, 1.2, _rng.randf() * TAU, Color(0.45, 0.33, 0.2), 1.0, 1.0, seed)
	_steam.append(Transform3D(Basis.from_scale(Vector3.ONE * 3.0), hp + fwd * 3.0 + Vector3(0, 2.0, 0)))
	_mark_occ(lot, 4.0)


# ------------------------------------------------------------------ links above the streets

## Truss sky-bridges and enclosed walkways between tall towers (40 .. 110 m apart), at 60 .. 80 % of the lower one.
func _sky_bridges() -> void:
	var n := 0
	# a seeded shuffle (Array.shuffle uses the global RNG: the bridges differed per run, which the cache can't key)
	var sr := RandomNumberGenerator.new()
	sr.seed = 7104
	for i in range(_towers.size() - 1, 0, -1):
		var j := sr.randi_range(0, i)
		var tmp = _towers[i]
		_towers[i] = _towers[j]
		_towers[j] = tmp
	for a in _towers.size():
		if n >= 28:
			break
		for b in range(a + 1, _towers.size()):
			var ta: Array = _towers[a]
			var tb: Array = _towers[b]
			var pa: Vector3 = ta[0]
			var pb: Vector3 = tb[0]
			var dxz := Vector2(pa.x - pb.x, pa.z - pb.z).length()
			if dxz < 30.0 or dxz > 110.0:
				continue
			var y := minf(float(ta[2]), float(tb[2])) * _rng.randf_range(0.55, 0.8)
			if y < 20.0:
				continue
			var a3 := Vector3(pa.x, y, pa.z)
			var b3 := Vector3(pb.x, y, pb.z)
			var dir := (b3 - a3).normalized()
			a3 += dir * float(ta[1])
			b3 -= dir * float(tb[1])
			var mb: MB = _chunk(Vector2((a3.x + b3.x) * 0.5, (a3.z + b3.z) * 0.5))[0]
			var seed := _rng.randf()
			if _rng.randf() < 0.5:
				_truss(mb, a3, b3, 3.0, 2.4, RUST_RED.lerp(GUNMETAL, _rng.randf() * 0.5), seed)
			else:
				var mid := (a3 + b3) * 0.5
				var yaw := atan2(dir.x, dir.z)
				var tc := Color(0.66, 0.6, 0.48)
				tc.a = 0.8
				mb.box(mid - Vector3(0, 1.6, 0), 3.4, 3.2, a3.distance_to(b3), yaw, tc, 0.0, 7.0, seed, Vector3.ZERO, true)
				_truss(mb, a3 - Vector3(0, 1.8, 0), b3 - Vector3(0, 1.8, 0), 3.6, 0.0, GUNMETAL, seed)
			n += 1
			break
	stats["sky_bridges"] = n


## A truss: two (or four, with `h` > 0) chords and diagonals, `w` wide.
func _truss(mb: MB, a: Vector3, b: Vector3, w: float, h: float, col: Color, seed: float) -> void:
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP).normalized() * w * 0.5
	var l := a.distance_to(b)
	var segs := maxi(1, int(l / 4.0))
	for s in [-1.0, 1.0]:
		mb.tube(a + side * s, b + side * s, 0.18, col, 1.0, seed, 4)
		if h > 0.0:
			mb.tube(a + side * s + Vector3(0, h, 0), b + side * s + Vector3(0, h, 0), 0.14, col, 1.0, seed, 4)
	for k in segs + 1:
		var p := a.lerp(b, float(k) / segs)
		mb.tube(p - side, p + side, 0.1, col, 1.0, seed, 3)
		if h > 0.0:
			for s in [-1.0, 1.0]:
				mb.tube(p + side * s, p + side * s + Vector3(0, h, 0), 0.08, col, 1.0, seed, 3)
				if k < segs:
					var q := a.lerp(b, float(k + 1) / segs)
					mb.tube(p + side * s, q + side * s + Vector3(0, h, 0), 0.07, col, 1.0, seed, 3)
	mb.box((a + b) * 0.5 - Vector3(0, 0.12, 0), w, 0.12, l, atan2(dir.x, dir.z), GUNMETAL, 1.0, 1.0, seed, Vector3.ZERO, true)


## Overhead clutter strung across the streets: sagging cables, lantern strings and pipes between the facades on
## either side, never lower than CLEARANCE, never over an object's footprint.
func _street_overhead() -> void:
	var n := 0
	for g in drive_rects:
		var along_x := g.size.x >= g.size.y
		var width := g.size.y if along_x else g.size.x
		var length := g.size.x if along_x else g.size.y
		if width > 26.0 or length < 8.0:
			continue
		var t := _rng.randf_range(2.0, 8.0)
		while t < length - 2.0:
			var pa: Vector2
			var dirv: Vector2
			if along_x:
				pa = Vector2(g.position.x + t, g.position.y)
				dirv = Vector2(0, 1)
			else:
				pa = Vector2(g.position.x, g.position.y + t)
				dirv = Vector2(1, 0)
			# anchors: the first facade high enough within ~9 m of each road edge; the line hangs below both roofs
			var a := _anchor(pa, -dirv, CLEARANCE + 3.0)
			var b := _anchor(pa + dirv * width, dirv, CLEARANCE + 3.0)
			t += _rng.randf_range(3.0, 8.0)
			if a == Vector2.INF or b == Vector2.INF or _crosses_footprint(a, b):
				continue
			var y := _rng.randf_range(CLEARANCE + 2.2, minf(minf(_occ_at(a), _occ_at(b)) - 1.0, 18.0))
			var a3 := Vector3(a.x, y, a.y)
			var b3 := Vector3(b.x, y + _rng.randf_range(-0.6, 0.6), b.y)
			var mb: MB = _chunk((a + b) * 0.5)[0]
			var md: MB = _chunk((a + b) * 0.5)[1]
			var seed := _rng.randf()
			var kind := _rng.randf()
			if kind < 0.22:
				mb.tube(a3, b3, _rng.randf_range(0.18, 0.32), GUNMETAL.lerp(RUST_RED, _rng.randf() * 0.6), 1.0, seed, 5)
			else:
				var sag := _rng.randf_range(0.4, 1.0)
				var cnt := _rng.randi_range(1, 3)
				for k in cnt:
					var off := Vector3(0, k * 0.35, 0)
					_cable(mb, a3 + off, b3 + off, sag, 0.035, seed)
				if kind > 0.72:
					var segs := int(a3.distance_to(b3) / 1.3)
					for k in segs:
						var s := (k + 0.5) / segs
						var lp := a3.lerp(b3, s) - Vector3(0, sag * 4.0 * s * (1.0 - s) + 0.25, 0)
						md.box(lp, 0.2, 0.26, 0.2, 0.0, [Color(1.0, 0.6, 0.25), Color(1.0, 0.25, 0.1), Color(1.0, 0.8, 0.45)][k % 3], 8.0, 8.0, seed)
			n += 1
	stats["overhead"] = n


func _anchor(p: Vector2, dir: Vector2, min_h: float) -> Vector2:
	for k in 10:
		var q := p + dir * (SETBACK + 0.8 + k * 0.9)
		if _occ_at(q) >= min_h:
			return q
	return Vector2.INF


func _crosses_footprint(a: Vector2, b: Vector2) -> bool:
	for f in footprints:
		var g := f.grow(1.5)
		for k in 9:
			if g.has_point(a.lerp(b, k / 8.0)):
				return true
	return false


func _cable(mb: MB, a: Vector3, b: Vector3, sag: float, r: float, seed: float) -> void:
	var segs := 6
	var prev := a
	for k in range(1, segs + 1):
		var s := float(k) / segs
		var p := a.lerp(b, s) - Vector3(0, sag * 4.0 * s * (1.0 - s), 0)
		mb.tube(prev, p, r, Color(0.08, 0.075, 0.07), 1.0, seed, 3)
		prev = p


## The rust-red elevated rail loop: a truss track on pylons (standing only on free ground) curving around the
## city centre at 30 .. 42 m, with a mustard-and-red train running on it.
func _rail_loop(center: Vector3) -> void:
	var half := _near_rect.size * 0.5 - Vector2(NEAR_EXT, NEAR_EXT) * 0.9
	var n := 120
	var pts := PackedVector3Array()
	var ph := _rng.randf() * TAU
	for k in n:
		var a := TAU * k / n
		var ca := cos(a)
		var sa := sin(a)
		var e := 2.6   # superellipse: long straights, rounded corners
		var rx := half.x * 0.62 * (1.0 + 0.08 * sin(a * 3.0 + ph))
		var rz := half.y * 0.58 * (1.0 + 0.08 * cos(a * 2.0 + ph))
		var x := signf(ca) * pow(absf(ca), 2.0 / e) * rx
		var z := signf(sa) * pow(absf(sa), 2.0 / e) * rz
		var y := 36.0 + 6.0 * sin(a * 2.0 + ph)
		pts.append(Vector3(_near_rect.get_center().x + x, y, _near_rect.get_center().y + z))
	# keep the track well above every object it passes over
	for k in n:
		var q := Vector2(pts[k].x, pts[k].z)
		for f in footprints.size():
			if footprints[f].grow(4.0).has_point(q):
				pts[k].y = maxf(pts[k].y, _foot_top[f] + 8.0)
	_rail = pts
	_rail_len.resize(n + 1)
	_rail_len[0] = 0.0
	for k in n:
		_rail_len[k + 1] = _rail_len[k] + pts[k].distance_to(pts[(k + 1) % n])
	var seed := _rng.randf()
	var pylons := 0
	for k in n:
		var a := pts[k]
		var b := pts[(k + 1) % n]
		var mb: MB = _chunk(Vector2(a.x, a.z))[0]
		var dir := (b - a).normalized()
		var yaw := atan2(dir.x, dir.z)
		var l := a.distance_to(b)
		var mid := (a + b) * 0.5
		var rc := RUST_RED
		rc.a = 0.8
		# deck (box section) with rails, truss sides
		mb.box(mid - Vector3(0, 1.2, 0), 4.2, 1.2, l + 0.3, yaw, rc, 1.0, 1.0, seed, Vector3(0, b.y - a.y, 0) * 0.0, true)
		var side := dir.cross(Vector3.UP).normalized()
		for s in [-1.0, 1.0]:
			mb.tube(a + side * s * 2.0 + Vector3(0, 1.4, 0), b + side * s * 2.0 + Vector3(0, 1.4, 0), 0.14, rc, 1.0, seed, 4)
			mb.tube(a + side * s * 2.0, a + side * s * 2.0 + Vector3(0, 1.4, 0), 0.08, rc, 1.0, seed, 3)
			mb.tube(a + side * s * 2.0, b + side * s * 2.0 + Vector3(0, 1.4, 0), 0.07, rc, 1.0, seed, 3)
			mb.tube(a + side * s * 0.75 + Vector3(0, 0.05, 0), b + side * s * 0.75 + Vector3(0, 0.05, 0), 0.06, GUNMETAL, 1.0, seed, 3)
		# a pylon every few segments where the ground is free (never on drivable cells / footprints)
		if k % 4 == 0:
			var tr := _tex_rect(Rect2(Vector2(a.x, a.z), Vector2.ZERO).grow(2.0))
			if _blocked(tr.position.x, tr.position.y, tr.end.x, tr.end.y) == 0:
				mb.box(Vector3(a.x, 0, a.z), 2.0, a.y - 1.2, 2.0, yaw, rc.lerp(GUNMETAL, 0.4), 1.0, -1.0, seed)
				mb.box(Vector3(a.x, a.y - 2.6, a.z), 5.4, 1.4, 1.6, yaw, rc, 1.0, 1.0, seed, Vector3.ZERO, true)
				pylons += 1
	stats["rail_pylons"] = pylons
	_train_f = _rng.randf()


## The train: five mustard cars with a red stripe and lit windows, running on the rail loop (_process).
func _build_train() -> void:
	var n := _rail.size()
	if n < 2:
		return
	var car := MB.new()
	var tc := Color(0.66, 0.5, 0.17)
	tc.a = 0.7
	car.box(Vector3(0, 0, 0), 2.8, 2.7, 9.4, 0.0, tc, 0.0, 1.0, 0.37, Vector3.ZERO, true)
	car.box(Vector3(0, 0.55, 0), 2.86, 0.4, 9.46, 0.0, RUST_RED, 1.0, -1.0, 0.37)
	car.box(Vector3(0, 2.7, 0), 2.2, 0.35, 8.0, 0.0, GUNMETAL, 1.0, 1.0, 0.37)
	var cm := car.commit()
	for k in 5:
		var mi := MeshInstance3D.new()
		mi.name = "TrainCar%d" % k
		mi.mesh = cm
		mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_train.append(mi)
	_train_s = _train_f * _rail_len[n]


func _rail_point(s: float) -> Vector3:
	var n := _rail.size()
	var total := _rail_len[n]
	s = fposmod(s, total)
	var k := _rail_len.bsearch(s, true) - 1
	k = clampi(k, 0, n - 1)
	var t := (s - _rail_len[k]) / maxf(_rail_len[k + 1] - _rail_len[k], 0.001)
	return _rail[k].lerp(_rail[(k + 1) % n], t)


func _process(delta: float) -> void:
	if _train.is_empty() or not active:
		return
	_train_s += delta * 13.0
	for k in _train.size():
		var s := _train_s - k * 10.0
		var p := _rail_point(s)
		var q := _rail_point(s + 1.0)
		_train[k].global_position = p + Vector3(0, 0.1, 0)
		if q.distance_squared_to(p) > 0.0001:
			_train[k].global_basis = Basis.looking_at(q - p, Vector3.UP) * Basis(Vector3.UP, PI)


# ------------------------------------------------------------------ far layers

## Megastructures beyond the map (1.1 .. 1.75 R): cylinders with stacked discs, tiered blocks, leaning slabs,
## stone-block giants, crowned with masts and cranes; truss bridges between neighbours.
func _far_ring(center: Vector3, radius: float) -> void:
	var count := 70
	var prev := Vector3.INF
	var placed := 0
	for k in count:
		var a := TAU * (k + _rng.randf() * 0.7) / count
		var dist := radius * _rng.randf_range(1.12, 1.75)
		var p := center + Vector3(cos(a), 0, sin(a)) * dist
		p.y = -6.0
		var size := _rng.randf_range(24.0, 60.0)
		if _near_rect.size != Vector2.ZERO and _near_rect.grow(size).has_point(Vector2(p.x, p.z)):
			continue
		var h := _rng.randf_range(90.0, 300.0)
		var col := _paint()
		col.a = 0.8
		var seed := _rng.randf()
		var kind := _rng.randi() % 5
		match kind:
			0:   # cylinder with disc rings
				_far.prism(p, 16, size * 0.5, size * 0.42, h, col, 0.0, 7.0, seed)
				var y := 20.0
				while y < h - 10.0:
					_far.prism(p + Vector3(0, y, 0), 16, size * 0.58, size * 0.58, 2.5, GUNMETAL.lerp(col, 0.4), 1.0, 1.0, seed, 0.0, true)
					y += _rng.randf_range(18.0, 34.0)
			1:   # stacked discs
				var y := 0.0
				var r := size * 0.5
				while y < h:
					var dh := _rng.randf_range(10.0, 28.0)
					var rr := r * _rng.randf_range(0.7, 1.25)
					_far.prism(p + Vector3(0, y, 0), 18, rr, rr, dh, col, 0.0, 7.0, seed, 0.0, true)
					_far.prism(p + Vector3(0, y + dh, 0), 18, rr * 0.55, rr * 0.55, 5.0, GUNMETAL, 1.0, 7.0, seed)
					y += dh + 5.0
				h = y
			2:   # tiered block
				var y := 0.0
				var w := size
				for t in 4:
					var th: float = h * [0.4, 0.27, 0.2, 0.13][t]
					_far.box(p + Vector3(0, y, 0), w, th, w * 0.8, a, col, 0.0, 7.0, seed)
					y += th
					w *= 0.75
			3:   # leaning slab
				var lean := Vector3(cos(a + 1.3), 0, sin(a + 1.3)) * h * 0.12
				_far.box(p, size * 1.3, h, size * 0.45, a + PI * 0.5, col, 0.0, 7.0, seed, lean)
				p += lean
			_:   # stone-block giant: sand masonry, canyon gap, tiny doorways at the base
				var sc := Color(0.7, 0.6, 0.44)
				sc.a = 0.6
				var w := size * 1.6
				_far.box(p + Vector3(cos(a + PI * 0.5), 0, sin(a + PI * 0.5)) * w * 0.36, w * 0.6, h * 0.8, w, a, sc, 6.0, 7.0, seed)
				_far.box(p - Vector3(cos(a + PI * 0.5), 0, sin(a + PI * 0.5)) * w * 0.36, w * 0.55, h * 0.66, w * 0.9, a, sc * 0.95, 6.0, 7.0, seed)
				h *= 0.8
		# crown
		for _j in _rng.randi_range(1, 4):
			var mp := p + Vector3(_rng.randf_range(-0.3, 0.3) * size, h, _rng.randf_range(-0.3, 0.3) * size)
			_far.tube(mp, mp + Vector3(0, _rng.randf_range(12.0, 45.0), 0), 0.6, GUNMETAL, 1.0, seed, 3)
		if _rng.randf() < 0.35:
			var dir := Vector3(cos(a + 2.0), 0, sin(a + 2.0))
			var cp := p + Vector3(0, h, 0)
			_far.box(cp, 2.0, 30.0, 2.0, 0.0, Color(0.6, 0.45, 0.15), 1.0, 1.0, seed)
			_far.tube(cp + Vector3(0, 30.0, 0) - dir * 8.0, cp + Vector3(0, 30.0, 0) + dir * 36.0, 1.0, Color(0.6, 0.45, 0.15), 1.0, seed, 4)
		# neon stacked up the face toward the city
		var toc := (center - p).normalized()
		toc.y = 0.0
		for _j in _rng.randi_range(0, 3):
			var ny := _rng.randf_range(10.0, h * 0.6)
			var o := p + toc * (size * 0.62) + Vector3(0, ny, 0)
			var tg := Vector3(-toc.z, 0, toc.x)
			var bw := _rng.randf_range(6.0, 14.0)
			var bh := _rng.randf_range(2.5, 6.0)
			_far.quad(o - tg * bw * 0.5, o + tg * bw * 0.5, o + tg * bw * 0.5 + Vector3(0, bh, 0), o - tg * bw * 0.5 + Vector3(0, bh, 0),
				toc, NEON[_rng.randi() % NEON.size()], Vector2(0, 0), Vector2(bw, 0), Vector2(bw, bh), Vector2(0, bh), 2.0, _rng.randf())
		if prev != Vector3.INF and prev.distance_to(p) < 160.0 and _rng.randf() < 0.5:
			var y := minf(h, prev.y) * _rng.randf_range(0.4, 0.7)
			_truss(_far, Vector3(prev.x, y, prev.z), Vector3(p.x, y, p.z), 6.0, 4.0, RUST_RED, seed)
		prev = Vector3(p.x, h, p.z)
		placed += 1
	stats["far"] = placed


## Hazy silhouettes far out (2.2 .. 4 R): huge simple towers, domes, cupolas and spires.
func _silhouettes(center: Vector3, radius: float) -> void:
	var count := 64
	for k in count:
		var a := TAU * (k + _rng.randf()) / count
		var dist := radius * _rng.randf_range(2.2, 4.0)
		var p := center + Vector3(cos(a), -20.0, sin(a)) * Vector3(dist, 1.0, dist)
		p.y = -20.0
		var col := _paint().lerp(Color(0.6, 0.55, 0.48), 0.4)
		col.a = 0.5
		var seed := _rng.randf()
		var r := _rng.randf()
		if r < 0.6:
			var size := _rng.randf_range(40.0, 120.0)
			var h := _rng.randf_range(180.0, 700.0) * (dist / (radius * 3.0))
			if _rng.randf() < 0.5:
				_sky.prism(p, 10, size * 0.5, size * 0.38, h, col, 0.0, 7.0, seed)
			else:
				_sky.box(p, size, h, size * 0.7, a, col, 0.0, 7.0, seed, Vector3(cos(a), 0, sin(a)) * h * _rng.randf_range(-0.08, 0.08))
			_sky.tube(p + Vector3(0, h, 0), p + Vector3(0, h + _rng.randf_range(30, 90), 0), 1.5, GUNMETAL, 1.0, seed, 3)
		elif r < 0.85:
			# dome with a cupola (old-world echo)
			var dr := _rng.randf_range(40.0, 100.0)
			var sc := Color(0.72, 0.64, 0.5)
			sc.a = 0.5
			_sky.prism(p, 14, dr, dr, dr * 0.5, sc, 6.0, -1.0, seed)
			var y := dr * 0.5
			for ring in 5:
				var t0 := float(ring) / 5.0
				var t1 := float(ring + 1) / 5.0
				_sky.prism(p + Vector3(0, y + dr * sin(t0 * PI * 0.5), 0), 14, dr * cos(t0 * PI * 0.5), dr * cos(t1 * PI * 0.5),
					dr * (sin(t1 * PI * 0.5) - sin(t0 * PI * 0.5)), sc, 6.0, -1.0, seed)
			_sky.prism(p + Vector3(0, y + dr, 0), 8, dr * 0.12, 0.0, dr * 0.5, sc, 6.0, -1.0, seed)
		else:
			# cathedral spire
			var sw := _rng.randf_range(15.0, 35.0)
			var sh := _rng.randf_range(200.0, 420.0)
			var sc := Color(0.66, 0.58, 0.46)
			sc.a = 0.5
			_sky.prism(p, 8, sw, sw * 0.8, sh * 0.45, sc, 6.0, 7.0, seed)
			_sky.prism(p + Vector3(0, sh * 0.45, 0), 8, sw * 0.6, 0.0, sh * 0.55, sc, 6.0, -1.0, seed)


## The floating mustard spheres hanging among the towers, and the ring-city floating on the horizon.
func _floating(center: Vector3, radius: float) -> void:
	for k in 3:
		var a := _rng.randf() * TAU
		var dist := radius * _rng.randf_range(1.5, 2.6)
		var r := _rng.randf_range(30.0, 65.0)
		var p := center + Vector3(cos(a) * dist, _rng.randf_range(150.0, 300.0), sin(a) * dist)
		var sc := Color(0.7, 0.52, 0.16)
		sc.a = 0.8
		_sky.sphere(p, r, 14, 24, sc, 5.0, _rng.randf())
		_sky.prism(p + Vector3(0, r * 0.92, 0), 12, r * 0.4, r * 0.25, r * 0.25, GUNMETAL, 1.0, 1.0, 0.5)
		for j in 3:
			var ca := TAU * j / 3.0
			var top := p + Vector3(cos(ca) * r * 0.6, r * 0.75, sin(ca) * r * 0.6)
			_sky.tube(top, top + Vector3(cos(ca) * r * 1.6, r * 2.4, sin(ca) * r * 1.6), 0.8, GUNMETAL, 1.0, 0.5, 3)
		_sky.tube(p - Vector3(0, r, 0), p - Vector3(0, r + 60.0, 0), 1.2, GUNMETAL, 1.0, 0.5, 4)
	# ring-city: a flat annulus far out above the clouds, spires on its rim
	var a := _rng.randf() * TAU
	var rc := center + Vector3(cos(a), 0, sin(a)) * radius * 4.2 + Vector3(0, 700.0, 0)
	var rr := radius * 1.1
	var col := Color(0.7, 0.62, 0.5)
	col.a = 0.5
	var segs := 48
	for k in segs:
		var a0 := TAU * k / segs
		var a1 := TAU * (k + 1) / segs
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var o0 := rc + d0 * rr
		var o1 := rc + d1 * rr
		var i0 := rc + d0 * rr * 0.8
		var i1 := rc + d1 * rr * 0.8
		var th := Vector3(0, 40.0, 0)
		var u0 := rr * a0
		var u1 := rr * a1
		_sky.quad(o0, o1, o1 + th, o0 + th, (d0 + d1).normalized(), col, Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 40), Vector2(u0, 40), 0.0, 0.3)
		_sky.quad(i0, i1, i1 + th, i0 + th, -(d0 + d1).normalized(), col, Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 40), Vector2(u0, 40), 0.0, 0.6)
		_sky.quad(o0 + th, o1 + th, i1 + th, i0 + th, Vector3.UP, col, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), 7.0, 0.3)
		_sky.quad(o0, o1, i1, i0, Vector3.DOWN, col * 0.7, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), 1.0, 0.3)
		if k % 2 == 0:
			var sp := rc + d0 * rr * _rng.randf_range(0.82, 0.98) + th
			_sky.prism(sp, 6, _rng.randf_range(6.0, 14.0), 0.5, _rng.randf_range(40.0, 160.0), col, 0.0, -1.0, 0.4)
	_sky.prism(rc + Vector3(0, -60, 0), 6, 10.0, 0.0, 380.0, col, 0.0, -1.0, 0.4)   # the needle at the centre


# ------------------------------------------------------------------ nodes

func _emit_meshes() -> void:
	var verts := 0
	var nchunk := 0
	for key in _chunks:
		var pair: Array = _chunks[key]
		for j in 3:
			var mb: MB = pair[j]
			if mb.vertex_count() == 0:
				continue
			verts += mb.vertex_count()
			var mi := MeshInstance3D.new()
			mi.name = "Block_%d_%d%s" % [key.x, key.y, ["", "_detail", "_close"][j]]
			mi.mesh = mb.commit()
			mi.material_override = material
			if j > 0:
				mi.visibility_range_end = DETAIL_RANGE if j == 1 else CLOSE_RANGE
				mi.visibility_range_end_margin = 20.0 if j == 1 else 10.0
				mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			nchunk += 1
	# the close-up kits: one MultiMesh per kit and chunk
	var kits := 0
	var kit_nodes := 0
	for key in _close:
		var d: Dictionary = _close[key]
		for kn in d:
			var arr: Array = d[kn]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = _kits[kn]
			mm.instance_count = arr.size() / 2
			var xfs := []
			var cols := []
			for i in mm.instance_count:
				xfs.append(arr[i * 2])
				cols.append(arr[i * 2 + 1])
			var buf := _mm_buffer(xfs, cols)
			mm.buffer = buf
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Close_%d_%d_%s" % [key.x, key.y, kn]
			mmi.multimesh = mm
			mmi.set_meta("buf", buf)
			mmi.material_override = material
			mmi.visibility_range_end = CLOSE_RANGE
			mmi.visibility_range_end_margin = 10.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kn in KIT_SHADOW \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
			kits += mm.instance_count
			kit_nodes += 1
	stats["kits"] = kits
	stats["kit_nodes"] = kit_nodes
	_close.clear()
	for pair in [[_far, "FarRing"], [_sky, "Silhouettes"]]:
		var mb: MB = pair[0]
		if mb.vertex_count() == 0:
			continue
		verts += mb.vertex_count()
		var mi := MeshInstance3D.new()
		mi.name = pair[1]
		mi.mesh = mb.commit()
		mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 50.0
		add_child(mi)
	stats["vertices"] = verts
	stats["chunks"] = nchunk
	_chunks.clear()


func _make_steam_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
// Steam / smoke rising from vents, kitchens and engines (AgeCityArt): a camera-facing column of scrolling noise.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.85, 0.78, 0.68);
uniform float alpha = 0.35;
varying float seed;
void vertex() {
	seed = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.11);
	vec3 cam_r = normalize(INV_VIEW_MATRIX[0].xyz);
	float sc = length(MODEL_MATRIX[0].xyz);
	vec3 wp = MODEL_MATRIX[3].xyz + cam_r * VERTEX.x * sc + vec3(0.0, 1.0, 0.0) * VERTEX.y * sc * 2.2;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
}
void fragment() {
	vec2 q = UV;
	float rise = TIME * 0.12 + seed * 7.0;
	float n = texture(noise_tex, vec2(q.x * 0.6 + seed, q.y * 0.5 + rise)).r * 0.6 + texture(noise_tex, vec2(q.x * 1.3 - seed, q.y * 1.1 + rise * 1.7)).g * 0.4;
	float col = smoothstep(0.5, 0.0, abs(q.x - 0.5 + (q.y - 1.0) * 0.15 * sin(seed * 9.0 + TIME * 0.3)) * (1.4 - (1.0 - q.y) * 0.6));
	float a = col * smoothstep(0.35, 0.75, n) * smoothstep(1.0, 0.75, q.y) * smoothstep(0.0, 0.5, 1.0 - q.y) * alpha;
	ALBEDO = tint;
	ALPHA = a * smoothstep(0.0, 0.15, 1.0 - UV.y);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("noise_tex", load(TextureBaker.NOISE_PATH))
	return m


func _build_steam() -> void:
	if _steam.is_empty():
		return
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	q.center_offset = Vector3(0, 0.5, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = _steam.size()
	var buf := _mm_buffer(_steam, [])
	mm.buffer = buf
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Steam"
	mmi.multimesh = mm
	mmi.material_override = steam_material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 10.0
	mmi.set_meta("buf", buf)
	add_child(mmi)
	stats["steam"] = _steam.size()


## A MultiMesh buffer (TRANSFORM_3D rows, then the colour when `cols` is given). Kept as the node's "buf" meta
## too: the cache restores the instances from it (a headless run's RenderingServer keeps no instance data).
static func _mm_buffer(xfs: Array, cols: Array) -> PackedFloat32Array:
	var stride := 16 if not cols.is_empty() else 12
	var b := PackedFloat32Array()
	b.resize(xfs.size() * stride)
	for i in xfs.size():
		var t: Transform3D = xfs[i]
		var o := i * stride
		b[o] = t.basis.x.x
		b[o + 1] = t.basis.y.x
		b[o + 2] = t.basis.z.x
		b[o + 3] = t.origin.x
		b[o + 4] = t.basis.x.y
		b[o + 5] = t.basis.y.y
		b[o + 6] = t.basis.z.y
		b[o + 7] = t.origin.y
		b[o + 8] = t.basis.x.z
		b[o + 9] = t.basis.y.z
		b[o + 10] = t.basis.z.z
		b[o + 11] = t.origin.z
		if stride == 16:
			var c: Color = cols[i]
			b[o + 12] = c.r
			b[o + 13] = c.g
			b[o + 14] = c.b
			b[o + 15] = c.a
	return b


# ------------------------------------------------------------------ close-up kits

## The instanced kits (white x the instance colour; seed -1 = from the instance's position). Local frame: x along
## the wall, y up, z out of the wall, origin on the wall (window kits: the window's bottom centre, unit width).
func _make_kits() -> void:
	var W := Color(1, 1, 1, 1)
	var D := Color(0.42, 0.42, 0.42, 1)
	var H := 0.58 * 3.3   # the facade shader's window height
	var win := func(m: MB) -> void:
		for s in [-1.0, 1.0]:
			m.box(Vector3(s * 0.52, -0.03, 0.05), 0.05, H + 0.06, 0.1, 0.0, W, 1.0, 1.0, -1.0)
		m.box(Vector3(0, H, 0.08), 1.16, 0.15, 0.16, 0.0, W, 1.0, 1.0, -1.0, Vector3.ZERO, true)
		m.box(Vector3(0, H + 0.15, 0.06), 1.08, 0.04, 0.12, 0.0, D, 1.0, 1.0, -1.0)
		m.box(Vector3(0, -0.12, 0.12), 1.2, 0.09, 0.24, 0.0, W * 0.9, 1.0, 1.0, -1.0, Vector3.ZERO, true)
		m.box(Vector3(0, 0, 0.02), 0.025, H, 0.04, 0.0, D, 1.0, 1.0, -1.0)
		m.box(Vector3(0, H * 0.62, 0.02), 1.0, 0.03, 0.04, 0.0, D, 1.0, 1.0, -1.0)
	var m := MB.new()
	win.call(m)
	_kits["win"] = m.commit()
	m = MB.new()
	win.call(m)
	for k in 5:
		var x := -0.4 + k * 0.2
		m.tube(Vector3(x, 0.0, 0.17), Vector3(x, H - 0.02, 0.17), 0.012, D, 1.0, -1.0, 3)
	for y in [0.25, H - 0.3]:
		m.box(Vector3(0, y, 0.17), 1.0, 0.035, 0.03, 0.0, D, 1.0, 1.0, -1.0)
	_kits["winb"] = m.commit()
	m = MB.new()
	win.call(m)
	var acc := Color(0.86, 0.84, 0.78, 1)
	m.box(Vector3(0.18, -0.78, 0.28), 0.42, 0.5, 0.5, 0.0, acc, 1.0, 1.0, -1.0, Vector3.ZERO, true)
	m.box(Vector3(0.18, -0.72, 0.535), 0.34, 0.38, 0.02, 0.0, D, 10.0, 10.0, -1.0)
	for x in [0.04, 0.32]:
		m.tube(Vector3(x, -1.05, 0.0), Vector3(x, -0.78, 0.45), 0.012, D, 1.0, -1.0, 3)
	m.tube(Vector3(0.3, -0.78, 0.3), Vector3(0.3, -1.7, 0.3), 0.01, D, 1.0, -1.0, 3)
	_kits["wina"] = m.commit()
	# ground floor: roller-shutter housing, guide rails, the shutter (down / half up over a dark opening), a step
	for kn in ["shop", "shopo"]:
		m = MB.new()
		m.box(Vector3(0, 2.2, 0.16), 1.06, 0.36, 0.32, 0.0, W, 1.0, 1.0, -1.0, Vector3.ZERO, true)
		for s in [-1.0, 1.0]:
			m.box(Vector3(s * 0.51, 0, 0.05), 0.025, 2.2, 0.1, 0.0, D, 1.0, 1.0, -1.0)
		if kn == "shop":
			m.box(Vector3(0, 0, 0.04), 1.0, 2.2, 0.025, 0.0, W, 9.0, 9.0, -1.0)
		else:
			m.box(Vector3(0, 1.45, 0.04), 1.0, 0.75, 0.025, 0.0, W, 9.0, 9.0, -1.0, Vector3.ZERO, true)
			m.box(Vector3(0, 0, 0.012), 0.98, 1.45, 0.02, 0.0, Color(0.06, 0.055, 0.05, 1), 1.0, 1.0, -1.0)
			m.box(Vector3(0, 0, 0.25), 0.9, 0.12, 0.5, 0.0, Color(0.55, 0.52, 0.48, 1), 7.0, 7.0, -1.0)
		_kits[kn] = m.commit()
	# balcony (2.4 m wide, scaled): slab, lip, posts, top / mid rails, brackets
	m = MB.new()
	m.box(Vector3(0, -0.15, 0.5), 2.4, 0.15, 1.0, 0.0, D, 1.0, 1.0, -1.0, Vector3.ZERO, true)
	m.box(Vector3(0, -0.2, 0.99), 2.44, 0.1, 0.05, 0.0, W, 1.0, 1.0, -1.0, Vector3.ZERO, true)
	for k in 7:
		var x := -1.17 + k * 0.39
		m.tube(Vector3(x, 0, 0.95), Vector3(x, 0.95, 0.95), 0.022, W, 1.0, -1.0, 3)
	for s in [-1.17, 1.17]:
		for z in [0.32, 0.64]:
			m.tube(Vector3(s, 0, z), Vector3(s, 0.95, z), 0.022, W, 1.0, -1.0, 3)
		m.tube(Vector3(s * 1.017, 0.97, 0.0), Vector3(s * 1.017, 0.97, 0.95), 0.035, W, 1.0, -1.0, 4)
		m.tube(Vector3(s * 0.77, -0.8, 0.02), Vector3(s * 0.77, -0.16, 0.85), 0.04, D, 1.0, -1.0, 4)
	m.tube(Vector3(-1.19, 0.97, 0.95), Vector3(1.19, 0.97, 0.95), 0.035, W, 1.0, -1.0, 4)
	m.tube(Vector3(-1.17, 0.45, 0.95), Vector3(1.17, 0.45, 0.95), 0.015, W, 1.0, -1.0, 3)
	_kits["balc"] = m.commit()
	# fire escape: a landing (grating, channel, posts, rails, brackets) and a flight to the next floor (both ways)
	m = MB.new()
	m.box(Vector3(0, -0.07, 0.5), 3.0, 0.07, 1.0, 0.0, W, 1.0, 10.0, -1.0, Vector3.ZERO, true)
	m.box(Vector3(0, -0.17, 0.98), 3.04, 0.12, 0.05, 0.0, W, 1.0, 1.0, -1.0, Vector3.ZERO, true)
	for x in [-1.48, -0.5, 0.5, 1.48]:
		m.tube(Vector3(x, 0, 0.97), Vector3(x, 1.0, 0.97), 0.025, W, 1.0, -1.0, 3)
	for s in [-1.0, 1.0]:
		m.tube(Vector3(s * 1.48, 0, 0.5), Vector3(s * 1.48, 1.0, 0.5), 0.025, W, 1.0, -1.0, 3)
		m.tube(Vector3(s * 1.5, 1.0, 0.0), Vector3(s * 1.5, 1.0, 0.97), 0.03, W, 1.0, -1.0, 4)
		m.tube(Vector3(s * 1.2, -0.95, 0.02), Vector3(s * 1.2, -0.17, 0.9), 0.04, D, 1.0, -1.0, 4)
	m.tube(Vector3(-1.5, 1.0, 0.97), Vector3(1.5, 1.0, 0.97), 0.03, W, 1.0, -1.0, 4)
	m.tube(Vector3(-1.48, 0.5, 0.97), Vector3(1.48, 0.5, 0.97), 0.015, W, 1.0, -1.0, 3)
	_kits["escl"] = m.commit()
	for kn in ["escf", "escg"]:
		var sg := 1.0 if kn == "escf" else -1.0
		m = MB.new()
		var a := Vector3(-1.15 * sg, 0.0, 0.0)
		var b := Vector3(1.15 * sg, 3.3, 0.0)
		for z in [0.32, 0.83]:
			m.tube(a + Vector3(0, 0, z), b + Vector3(0, 0, z), 0.035, W, 1.0, -1.0, 4)
		for k in range(1, 12):
			var t := k / 12.0
			m.box(a.lerp(b, t) + Vector3(0, -0.03, 0.575), 0.2, 0.03, 0.5, 0.0, W, 1.0, 10.0, -1.0, Vector3.ZERO, true)
		m.tube(a + Vector3(0, 0.95, 0.86), b + Vector3(0, 0.95, 0.86), 0.025, W, 1.0, -1.0, 3)
		for t in [0.15, 0.85]:
			var q := a.lerp(b, t) + Vector3(0, 0, 0.86)
			m.tube(q, q + Vector3(0, 0.95, 0), 0.02, W, 1.0, -1.0, 3)
		_kits[kn] = m.commit()
	# pipe clamp (unit band, scaled to the pipe) with a strap to the wall
	m = MB.new()
	m.box(Vector3.ZERO, 1.0, 0.07, 1.0, 0.0, W, 1.0, 1.0, -1.0, Vector3.ZERO, true)
	m.box(Vector3(0, 0.005, -0.45), 0.25, 0.06, 0.5, 0.0, D, 1.0, 1.0, -1.0)
	_kits["clamp"] = m.commit()
	# riveted repair plate (unit, scaled)
	m = MB.new()
	m.box(Vector3(0, 0, 0.018), 1.0, 1.0, 0.036, 0.0, W, 1.0, 1.0, -1.0)
	_kits["plate"] = m.commit()


# ------------------------------------------------------------------ distant craft

## Specks and small craft crossing the sky high up (setting bible: "a few large vessels per shot and many small
## specks of craft in the distance"): red darting craft weaving, capsule airships, haulers, a galleon, a colossal
## carrier covered in warm lights, ~150 specks. Each flies a straight chord of a circle (5.5 R) at its altitude,
## wrapping, moved in the vertex shader (INSTANCE_CUSTOM). Never low over the playable area: >= 160 m over the map
## (+ 20 %), >= 140 m anywhere. No collision, no radar (not level objects).
func _aircraft(center: Vector3, radius: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 7103
	var rmax := radius * 5.5
	# name, count, altitude min / max, offset min / max (x radius), speed min / max, weave, scale min / max
	var types := [
		["dart", 9, 140.0, 260.0, 0.2, 2.6, 45.0, 70.0, 30.0, 1.0, 1.3],
		["capsule", 4, 230.0, 420.0, 0.6, 3.2, 8.0, 14.0, 0.0, 0.8, 1.3],
		["hauler", 6, 170.0, 330.0, 0.3, 3.0, 16.0, 26.0, 0.0, 0.9, 1.2],
		["galleon", 2, 380.0, 560.0, 2.0, 3.6, 5.0, 8.0, 0.0, 1.0, 1.3],
		["carrier", 1, 520.0, 600.0, 3.0, 3.4, 3.0, 4.0, 0.0, 1.0, 1.0],
		["speck", 150, 260.0, 950.0, 0.3, 4.6, 30.0, 85.0, 12.0, 1.5, 3.5],
	]
	var total := 0
	for t in types:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _craft_mesh(t[0])
		mm.instance_count = t[1]
		var xfs := []
		var cds := []
		for i in int(t[1]):
			var yaw := r.randf() * TAU
			var b := radius * r.randf_range(t[4], t[5]) * (1.0 if r.randf() < 0.5 else -1.0)
			var y := r.randf_range(t[2], t[3])
			if absf(b) < radius * 1.2 + 60.0:
				y = maxf(y, 160.0)
			var perp := Vector3(cos(yaw), 0.0, -sin(yaw))
			var L := 2.0 * sqrt(maxf(rmax * rmax - b * b, radius * radius))
			var sc := r.randf_range(t[9], t[10])
			var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * sc),
				Vector3(center.x, 0.0, center.z) + perp * b + Vector3(0, y, 0))
			var cd := Color(r.randf() * L, r.randf_range(t[6], t[7]), L, float(t[8]) * r.randf_range(0.5, 1.0))
			mm.set_instance_transform(i, xf)
			mm.set_instance_custom_data(i, cd)
			xfs.append(xf)
			cds.append(cd)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Craft_%s" % t[0]
		mmi.multimesh = mm
		mmi.set_meta("xfs", xfs)   # (tests: a headless RenderingServer keeps no instance data)
		mmi.set_meta("custom", cds)
		mmi.material_override = material
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = AABB(Vector3(center.x - rmax - 300.0, 0.0, center.z - rmax - 300.0),
			Vector3((rmax + 300.0) * 2.0, 1400.0, (rmax + 300.0) * 2.0))
		add_child(mmi)
		total += int(t[1])
	stats["craft"] = total


## One craft model (local +z forward, centred), in the city material.
func _craft_mesh(kind: String) -> ArrayMesh:
	var m := MB.new()
	var glow := Color(1.0, 0.5, 0.2)
	match kind:
		"dart":   # red darting craft with stubby wings
			var red := Color(0.6, 0.12, 0.07, 0.6)
			m.frustum(Vector3(0, 0, -3.2), Vector3(0, 0, 1.8), 0.5, 0.62, red, 1.0, 0.21, 6)
			m.frustum(Vector3(0, 0, 1.8), Vector3(0, 0, 3.6), 0.62, 0.08, red, 1.0, 0.21, 6)
			m.box(Vector3(0, -0.2, -0.6), 5.4, 0.12, 1.7, 0.0, red, 1.0, 1.0, 0.21, Vector3.ZERO, true)
			m.box(Vector3(0, 0.3, -2.7), 0.12, 1.2, 1.0, 0.0, red * 0.8, 1.0, 1.0, 0.21)
			m.box(Vector3(0, 0.35, 1.0), 0.6, 0.35, 1.2, 0.0, Color(0.15, 0.16, 0.17, 0.2), 1.0, 1.0, 0.21)
			m.box(Vector3(0, -0.4, -3.25), 0.7, 0.8, 0.1, 0.0, glow, 8.0, 8.0, 0.2)
			m.box(Vector3(2.7, -0.2, -0.6), 0.18, 0.18, 0.18, 0.0, Color(1.0, 0.15, 0.1), 11.0, 11.0, 0.1)
			m.box(Vector3(-2.7, -0.2, -0.6), 0.18, 0.18, 0.18, 0.0, Color(1.0, 0.85, 0.6), 11.0, 11.0, 0.6)
		"capsule":   # long capsule airship: lit window decks, fins, a gondola
			var hull := Color(0.68, 0.52, 0.2, 0.7)
			var cream := Color(0.7, 0.64, 0.52, 0.6)
			m.frustum(Vector3(0, 0, -24), Vector3(0, 0, 22), 6.5, 6.5, hull, 1.0, 0.33, 12)
			m.frustum(Vector3(0, 0, 22), Vector3(0, 0, 29), 6.5, 1.5, hull, 1.0, 0.33, 12)
			m.frustum(Vector3(0, 0, -24), Vector3(0, 0, -30), 6.5, 2.5, hull, 1.0, 0.33, 12)
			for s in [-1.0, 1.0]:
				m.box(Vector3(s * 6.0, -1.6, -1.0), 1.2, 3.0, 36.0, 0.0, cream, 0.0, 7.0, 0.31)
				m.box(Vector3(s * 8.5, -0.3, -26.0), 5.0, 0.5, 6.0, 0.0, RUST_RED, 1.0, 1.0, 0.33)
				m.box(Vector3(s * 3.5, -3.0, -30.2), 2.0, 2.0, 0.3, 0.0, glow, 8.0, 8.0, 0.4)
			m.box(Vector3(0, 5.5, -26.0), 0.5, 6.0, 6.0, 0.0, RUST_RED, 1.0, 1.0, 0.33)
			m.box(Vector3(0, -10.5, -1.0), 4.0, 3.0, 16.0, 0.0, cream, 0.0, 7.0, 0.32, Vector3.ZERO, true)
			m.box(Vector3(0, 6.4, 4.0), 0.8, 0.8, 0.8, 0.0, Color(1.0, 0.2, 0.1), 11.0, 11.0, 0.2)
			m.box(Vector3(0, 11.4, -26.0), 0.7, 0.7, 0.7, 0.0, Color(1.0, 0.85, 0.6), 11.0, 11.0, 0.7)
		"hauler":   # boxy hauler with four engine pods
			var body := Color(0.6, 0.46, 0.16, 0.8)
			m.box(Vector3(0, -2.5, 0), 7.0, 5.0, 18.0, 0.0, body, 1.0, 7.0, 0.41, Vector3.ZERO, true)
			m.box(Vector3(0, -1.0, 0), 7.1, 0.7, 18.1, 0.0, RUST_RED, 1.0, -1.0, 0.41)
			m.box(Vector3(0, -2.0, 10.6), 5.0, 3.5, 3.5, 0.0, GUNMETAL, 1.0, 1.0, 0.41, Vector3.ZERO, true)
			m.box(Vector3(0, -0.4, 12.3), 4.4, 1.0, 0.1, 0.0, Color(1.0, 0.7, 0.4), 8.0, 8.0, 0.5)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var e := Vector3(sx * 4.6, -1.2, sz * 5.5)
					m.frustum(e - Vector3(0, 0, 3.0), e + Vector3(0, 0, 3.0), 1.4, 1.2, GUNMETAL, 1.0, 0.42, 8)
					m.box(e - Vector3(0, 1.0, 3.1), 2.0, 2.0, 0.1, 0.0, glow, 8.0, 8.0, 0.43)
			m.box(Vector3(0, 2.5, -8.0), 0.6, 0.6, 0.6, 0.0, Color(1.0, 0.2, 0.1), 11.0, 11.0, 0.3)
		"galleon":   # ship-shaped hull with a lit superstructure and masts
			var hullc := Color(0.42, 0.2, 0.12, 0.8)
			var cream := Color(0.68, 0.62, 0.5, 0.6)
			m.box(Vector3(0, -16, -5), 22.0, 16.0, 110.0, 0.0, hullc, 0.0, 7.0, 0.51, Vector3.ZERO, true)
			m.frustum(Vector3(0, -8, 50), Vector3(0, -8, 74), 15.0, 1.5, hullc, 1.0, 0.51, 4)
			m.box(Vector3(0, -22, -5), 6.0, 6.0, 90.0, 0.0, GUNMETAL, 1.0, 1.0, 0.51)
			m.box(Vector3(0, 0, -34), 18.0, 14.0, 30.0, 0.0, cream, 0.0, 7.0, 0.52)
			m.box(Vector3(0, 14, -38), 12.0, 10.0, 18.0, 0.0, cream, 0.0, 7.0, 0.53)
			for mz in [10.0, 35.0]:
				m.tube(Vector3(0, 0, mz), Vector3(0, 46, mz), 0.8, GUNMETAL, 1.0, 0.5, 4)
				m.tube(Vector3(-12, 32, mz), Vector3(12, 32, mz), 0.4, GUNMETAL, 1.0, 0.5, 3)
				m.box(Vector3(0, 46, mz), 1.2, 1.2, 1.2, 0.0, Color(1.0, 0.2, 0.1), 11.0, 11.0, 0.2 + mz * 0.01)
			for s in [-1.0, 0.0, 1.0]:
				m.box(Vector3(s * 7.0, -14, -60.2), 4.0, 6.0, 0.4, 0.0, glow, 8.0, 8.0, 0.5)
		"carrier":   # colossal dark slab covered in thousands of warm lights
			var dark := Color(0.2, 0.18, 0.16, 0.8)
			m.box(Vector3(0, -25, 0), 110.0, 40.0, 330.0, 0.0, dark, 0.0, 7.0, 0.61, Vector3.ZERO, true)
			m.frustum(Vector3(0, -5, 165), Vector3(0, -5, 230), 70.0, 5.0, dark, 1.0, 0.61, 4)
			m.box(Vector3(20, 15, -60), 30.0, 25.0, 50.0, 0.0, dark, 0.0, 7.0, 0.62)
			m.box(Vector3(-25, 15, 40), 22.0, 14.0, 70.0, 0.0, dark, 0.0, 7.0, 0.63)
			for k in 6:
				m.box(Vector3(-40 + k * 16.0, -26, -100 + (k % 2) * 60.0), 10.0, 1.0, 10.0, 0.0, glow, 8.0, 8.0, 0.6)
			m.box(Vector3(20, 41, -60), 2.0, 2.0, 2.0, 0.0, Color(1.0, 0.2, 0.1), 11.0, 11.0, 0.8)
		_:   # speck: a tiny dark craft with a light
			m.box(Vector3(0, -0.4, 0), 1.2, 0.8, 3.0, 0.0, Color(0.2, 0.19, 0.18, 0.5), 1.0, 1.0, 0.71)
			m.box(Vector3(0, 0.4, -1.0), 0.4, 0.4, 0.4, 0.0, Color(1.0, 0.75, 0.5), 11.0, 11.0, 0.72)
	return m.commit()


# ------------------------------------------------------------------ cache

## The cache file of a level's city for one key: CACHE_DIR/<level>_<key prefix>.scn. A few keys per level are kept
## (CACHE_KEEP, newest first): the key follows the objects' positions at load, so a saved game can differ.
static func cache_path(lv: String, key: String) -> String:
	return CACHE_DIR + "%s_%s.scn" % [lv, key.substr(0, 16)]


## A level's cache files (names in CACHE_DIR).
static func cache_files(lv: String) -> PackedStringArray:
	var out := PackedStringArray()
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(CACHE_DIR)):
		for f in DirAccess.get_files_at(CACHE_DIR):
			if f.begins_with(lv + "_") and f.ends_with(".scn") and not f.ends_with(".tmp.scn"):
				out.append(f)
	return out


## Removes a level's cached cities (tests), or all but the `keep` newest.
static func clear_cache(lv: String, keep := 0) -> void:
	var files := Array(cache_files(lv))
	files.sort_custom(func(x: String, y: String) -> bool:
		return FileAccess.get_modified_time(CACHE_DIR + x) > FileAccess.get_modified_time(CACHE_DIR + y))
	for k in range(keep, files.size()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CACHE_DIR + String(files[k])))


## What the built city depends on: the generator (GEN_VERSION, this script's source), the engine, the level's
## placement data (road cells, footprints and tops, zones, segment lines) and the environment's centre / radius.
func _cache_key(center: Vector3, radius: float) -> String:
	var src := ""
	var sc := get_script() as Script
	if sc and sc.has_source_code():
		src = sc.source_code
	var parts := [GEN_VERSION, Engine.get_version_info().get("hex", 0), level, mode, center, radius, drive_rects,
		footprints, _foot_top, _zone_rects, _segs, src.sha256_text()]
	return var_to_str(parts).sha256_text()


## Loads the cached nodes when their key matches; false (nothing changed) otherwise.
func _load_cache(key: String) -> bool:
	if not cache_enabled:
		return false
	var path := cache_path(level, key)
	cache_file = path
	if not FileAccess.file_exists(path):
		return false
	var t0 := Time.get_ticks_usec()
	var ps := ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if ps == null:
		return false
	var root := ps.instantiate()
	if root == null:
		return false
	if String(root.get_meta("key", "")) != key:
		root.free()
		return false
	_rail = root.get_meta("rail", PackedVector3Array())
	_rail_len = root.get_meta("rail_len", PackedFloat32Array())
	_train_f = float(root.get_meta("train_f", 0.0))
	stats = (root.get_meta("stats", {}) as Dictionary).duplicate()
	for c in root.get_children():
		root.remove_child(c)
		c.owner = null
		add_child(c)
		var gi := c as GeometryInstance3D
		if gi:
			gi.material_override = steam_material if c.name == "Steam" else material
		if c is MultiMeshInstance3D and c.has_meta("buf"):
			(c as MultiMeshInstance3D).multimesh.buffer = c.get_meta("buf")
	root.free()
	cache_ms = (Time.get_ticks_usec() - t0) / 1000.0
	return true


## Saves the built nodes (meshes, kits, far layers, steam; not the train / craft, rebuilt cheaply) with the key:
## written to a temporary file, then renamed, so a reader never sees half a file.
func _save_cache(key: String) -> void:
	if not cache_enabled:
		return
	var t0 := Time.get_ticks_usec()
	var root := Node3D.new()
	root.name = "AgeCityCache"
	for c in get_children():
		if not (c is GeometryInstance3D):
			continue
		var d := c.duplicate() as GeometryInstance3D
		d.material_override = null
		root.add_child(d)
		d.owner = root
	root.set_meta("key", key)
	root.set_meta("rail", _rail)
	root.set_meta("rail_len", _rail_len)
	root.set_meta("train_f", _train_f)
	root.set_meta("stats", stats)
	var ps := PackedScene.new()
	var err := ps.pack(root)
	root.free()
	if err != OK:
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_DIR))
	var path := cache_path(level, key)
	var tmp := CACHE_DIR + "%s_%d.tmp.scn" % [level, OS.get_process_id()]
	if ResourceSaver.save(ps, tmp) != OK:
		return
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return
	cache_file = path
	clear_cache(level, CACHE_KEEP)
	cache_ms = (Time.get_ticks_usec() - t0) / 1000.0


## Pieces for AgeEnvArt's shader warm-up viewport (the city material and the steam).
func warmup_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	var mb := MB.new()
	mb.box(Vector3.ZERO, 1.0, 1.0, 1.0, 0.0, Color(0.6, 0.45, 0.17), 0.0, 7.0, 0.1)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit()
	mi.material_override = material
	out.append(mi)
	var q := MeshInstance3D.new()
	q.mesh = QuadMesh.new()
	q.material_override = steam_material
	out.append(q)
	return out


# ------------------------------------------------------------------ toggle and grade

func _on_toggle(_on: bool) -> void:
	refresh()


## Shows / hides the city for the setting and the look (F2 never shows it) and re-grades the environment.
func refresh() -> void:
	active = Display.rust_glow_city and not bool(env.get("classic"))
	visible = active
	set_process(active)
	env.call("update")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == TOGGLE_KEY:
		Display.set_rust_glow_city(not Display.rust_glow_city)
		if host and host.has_method("show_message"):
			host.call("show_message", I18n.ui("opt_rust_glow_city").get_slice("(", 0).strip_edges()
				+ (": on" if Display.rust_glow_city else ": off"))
		get_viewport().set_input_as_handled()


## The golden-hour grade over AgeEnvArt's day / night (called at the end of AgeEnvArt.update): warm light,
## amber haze and horizon, pale blue-grey zenith, lifted warm blacks; at night fog lit red / orange by the neon,
## wet streets mirroring it. Off (or F2): the ground's wet film off and no colour correction.
func grade() -> void:
	var e: Environment = env.get("environment")
	var gm: ShaderMaterial = env.get("ground_material")
	var gd: GroundDetail = env.get("ground_detail")
	var patch: ShaderMaterial = gd.ground_patch if gd else null
	if not active:
		e.adjustment_color_correction = null
		for m in [gm, patch]:
			if m:
				m.set_shader_parameter("city_wet", 0.0)
		return
	var pal: AgePalette = host.get("palette")
	var night := float(pal.weight) / 32.0 if pal else 0.0
	var se := sin(deg_to_rad(float(env.get("sun_elevation"))))
	var sun_f := smoothstep(-0.03, 0.12, se)
	var low := 1.0 - smoothstep(0.05, 0.45, se)
	var day := (1.0 - night) * sun_f
	var sky: ShaderMaterial = env.get("sky_material")
	var light: DirectionalLight3D = env.get("light")
	# sun: golden, low-feeling all day, deeper amber at dusk / dawn
	if str(env.get("light_role")) == "sun":
		light.light_color = light.light_color.lerp(Color(1.0, 0.74, 0.46).lerp(Color(1.0, 0.55, 0.28), low), 0.6)
		light.light_energy *= 1.08
	# sky: pale blue-grey zenith, amber horizon and haze by day; a red-orange city glow under the night sky
	var zen: Color = sky.get_shader_parameter("zenith_color")
	var mid: Color = sky.get_shader_parameter("mid_color")
	var hor: Color = sky.get_shader_parameter("horizon_color")
	var hz: Color = sky.get_shader_parameter("haze_color")
	var amber := Color(0.9, 0.7, 0.46).lerp(Color(0.95, 0.55, 0.3), low)
	var glow := Color(0.34, 0.16, 0.1)
	zen = zen.lerp(Color(0.46, 0.54, 0.62), 0.45 * day).lerp(Color(0.06, 0.07, 0.11), 0.25 * night)
	mid = mid.lerp(Color(0.72, 0.68, 0.6), 0.45 * day).lerp(glow * 0.5, 0.2 * night)
	hor = hor.lerp(amber, 0.6 * day).lerp(glow, 0.45 * night)
	hz = hz.lerp(amber * 1.05, 0.65 * day).lerp(glow, 0.45 * night)
	sky.set_shader_parameter("zenith_color", zen)
	sky.set_shader_parameter("mid_color", mid)
	sky.set_shader_parameter("horizon_color", hor)
	sky.set_shader_parameter("haze_color", hz)
	# fog colour (the density is unchanged: what the player can see stays the same)
	var fog := Color(0.8, 0.64, 0.44).lerp(Color(0.92, 0.56, 0.32), low).lerp(Color(0.27, 0.15, 0.11), night)
	e.fog_light_color = e.fog_light_color.lerp(fog, 0.75)
	e.ambient_light_color = e.ambient_light_color.lerp(Color(0.66, 0.54, 0.4), 0.4 * day).lerp(Color(0.2, 0.14, 0.13), 0.35 * night)
	e.adjustment_saturation = lerpf(1.06, 0.88, night)
	e.adjustment_color_correction = _grade_ramp(night)
	var hm: ShaderMaterial = (env.get("_d") as Dictionary).get("horizon_material")
	if hm:
		hm.set_shader_parameter("haze_color", hz)
	# the city's material: haze (lit air by day, neon-lit fog by night), windows and neon
	var haze := Color(0.86, 0.72, 0.52).lerp(Color(0.95, 0.62, 0.36), low * 0.6) * lerpf(0.35, 1.0, sun_f)
	haze = haze.lerp(Color(0.2, 0.1, 0.07), night)
	material.set_shader_parameter("haze_color", haze)
	material.set_shader_parameter("haze_glow", lerpf(0.55, 0.9, sun_f))
	material.set_shader_parameter("window_lit", lerpf(0.14, 0.5, maxf(night, low * 0.4)))
	material.set_shader_parameter("window_energy", lerpf(1.1, 1.6, night))
	material.set_shader_parameter("neon_energy", lerpf(1.1, 3.2, maxf(night, low * 0.5)))
	material.set_shader_parameter("night", night)
	steam_material.set_shader_parameter("tint", Color(0.85, 0.76, 0.64).lerp(Color(0.6, 0.3, 0.18), night) * lerpf(0.4, 1.0, maxf(sun_f, night * 0.6)))
	# wet streets: puddles by day; at dusk / night a damp dark film with a faint sheen of the lit fog and sparse
	# streaks of window light and red / orange neon (setting bible's night variant), not a painted glow
	var wet := lerpf(0.4, 1.0, maxf(night, low * 0.6))
	var ra := Color(0.75, 0.62, 0.45).lerp(Color(0.45, 0.27, 0.19), night) * lerpf(0.22, 0.2, night)
	var rb := Color(1.0, 0.64, 0.3).lerp(Color(1.0, 0.74, 0.46), night) * lerpf(0.12, 0.6, night)
	var rn := Color(1.0, 0.38, 0.15).lerp(Color(1.0, 0.3, 0.1), night) * lerpf(0.06, 0.55, night)
	for m in [gm, patch]:
		if m:
			m.set_shader_parameter("city_wet", wet)
			m.set_shader_parameter("city_reflect", ra)
			m.set_shader_parameter("city_reflect_b", rb)
			m.set_shader_parameter("city_neon", rn)


var _ramp_cache := {}


## Per-channel colour curves: warm-lifted blacks, amber mids, cream highlights (night: deeper, redder).
func _grade_ramp(night: float) -> GradientTexture1D:
	var key := snappedf(night, 0.05)
	if _ramp_cache.has(key):
		return _ramp_cache[key]
	var g := Gradient.new()
	var lo := Color(0.045, 0.03, 0.022).lerp(Color(0.03, 0.015, 0.012), key)
	var m1 := Color(0.27, 0.235, 0.195).lerp(Color(0.26, 0.22, 0.2), key)
	var m2 := Color(0.53, 0.49, 0.42).lerp(Color(0.53, 0.47, 0.44), key)
	var m3 := Color(0.78, 0.74, 0.65).lerp(Color(0.78, 0.72, 0.68), key)
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	g.colors = PackedColorArray([lo, m1, m2, m3, Color(1.0, 0.97, 0.9)])
	var t := GradientTexture1D.new()
	t.gradient = g
	t.width = 256
	_ramp_cache[key] = t
	return t
