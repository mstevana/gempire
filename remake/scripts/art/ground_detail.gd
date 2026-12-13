class_name GroundDetail
extends Node3D
## Ground detail of a planet (user request 2026-10-03; art direction "gritty and dirty"): a slightly uneven,
## finely tessellated ground patch that follows the player (visual relief 0..~0.2 m), detail normals / parallax,
## dried-mud cracks, grime at the base of every object, oil / chemical stains, hover-scorch and skid marks along
## the scripted movers' lanes and at the player start (shaders/ground.gdshader), and instanced scatter: pebbles,
## rocks, slabs, scrap / junk bits (shaders/ground_rock.gdshader) and alien grass tufts swaying in the wind
## (shaders/ground_grass.gdshader, foliage_sway.gdshaderinc).
##
## Gameplay is unchanged: collision stays the original flat ground (y = 0, WorldLoader "Ground"); nothing here has
## collision or sits on a physics layer (interaction rays, radar, movers never see it). The relief (shared by the
## ground and the scatter: shaders/ground_height.gdshaderinc) is 0 within ~0.5 m of every object footprint (ramping
## up by ~1.9 m), on the movers' lanes (data/worlds/ground_traffic_<planet>.json, tests/ground_traffic_bake.gd),
## along the danger cordons, at the player start, and under every creature / moving object near the view (up to
## MAX_FLAT discs updated each frame: the player, NPC pods, animals, moved objects, steaks), so nothing visibly
## floats or sinks. Scatter is placed once, deterministically (seeded per planet), never within CLEAR of a
## footprint, on a lane, a cordon band or the start; grass under a creature is trampled flat.
##
## Mask textures (TEXEL m per texel over the world bounds + MARGIN): gd_mask R = distance to the nearest
## footprint / RANGE, G = distance to a danger-cordon zone edge / RANGE; gd_lane = mover lane. The patch is PATCH_HALF m around the camera
## (snapped to PATCH_SNAP = two cells so the vertices and the alternating quad diagonals stay on a fixed world lattice); the big ground plane (dress_world)
## lies 3 mm below it and carries the same shading with no relief. Scatter: one MultiMeshInstance3D per CHUNK
## and kind, culled by its visibility range; every instance fades out by its own distance (thinning density).
##
## Hook: main.gd `GroundDetail.build(planet, loader, env_dict, entities)` after the danger cordons; the node is a
## remake overlay (hidden in the classic look, which shows the original flat colours). Shader warm-up:
## `warmup_nodes()` (shader_warmup.gd). `set_detail(false)` shows the plain ground (tests/ground_perf.gd A/B).

const EnvArt := preload("res://scripts/art/environment_art.gd")
const TextureBaker := preload("res://scripts/art/texture_baker.gd")

const TEXEL := 0.5
const RANGE := 4.0          # metres encoded in the mask's distance channels
const MARGIN := 12.0
const PATCH_HALF := 24.0
const PATCH_STEP := 0.2
## The patch follows the camera in steps of two cells (keeps the checkerboard of quad diagonals world-fixed).
const PATCH_SNAP := PATCH_STEP * 2.0
const CHUNK := 24.0
const MAX_FLAT := 16
const FLAT_RANGE := 30.0
## Flat disc under the player (m; the relief ramps back up over 1.3 m more, grass there is trampled).
const PLAYER_FLAT := 0.6
const FAR_PLANE_DROP := 0.003
## Scatter chunks are placed (worker thread) when the view comes this near (m, chunk centre).
const STREAM_RANGE := 80.0
## Chunks within this of the player start are built at load.
const START_RANGE := 50.0
## Chunks placed on worker threads at a time while streaming.
const MAX_TASKS := 2
## Scatter keeps at least this far (m) from any footprint (centre of the instance; the largest rock is ~0.3 m).
const CLEAR := 1.0
## ... and this far from a danger-cordon zone edge (the band is 0.7 m wide, inside or outside the edge).
const CLEAR_BAND := 1.4
## Lane values at or above this have no scatter.
const LANE_MAX := 0.03

