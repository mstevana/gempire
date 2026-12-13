class_name AgeEnvArt
extends Node
## AGE art pass (2026-10-03): the remade ground, roads, sky, horizon and day / night lighting of the 6 AGE 3D
## levels (M1_00 city, M1_01 prison, M2_00 fortress, M2_09, M4_00 desert island, M4_01 robot complex), in the
## remake look only. The classic look (F2) keeps AgeMain's original sky / ground ramps and flat palette models:
## set_classic(true) hands the WorldEnvironment back to AgeMain's own Environment and hides everything here.
##
## Built on GE's art (shared, unchanged for GE):
##   * ground: games/age/shaders/age_ground.gdshader (GE's ground.gdshader + AGE roads) on the loader's Ground
##     plane, and GroundDetail (relief patch, cracks, grime, stains, rocks, junk, alien grass, the shimmer-free
##     patch) with a per-level preset (GroundDetail.build's `preset`) and the road polygons as its lane field
##     (games/age/data/worlds/ground_roads_<LEVEL>.json, bake_ground_roads.py): roads are flat, scatter-free and
##     painted as worn asphalt, concrete slabs, deck plates or dirt tracks;
##   * acid (2026-10-05): the tag-3 ground polygons are acid channels / pools (every "CAREFUL ACID!" zone lies on
##     one); bake_ground_roads.py leaves them out of the roads and bakes their signed distance field
##     (ground_acid_<LEVEL>.json), which age_ground.gdshader draws as a sunken channel of glowing, bubbling acid
##     with stained, striped banks (ACID per level); their inside joins GroundDetail's lanes (flat, no scatter);
##   * quicksand (2026-10-08): the tag-6 polygon (M2_00, zone 118) is baked the same way
##     (ground_quicksand_<LEVEL>.json, `sand_field`) and drawn as wet, rippling sand with sinking tracks;
##   * sky: shaders/alien_sky.gdshader (SkyArt, preset registered in SkyArt.EXTRA under the level's id) whose
##     scattering colours follow the level's live VGA sky / ground ramps (AgePalette: JOUR / NUIT blended by the
##     night weight), graded to dusty, desaturated tones, so day, dusk, night and dawn keep the original's colour
##     direction; stars and the night glow come out when the palette goes dark;
##   * horizon: HorizonArt (preset in HorizonArt.EXTRA): badlands, mesas, mountains and structures per level;
##   * light: one DirectionalLight3D is the sun by day (rises / sets with the clock, warm and low at dusk and
##     dawn) and the moon by night (cold, dim, drawn by the sky as a small bright disc), plus a night ambient tint
##     and exposure, so night reads as night.
## Hooks (AgeMain): AgeEnvArt.attach(host) at the end of build(), set_classic(on) from set_classic_look,
## update() from _update_sky; the node follows the clock itself (AgeState.clock_changed).

const SkyArt := preload("res://scripts/art/sky_art.gd")
const HorizonArt := preload("res://scripts/art/horizon_art.gd")
const TextureBaker := preload("res://scripts/art/texture_baker.gd")
const GROUND_SHADER := preload("res://games/age/shaders/age_ground.gdshader")

## Preset ids (SkyArt / HorizonArt EXTRA, GroundDetail seeds and mask cache): clear of GE's planets 1, 2, 4.
const IDS := {"M1_00": 101, "M1_01": 102, "M2_00": 103, "M2_09": 104, "M4_00": 105, "M4_01": 106, "M3_00": 107}
## Levels drawn with another level's look (2026-10-08): M3_00, the arrival band (AgeRoomHost) flying over Shade,
## takes M1_00's sky, soil, roads style and city horizon; its own road mask (ground_roads_M3_00.json) and id.
const LOOK_OF := {"M3_00": "M1_00"}

