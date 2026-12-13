extends RefCounted
## Per-planet alien sky for the remake looks (modern HUD, remade cockpit): shaders/alien_sky.gdshader on the
## planet Environment's Sky (so it also drives the ambient light and reflections). The classic look swaps the
## whole Environment for the original ramps (EnvironmentArt.classic_environment), so it never shows this.
##
##   SkyArt.apply(planet, d)   # d = EnvironmentArt.build() dictionary: replaces d.environment.sky's material,
##                             # sets the fog colour to the sky's haze, stores d.sky_material / d.haze_color
##
## Colour direction from the original world headers' sky entry (.3DW +0x36): planet 1 = 3 (cyan), planet 2 = 12
## (light red), planet 4 = 7 (light grey). Gritty: dusty / smoggy / humid haze, murky cloud bellies.

const SHADER := preload("res://shaders/alien_sky.gdshader")
const TextureBaker := preload("res://scripts/art/texture_baker.gd")

const PRESETS := {
	# Arrival compound on Ether: dusty teal sky (cyan), ochre dust haze, broken dust clouds and cirrus, a ringed
	# banded gas giant, two small moons, a pale blue companion star, faint stars at the zenith.
	1: {
		"zenith": Color(0.12, 0.3, 0.37), "mid": Color(0.34, 0.5, 0.52), "horizon": Color(0.74, 0.68, 0.56),
		"haze": Color(0.76, 0.67, 0.55), "floor": Color(0.45, 0.37, 0.29), "mie": Color(1.0, 0.8, 0.56),
		"mie_amount": 0.55, "haze_height": 0.075, "haze_amount": 0.88, "strata": 0.6,
		"sun_size": 0.011, "glare": 1.0, "sun2_dir": Vector3(0.62, 0.16, 0.55), "sun2": Color(0.7, 0.82, 1.0), "sun2_size": 0.0035,
		"cloud_lit": Color(0.96, 0.86, 0.72), "cloud_shade": Color(0.4, 0.37, 0.35), "cover": 0.42, "cloud_density": 1.1,
		"cloud_scale": 1.0, "wind": Vector2(0.0035, 0.0012), "cirrus": 0.5,
		"moon": 0.09, "moon_dir": Vector3(-0.55, 0.32, -0.77), "moon_a": Color(0.85, 0.72, 0.56), "moon_b": Color(0.5, 0.38, 0.3),
		"bands": 1.0, "ring": 0.7, "ring_tilt": 0.9,
		"moon2": 0.018, "moon2_dir": Vector3(0.3, 0.55, -0.78), "moon2_col": Color(0.66, 0.6, 0.54),
		"moon3": 0.008, "moon3_dir": Vector3(-0.25, 0.6, 0.76), "moon3_col": Color(0.72, 0.62, 0.58),
		"stars": 0.6, "range": Color(0.4, 0.33, 0.28), "range_h": 0.045, "range_haze": 0.68, "fog_sky": 0.0,
	},
	# Tiph-Ether, the city world: rose sky (light red) under brown-red smog, a heavy smoggy cloud deck with dark
	# bellies, a big pale cratered moon and a small rust one.
	2: {
		"zenith": Color(0.28, 0.16, 0.24), "mid": Color(0.6, 0.35, 0.37), "horizon": Color(0.84, 0.56, 0.46),
		"haze": Color(0.8, 0.58, 0.5), "floor": Color(0.4, 0.27, 0.24), "mie": Color(1.0, 0.7, 0.5),
		"mie_amount": 0.6, "haze_height": 0.07, "haze_amount": 0.85, "strata": 0.8,
		"sun_size": 0.012, "glare": 1.1, "sun2_dir": Vector3.ZERO, "sun2": Color.BLACK, "sun2_size": 0.0,
		"cloud_lit": Color(1.0, 0.76, 0.64), "cloud_shade": Color(0.34, 0.22, 0.23), "cover": 0.52, "cloud_density": 1.3,
		"cloud_scale": 1.25, "wind": Vector2(-0.003, 0.0018), "cirrus": 0.3,
		"moon": 0.055, "moon_dir": Vector3(0.6, 0.45, 0.66), "moon_a": Color(0.9, 0.86, 0.88), "moon_b": Color(0.5, 0.46, 0.52),
		"bands": 0.0, "ring": 0.0, "ring_tilt": 0.0,
		"moon2": 0.016, "moon2_dir": Vector3(-0.72, 0.3, 0.3), "moon2_col": Color(0.7, 0.45, 0.36),
		"moon3": 0.0, "moon3_dir": Vector3.UP, "moon3_col": Color.BLACK,
		"stars": 0.35, "range": Color(0.4, 0.27, 0.26), "range_h": 0.04, "range_haze": 0.72, "fog_sky": 0.0,
	},
	# The Ether surface near the Malkout: humid grey-green overcast (light grey), low mist, a veiled ringed planet.
	4: {
		"zenith": Color(0.33, 0.39, 0.39), "mid": Color(0.52, 0.58, 0.56), "horizon": Color(0.7, 0.75, 0.69),
		"haze": Color(0.64, 0.71, 0.65), "floor": Color(0.28, 0.32, 0.27), "mie": Color(0.95, 0.95, 0.82),
		"mie_amount": 0.4, "haze_height": 0.11, "haze_amount": 0.9, "strata": 0.4,
		"sun_size": 0.014, "glare": 0.7, "sun2_dir": Vector3.ZERO, "sun2": Color.BLACK, "sun2_size": 0.0,
		"cloud_lit": Color(0.84, 0.88, 0.84), "cloud_shade": Color(0.3, 0.34, 0.33), "cover": 0.74, "cloud_density": 1.5,
		"cloud_scale": 0.9, "wind": Vector2(0.002, -0.003), "cirrus": 0.0,
		"moon": 0.11, "moon_dir": Vector3(0.3, 0.4, -0.86), "moon_a": Color(0.68, 0.82, 0.76), "moon_b": Color(0.36, 0.5, 0.5),
		"bands": 1.0, "ring": 0.35, "ring_tilt": -0.6,
		"moon2": 0.0, "moon2_dir": Vector3.UP, "moon2_col": Color.BLACK,
		"moon3": 0.0, "moon3_dir": Vector3.UP, "moon3_col": Color.BLACK,
		"stars": 0.0, "range": Color(0.22, 0.28, 0.24), "range_h": 0.05, "range_haze": 0.75, "fog_sky": 0.0,
	},
}