## Per-planet look. Colours: planet 1 (Ether arrival compound) dusty tan with cool slate-blue rocks (the
## original's navy ground), planet 2 (Tiph-Ether city) maroon-brown clay with paving debris (the original
## #553838), planet 4 (Ether surface) dark humid soil with moss and rust-red iron mud (the original's #751C0C).
const PLANETS := {
	1: {
		"amp": 1.0, "mound": 0.12, "start_r": 3.0,
		"ground": {"crack_amount": 0.5, "crack_scale": 2.6, "crack_width": 0.05, "mud_color": Color(0.6, 0.5, 0.39),
			"grime_color": Color(0.24, 0.21, 0.18), "grime_amount": 0.7, "oil_amount": 0.55, "scorch_amount": 0.8,
			"skid_amount": 0.7, "chem_color": Color(0.36, 0.38, 0.24), "saturation": 0.78, "specular_level": 0.22,
			"iron_amount": 0.0},
		"rock_a": Color(0.47, 0.46, 0.47), "rock_b": Color(0.28, 0.29, 0.33), "rock_tint": Color(0.5, 0.38, 0.27),
		"dust": Color(0.64, 0.54, 0.42), "paint": [Color(0.55, 0.45, 0.2), Color(0.35, 0.38, 0.32), Color(0.5, 0.2, 0.14)],
		"grass": [
			{"blades": 9, "h": [0.1, 0.26], "w": 0.011, "bend": 0.35, "curl": 0.0, "col": Color(0.46, 0.44, 0.3),
				"tip": Color(0.72, 0.64, 0.42), "alt": Color(0.45, 0.38, 0.42), "dry": Color(0.58, 0.5, 0.36)},
			{"blades": 5, "h": [0.08, 0.16], "w": 0.024, "bend": 0.6, "curl": 1.0, "col": Color(0.32, 0.4, 0.37),
				"tip": Color(0.55, 0.32, 0.24), "alt": Color(0.4, 0.33, 0.3), "dry": Color(0.52, 0.46, 0.35)},
		],
		"density": {"pebble": 1.8, "rock": 0.16, "slab": 0.03, "junk": 0.04, "grass0": 0.25, "grass1": 0.08},
	},
	2: {
		"amp": 0.8, "mound": 0.1, "start_r": 3.0,
		"ground": {"crack_amount": 0.85, "crack_scale": 2.2, "crack_width": 0.055, "mud_color": Color(0.56, 0.42, 0.37),
			"grime_color": Color(0.2, 0.15, 0.14), "grime_amount": 0.75, "oil_amount": 0.7, "scorch_amount": 0.75,
			"skid_amount": 0.75, "chem_color": Color(0.3, 0.36, 0.26), "saturation": 0.74, "specular_level": 0.22,
			"iron_amount": 0.0},
		"rock_a": Color(0.5, 0.42, 0.4), "rock_b": Color(0.3, 0.24, 0.24), "rock_tint": Color(0.55, 0.5, 0.45),
		"dust": Color(0.6, 0.47, 0.41), "paint": [Color(0.32, 0.4, 0.36), Color(0.55, 0.5, 0.42), Color(0.18, 0.3, 0.34)],
		"grass": [
			{"blades": 7, "h": [0.08, 0.2], "w": 0.009, "bend": 0.45, "curl": 0.3, "col": Color(0.34, 0.3, 0.2),
				"tip": Color(0.55, 0.25, 0.18), "alt": Color(0.36, 0.26, 0.34), "dry": Color(0.48, 0.38, 0.3)},
			{"blades": 4, "h": [0.06, 0.12], "w": 0.03, "bend": 0.5, "curl": 0.8, "col": Color(0.36, 0.28, 0.36),
				"tip": Color(0.45, 0.42, 0.25), "alt": Color(0.28, 0.32, 0.26), "dry": Color(0.45, 0.36, 0.32)},
		],
		"density": {"pebble": 2.2, "rock": 0.12, "slab": 0.07, "junk": 0.07, "grass0": 0.14, "grass1": 0.05},
	},
	4: {
		"amp": 1.15, "mound": 0.13, "start_r": 3.0,
		"ground": {"crack_amount": 0.2, "crack_scale": 1.8, "mud_color": Color(0.33, 0.3, 0.2),
			"grime_color": Color(0.13, 0.13, 0.09), "grime_amount": 0.7, "oil_amount": 0.3, "scorch_amount": 0.6,
			"skid_amount": 0.5, "chem_color": Color(0.36, 0.38, 0.18), "saturation": 0.8, "specular_level": 0.24,
			"iron_amount": 0.35, "iron_color": Color(0.36, 0.2, 0.12)},
		"rock_a": Color(0.4, 0.4, 0.36), "rock_b": Color(0.22, 0.23, 0.2), "rock_tint": Color(0.4, 0.24, 0.16),
		"dust": Color(0.26, 0.32, 0.2), "paint": [Color(0.3, 0.34, 0.3), Color(0.45, 0.4, 0.3), Color(0.4, 0.18, 0.12)],
		"grass": [
			{"blades": 11, "h": [0.1, 0.3], "w": 0.012, "bend": 0.45, "curl": 0.15, "col": Color(0.2, 0.33, 0.24),
				"tip": Color(0.5, 0.54, 0.3), "alt": Color(0.22, 0.34, 0.36), "dry": Color(0.4, 0.38, 0.24)},
			{"blades": 6, "h": [0.12, 0.26], "w": 0.035, "bend": 0.55, "curl": 1.0, "col": Color(0.18, 0.36, 0.34),
				"tip": Color(0.58, 0.32, 0.42), "alt": Color(0.3, 0.36, 0.2), "dry": Color(0.36, 0.34, 0.24)},
		],
		"density": {"pebble": 0.8, "rock": 0.08, "slab": 0.015, "junk": 0.012, "grass0": 3.2, "grass1": 0.6},
	},
}

## Scatter kinds: mesh, material kind, base scale range (m), fade near / far (m), shadow.
const KINDS := {
	"pebble": {"scale": [0.03, 0.085], "fade": [10.0, 18.0], "shadow": false},
	"rock": {"scale": [0.1, 0.26], "fade": [26.0, 45.0], "shadow": true},
	"slab": {"scale": [0.2, 0.42], "fade": [30.0, 50.0], "shadow": true},
	"junk": {"scale": [0.7, 1.3], "fade": [16.0, 28.0], "shadow": false},
	"grass0": {"scale": [0.8, 1.25], "fade": [16.0, 32.0], "shadow": false},
	"grass1": {"scale": [0.8, 1.3], "fade": [14.0, 26.0], "shadow": false},
}

var planet := 1
## The look in use: PLANETS[planet], or the caller's own preset (build's `preset`, AGE levels: AgeEnvArt).
var preset_cfg: Dictionary
## Lane source override (build's `lanes`): Callable(origin: Vector2, w: int, h: int, texel: float) ->
## PackedByteArray (w * h, L8); AGE paints its road polygons there. Invalid = the baked mover lanes.
var _lanes_fn := Callable()
var loader: WorldLoader
## Every material that reads the relief uniforms (the two ground materials, scatter).
var materials: Array[ShaderMaterial] = []
var ground_far: ShaderMaterial
var ground_patch: ShaderMaterial
var patch: MeshInstance3D
var scatter: Node3D
var mask_texture: ImageTexture
## Mask grid: world xz of texel (0, 0)'s corner, size in texels.
var origin := Vector2.ZERO
var gw := 0
var gh := 0
## Mask bytes: `rg` = distance to the nearest footprint, distance to a cordon zone edge (each / RANGE * 255,
## interleaved), `lane` = mover lane (0..255).
var rg := PackedByteArray()
var lane := PackedByteArray()
var lane_texture: ImageTexture
## Mask bytes per planet (the objects' starting places only depend on the planet).
static var _cache := {}
## Footprints used: [centre: Vector2, axis_x: Vector2, axis_z: Vector2, half_x, half_z] (world metres).
var footprints: Array = []
var start_xz := Vector2.ZERO
var start_r := 3.0
## Placed scatter (world xz), per kind (tests).
var placed := {}
var build_ms := 0.0
var _radius := {}
var _snap := Vector3(INF, 0, INF)
var _view := Vector3(INF, 0, INF)
var _flat := PackedVector4Array()
var _flat_count := 0
var _chunks: Array[Vector2i] = []
var _meshes := {}
var _mats := {}
var _fn: FastNoiseLite
var _fn2: FastNoiseLite
var _tasks: Array[int] = []
var _ready_chunks: Array = []
var _mutex := Mutex.new()