## Per-level look. sky: SkyArt keys (colours are replaced from the palette at runtime) + base planet;
## grade: [desaturation, dust colour, dust mix] for the palette colours; soil: ground material; road: road
## look (age_ground.gdshader road_*); gd: GroundDetail overrides on a GE planet preset; horizon: HorizonArt
## overrides on a GE planet preset; fog: density; moon_dir: the night light; ambient: day ambient energy.
const LEVELS := {
	# Shade, the capital city: smoggy blue sky, a big ringed gas giant; urban wasteland verges between worn
	# asphalt roads, weeds and junk; the city's other districts on the horizon (lit windows at night)
	"M1_00": {
		"sky_base": 1, "sky": {"cover": 0.45, "cloud_density": 1.2, "cirrus": 0.35, "stars": 1.0, "strata": 0.7,
			"moon": 0.085, "moon_dir": Vector3(0.62, 0.3, -0.72), "moon_a": Color(0.78, 0.74, 0.68), "moon_b": Color(0.45, 0.42, 0.4),
			"bands": 1.0, "ring": 0.6, "ring_tilt": -0.7, "moon2": 0.014, "moon2_dir": Vector3(-0.4, 0.5, -0.77),
			"moon2_col": Color(0.66, 0.62, 0.6), "moon3": 0.0, "sun2_size": 0.0, "range_h": 0.04},
		"grade": [0.5, Color(0.55, 0.52, 0.46), 0.25],
		"soil": {"soil_a": Color(0.44, 0.44, 0.38), "soil_b": Color(0.31, 0.32, 0.28), "patch": Color(0.36, 0.36, 0.34),
			"speck": Color(0.2, 0.2, 0.19), "patch_amt": 0.35, "ripple": 0.15, "crack": 0.45, "speck_amt": 0.5, "wet": 0.15},
		"road": {"road_amount": 1.0, "road_color": Color(0.19, 0.19, 0.2), "road_color2": Color(0.12, 0.12, 0.13),
			"road_paint": Color(0.66, 0.58, 0.3), "road_paint_amount": 0.7, "road_crack": 0.9, "road_pothole": 0.6,
			"road_spill": Color(0.38, 0.37, 0.32)},
		"gd_base": 2, "gd": {"amp": 0.8, "mound": 0.1,
			"ground": {"crack_amount": 0.55, "mud_color": Color(0.47, 0.46, 0.4), "grime_color": Color(0.15, 0.15, 0.14),
				"grime_amount": 0.8, "oil_amount": 0.8, "chem_color": Color(0.32, 0.38, 0.22), "saturation": 0.7},
			"rock_a": Color(0.45, 0.45, 0.46), "rock_b": Color(0.26, 0.27, 0.29), "rock_tint": Color(0.42, 0.4, 0.36),
			"dust": Color(0.45, 0.45, 0.4),
			"grass": [
				{"blades": 8, "h": [0.08, 0.24], "w": 0.011, "bend": 0.4, "curl": 0.2, "col": Color(0.3, 0.38, 0.3),
					"tip": Color(0.5, 0.5, 0.36), "alt": Color(0.36, 0.3, 0.4), "dry": Color(0.5, 0.48, 0.36)},
				{"blades": 5, "h": [0.06, 0.14], "w": 0.026, "bend": 0.55, "curl": 0.9, "col": Color(0.26, 0.36, 0.38),
					"tip": Color(0.52, 0.3, 0.42), "alt": Color(0.34, 0.36, 0.26), "dry": Color(0.46, 0.42, 0.34)}],
			"density": {"pebble": 2.0, "rock": 0.1, "slab": 0.06, "junk": 0.09, "grass0": 0.5, "grass1": 0.15}},
		"horizon_base": 2, "horizon": {"rock_a": Color(0.42, 0.42, 0.4), "rock_b": Color(0.3, 0.3, 0.3),
			"rock_dark": Color(0.12, 0.12, 0.13), "dust": Color(0.48, 0.47, 0.42), "structures": "city"},
		"fog": 0.0022, "moon_dir": Vector3(-0.4, 0.55, -0.73), "ambient": 0.9, "windows": [0.12, 0.35],
	},
	# The prison block: an interior; the corridors' floor is grimy concrete slabs
	"M1_01": {
		"sky_base": 1, "sky": {"cover": 0.6, "cloud_density": 1.3, "cirrus": 0.2, "stars": 0.8, "strata": 0.6,
			"moon": 0.0, "moon2": 0.0, "moon3": 0.0, "sun2_size": 0.0, "range_h": 0.03},
		"grade": [0.5, Color(0.52, 0.5, 0.5), 0.25],
		"soil": {"soil_a": Color(0.38, 0.37, 0.36), "soil_b": Color(0.28, 0.27, 0.27), "patch": Color(0.32, 0.31, 0.31),
			"speck": Color(0.18, 0.17, 0.17), "patch_amt": 0.2, "ripple": 0.0, "crack": 0.3, "speck_amt": 0.4, "wet": 0.25},
		"road": {"road_amount": 1.0, "road_color": Color(0.36, 0.35, 0.37), "road_color2": Color(0.27, 0.26, 0.27),
			"road_paint": Color(0.6, 0.5, 0.2), "road_paint_amount": 0.8, "road_tile": 1.6, "road_crack": 0.7,
			"road_pothole": 0.35, "road_spill": Color(0.3, 0.29, 0.28)},
		"gd_base": 2, "gd": {"amp": 0.4, "mound": 0.05,
			"ground": {"crack_amount": 0.4, "mud_color": Color(0.4, 0.39, 0.38), "grime_color": Color(0.12, 0.11, 0.12),
				"grime_amount": 0.9, "oil_amount": 0.8, "saturation": 0.6},
			"rock_a": Color(0.42, 0.41, 0.42), "rock_b": Color(0.25, 0.24, 0.26), "rock_tint": Color(0.4, 0.38, 0.38),
			"dust": Color(0.4, 0.39, 0.38),
			"density": {"pebble": 1.5, "rock": 0.04, "slab": 0.08, "junk": 0.06, "grass0": 0.0, "grass1": 0.0}},
		"horizon_base": 2, "horizon": {"rock_a": Color(0.4, 0.38, 0.4), "rock_b": Color(0.28, 0.27, 0.29),
			"structures": "city"},
		"fog": 0.002, "moon_dir": Vector3(-0.4, 0.55, -0.73), "ambient": 0.95, "windows": [0.12, 0.35],
	},
	# The general's fortress area (planet 2): pink smoggy sky, cracked maroon clay, concrete slab roads, outposts
	"M2_00": {
		"sky_base": 2, "sky": {"cover": 0.5, "cloud_density": 1.3, "cirrus": 0.3, "stars": 0.9, "strata": 0.85,
			"moon": 0.06, "moon_dir": Vector3(0.6, 0.42, 0.68), "moon_a": Color(0.88, 0.84, 0.86), "moon_b": Color(0.5, 0.46, 0.5),
			"bands": 0.0, "ring": 0.0, "moon2": 0.017, "moon2_dir": Vector3(-0.7, 0.32, 0.3), "moon2_col": Color(0.7, 0.45, 0.36),
			"moon3": 0.0, "sun2_size": 0.0, "range_h": 0.045},
		"grade": [0.45, Color(0.6, 0.48, 0.44), 0.25],
		"soil": {"soil_a": Color(0.56, 0.42, 0.37), "soil_b": Color(0.42, 0.3, 0.27), "patch": Color(0.5, 0.45, 0.43),
			"speck": Color(0.26, 0.19, 0.17), "patch_amt": 0.4, "ripple": 0.25, "crack": 0.7, "speck_amt": 0.35, "wet": 0.0},
		"road": {"road_amount": 1.0, "road_color": Color(0.46, 0.41, 0.4), "road_color2": Color(0.33, 0.29, 0.28),
			"road_paint": Color(0.7, 0.62, 0.45), "road_paint_amount": 0.4, "road_tile": 3.0, "road_crack": 0.8,
			"road_pothole": 0.3, "road_spill": Color(0.52, 0.38, 0.33)},
		"gd_base": 2, "gd": {},
		"horizon_base": 2, "horizon": {"structures": "outpost"},
		"fog": 0.0022, "moon_dir": Vector3(0.45, 0.6, 0.66), "ambient": 0.9, "windows": [0.0, 0.0],
	},
	# M2_09, the stand-alone scene on planet 2: the same land, no roads
	"M2_09": {
		"sky_base": 2, "sky": {"cover": 0.45, "cloud_density": 1.3, "cirrus": 0.35, "stars": 0.9, "strata": 0.85,
			"moon": 0.06, "moon_dir": Vector3(0.6, 0.42, 0.68), "moon_a": Color(0.88, 0.84, 0.86), "moon_b": Color(0.5, 0.46, 0.5),
			"bands": 0.0, "ring": 0.0, "moon2": 0.017, "moon2_dir": Vector3(-0.7, 0.32, 0.3), "moon2_col": Color(0.7, 0.45, 0.36),
			"moon3": 0.0, "sun2_size": 0.0, "range_h": 0.05},
		"grade": [0.45, Color(0.6, 0.48, 0.44), 0.25],
		"soil": {"soil_a": Color(0.58, 0.44, 0.38), "soil_b": Color(0.44, 0.31, 0.27), "patch": Color(0.5, 0.45, 0.43),
			"speck": Color(0.26, 0.19, 0.17), "patch_amt": 0.4, "ripple": 0.35, "crack": 0.75, "speck_amt": 0.35, "wet": 0.0},
		"road": {"road_amount": 0.0},
		"gd_base": 2, "gd": {},
		"horizon_base": 2, "horizon": {"structures": "outpost"},
		"fog": 0.0018, "moon_dir": Vector3(0.45, 0.6, 0.66), "ambient": 0.9, "windows": [0.0, 0.0],
	},
	# The desert island (planet 4): deep blue sky, wind-rippled sand, dry tufts, dirt tracks, bare rock ranges
	"M4_00": {
		"sky_base": 1, "sky": {"cover": 0.22, "cloud_density": 0.9, "cirrus": 0.6, "stars": 1.2, "strata": 0.5,
			"moon": 0.11, "moon_dir": Vector3(-0.5, 0.38, -0.78), "moon_a": Color(0.62, 0.68, 0.86), "moon_b": Color(0.32, 0.36, 0.5),
			"bands": 1.0, "ring": 0.75, "ring_tilt": 0.9, "moon2": 0.016, "moon2_dir": Vector3(0.35, 0.52, -0.78),
			"moon2_col": Color(0.7, 0.62, 0.55), "moon3": 0.008, "moon3_dir": Vector3(-0.2, 0.62, 0.75),
			"moon3_col": Color(0.72, 0.66, 0.6), "sun2_size": 0.0, "range_h": 0.035, "haze_height": 0.06},
		"grade": [0.4, Color(0.72, 0.64, 0.48), 0.2],
		"soil": {"soil_a": Color(0.68, 0.6, 0.43), "soil_b": Color(0.55, 0.47, 0.33), "patch": Color(0.5, 0.45, 0.38),
			"speck": Color(0.3, 0.26, 0.2), "patch_amt": 0.22, "ripple": 1.0, "crack": 0.2, "speck_amt": 0.4, "wet": 0.0},
		"road": {"road_amount": 1.0, "road_dirt": 1.0, "road_color": Color(0.5, 0.43, 0.32), "road_spill": Color(0.62, 0.55, 0.4),
			"road_paint_amount": 0.0},
		"gd_base": 1, "gd": {"amp": 1.2, "mound": 0.14,
			"ground": {"crack_amount": 0.3, "mud_color": Color(0.66, 0.58, 0.44), "grime_color": Color(0.26, 0.22, 0.17),
				"grime_amount": 0.6, "oil_amount": 0.35, "saturation": 0.8},
			"rock_a": Color(0.55, 0.48, 0.4), "rock_b": Color(0.32, 0.28, 0.25), "rock_tint": Color(0.6, 0.45, 0.3),
			"dust": Color(0.7, 0.6, 0.44),
			"grass": [
				{"blades": 9, "h": [0.1, 0.3], "w": 0.01, "bend": 0.35, "curl": 0.0, "col": Color(0.52, 0.5, 0.3),
					"tip": Color(0.78, 0.7, 0.45), "alt": Color(0.5, 0.42, 0.3), "dry": Color(0.66, 0.56, 0.38)},
				{"blades": 6, "h": [0.08, 0.2], "w": 0.03, "bend": 0.55, "curl": 1.0, "col": Color(0.42, 0.5, 0.3),
					"tip": Color(0.75, 0.36, 0.2), "alt": Color(0.5, 0.46, 0.28), "dry": Color(0.6, 0.5, 0.34)}],
			"density": {"pebble": 1.4, "rock": 0.12, "slab": 0.02, "junk": 0.015, "grass0": 0.18, "grass1": 0.06}},
		"horizon_base": 1, "horizon": {"rock_a": Color(0.66, 0.54, 0.38), "rock_b": Color(0.48, 0.38, 0.27),
			"dust": Color(0.72, 0.62, 0.45), "structures": "ruins"},
		"fog": 0.0014, "moon_dir": Vector3(-0.3, 0.6, 0.74), "ambient": 0.85, "windows": [0.0, 0.0],
	},
	# The robot complex (planet 4): oily dark sand with rust-red iron mud, metal deck plate corridors, masts
	"M4_01": {
		"sky_base": 1, "sky": {"cover": 0.35, "cloud_density": 1.1, "cirrus": 0.4, "stars": 1.1, "strata": 0.6,
			"moon": 0.1, "moon_dir": Vector3(-0.5, 0.38, -0.78), "moon_a": Color(0.62, 0.68, 0.86), "moon_b": Color(0.32, 0.36, 0.5),
			"bands": 1.0, "ring": 0.75, "ring_tilt": 0.9, "moon2": 0.016, "moon2_dir": Vector3(0.35, 0.52, -0.78),
			"moon2_col": Color(0.7, 0.62, 0.55), "moon3": 0.0, "sun2_size": 0.0, "range_h": 0.04},
		"grade": [0.45, Color(0.6, 0.56, 0.46), 0.25],
		"soil": {"soil_a": Color(0.46, 0.42, 0.33), "soil_b": Color(0.33, 0.3, 0.24), "patch": Color(0.36, 0.33, 0.3),
			"speck": Color(0.18, 0.16, 0.14), "patch_amt": 0.35, "ripple": 0.4, "crack": 0.35, "speck_amt": 0.5, "wet": 0.2},
		"road": {"road_amount": 1.0, "road_color": Color(0.3, 0.31, 0.31), "road_color2": Color(0.22, 0.22, 0.23),
			"road_paint": Color(0.72, 0.6, 0.2), "road_paint_amount": 0.75, "road_tile": 2.0, "road_metal": 1.0,
			"road_crack": 0.25, "road_pothole": 0.1, "road_spill": Color(0.4, 0.36, 0.28)},
		"gd_base": 4, "gd": {"amp": 0.9,
			"ground": {"crack_amount": 0.35, "mud_color": Color(0.45, 0.4, 0.3), "grime_color": Color(0.12, 0.11, 0.09),
				"grime_amount": 0.85, "oil_amount": 0.9, "iron_amount": 0.4, "iron_color": Color(0.38, 0.2, 0.12), "saturation": 0.75},
			"density": {"pebble": 1.6, "rock": 0.08, "slab": 0.04, "junk": 0.1, "grass0": 0.6, "grass1": 0.15}},
		"horizon_base": 1, "horizon": {"rock_a": Color(0.5, 0.44, 0.36), "rock_b": Color(0.34, 0.3, 0.25), "structures": "outpost"},
		"fog": 0.0018, "moon_dir": Vector3(-0.3, 0.6, 0.74), "ambient": 0.85, "windows": [0.0, 0.0],
	},
}