## Presets other games register under their own ids (AGE levels: AgeEnvArt, ids >= 100; same keys).
static var EXTRA := {}


## The planet's preset (planet 1's for unknown planets).
static func preset(planet: int) -> Dictionary:
	return PRESETS.get(planet, EXTRA.get(planet, PRESETS[1]))


## Puts the alien sky on the Environment of an EnvironmentArt.build() dictionary `d`.
static func apply(planet: int, d: Dictionary) -> void:
	var env: Environment = d.get("environment")
	if env == null or env.sky == null:
		return
	var p := preset(planet)
	var m := material(planet)
	d["legacy_sky_material"] = env.sky.sky_material  # (perf A/B only: tests/sky_perf.gd)
	env.sky.sky_material = m
	# the sky paints its own horizon haze; fog only veils the scene, in the sky's haze colour so the ground, the
	# distant terrain (HorizonArt) and the sky meet without a seam
	env.fog_light_color = p.haze
	env.fog_sky_affect = p.fog_sky
	d["sky_material"] = m
	d["haze_color"] = p.haze


## A new sky material for `planet`.
static func material(planet: int) -> ShaderMaterial:
	var p := preset(planet)
	TextureBaker.bake_all()
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("noise_tex", load(TextureBaker.NOISE_PATH))
	var map := {
		"zenith_color": "zenith", "mid_color": "mid", "horizon_color": "horizon", "haze_color": "haze",
		"floor_color": "floor", "mie_color": "mie", "mie_amount": "mie_amount", "haze_height": "haze_height",
		"haze_amount": "haze_amount", "dust_strata": "strata", "sun_size": "sun_size", "sun_glare": "glare",
		"sun2_dir": "sun2_dir", "sun2_color": "sun2", "sun2_size": "sun2_size", "cloud_lit": "cloud_lit",
		"cloud_shade": "cloud_shade", "cloud_cover": "cover", "cloud_density": "cloud_density",
		"cloud_scale": "cloud_scale", "wind": "wind", "cirrus_amount": "cirrus", "moon_dir": "moon_dir",
		"moon_size": "moon", "moon_color_a": "moon_a", "moon_color_b": "moon_b", "moon_bands": "bands",
		"moon_ring": "ring", "ring_tilt": "ring_tilt", "moon2_dir": "moon2_dir", "moon2_size": "moon2",
		"moon2_color": "moon2_col", "moon3_dir": "moon3_dir", "moon3_size": "moon3", "moon3_color": "moon3_col",
		"star_amount": "stars", "range_color": "range", "range_height": "range_h", "range_haze": "range_haze",
	}
	for u: String in map:
		m.set_shader_parameter(u, p[map[u]])
	return m


## Shader warm-up (ShaderWarmup): a tiny own-world viewport that draws the planet's realistic Environment (this
## sky's background and radiance passes), so it is compiled even when the game starts in the classic look.
static func add_warmup(parent: Node, host: Node, like: Viewport) -> SubViewport:
	var env: Environment = host.get("environment")
	if env == null or env.sky == null or not env.sky.sky_material is ShaderMaterial \
			or (env.sky.sky_material as ShaderMaterial).shader != SHADER:
		return null
	var vp := SubViewport.new()
	vp.name = "SkyWarmup"
	vp.size = Vector2i(64, 64)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.audio_listener_enable_3d = false
	if like:
		vp.use_debanding = like.use_debanding
	Display.register_aa(vp)   # the main view's anti-aliasing (the pipelines depend on the sample count)
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var cam := Camera3D.new()
	cam.rotation.x = 0.1
	cam.far = 50.0
	vp.add_child(cam)
	cam.current = true
	parent.add_child(vp)
	return vp