## Builds the detail for a loaded, dressed world and adds it under `loader` ("GroundDetail").
## `d` = EnvironmentArt's dictionary (its ground_material becomes the far plane's), `entities` = the .DAT
## entities (GameState.world_data) for the danger-cordon zones. Other games (AGE) pass their own `preset` (same
## keys as PLANETS; `p_planet` is then only an id for seeds and the mask cache) and `lanes` (see _lanes_fn).
static func build(p_planet: int, p_loader: WorldLoader, d: Dictionary, entities := {}, preset := {},
		lanes := Callable()) -> GroundDetail:
	var t0 := Time.get_ticks_usec()
	var g := GroundDetail.new()
	g.name = "GroundDetail"
	g.planet = p_planet if PLANETS.has(p_planet) or not preset.is_empty() else 1
	g.preset_cfg = preset if not preset.is_empty() else PLANETS[g.planet]
	g._lanes_fn = lanes
	g.loader = p_loader
	var cfg: Dictionary = g.preset_cfg
	g.start_r = float(cfg.start_r)
	g.start_xz = Vector2(p_loader.player_start.origin.x, p_loader.player_start.origin.z)
	g._build_mask(entities)
	g._setup_ground(d)
	g._build_patch()
	g._build_scatter()
	p_loader.add_child(g)
	g.build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	print_verbose("GroundDetail w%d: %.0f ms, %s" % [g.planet, g.build_ms, g.counts()])
	d["ground_detail_node"] = g
	return g


## Scatter instance counts per kind.
func counts() -> Dictionary:
	var out := {}
	for k in placed:
		out[k] = (placed[k] as PackedVector2Array).size()
	return out


## Detail on (default) or off: off hides the patch and the scatter and gives the far plane the plain soil
## shading (tests/ground_perf.gd A/B timing).
func set_detail(on: bool) -> void:
	patch.visible = on
	scatter.visible = on
	ground_far.set_shader_parameter("grit", on)


# ------------------------------------------------------------------ mask

func _build_mask(entities: Dictionary) -> void:
	var b := loader.bounds
	var c0 := WorldLoader.to_godot([b.position.x, 0, b.end.y])
	var c1 := WorldLoader.to_godot([b.end.x, 0, b.position.y])
	origin = Vector2(minf(c0.x, c1.x), minf(c0.z, c1.z)) - Vector2.ONE * MARGIN
	gw = int(ceil((absf(c1.x - c0.x) + 2.0 * MARGIN) / TEXEL))
	gh = int(ceil((absf(c1.z - c0.z) + 2.0 * MARGIN) / TEXEL))
	# object footprints (every object on the map, hidden ones too: they may show later)
	for wo in loader.objects:
		if wo.in_store or wo.visual == null or wo.visual.mesh == null:
			continue
		var fp := footprint(wo.visual)
		if not fp.is_empty():
			footprints.append(fp)
	# the world's objects start where the data puts them, so the fields only depend on the planet: cached
	var key := "%d/%d/%d" % [planet, footprints.size(), gw * gh]
	if _cache.has(key):
		var c: Array = _cache[key]
		rg = c[0]
		lane = c[1]
	else:
		rg.resize(gw * gh * 2)
		rg.fill(255)
		for fp in footprints:
			_stamp_rect(0, fp[0], fp[1], fp[2], fp[3], fp[4], false)
		# danger-cordon zones (DangerCordon): the band lies along the zone edge, inside or outside
		if not entities.is_empty():
			var danger := DangerCordon.hazard_zones(entities, loader.data)
			for z in loader.zones:
				if not danger.has(int(z.id)):
					continue
				var za := WorldLoader.to_godot([z.x1, 0, z.z1])
				var ze := WorldLoader.to_godot([z.x2, 0, z.z2])
				var zc := Vector2((za.x + ze.x) * 0.5, (za.z + ze.z) * 0.5)
				_stamp_rect(1, zc, Vector2.RIGHT, Vector2.DOWN, absf(ze.x - za.x) * 0.5, absf(ze.z - za.z) * 0.5, true)
		lane = _load_lanes()
		_cache[key] = [rg, lane]
	mask_texture = ImageTexture.create_from_image(Image.create_from_data(gw, gh, false, Image.FORMAT_RG8, rg))
	lane_texture = ImageTexture.create_from_image(Image.create_from_data(gw, gh, false, Image.FORMAT_L8, lane))


## World-space XZ footprint of a mesh instance's AABB: [centre, unit axis x, unit axis z, half x, half z].
static func footprint(mi: MeshInstance3D) -> Array:
	var a: AABB = mi.get_aabb()
	var xf: Transform3D = mi.global_transform
	var c3 := xf * a.get_center()
	var ax3 := xf.basis.x * a.size.x * 0.5
	var az3 := xf.basis.z * a.size.z * 0.5
	var ax := Vector2(ax3.x, ax3.z)
	var az := Vector2(az3.x, az3.z)
	# a tilted object (ground ribbons, tilted plates): the y axis may also reach out sideways
	var ay3 := xf.basis.y * a.size.y * 0.5
	var ay := Vector2(ay3.x, ay3.z)
	var hx := ax.length() + absf(ay.dot(ax.normalized() if ax.length() > 1e-4 else Vector2.RIGHT))
	var hz := az.length() + absf(ay.dot(az.normalized() if az.length() > 1e-4 else Vector2.DOWN))
	var ux := ax.normalized() if ax.length() > 1e-4 else Vector2.RIGHT
	var uz := Vector2(-ux.y, ux.x)
	return [Vector2(c3.x, c3.z), ux, uz, maxf(hx, 0.05), maxf(hz, 0.05)]


## Distance (m) from world xz `q` to a footprint (0 inside).
static func footprint_distance(fp: Array, q: Vector2) -> float:
	var r: Vector2 = q - fp[0]
	var u := absf(r.dot(fp[1])) - float(fp[3])
	var v := absf(r.dot(fp[2])) - float(fp[4])
	return Vector2(maxf(u, 0.0), maxf(v, 0.0)).length()