## Acid look per level (age_ground.gdshader acid_*; levels without a ground_acid_<LEVEL>.json have none).
const ACID := {
	"M1_00": {"acid_color": Color(0.15, 0.3, 0.035), "acid_glow": Color(0.45, 1.0, 0.1), "acid_stain": Color(0.36, 0.38, 0.13)},
	"M2_00": {"acid_color": Color(0.24, 0.32, 0.035), "acid_glow": Color(0.62, 0.95, 0.1), "acid_stain": Color(0.4, 0.34, 0.13),
		"acid_wall": Color(0.42, 0.34, 0.31)},
	"M4_00": {"acid_color": Color(0.14, 0.33, 0.06), "acid_glow": Color(0.4, 1.0, 0.2), "acid_stain": Color(0.48, 0.46, 0.2),
		"acid_wall": Color(0.5, 0.45, 0.37), "acid_wall_tilt": 0.6, "acid_wall_fill": 0.25},
}

var host: Node
var level := ""
## The acid distance field (L8, v = 0.5 + 0.5 d / range) and its placement; null when the level has none.
var acid_image: Image
var acid_origin := Vector2.ZERO
var acid_texel := 0.5
var acid_range := 4.0
## The quicksand distance field (same format, ground_quicksand_<LEVEL>.json); null when the level has none.
var sand_image: Image
var sand_origin := Vector2.ZERO
var sand_texel := 0.5
var sand_range := 4.0
var id := 0
var cfg: Dictionary
var environment: Environment
var light: DirectionalLight3D
var sky_material: ShaderMaterial
var ground_material: ShaderMaterial
var horizon: Node3D
var ground_detail: GroundDetail
## The rust-glow city (AgeCityArt, M1_00 / M3_00; Display.rust_glow_city): scenery + golden-hour grade.
var city: AgeCityArt
## The road-lining repeaters drawn as street lamps (age_street_lamps.gd; M1_00, with the rust-glow city on).
var lamps: Node3D
const StreetLamps := preload("res://games/age/scripts/art/age_street_lamps.gd")
var center := Vector3.ZERO
var radius := 60.0
var classic := false
var build_ms := 0.0
## The light's role and values of the last update (tests): "sun" / "moon", elevation (deg), energy.
var light_role := "sun"
var sun_elevation := 0.0
var _d := {}


