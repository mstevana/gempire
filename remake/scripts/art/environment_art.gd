extends RefCounted
## Per-planet environment: sky, sun, fog, tonemapping, procedural ground material and a distant hill ring.
##
##   var d := EnvironmentArt.build(planet)            # planet 1, 2 or 4
##   d.environment      Environment (for a WorldEnvironment)
##   d.sun              DirectionalLight3D (add to the scene)
##   d.ground_material  ShaderMaterial for the ground plane (world-space mapped, any size)
##   d.backdrop         only when radius > 0: Node3D ring of distant hills around `center` (radius in metres,
##                      it sits just outside it). dress_world() does this for a loaded world.
##
## Engine wiring (main.gd): use `build(planet)` for the WorldEnvironment + sun, then after the WorldLoader has
## loaded call `EnvironmentArt.dress_world(planet, loader, d)`: it puts the ground material on the loader's
## "Ground" plane (enlarged to meet the hills) and adds the backdrop ring around the playable bounds.
##
## Colours echo the original world headers (colour_36 = sky: 3 cyan / 12 light red / 7 light grey).

const TextureBaker := preload("res://scripts/art/texture_baker.gd")
const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Mats := preload("res://scripts/art/materials.gd")
const SkyArt := preload("res://scripts/art/sky_art.gd")  # sky / horizon pass (2026-10-03): alien sky
const HorizonArt := preload("res://scripts/art/horizon_art.gd")  # sky / horizon pass: layered distant ranges

const PRESETS := {
	# Ether arrival compound: dry, dusty, warm light, pale teal sky with a big ringed gas giant.
	1: {
		"zenith": Color(0.2, 0.42, 0.52), "horizon": Color(0.86, 0.76, 0.64), "sky_ground": Color(0.45, 0.38, 0.3),
		"sun": Color(1.0, 0.9, 0.76), "sun_energy": 1.35, "sun_rot": Vector3(-0.72, 2.45, 0), "clouds": 0.25, "sky_sharp": 6.0,
		"cloud_col": Color(0.96, 0.9, 0.84),
		"moon": 0.09, "moon_dir": Vector3(-0.55, 0.32, -0.77), "moon_a": Color(0.85, 0.74, 0.6), "moon_b": Color(0.55, 0.42, 0.34), "ring": 0.6,
		"fog": Color(0.78, 0.7, 0.6), "fog_density": 0.0018, "fog_sky": 0.2, "ambient": 0.9,
		"soil_a": Color(0.66, 0.55, 0.42), "soil_b": Color(0.5, 0.4, 0.31), "patch": Color(0.44, 0.4, 0.36),
		"speck": Color(0.28, 0.24, 0.21), "patch_amt": 0.3, "ripple": 0.8, "crack": 0.25, "speck_amt": 0.45, "wet": 0.0,
		"hill": Color(0.55, 0.43, 0.33), "hill_h": 38.0, "hill_sharp": 1.6,
	},
	# Tiph-Ether: the alien city under a rose sky, warm dust, cracked clay and paving debris.
	2: {
		"zenith": Color(0.42, 0.3, 0.46), "horizon": Color(0.93, 0.66, 0.58), "sky_ground": Color(0.4, 0.28, 0.26),
		"sun": Color(1.0, 0.82, 0.7), "sun_energy": 1.25, "sun_rot": Vector3(-0.62, -2.2, 0), "clouds": 0.45,
		"cloud_col": Color(1.0, 0.84, 0.8),
		"moon": 0.05, "moon_dir": Vector3(0.6, 0.45, 0.66), "moon_a": Color(0.9, 0.88, 0.95), "moon_b": Color(0.6, 0.58, 0.7), "ring": 0.0,
		"fog": Color(0.86, 0.66, 0.6), "fog_density": 0.002, "fog_sky": 0.4, "ambient": 0.9,
		"soil_a": Color(0.6, 0.45, 0.38), "soil_b": Color(0.44, 0.31, 0.27), "patch": Color(0.52, 0.47, 0.44),
		"speck": Color(0.27, 0.2, 0.18), "patch_amt": 0.4, "ripple": 0.25, "crack": 0.7, "speck_amt": 0.35, "wet": 0.0,
		"hill": Color(0.5, 0.36, 0.33), "hill_h": 30.0, "hill_sharp": 2.4,
	},
	# The Ether surface near the Malkout: humid, overcast, lush dark soil with moss.
	4: {
		"zenith": Color(0.45, 0.52, 0.52), "horizon": Color(0.78, 0.82, 0.76), "sky_ground": Color(0.3, 0.33, 0.28),
		"sun": Color(0.95, 0.97, 0.85), "sun_energy": 0.95, "sun_rot": Vector3(-0.95, 0.6, 0), "clouds": 0.75,
		"cloud_col": Color(0.86, 0.9, 0.86),
		"moon": 0.07, "moon_dir": Vector3(0.3, 0.4, -0.86), "moon_a": Color(0.7, 0.85, 0.8), "moon_b": Color(0.4, 0.55, 0.55), "ring": 0.0,
		"fog": Color(0.66, 0.74, 0.68), "fog_density": 0.0028, "fog_sky": 0.5, "ambient": 1.05,
		"soil_a": Color(0.3, 0.34, 0.2), "soil_b": Color(0.27, 0.27, 0.17), "patch": Color(0.23, 0.3, 0.16),
		"speck": Color(0.16, 0.14, 0.11), "patch_amt": 0.4, "ripple": 0.0, "crack": 0.0, "speck_amt": 0.3, "wet": 0.6,
		"hill": Color(0.2, 0.28, 0.17), "hill_h": 45.0, "hill_sharp": 1.2,
	},
}