## Writes min(distance to the rect) into channel `ch` (0 footprints, 1 cordon zones) of `rg` (bytes:
## distance / RANGE * 255) around it. `edge`: distance to the rect's outline instead (inside counts too: zone
## bands lie on either side of the edge).
func _stamp_rect(ch: int, c: Vector2, ux: Vector2, uz: Vector2, hx: float, hz: float, edge: bool) -> void:
	var ex := absf(ux.x) * hx + absf(uz.x) * hz + RANGE
	var ez := absf(ux.y) * hx + absf(uz.y) * hz + RANGE
	var x0 := maxi(int(floor((c.x - ex - origin.x) / TEXEL)), 0)
	var x1 := mini(int(ceil((c.x + ex - origin.x) / TEXEL)), gw - 1)
	var y0 := maxi(int(floor((c.y - ez - origin.y) / TEXEL)), 0)
	var y1 := mini(int(ceil((c.y + ez - origin.y) / TEXEL)), gh - 1)
	var k := 255.0 / RANGE
	var uxx := ux.x
	var uxy := ux.y
	var uzx := uz.x
	var uzy := uz.y
	# a zone outline (axis-aligned) only needs the strips along its edges
	var skip0 := x1 + 1
	var skip1 := x1 + 1
	if edge and hx > RANGE * 2.0:
		skip0 = int(ceil((c.x - hx + RANGE - origin.x) / TEXEL))
		skip1 = int(floor((c.x + hx - RANGE - origin.x) / TEXEL))
	for y in range(y0, y1 + 1):
		var ry := origin.y + (y + 0.5) * TEXEL - c.y
		var row := (y * gw) * 2 + ch
		var inner := absf(ry) < hz - RANGE
		var rx := origin.x + (x0 + 0.5) * TEXEL - c.x
		for x in range(x0, x1 + 1):
			if inner and x >= skip0 and x <= skip1:
				rx += TEXEL
				continue
			var u := absf(rx * uxx + ry * uxy) - hx
			var v := absf(rx * uzx + ry * uzy) - hz
			rx += TEXEL
			var d: float
			if u < 0.0 and v < 0.0:
				d = minf(-u, -v) if edge else 0.0
			else:
				u = maxf(u, 0.0)
				v = maxf(v, 0.0)
				d = sqrt(u * u + v * v)
			var q := mini(int(d * k), 255)
			var i := row + x * 2
			if q < rg[i]:
				rg[i] = q


## The baked mover lanes (data/worlds/ground_traffic_<planet>.json, 1 m texels) as L8 bytes on this grid.
func _load_lanes() -> PackedByteArray:
	if _lanes_fn.is_valid():
		return _lanes_fn.call(origin, gw, gh, TEXEL)
	var out := PackedByteArray()
	out.resize(gw * gh)
	out.fill(0)
	var path := "res://data/worlds/ground_traffic_%d.json" % planet
	if not FileAccess.file_exists(path):
		return out
	var t = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not t is Dictionary:
		return out
	var tw := int(t.get("w", 0))
	var th := int(t.get("h", 0))
	var bytes := Marshalls.base64_to_raw(String(t.get("data", "")))
	if tw <= 0 or th <= 0 or bytes.size() != tw * th:
		return out
	var ts := float(t.get("texel", 1.0))
	var im := Image.create_from_data(tw, th, false, Image.FORMAT_L8, bytes)
	im.resize(int(round(tw * ts / TEXEL)), int(round(th * ts / TEXEL)), Image.INTERPOLATE_BILINEAR)
	var dst := Image.create_from_data(gw, gh, false, Image.FORMAT_L8, out)
	var off := (Vector2(float(t.origin[0]), float(t.origin[1])) - origin) / TEXEL
	dst.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(roundi(off.x), roundi(off.y)))
	return dst.get_data()


## Mask sample at world xz (nearest texel): [distance to footprint (m), lane (0..1), distance to cordon edge (m)].
func sample(q: Vector2) -> Vector3:
	var x := int(floor((q.x - origin.x) / TEXEL))
	var y := int(floor((q.y - origin.y) / TEXEL))
	if x < 0 or y < 0 or x >= gw or y >= gh:
		return Vector3(RANGE, 0.0, RANGE)
	var i := y * gw + x
	return Vector3(rg[i * 2] * RANGE / 255.0, lane[i] / 255.0, rg[i * 2 + 1] * RANGE / 255.0)


## May scatter go at world xz `q` (clear of footprints, lanes, cordon bands and the start)?
func clear_at(q: Vector2, clear := CLEAR) -> bool:
	var s := sample(q)
	# the texel sample is up to TEXEL * 0.71 off the point
	return s.x >= clear + TEXEL * 0.71 and s.y < LANE_MAX and s.z >= CLEAR_BAND + TEXEL * 0.71 \
		and q.distance_to(start_xz) > start_r + 1.0


# ------------------------------------------------------------------ ground

func _setup_ground(d: Dictionary) -> void:
	var cfg: Dictionary = preset_cfg
	var noise: Texture2D = load(TextureBaker.NOISE_PATH)
	ground_far = d.get("ground_material")
	if ground_far == null:
		ground_far = EnvArt.build(planet).ground_material
	for k in cfg.ground:
		ground_far.set_shader_parameter(k, cfg.ground[k])
	ground_far.set_shader_parameter("grit", true)
	ground_patch = ground_far.duplicate()
	ground_patch.set_shader_parameter("displace", true)
	materials.append(ground_far)
	materials.append(ground_patch)
	_init_relief(ground_far, noise)
	_init_relief(ground_patch, noise)
	# the big plane goes 3 mm under the patch (the patch's flat parts are at y = 0)
	var ground := loader.get_node_or_null("Ground")
	if ground:
		for ch in ground.get_children():
			if ch is MeshInstance3D:
				(ch as MeshInstance3D).position.y = -FAR_PLANE_DROP


func _init_relief(m: ShaderMaterial, noise: Texture2D) -> void:
	var cfg: Dictionary = preset_cfg
	m.set_shader_parameter("gd_noise", noise)
	m.set_shader_parameter("gd_mask", mask_texture)
	m.set_shader_parameter("gd_lane", lane_texture)
	m.set_shader_parameter("gd_mask_rect", Vector4(origin.x, origin.y, 1.0 / (gw * TEXEL), 1.0 / (gh * TEXEL)))
	m.set_shader_parameter("gd_start", Vector4(start_xz.x, start_xz.y, 0.0, start_r))
	m.set_shader_parameter("gd_amp", float(cfg.amp))
	m.set_shader_parameter("gd_mound", float(cfg.mound))
	m.set_shader_parameter("gd_fade", PATCH_HALF - 2.0)
	m.set_shader_parameter("gd_view", Vector3(INF, 0, INF))
	m.set_shader_parameter("gd_flat_count", 0)