static func has_level(lv: String) -> bool:
	return LEVELS.has(LOOK_OF.get(lv, lv))


## Builds the remade ground / sky / horizon / light for the host's level (after its world, palette and
## environment exist) and adds itself to the host. Null for a level without a look here.
static func attach(p_host: Node) -> AgeEnvArt:
	var lv := String(p_host.get("level"))
	if not has_level(lv):
		return null
	var t0 := Time.get_ticks_usec()
	var a := AgeEnvArt.new()
	a.name = "AgeEnvArt"
	a.host = p_host
	a.level = lv
	a.id = IDS[lv]
	a.cfg = LEVELS[LOOK_OF.get(lv, lv)]
	p_host.add_child(a)
	a._build()
	a.build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	print_verbose("AgeEnvArt %s: %.0f ms" % [lv, a.build_ms])
	return a


func _build() -> void:
	TextureBaker.bake_all()
	var loader: WorldLoader = host.get("loader")
	_play_area(loader)
	# sky preset (colours get replaced by update())
	var sp: Dictionary = SkyArt.PRESETS[int(cfg.sky_base)].duplicate(true)
	sp.merge(cfg.sky, true)
	SkyArt.EXTRA[id] = sp
	sky_material = SkyArt.material(id)
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	# frame budget (AGE art pass: within ~1 ms of the earlier remake look): no radiance cubemap (the animated
	# sky would re-render it all the time): the ambient is a colour taken from the live palette (update()),
	# reflections off; no SSAO, no glow (tests/age_art_perf.tscn --parts: glow ~0.2..1.4 ms GPU); the sun's
	# shadows in two splits over 80 m (four splits cost ~0.8..1.6 ms more)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_white = 6.0
	environment.glow_enabled = false
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	environment.fog_density = float(cfg.fog)
	environment.fog_sky_affect = 0.0
	environment.fog_aerial_perspective = 0.35
	environment.fog_sun_scatter = 0.15
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 1.0
	environment.adjustment_contrast = 1.05
	light = DirectionalLight3D.new()
	light.name = "SunMoon"
	light.shadow_enabled = true
	light.shadow_blur = 1.0
	light.shadow_bias = 0.03
	light.shadow_normal_bias = 1.2
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	light.directional_shadow_blend_splits = true
	light.directional_shadow_max_distance = 80.0
	add_child(light)
	# ground plane (enlarged to meet the horizon) with the AGE ground material
	ground_material = ShaderMaterial.new()
	ground_material.shader = GROUND_SHADER
	ground_material.set_shader_parameter("noise_tex", load(TextureBaker.NOISE_PATH))
	ground_material.set_shader_parameter("normal_tex", load(TextureBaker.NORMAL_PATH))
	var s: Dictionary = cfg.soil
	for k in [["color_a", "soil_a"], ["color_b", "soil_b"], ["patch_color", "patch"], ["speck_color", "speck"],
			["patch_amount", "patch_amt"], ["ripple_amount", "ripple"], ["crack_amount", "crack"],
			["speck_amount", "speck_amt"], ["wet_amount", "wet"]]:
		ground_material.set_shader_parameter(k[0], s[k[1]])
	for k in cfg.road:
		ground_material.set_shader_parameter(k, cfg.road[k])
	_setup_acid()
	var ground := loader.get_node_or_null("Ground")
	if ground:
		for ch in ground.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).mesh is PlaneMesh:
				var pm := PlaneMesh.new()   # own mesh: AgeMain's classic tint stays on the original one's material
				pm.size = Vector2.ONE * radius * 2.7
				pm.material = ground_material
				(ch as MeshInstance3D).mesh = pm
				# the flat plane never needs to cast (it lies 3 mm under the relief patch: it would speckle it)
				(ch as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				(ch as MeshInstance3D).global_position = Vector3(center.x, 0, center.z)
	# horizon
	var hp: Dictionary = HorizonArt.PRESETS[int(cfg.horizon_base)].duplicate(true)
	hp.merge(cfg.horizon, true)
	HorizonArt.EXTRA[id] = hp
	_d = {"environment": environment, "sun": light, "haze_color": sp.haze}
	horizon = HorizonArt.build(id, center, radius, _d)
	loader.add_child(horizon)
	# ground detail: relief, cracks, grime, stains, rocks, junk, grass; the roads as its lanes
	var gp: Dictionary = GroundDetail.PLANETS[int(cfg.gd_base)].duplicate(true)
	for k in cfg.gd:
		if k == "ground":
			(gp.ground as Dictionary).merge(cfg.gd.ground, true)
		else:
			gp[k] = cfg.gd[k]
	ground_detail = GroundDetail.build(id, loader, {"ground_material": ground_material}, {}, gp, _road_lanes)
	if AgeCityArt.wants(level):
		city = AgeCityArt.attach(self)
	if StreetLamps.wants(self):
		lamps = StreetLamps.attach(self)
	var st: Object = host.get("state")
	if st and st.has_signal("clock_changed"):
		st.clock_changed.connect(func(_t: int) -> void: update())
	update()
	set_classic(bool(host.get("classic_look")))
	_warm_up()


## The play area: the road polygons (and the player start), else the objects (5..95 % of each axis: AGE
## levels keep stored objects far away).
func _play_area(loader: WorldLoader) -> void:
	var xs: Array[float] = []
	var zs: Array[float] = []
	for pl in loader.data.get("polylines", []):
		var pts: Array = pl.get("points", [])
		if pts.size() >= 3:
			for p in pts:
				xs.append(float(p[0]))
				zs.append(float(p[1]))
	if xs.is_empty():
		for o in loader.data.objects:
			xs.append(float(o.pos[0]))
			zs.append(float(o.pos[2]))
		xs.sort()
		zs.sort()
		var n := xs.size()
		xs = [xs[int(n * 0.05)], xs[mini(int(n * 0.95), n - 1)]]
		zs = [zs[int(n * 0.05)], zs[mini(int(n * 0.95), n - 1)]]
	var st := WorldLoader.to_original(loader.player_start.origin)
	xs.append(st.x)
	zs.append(st.z)
	var r := Rect2(Vector2(xs.min(), zs.min()), Vector2.ZERO).expand(Vector2(xs.max(), zs.max()))
	center = WorldLoader.to_godot([r.get_center().x, 0, r.get_center().y])
	center.y = 0.0
	radius = maxf(r.size.length() * 0.5 * Model3D.unit_scale * 1.05, 80.0)


## The acid field of the level (ground_acid_<LEVEL>.json) on the ground material (set before GroundDetail
## duplicates it for its patch).
func _setup_acid() -> void:
	var f := _load_field("acid")
	if not f.is_empty():
		acid_image = f.image
		acid_origin = f.origin
		acid_texel = f.texel
		acid_range = f.range
		var look: Dictionary = ACID.get(level, ACID.get(LOOK_OF.get(level, level), {}))
		for k in look:
			ground_material.set_shader_parameter(k, look[k])
	f = _load_field("sand")
	if not f.is_empty():
		sand_image = f.image
		sand_origin = f.origin
		sand_texel = f.texel
		sand_range = f.range


## A baked distance field (ground_<acid|quicksand>_<LEVEL>.json) on the ground material's `<prefix>_*`
## uniforms; {} (and `<prefix>_amount` 0) when the level has none.
func _load_field(prefix: String) -> Dictionary:
	var path := Game.get_def("age").data("worlds/ground_%s_%s.json" % ["acid" if prefix == "acid" else "quicksand", level])
	ground_material.set_shader_parameter(prefix + "_amount", 0.0)
	if not FileAccess.file_exists(path):
		return {}
	var t = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not t is Dictionary:
		return {}
	var bytes := Marshalls.base64_to_raw(String(t.data))
	if bytes.size() != int(t.w) * int(t.h):
		return {}
	var f := {"image": Image.create_from_data(int(t.w), int(t.h), false, Image.FORMAT_L8, bytes),
		"origin": Vector2(float(t.origin[0]), float(t.origin[1])), "texel": float(t.texel),
		"range": float(t.get("range", 4.0))}
	ground_material.set_shader_parameter(prefix + "_field", ImageTexture.create_from_image(f.image))
	ground_material.set_shader_parameter(prefix + "_rect", Vector4(f.origin.x, f.origin.y,
		1.0 / (int(t.w) * f.texel), 1.0 / (int(t.h) * f.texel)))
	ground_material.set_shader_parameter(prefix + "_range", f.range)
	ground_material.set_shader_parameter(prefix + "_amount", 1.0)
	return f


## Signed distance (m, > 0 inside) to the acid edge at Godot xz `q`; -range where there is no acid.
func acid_distance(q: Vector2) -> float:
	return _field_distance(q, acid_image, acid_origin, acid_texel, acid_range)


## Signed distance (m, > 0 inside) to the quicksand edge at Godot xz `q`; -range where there is none.
func sand_distance(q: Vector2) -> float:
	return _field_distance(q, sand_image, sand_origin, sand_texel, sand_range)


static func _field_distance(q: Vector2, im: Image, origin: Vector2, texel: float, rng: float) -> float:
	if im == null:
		return -rng
	var f := (q - origin) / texel - Vector2(0.5, 0.5)
	var x := clampi(roundi(f.x), 0, im.get_width() - 1)
	var y := clampi(roundi(f.y), 0, im.get_height() - 1)
	if f.x < -1.0 or f.y < -1.0 or f.x > im.get_width() or f.y > im.get_height():
		return -rng
	return (im.get_pixel(x, y).r - 0.5) * 2.0 * rng


## GroundDetail lane source: the baked road mask resampled onto its grid, plus the inside of the acid channels
## and the quicksand (flat, no scatter; the shader draws them as acid / quicksand, not as road).
func _road_lanes(origin: Vector2, w: int, h: int, texel: float) -> PackedByteArray:
	var out := _road_mask(origin, w, h, texel)
	out = _add_field_lanes(out, origin, w, h, texel, acid_image, acid_origin, acid_texel, acid_range)
	return _add_field_lanes(out, origin, w, h, texel, sand_image, sand_origin, sand_texel, sand_range)


static func _add_field_lanes(out: PackedByteArray, origin: Vector2, w: int, h: int, texel: float, field: Image,
		f_origin: Vector2, f_texel: float, f_range: float) -> PackedByteArray:
	if field == null:
		return out
	var im := field.duplicate() as Image
	if not is_equal_approx(f_texel, texel):
		im.resize(roundi(im.get_width() * f_texel / texel), roundi(im.get_height() * f_texel / texel),
			Image.INTERPOLATE_BILINEAR)
	var src := im.get_data()
	var iw := im.get_width()
	var ih := im.get_height()
	var off := (f_origin - origin) / texel
	var ox := roundi(off.x)
	var oy := roundi(off.y)
	# inside from 0.15 m in: full lane (v 0.5 -> 0.519 at range 4 m)
	var lo := 0.5 + 0.5 * 0.05 / f_range
	var hi := 0.5 + 0.5 * 0.2 / f_range
	for y in ih:
		var dy := y + oy
		if dy < 0 or dy >= h:
			continue
		for x in iw:
			var dx := x + ox
			if dx < 0 or dx >= w:
				continue
			var v := src[y * iw + x] / 255.0
			if v <= lo:
				continue
			var a := int(clampf((v - lo) / (hi - lo), 0.0, 1.0) * 255.0)
			var i := dy * w + dx
			if a > out[i]:
				out[i] = a
	return out


## The baked road mask (ground_roads_<LEVEL>.json, acid excluded) on GroundDetail's grid.
func _road_mask(origin: Vector2, w: int, h: int, texel: float) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(w * h)
	out.fill(0)
	var path := Game.get_def("age").data("worlds/ground_roads_%s.json" % level)
	if not FileAccess.file_exists(path) or float(cfg.road.get("road_amount", 0.0)) <= 0.0:
		return out
	var t = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not t is Dictionary:
		return out
	var tw := int(t.w)
	var th := int(t.h)
	var bytes := Marshalls.base64_to_raw(String(t.data))
	if bytes.size() != tw * th:
		return out
	var im := Image.create_from_data(tw, th, false, Image.FORMAT_L8, bytes)
	var ts := float(t.texel)
	if not is_equal_approx(ts, texel):
		im.resize(roundi(tw * ts / texel), roundi(th * ts / texel), Image.INTERPOLATE_BILINEAR)
	var dst := Image.create_from_data(w, h, false, Image.FORMAT_L8, out)
	var off := (Vector2(float(t.origin[0]), float(t.origin[1])) - origin) / texel
	dst.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(roundi(off.x), roundi(off.y)))
	return dst.get_data()