static func build(planet: int, center := Vector3.ZERO, radius := 0.0) -> Dictionary:
	var p: Dictionary = PRESETS.get(planet, PRESETS[1])
	TextureBaker.bake_all()
	var noise: Texture2D = load(TextureBaker.NOISE_PATH)
	var nrm: Texture2D = load(TextureBaker.NORMAL_PATH)

	# --- sky
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("noise_tex", noise)
	sky_mat.set_shader_parameter("zenith_color", p.zenith)
	sky_mat.set_shader_parameter("horizon_color", p.horizon)
	sky_mat.set_shader_parameter("ground_color", p.sky_ground)
	sky_mat.set_shader_parameter("sun_tint", p.sun)
	sky_mat.set_shader_parameter("cloud_amount", p.clouds)
	sky_mat.set_shader_parameter("horizon_sharpness", p.get("sky_sharp", 3.0))
	sky_mat.set_shader_parameter("cloud_color", p.cloud_col)
	sky_mat.set_shader_parameter("moon_size", p.moon)
	sky_mat.set_shader_parameter("moon_dir", p.moon_dir)
	sky_mat.set_shader_parameter("moon_color_a", p.moon_a)
	sky_mat.set_shader_parameter("moon_color_b", p.moon_b)
	sky_mat.set_shader_parameter("moon_ring", p.ring)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL

	# --- environment
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = p.ambient
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.ssao_detail = 0.6
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = p.fog
	env.fog_density = p.fog_density
	env.fog_sky_affect = p.fog_sky
	env.fog_aerial_perspective = 0.35
	env.fog_sun_scatter = 0.15
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.05
	env.adjustment_contrast = 1.04

	# --- sun
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation = p.sun_rot
	sun.light_color = p.sun
	sun.light_energy = p.sun_energy
	sun.shadow_enabled = true
	# clean shadows: no PCSS (a light angular distance > 0 turns it on, and its penumbra dithers into
	# visible grain without TAA); the soft edge comes from the high-quality PCF filter (project.godot)
	sun.shadow_blur = 1.0
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 120.0
	sun.light_angular_distance = 0.0

	# --- ground
	var gm := ShaderMaterial.new()
	gm.shader = load("res://shaders/ground.gdshader")
	gm.set_shader_parameter("noise_tex", noise)
	gm.set_shader_parameter("normal_tex", nrm)
	gm.set_shader_parameter("color_a", p.soil_a)
	gm.set_shader_parameter("color_b", p.soil_b)
	gm.set_shader_parameter("patch_color", p.patch)
	gm.set_shader_parameter("speck_color", p.speck)
	gm.set_shader_parameter("patch_amount", p.patch_amt)
	gm.set_shader_parameter("ripple_amount", p.ripple)
	gm.set_shader_parameter("crack_amount", p.crack)
	gm.set_shader_parameter("speck_amount", p.speck_amt)
	gm.set_shader_parameter("wet_amount", p.wet)

	var d := {
		"environment": env,
		"sun": sun,
		"ground_material": gm,
	}
	SkyArt.apply(planet, d)  # sky / horizon pass: the alien sky replaces sky_mat (sky_art.gd)
	if radius > 0.0:
		d["backdrop"] = HorizonArt.build(planet, center, radius, d)  # sky / horizon pass (horizon_art.gd)
	return d