static var _patch_mesh: ArrayMesh


func _build_patch() -> void:
	if _patch_mesh == null:
		_patch_mesh = grid_mesh(int(round(PATCH_HALF * 2.0 / PATCH_STEP)), PATCH_STEP)
	patch = MeshInstance3D.new()
	patch.name = "GroundPatch"
	patch.mesh = _patch_mesh
	patch.material_override = ground_patch
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.extra_cull_margin = 0.5  # the relief rises up to ~0.25 m above the flat mesh
	add_child(patch)


## A flat n x n quad grid of cell size `step`, centred on the origin, normals up.
static func grid_mesh(n: int, step: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	verts.resize((n + 1) * (n + 1))
	norms.resize((n + 1) * (n + 1))
	var half := n * step * 0.5
	for j in n + 1:
		for i in n + 1:
			verts[j * (n + 1) + i] = Vector3(i * step - half, 0.0, j * step - half)
			norms[j * (n + 1) + i] = Vector3.UP
	idx.resize(n * n * 6)
	var k := 0
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			var b := a + 1
			var c := a + n + 1
			var d := c + 1
			# alternate the diagonal so the relief has no directional grain
			if (i + j) & 1:
				idx[k] = a; idx[k + 1] = b; idx[k + 2] = d
				idx[k + 3] = a; idx[k + 4] = d; idx[k + 5] = c
			else:
				idx[k] = a; idx[k + 1] = b; idx[k + 2] = c
				idx[k + 3] = b; idx[k + 4] = d; idx[k + 5] = c
			k += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(-half, -0.05, -half), Vector3(half * 2.0, 0.4, half * 2.0))
	return m


# ------------------------------------------------------------------ per frame

func _process(_delta: float) -> void:
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	if cam == null:
		return
	follow(cam.global_position)


## Moves the patch / relief / scatter to the view at `cp` (each frame from the camera; tests call it directly).
func follow(cp: Vector3) -> void:
	# Snapped to two cells: the grid alternates its quad diagonals (checkerboard), so a one-cell move would flip
	# every quad's triangulation and the relief between the vertices would change shape under a walking
	# player (it shimmered, user report 2026-10-03). The fades follow the camera itself, smoothly (snapped,
	# the relief / scatter in the fade band stepped up a little at every snap).
	var snap := Vector3(snappedf(cp.x, PATCH_SNAP), 0.0, snappedf(cp.z, PATCH_SNAP))
	if snap != _snap:
		_snap = snap
		patch.global_position = snap
		ground_patch.set_shader_parameter("gd_patch", snap)
	var view := Vector3(cp.x, 0.0, cp.z)
	if view != _view:
		_view = view
		for m in materials:
			m.set_shader_parameter("gd_view", view)
	if not _chunks.is_empty():
		_stream(Vector2(cp.x, cp.z))
	if not _tasks.is_empty() or not _ready_chunks.is_empty():
		_apply_ready(2)
	_gather_flat(Vector2(cp.x, cp.z))
	for m in materials:
		m.set_shader_parameter("gd_flat", _flat)
		m.set_shader_parameter("gd_flat_count", _flat_count)


## The flat discs under creatures / moving objects near the view (nearest MAX_FLAT).
func _gather_flat(view: Vector2) -> void:
	var cand: Array = []
	var host := loader.get_parent()
	var player = host.get("player") if host else null
	if player is Node3D and (player as Node3D).is_inside_tree():
		var pp: Vector3 = (player as Node3D).global_position
		cand.append(Vector4(pp.x, pp.z, PLAYER_FLAT, 0.0))
	var r2 := FLAT_RANGE * FLAT_RANGE
	for wo in loader.objects:
		if wo.in_store or wo.hidden or wo.root == null:
			continue
		if not wo.creature and wo.pos == wo.init_pos:
			continue
		var p: Vector3 = wo.root.global_position
		if Vector2(p.x, p.z).distance_squared_to(view) > r2:
			continue
		cand.append(Vector4(p.x, p.z, _radius_of(wo.visual), 0.0))
	var animals = host.get("animals") if host else null
	if animals != null:
		for a in animals.get("animals"):
			var proxy: WorldObj = a.get("proxy")
			if proxy and proxy.root and proxy.root.is_inside_tree():
				var p: Vector3 = proxy.root.global_position
				if Vector2(p.x, p.z).distance_squared_to(view) <= r2:
					cand.append(Vector4(p.x, p.z, _radius_of(proxy.visual) * proxy.root.scale.x, 0.0))
		for s in animals.get("steaks"):
			var node: Node3D = s.get("node")
			if node and node.is_inside_tree():
				var p := node.global_position
				if Vector2(p.x, p.z).distance_squared_to(view) <= r2:
					cand.append(Vector4(p.x, p.z, 0.4, 0.0))
	if cand.size() > MAX_FLAT:
		cand.sort_custom(func(a: Vector4, b: Vector4) -> bool:
			return Vector2(a.x, a.y).distance_squared_to(view) < Vector2(b.x, b.y).distance_squared_to(view))
		cand.resize(MAX_FLAT)
	_flat.resize(MAX_FLAT)
	for i in MAX_FLAT:
		_flat[i] = cand[i] if i < cand.size() else Vector4.ZERO
	_flat_count = cand.size()


func _radius_of(mi: MeshInstance3D) -> float:
	if mi == null:
		return 1.0
	var r = _radius.get(mi)
	if r == null:
		var a := mi.get_aabb()
		r = clampf(maxf(a.size.x, a.size.z) * 0.5, 0.3, 5.0)
		_radius[mi] = r
	return r


# ------------------------------------------------------------------ scatter