# ------------------------------------------------------------------ day / night

## The palette colour graded for the remake: desaturated and dusted (cfg.grade).
func _grade(c: Color) -> Color:
	var g: Array = cfg.grade
	var l := c.get_luminance()
	var d := Color(l, l, l).lerp(c, 1.0 - float(g[0]))
	var dust: Color = g[1]
	return d.lerp(dust * maxf(l, 0.05) * 1.6, float(g[2]) * l)


## Sun elevation (degrees, < 0 below the horizon) and azimuth (rad) for the clock: up from ~350 to ~205
## (AGE's day is 17..163, dusk 164..196, night 197..343, dawn 344..16), highest at 90.
static func sun_angles(clock: int) -> Vector2:
	var c := float(clock if clock < 300 else clock - 360)
	var t := (c + 10.0) / 215.0
	var el := sin(PI * t) * 62.0
	if t < 0.0 or t > 1.0:
		el = -absf(el) - 5.0
	var az := lerpf(-1.9, 1.9, clampf(t, 0.0, 1.0))
	return Vector2(el, az)


## Moon light fade (0..1): rises after sunset (205..215), sets before sunrise (335..345).
static func moon_fade(clock: int) -> float:
	var c := float(clock)
	if c >= 205.0 and c < 345.0:
		return smoothstep(205.0, 215.0, c) * (1.0 - smoothstep(335.0, 345.0, c))
	return 0.0