## Dresses a loaded WorldLoader: ground material on its Ground plane (enlarged) and the hill ring around it.
## `d` is the dictionary returned by build() for the same planet (built on demand when empty).
static func dress_world(planet: int, loader: Node3D, d := {}) -> void:
	if d.is_empty():
		d = build(planet)
	var bounds: Rect2 = loader.get("bounds")
	var center := Vector3(bounds.get_center().x, 0, -bounds.get_center().y) * Model3D.unit_scale
	var radius := maxf(bounds.size.length() * 0.5 * Model3D.unit_scale, 60.0)
	var ground := loader.get_node_or_null("Ground")
	if ground:
		for ch in ground.get_children():
			if ch is MeshInstance3D and ch.mesh is PlaneMesh:
				var pm: PlaneMesh = ch.mesh
				pm.material = d.ground_material
				pm.size = Vector2.ONE * radius * 2.7
				(ch as MeshInstance3D).global_position = Vector3(center.x, 0, center.z)
	var bd := HorizonArt.build(planet, center, radius, d)  # sky / horizon pass: layered ranges (horizon_art.gd)
	loader.add_child(bd)
	d["backdrop_node"] = bd  # main.gd hides it in the classic look


## The former ring of low-poly hills (replaced by HorizonArt; kept for the A/B frame-time tool tests/sky_perf.gd).
static func _backdrop(planet: int, p: Dictionary, center: Vector3, radius: float) -> Node3D:
	var k := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = planet * 7919
	var n := FastNoiseLite.new()
	n.seed = planet * 31
	n.frequency = 1.3
	n.fractal_octaves = 4
	var segs := 160
	var rows := 5
	var r0 := radius * 1.25
	var r1 := radius * 2.4
	var hmax: float = p.hill_h
	var pts := []
	for i in rows + 1:
		var row := []
		var t := float(i) / rows
		var r := lerpf(r0, r1, t)
		for j in segs:
			var a := TAU * j / segs
			var dirv := Vector2(cos(a), sin(a))
			var hn := (n.get_noise_2d(dirv.x * 1.6, dirv.y * 1.6) * 0.5 + 0.5)
			hn = pow(clampf(hn, 0.0, 1.0), p.hill_sharp)
			var prof := sin(PI * clampf(t * 1.1, 0.0, 1.0))   # rises then falls away behind the crest
			var h := hmax * hn * prof * (0.6 + 0.4 * n.get_noise_2d(dirv.x * 5.0 + t, dirv.y * 5.0))
			if i == 0:
				h = -1.0
			row.append(Vector3(dirv.x * r, h, dirv.y * r))
		pts.append(row)
	k.tint(p.hill)
	for i in rows:
		for j in segs:
			var jj := (j + 1) % segs
			var a: Vector3 = pts[i][j]
			var b: Vector3 = pts[i][jj]
			var c: Vector3 = pts[i + 1][jj]
			var d: Vector3 = pts[i + 1][j]
			# faces point inward (towards the player at the centre)
			k.tri("rock", a, c, b)
			k.tri("rock", a, d, c)
	var mesh := k.commit({"rock": _hill_material(p)}, false)
	var mi := MeshInstance3D.new()
	mi.name = "Backdrop"
	mi.mesh = mesh
	mi.position = Vector3(center.x, 0, center.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _hill_material(p: Dictionary) -> Material:
	var m: ShaderMaterial = Mats.get_mat("rock").duplicate()
	m.set_shader_parameter("tex_scale", 0.02)
	m.set_shader_parameter("grime_amount", 0.0)
	m.set_shader_parameter("streak_amount", 0.6)
	m.set_shader_parameter("normal_coarse", 1.2)
	return m


# ------------------------------------------------------------------ classic look

const _CLASSIC_SKY := preload("res://shaders/classic_sky.gdshader")


## The original's backdrop ramps (1B7D:159D sky / 1B7D:1700 ground, at world load): entry i (0..15) of a ramp is
## base * i / 32 + base / 2 per 6-bit DAC channel, base = planet palette entry `index` (.3DW header +0x36 sky:
## 3 / 12 / 7, +0x38 ground: 1 on every planet). Returned as sRGB colours.
static func classic_ramp(planet: int, index: int) -> Array[Color]:
	var base: Color = ClassicModels.palette(planet)[index & 15]
	var b := [base.r8 >> 2, base.g8 >> 2, base.b8 >> 2]
	var out: Array[Color] = []
	for i in 16:
		var c := []
		for ch: int in b:
			c.append(ClassicModels.dac8(ch * i / 32 + ch / 2))
		out.append(Color8(c[0], c[1], c[2]))
	return out


## The classic look's Environment (cached in `d`): the original's background ramps (shaders/classic_sky.gdshader),
## no fog, glow, SSAO or colour grading and a linear tone map, so the backdrop and the unlit classic models
## (ClassicModels.material) show the palette colours exactly. `header` = the world's .3DW header.
static func classic_environment(planet: int, d: Dictionary, header: Dictionary) -> Environment:
	if d.has("classic_env"):
		return d.classic_env
	var mat := ShaderMaterial.new()
	mat.shader = _CLASSIC_SKY
	for key in [["sky_ramp", "colour_36", 3], ["ground_ramp", "colour_38", 1]]:
		var ramp := PackedVector3Array()
		for c in classic_ramp(planet, int(header.get(key[1], key[2]))):
			var l := c.srgb_to_linear()
			ramp.append(Vector3(l.r, l.g, l.b))
		mat.set_shader_parameter(key[0], ramp)
	# the ground-dot grid (ClassicGroundDots, 2D3F:0091): a 320x90 overlay filled every frame by main.gd
	var dots := Image.create_empty(ClassicGroundDots.COLS, ClassicGroundDots.ROWS, false, Image.FORMAT_RGBA8)
	var dots_tex := ImageTexture.create_from_image(dots)
	mat.set_shader_parameter("dots", dots_tex)
	d["classic_dots_image"] = dots
	d["classic_dots_texture"] = dots_tex
	var sky := Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.6, 0.6)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	d["classic_env"] = env
	d["classic_sky"] = mat
	return env


## Places the backdrop rows: the 3D view's top and height and the horizon, in screen UV (main.gd, every frame);
## `view_left` / `view_width` place the ground-dot overlay's 320 columns.
static func set_classic_sky(d: Dictionary, view_top: float, view_height: float, horizon: float,
		view_left := 0.0, view_width := 1.0) -> void:
	var mat: ShaderMaterial = d.get("classic_sky")
	if mat == null:
		return
	mat.set_shader_parameter("view_top", view_top)
	mat.set_shader_parameter("view_height", maxf(view_height, 0.001))
	mat.set_shader_parameter("horizon", horizon)
	mat.set_shader_parameter("view_left", view_left)
	mat.set_shader_parameter("view_width", maxf(view_width, 0.001))


## Classic look: the loader's Ground plane is not drawn (the original fills the rows below the horizon with
## the ground ramp instead, classic_sky.gdshader); its collision stays.
static func set_classic_ground(loader: Node, on: bool) -> void:
	var ground := loader.get_node_or_null("Ground") if loader else null
	if ground == null:
		return
	for ch in ground.get_children():
		if ch is MeshInstance3D:
			(ch as MeshInstance3D).visible = not on