func _build_scatter() -> void:
	scatter = Node3D.new()
	scatter.name = "Scatter"
	add_child(scatter)
	var cfg: Dictionary = preset_cfg
	var noise: Texture2D = load(TextureBaker.NOISE_PATH)
	_meshes = {
		"pebble": rock_mesh(0, planet * 101 + 1),
		"rock": rock_mesh(1, planet * 101 + 2),
		"slab": rock_mesh(2, planet * 101 + 3),
		"junk": junk_mesh(cfg.paint, planet * 101 + 4),
		"grass0": tuft_mesh(cfg.grass[0], planet * 101 + 5),
		"grass1": tuft_mesh(cfg.grass[1], planet * 101 + 6),
	}
	for kind in KINDS:
		var m := _material(kind, cfg, noise)
		_mats[kind] = m
		materials.append(m)
		_init_relief(m, noise)
		placed[kind] = PackedVector2Array()
	# density fields (deterministic per planet)
	_fn = FastNoiseLite.new()
	_fn.seed = planet * 7717
	_fn.frequency = 0.045
	_fn.fractal_octaves = 3
	_fn2 = FastNoiseLite.new()
	_fn2.seed = planet * 3301 + 9
	_fn2.frequency = 0.16
	var x_chunks := int(ceil(gw * TEXEL / CHUNK))
	var z_chunks := int(ceil(gh * TEXEL / CHUNK))
	for cz in z_chunks:
		for cx in x_chunks:
			_chunks.append(Vector2i(cx, cz))
	# the chunks around the start now (placed on worker threads), the rest streams in as the view comes near
	var near: Array[Vector2i] = []
	for c in _chunks:
		if _chunk_centre(c).distance_to(start_xz) < START_RANGE:
			near.append(c)
	_build_now(near)


## Builds every chunk not built yet (tests: the whole planet's scatter), on worker threads.
func build_all() -> void:
	_wait_tasks()
	_apply_ready(1 << 30)
	_build_now(_chunks.duplicate())


func _build_now(list: Array[Vector2i]) -> void:
	for c in list:
		_chunks.erase(c)
	var results: Array = []
	results.resize(list.size())
	var gid := WorkerThreadPool.add_group_task(func(i: int) -> void: results[i] = _chunk_data(list[i]), list.size())
	WorkerThreadPool.wait_for_group_task_completion(gid)
	for r in results:
		_apply_chunk(r)


func _chunk_centre(c: Vector2i) -> Vector2:
	return origin + (Vector2(c) + Vector2(0.5, 0.5)) * CHUNK


## Starts placing the nearest unbuilt chunk within STREAM_RANGE of `view` on a worker thread (at most
## MAX_TASKS at a time); `_apply_ready` adds the finished ones (main thread, a couple per frame).
func _stream(view: Vector2) -> void:
	if _tasks.size() >= MAX_TASKS:
		return
	var best := -1
	var bd := STREAM_RANGE * STREAM_RANGE
	for i in _chunks.size():
		var d := _chunk_centre(_chunks[i]).distance_squared_to(view)
		if d < bd:
			bd = d
			best = i
	if best < 0:
		return
	var c := _chunks[best]
	_chunks.remove_at(best)
	_tasks.append(WorkerThreadPool.add_task(_chunk_task.bind(c)))


func _chunk_task(c: Vector2i) -> void:
	var r := _chunk_data(c)
	_mutex.lock()
	_ready_chunks.append(r)
	_mutex.unlock()


func _apply_ready(limit: int) -> void:
	for i in range(_tasks.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_tasks[i]):
			WorkerThreadPool.wait_for_task_completion(_tasks[i])
			_tasks.remove_at(i)
	_mutex.lock()
	var take := _ready_chunks.slice(0, limit)
	_ready_chunks = _ready_chunks.slice(limit)
	_mutex.unlock()
	for r in take:
		_apply_chunk(r)


func _wait_tasks() -> void:
	for t in _tasks:
		WorkerThreadPool.wait_for_task_completion(t)
	_tasks.clear()


func _exit_tree() -> void:
	_wait_tasks()


## Places one chunk's scatter (thread-safe: reads the mask bytes and the noise only). Returns
## {c: Vector2i, kinds: {kind: [multimesh buffer (12 transform + 4 custom floats each), count, positions]}}.
func _chunk_data(c: Vector2i) -> Dictionary:
	var cfg: Dictionary = preset_cfg
	var c0 := origin + Vector2(c) * CHUNK
	var centre := c0 + Vector2.ONE * CHUNK * 0.5
	var rng := RandomNumberGenerator.new()
	var kinds := {}
	for kind in KINDS:
		rng.seed = hash([planet, kind, c.x, c.y])
		var buf := PackedFloat32Array()
		var pos := PackedVector2Array()
		_place_kind(kind, cfg, c0, centre, rng, buf, pos)
		if not pos.is_empty():
			kinds[kind] = [buf, pos.size(), pos]
	return {"c": c, "kinds": kinds}