## Sky colours from the live palette, the light from the clock.
func update() -> void:
	var pal: AgePalette = host.get("palette")
	var st: Object = host.get("state")
	if pal == null or st == null or sky_material == null:
		return
	var night := float(pal.weight) / 32.0
	var clock := int(st.get("clock"))
	var sky := pal.sky_ramp()
	var gr := pal.ground_ramp()
	var zen := _grade(sky[1])
	var mid := _grade(sky[8])
	var hor := _grade(sky[15])
	var haze := hor.lerp(_grade(gr[0]), 0.25)
	var p: Dictionary = SkyArt.EXTRA[id]
	sky_material.set_shader_parameter("zenith_color", zen)
	sky_material.set_shader_parameter("mid_color", mid)
	sky_material.set_shader_parameter("horizon_color", hor)
	sky_material.set_shader_parameter("haze_color", haze)
	sky_material.set_shader_parameter("floor_color", _grade(gr[0]) * 0.6)
	# the light: sun by day, moon by night
	var a := sun_angles(clock)
	sun_elevation = a.x
	var se := sin(deg_to_rad(a.x))
	var sun_f := smoothstep(-0.03, 0.12, se)
	var low := 1.0 - smoothstep(0.05, 0.45, se)   # dusk / dawn warmth
	# clouds: sunlit (warm and pink when the sun is low), by night dim, lit from below by the horizon glow
	var warm := Color(1.0, 0.95, 0.9).lerp(Color(1.0, 0.62, 0.45), low)
	var lit_k := lerpf(0.1, 1.0, sun_f)
	sky_material.set_shader_parameter("cloud_lit", ((p.cloud_lit as Color) * warm * lit_k).lerp(hor * 0.55, 1.0 - sun_f))
	sky_material.set_shader_parameter("cloud_shade", ((p.cloud_shade as Color) * lit_k).lerp(hor * 0.25, 1.0 - sun_f))
	sky_material.set_shader_parameter("range_color", (p.range as Color) * lerpf(0.15, 1.0, sun_f))
	sky_material.set_shader_parameter("star_amount", float(p.stars) * smoothstep(0.35, 0.9, night) * 1.4)
	environment.fog_light_color = haze
	ground_material.set_shader_parameter("acid_night", night)
	# night road readability (user report 2026-10-11 "the road is hardly visible at night"): a faint glow on the
	# paved roads only (every remake look; the street lamps add their pools in M1_00 with the city on)
	var lift := 0.3 * smoothstep(0.2, 0.8, night)
	ground_material.set_shader_parameter("road_night_lift", lift)
	ground_material.set_shader_parameter("acid_reflect", hor)
	if ground_detail and ground_detail.ground_patch:
		ground_detail.ground_patch.set_shader_parameter("acid_night", night)
		ground_detail.ground_patch.set_shader_parameter("road_night_lift", lift)
		ground_detail.ground_patch.set_shader_parameter("acid_reflect", hor)
	var mf := moon_fade(clock)
	var dir: Vector3
	if sun_f > 0.0 or mf <= 0.0:
		light_role = "sun"
		var el := deg_to_rad(maxf(a.x, 1.0))
		dir = Vector3(sin(a.y) * cos(el), sin(el), cos(a.y) * cos(el)).normalized()
		light.light_color = Color(1.0, 0.95, 0.86).lerp(Color(1.0, 0.56, 0.32), low)
		light.light_energy = 1.3 * sun_f
		sky_material.set_shader_parameter("sun_size", float(p.sun_size))
		sky_material.set_shader_parameter("sun_glare", float(p.glare))
		sky_material.set_shader_parameter("mie_color", (p.mie as Color).lerp(Color(1.0, 0.5, 0.3), low * 0.7))
		sky_material.set_shader_parameter("mie_amount", float(p.mie_amount) * (0.6 + 0.6 * low) * sun_f)
	else:
		light_role = "moon"
		dir = (cfg.moon_dir as Vector3).normalized()
		light.light_color = Color(0.62, 0.7, 0.95)
		light.light_energy = 0.24 * mf
		sky_material.set_shader_parameter("sun_size", 0.02)
		sky_material.set_shader_parameter("sun_glare", 0.25)
		sky_material.set_shader_parameter("mie_color", Color(0.6, 0.65, 0.9))
		sky_material.set_shader_parameter("mie_amount", 0.15 * mf)
	light.basis = Basis.looking_at(-dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.FORWARD)
	light.shadow_enabled = light.light_energy > 0.05
	# ambient and exposure: night stays readable but dark and cold
	# ambient: the sky's colour (zenith / mid / haze), cold and dim at night
	var amb := zen.lerp(mid, 0.5).lerp(haze, 0.3)
	amb = amb.lerp(Color(0.1, 0.12, 0.2), night * 0.6)
	environment.ambient_light_color = amb
	environment.ambient_light_energy = lerpf(float(cfg.ambient), 0.5, night)
	environment.tonemap_exposure = lerpf(1.0, 1.35, night)
	environment.adjustment_saturation = lerpf(1.0, 0.7, night)
	var hm: ShaderMaterial = _d.get("horizon_material")
	if hm:
		hm.set_shader_parameter("haze_color", haze)
		hm.set_shader_parameter("sun_dir", dir)
		hm.set_shader_parameter("mie_color", (p.mie as Color) * sun_f)
		var win: Array = cfg.windows
		hm.set_shader_parameter("window_amount", lerpf(float(win[0]), float(win[1]), night))
	if city:
		city.grade()   # the rust-glow city's golden-hour grade over this (or its removal when off / F2)
	if lamps:
		lamps.grade()   # street lamps on from dusk (their pools on the ground / facades)


# ------------------------------------------------------------------ looks

## Classic look (F2): AgeMain's own Environment and sun, nothing of this drawn.
func set_classic(on: bool) -> void:
	classic = on
	var we: WorldEnvironment = host.get("_world_env")
	if we:
		we.environment = host.get("environment") if on else environment
	var hs: DirectionalLight3D = host.get("_sun")
	if hs and not on:
		hs.visible = false
	light.visible = not on
	if horizon:
		horizon.visible = not on
	if ground_detail:
		ground_detail.visible = not on
		ground_detail.set_process(not on)
	if city:
		city.refresh()
	if lamps:
		lamps.refresh()


## Shader warm-up: the remade sky (both passes), the ground patch and every scatter kind draw for a few
## frames in a tiny own-world viewport, so a start in the classic look or streamed scatter compile nothing later.
func _warm_up() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var vp := SubViewport.new()
	vp.name = "EnvWarmup"
	vp.size = Vector2i(64, 64)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.audio_listener_enable_3d = false
	Display.register_aa(vp)   # the main view's MSAA / AA: the pipelines depend on the sample count
	var we := WorldEnvironment.new()
	we.environment = environment
	vp.add_child(we)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 3, 6)
	cam.rotation.x = -0.3
	cam.far = 100.0
	vp.add_child(cam)
	cam.current = true
	var l := DirectionalLight3D.new()
	l.shadow_enabled = true
	vp.add_child(l)
	var i := 0
	var nodes: Array[Node3D] = ground_detail.warmup_nodes()
	if city:
		nodes.append_array(city.warmup_nodes())
	if lamps:
		nodes.append_array(lamps.warmup_nodes())
	for n in nodes:
		n.position = Vector3((i % 4) - 1.5, 0.0, -float(i / 4))
		vp.add_child(n)
		i += 1
	add_child(vp)
	get_tree().create_timer(0.5).timeout.connect(vp.queue_free)