func _apply_chunk(r: Dictionary) -> void:
	var c: Vector2i = r.c
	var centre := _chunk_centre(c)
	for kind in r.kinds:
		var e: Array = r.kinds[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _meshes[kind]
		mm.instance_count = int(e[1])
		mm.buffer = e[0]
		# setting the buffer directly leaves the AABB empty (the chunk would be culled by its centre)
		mm.custom_aabb = AABB(Vector3(-CHUNK * 0.5 - 0.5, -0.3, -CHUNK * 0.5 - 0.5), Vector3(CHUNK + 1.0, 1.2, CHUNK + 1.0))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d_%d" % [kind, c.x, c.y]
		mmi.multimesh = mm
		mmi.material_override = _mats[kind]
		mmi.position = Vector3(centre.x, 0.0, centre.y)
		var k: Dictionary = KINDS[kind]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k.shadow \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = float(k.fade[1]) + CHUNK * 0.75
		mmi.extra_cull_margin = 0.5
		scatter.add_child(mmi)
		var list: PackedVector2Array = placed[kind]
		list.append_array(e[2])
		placed[kind] = list


func _place_kind(kind: String, cfg: Dictionary, c0: Vector2, centre: Vector2, rng: RandomNumberGenerator,
		buf: PackedFloat32Array, pos: PackedVector2Array) -> void:
	var dens: float = cfg.density.get(kind, 0.0)
	var n := int(dens * CHUNK * CHUNK)
	var k: Dictionary = KINDS[kind]
	var grass := kind.begins_with("grass")
	var clear := CLEAR if not grass else CLEAR - 0.1
	var s0 := float(k.scale[0])
	var s1 := float(k.scale[1])
	for i in n:
		var q := c0 + Vector2(rng.randf(), rng.randf()) * CHUNK
		var a := rng.randf()
		if not clear_at(q, clear):
			continue
		var s := sample(q)
		# density: clumped by noise; junk gathers near objects (but clear of them), grass avoids busy ground
		var field := _fn.get_noise_2d(q.x, q.y) * 0.5 + 0.5
		var p: float
		match kind:
			"pebble": p = 0.35 + 0.65 * smoothstep(0.3, 0.7, field)
			"rock", "slab": p = smoothstep(0.45, 0.75, field + (_fn2.get_noise_2d(q.x, q.y) * 0.25))
			"junk": p = 0.25 + 0.75 * (1.0 - smoothstep(CLEAR + 0.5, 6.0, s.x)) + 0.3 * smoothstep(0.0, 0.02, s.y)
			_: p = smoothstep(0.35, 0.65, 1.0 - field + _fn2.get_noise_2d(q.y, q.x) * 0.35) \
				* (0.35 + 0.65 * smoothstep(CLEAR, 3.0, s.x))
		if a > p:
			continue
		var sc := lerpf(s0, s1, pow(rng.randf(), 1.7))
		var basis := Basis(Vector3.UP, rng.randf() * TAU)
		if grass:
			basis = Basis(Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized(), rng.randf_range(-0.12, 0.12)) * basis
			basis = basis.scaled_local(Vector3(sc, sc * rng.randf_range(0.75, 1.3), sc))
		else:
			if kind != "pebble":
				basis = Basis(Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized(), rng.randf_range(-0.25, 0.25)) * basis
			basis = basis.scaled_local(Vector3(sc * rng.randf_range(0.8, 1.25), sc * rng.randf_range(0.8, 1.2), sc * rng.randf_range(0.8, 1.25)))
		var o := Vector2(q.x - centre.x, q.y - centre.y)
		buf.append_array([basis.x.x, basis.y.x, basis.z.x, o.x, basis.x.y, basis.y.y, basis.z.y, 0.0,
			basis.x.z, basis.y.z, basis.z.z, o.y,
			rng.randf(), rng.randf() * rng.randf(), rng.randf() * (0.4 + 0.6 * float(grass)), rng.randf()])
		pos.append(q)


func _material(kind: String, cfg: Dictionary, noise: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var k: Dictionary = KINDS[kind]
	if kind.begins_with("grass"):
		var g: Dictionary = cfg.grass[0 if kind == "grass0" else 1]
		m.shader = load("res://shaders/ground_grass.gdshader")
		m.set_shader_parameter("tip_color", g.tip)
		m.set_shader_parameter("alt_color", g.alt)
		m.set_shader_parameter("dry_color", g.dry)
		m.set_shader_parameter("dust_color", cfg.dust)
		m.set_shader_parameter("sway", 0.06)
		m.set_shader_parameter("sway_speed", 1.5)
	else:
		m.shader = load("res://shaders/ground_rock.gdshader")
		m.set_shader_parameter("color_a", cfg.rock_a)
		m.set_shader_parameter("color_b", cfg.rock_b)
		m.set_shader_parameter("tint", cfg.rock_tint)
		m.set_shader_parameter("dust_color", cfg.dust)
		m.set_shader_parameter("metal", 1.0 if kind == "junk" else 0.0)
		m.set_shader_parameter("sink", {"pebble": 0.2, "rock": 0.22, "slab": 0.15, "junk": 0.004}[kind])
		m.set_shader_parameter("dust_amount", 0.45 if kind == "junk" else 0.6)
		m.set_shader_parameter("pattern_scale", 12.0 if kind == "junk" else 1.6)
	m.set_shader_parameter("noise_tex", noise)
	m.set_shader_parameter("fade_near", float(k.fade[0]))
	m.set_shader_parameter("fade_far", float(k.fade[1]))
	m.set_shader_parameter("saturation", float(cfg.ground.saturation))
	return m


# ------------------------------------------------------------------ meshes

## Rock meshes, radius ~1 (the instance scale sizes them): 0 pebble (12-vertex), 1 rock, 2 flat slab.
static func rock_mesh(variant: int, seed_: int) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = 1.1
	var verts := _icosphere(0 if variant == 0 else 1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var squash: float = [0.6, 0.62, 0.3][variant]
	var pv := PackedVector3Array()
	for v: Vector3 in verts:
		var r := 1.0 + n.get_noise_3dv(v * 1.3) * (0.35 if variant != 2 else 0.2)
		var w := v * r
		w.y *= squash
		if variant == 2:  # angular, broken slab: flatten the top
			w.y = minf(w.y, 0.16)
		pv.append(w)
	for i in range(0, pv.size(), 3):
		var a := pv[i]
		var b := pv[i + 1]
		var c := pv[i + 2]
		var nn := (c - a).cross(b - a).normalized()  # clockwise (Godot front) faces
		for v in [a, b, c]:
			st.set_normal(nn if variant != 1 else ((v as Vector3).normalized() * 0.5 + nn * 0.5).normalized())
			st.set_color(Color.WHITE)
			st.add_vertex(v)
	return st.commit()


## Triangle soup of a unit icosphere (0 or 1 subdivision), outward winding for Godot (clockwise front faces).
static func _icosphere(sub: int) -> PackedVector3Array:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var p := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var f := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2],
		[10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11],
		[6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var tris := PackedVector3Array()
	for fc in f:
		tris.append_array([(p[fc[0]] as Vector3).normalized(), (p[fc[1]] as Vector3).normalized(), (p[fc[2]] as Vector3).normalized()])
	for s in sub:
		var nt := PackedVector3Array()
		for i in range(0, tris.size(), 3):
			var a := tris[i]
			var b := tris[i + 1]
			var c := tris[i + 2]
			var ab := ((a + b) * 0.5).normalized()
			var bc := ((b + c) * 0.5).normalized()
			var ca := ((c + a) * 0.5).normalized()
			nt.append_array([a, ab, ca, b, bc, ab, c, ca, bc, ab, bc, ca])
		tris = nt
	# the table above winds counter-clockwise seen from outside; Godot's front faces are clockwise
	for i in range(0, tris.size(), 3):
		var tmp := tris[i + 1]
		tris[i + 1] = tris[i + 2]
		tris[i + 2] = tmp
	return tris


## A small heap of scrap (metres, ~0.35 m across): a bent painted plate, a pipe stub, a hex nut, a rod and an
## angle bracket. COLOR.rgb = paint, COLOR.a = 1 painted / 0 bare metal.
static func junk_mesh(paints: Array, seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint: Color = paints[rng.randi() % paints.size()]
	paint.a = 1.0
	var bare := Color(0.5, 0.5, 0.5, 0.0)
	# bent plate: two panels meeting at a crease
	var t1 := Transform3D(Basis(Vector3.FORWARD, 0.0), Vector3(-0.06, 0.004, 0.0))
	_box(st, t1, Vector3(0.16, 0.006, 0.14), paint)
	var t2 := Transform3D(Basis(Vector3.BACK, deg_to_rad(28.0)), Vector3(0.075, 0.022, 0.0))
	_box(st, t2, Vector3(0.12, 0.006, 0.14), paint)
	# pipe stub lying across
	_cyl(st, Transform3D(Basis(Vector3.FORWARD, PI * 0.5) * Basis(Vector3.UP, 0.6), Vector3(0.02, 0.022, 0.11)), 0.022, 0.24, 8, bare)
	# hex nut
	_cyl(st, Transform3D(Basis.IDENTITY, Vector3(-0.13, 0.009, -0.1)), 0.022, 0.018, 6, bare)
	# rod
	_box(st, Transform3D(Basis(Vector3.UP, -0.9), Vector3(0.1, 0.006, -0.1)), Vector3(0.22, 0.01, 0.01), bare)
	# angle bracket (painted)
	var tb := Transform3D(Basis(Vector3.UP, 1.9), Vector3(-0.12, 0.004, 0.11))
	_box(st, tb, Vector3(0.07, 0.005, 0.035), paints[(rng.randi() + 1) % paints.size()] * Color(1, 1, 1, 0) + Color(0, 0, 0, 1))
	_box(st, tb * Transform3D(Basis.IDENTITY, Vector3(0.035, 0.02, 0.0)), Vector3(0.005, 0.04, 0.035), Color(paint, 1.0))
	st.generate_normals()
	return st.commit()


static func _box(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var c := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var faces := [[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0]]
	for f in faces:
		var q := [xf * (c[f[0]] as Vector3), xf * (c[f[1]] as Vector3), xf * (c[f[2]] as Vector3), xf * (c[f[3]] as Vector3)]
		for tri in [[0, 1, 2], [0, 2, 3]]:
			for k in tri:
				st.set_color(col)
				st.add_vertex(q[k])


static func _cyl(st: SurfaceTool, xf: Transform3D, r: float, h: float, sides: int, col: Color) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0, sin(a1) * r)
		var up := Vector3(0, h * 0.5, 0)
		var quad := [xf * (p0 - up), xf * (p1 - up), xf * (p1 + up), xf * (p0 + up)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.add_vertex(quad[k])
		for cap in [[xf * up, xf * (p0 + up), xf * (p1 + up)], [xf * -up, xf * (p1 - up), xf * (p0 - up)]]:
			for v in cap:
				st.set_color(col)
				st.add_vertex(v)


## A grass / plant tuft (metres): `blades` tapered blades in a loose clump, each 4 segments, bending out
## and (curl > 0) curling over at the tip like an alien frond. COLOR.rgb tint, COLOR.a flex (0 base .. 1 tip).
static func tuft_mesh(g: Dictionary, seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 4
	var col: Color = g.col
	for b in int(g.blades):
		var yaw := TAU * b / float(g.blades) + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(yaw), 0, sin(yaw))
		var root := out * rng.randf_range(0.0, 0.035)
		var hgt := rng.randf_range(g.h[0], g.h[1])
		var lean := rng.randf_range(0.15, 1.0) * float(g.bend)
		var curl := float(g.curl) * rng.randf_range(0.5, 1.0)
		var w := float(g.w) * rng.randf_range(0.8, 1.25)
		var side := out.cross(Vector3.UP).normalized()
		var shade := rng.randf_range(0.8, 1.15)
		var pts: Array[Vector3] = []
		var ang := 0.0
		var p := root
		pts.append(p)
		for s in segs:
			var t := float(s + 1) / segs
			ang = lean * t + curl * t * t * 1.6
			var dir := (Vector3.UP * cos(ang) + out * sin(ang)).normalized()
			p += dir * hgt / segs
			pts.append(p)
		for s in segs:
			var t0 := float(s) / segs
			var t1 := float(s + 1) / segs
			var w0 := w * (1.0 - t0 * 0.85)
			var w1 := w * (1.0 - t1 * 0.85) if s < segs - 1 else 0.0
			var a0 := pts[s] - side * w0
			var b0 := pts[s] + side * w0
			var a1 := pts[s + 1] - side * w1
			var b1 := pts[s + 1] + side * w1
			var c0 := Color(col.r * shade, col.g * shade, col.b * shade, t0)
			var c1 := Color(col.r * shade, col.g * shade, col.b * shade, t1)
			var nrm := (b0 - a0).cross(a1 - a0).normalized()
			if nrm.dot(out) < 0.0:
				nrm = -nrm
			for v in [[a0, c0, Vector2(0, t0)], [b0, c0, Vector2(1, t0)], [b1, c1, Vector2(1, t1)],
					[a0, c0, Vector2(0, t0)], [b1, c1, Vector2(1, t1)], [a1, c1, Vector2(0, t1)]]:
				st.set_normal((nrm + Vector3.UP * 0.6).normalized())
				st.set_color(v[1])
				st.set_uv(v[2])
				st.add_vertex(v[0])
	return st.commit()


# ------------------------------------------------------------------ warm-up

## One small instance of every ground-detail look (patch material, each scatter kind with its material) for the
## shader warm-up (shader_warmup.gd), so a kind first seen mid-game does not hitch.
func warmup_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	var p := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.6, 0.6)
	p.mesh = pm
	p.material_override = ground_patch
	p.rotation.x = PI * 0.5
	out.append(p)
	for kind in KINDS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _meshes[kind]
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		mm.set_instance_custom_data(0, Color(0.5, 0.5, 0.5, 0.0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _mats[kind]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if KINDS[kind].shadow 			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3.ONE * (4.0 if kind in ["pebble", "rock", "slab"] else 2.0)
		out.append(mi)
	return out
