class_name RemadeScene
extends Node3D
## The remade cockpit's 3D set (own world, rendered once into RemadeCockpit's transparent SubViewport):
## canopy frame, instrument console with display housings, centre pedestal with the Z/C/H knobs, a yoke
## and the pilot's armoured gloves. All procedural: one MeshKit mesh (one surface per material) with the
## shared material library (scripts/art/materials.gd, surface.gdshader: edge wear on the bevels from the
## kit's edge alpha, panel seams and rivets on the big plates), a few Label3D stencils.
##
## Layout units (RemadeCockpit.L): x/y in screen half-heights from the screen centre, y down. A point at
## layout (X, Y) and depth d (metres in front of the eye) is world (X*d*T, -Y*d*T, -d), T = tan(fov/2),
## so the 2D overlays line up with the housings at any window aspect (the camera keeps the height).
##
## Nothing new may reach into RemadeCockpit.VIEW (the windscreen): header details stay above its top edge
## (the rim), console details below the glare shield, pillar details inside the pillars' outline.
## tests/remade_cockpit_perf.tscn prints how much of the windscreen stays clear, and the build cost.

const FOV := 62.0
const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Materials := preload("res://scripts/art/materials.gd")
## local +Y -> +Z (towards the pilot): for cylinders / lathes standing out of a camera-facing panel
const Y2Z := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))

var T := tan(deg_to_rad(FOV / 2.0))
var camera: Camera3D
var tint := Color(0.45, 0.48, 0.56)
var accent := Color(0.35, 0.8, 1.0)

var k: MeshKit
var mats := {}
var _stencil_font: Font


static func planet_colours(p: int) -> Array:
	match p:
		2: return [Color(0.5, 0.43, 0.43), Color(0.35, 1.0, 0.72)]
		4: return [Color(0.56, 0.4, 0.3), Color(1.0, 0.62, 0.22)]
	return [Color(0.42, 0.46, 0.56), Color(0.35, 0.8, 1.0)]


func build(planet: int) -> void:
	var pc := planet_colours(planet)
	tint = pc[0]
	accent = pc[1]
	_materials()
	_environment()
	camera = Camera3D.new()
	camera.fov = FOV
	camera.near = 0.02
	camera.far = 20.0
	add_child(camera)
	k = MeshKit.new()
	k.tint(Color.WHITE, 0.0)
	_frame()
	_console()
	_side_panels()
	_pedestal()
	_yoke_and_hands()
	# one surface per material, committed without MeshKit.commit()'s index() pass (~40 ms of the build here;
	# the set is drawn for a few frames only, so unindexed vertices cost nothing that matters)
	var mesh := ArrayMesh.new()
	for key: String in k._st:
		(k._st[key] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mats[key])
		mesh.surface_set_name(mesh.get_surface_count() - 1, key)
	var mi := MeshInstance3D.new()
	mi.name = "Set"
	mi.mesh = mesh
	add_child(mi)
	k = null


## world point of a layout point at depth d
func wp(x: float, y: float, d: float) -> Vector3:
	return Vector3(x * d * T, -y * d * T, -d)


# ------------------------------------------------------------------ materials

## A copy of a library material with cockpit-scale parameters (the presets are tuned for metre-sized walls).
func _lib(key: String, params: Dictionary) -> Material:
	var m := (Materials.get_mat(key) as ShaderMaterial).duplicate() as ShaderMaterial
	for p in params:
		m.set_shader_parameter(p, params[p])
	return m


func _materials() -> void:
	# painted hull: tex_scale for parts a few cm to 1 m across, small panel grid with rivets, almost no grime
	# (the shader's grime rises from object y = 0, here the eye height)
	var paint := {"tex_scale": 5.0, "grime_amount": 0.05, "grime_height": 0.1, "streak_amount": 0.1,
		"rust_amount": 0.0, "wear_amount": 0.3, "metallic_base": 0.6, "roughness_base": 0.44, "roughness_var": 0.16,
		"normal_fine": 0.14, "var_amount": 0.07, "macro_amount": 0.05, "wear_color": Color(0.6, 0.6, 0.58)}
	var hull := paint.duplicate()
	hull.merge({"base_tint": tint.darkened(0.12), "panel_size": 0.34, "seam_width": 0.0022, "rivets": 1.0})
	mats["hull"] = _lib("paint_panel", hull)
	var plain := paint.duplicate()
	plain.base_tint = tint.darkened(0.12)
	mats["hull_plain"] = _lib("paint", plain)
	var neutral := paint.duplicate()  # colour from the vertex tint (stripes, guards, pointers)
	neutral.merge({"base_tint": Color.WHITE, "metallic_base": 0.0, "wear_amount": 0.3})
	mats["paint"] = _lib("paint", neutral)
	var armour := paint.duplicate()
	armour.merge({"base_tint": tint.darkened(0.1), "metallic_base": 0.45, "roughness_base": 0.42, "wear_amount": 0.5})
	mats["armour"] = _lib("paint", armour)
	mats["trim"] = _lib("steel", {"base_tint": tint.lightened(0.3), "tex_scale": 8.0, "stretch_y": 1.5, "normal_fine": 0.12, "grime_amount": 0.04,
		"grime_height": 0.1, "rust_amount": 0.0, "streak_amount": 0.05, "roughness_base": 0.34})
	mats["steel"] = _lib("steel", {"base_tint": Color(0.66, 0.67, 0.69), "tex_scale": 6.0, "grime_amount": 0.05,
		"grime_height": 0.1, "rust_amount": 0.0, "streak_amount": 0.0})
	mats["plastic"] = _lib("plastic", {"base_tint": Color(0.06, 0.065, 0.075), "tex_scale": 4.0,
		"wear_amount": 0.12, "grime_amount": 0.04, "grime_height": 0.1, "roughness_base": 0.5})
	mats["rubber"] = _lib("rubber", {"base_tint": Color(0.055, 0.055, 0.06), "tex_scale": 9.0, "grime_amount": 0.0})
	mats["cloth"] = _lib("cloth", {"base_tint": Color(0.16, 0.16, 0.17), "tex_scale": 14.0, "grime_amount": 0.08,
		"grime_height": 0.1})
	# lamps: unshaded, colour from the vertex tint; no pulse (the set is rendered once, then frozen)
	mats["glow"] = _lib("glow", {"energy": 2.6, "pulse": 0.0})
	var screen := StandardMaterial3D.new()
	screen.albedo_color = Color(0.01, 0.012, 0.016)
	screen.roughness = 0.08
	screen.metallic_specular = 1.0
	mats["screen"] = screen


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.35, 0.4, 0.5)
	sm.sky_horizon_color = Color(0.85, 0.8, 0.75)
	sm.ground_horizon_color = Color(0.3, 0.28, 0.26)
	sm.ground_bottom_color = Color(0.05, 0.05, 0.05)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	# contact shadows in the seams, under the screws and greebles, between the fingers
	env.ssao_enabled = true
	env.ssao_radius = 0.06
	env.ssao_intensity = 1.8
	env.ssao_power = 1.3
	env.ssao_detail = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# daylight through the windscreen
	var sun := DirectionalLight3D.new()
	# lighting tweak: a higher, softer key so the dashboard lip and the frame edges no longer catch a hard
	# specular band, and the undersides get a little more ambient
	sun.rotation = Vector3(deg_to_rad(-55), deg_to_rad(165), 0)
	sun.light_energy = 1.0
	sun.light_color = Color(1.0, 0.95, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 4.0
	sun.shadow_blur = 1.5
	add_child(sun)
	# cabin light above and behind the pilot (soft shadows of the hands and yoke on the pedestal)
	var cabin := OmniLight3D.new()
	cabin.position = Vector3(0, 0.35, 0.25)
	cabin.omni_range = 2.5
	cabin.light_energy = 0.7
	cabin.light_color = Color(0.8, 0.88, 1.0)
	cabin.shadow_enabled = true
	cabin.shadow_blur = 2.0
	add_child(cabin)
	# display glow
	for x: float in [-0.9, 0.9]:
		var g := OmniLight3D.new()
		g.position = wp(x, 0.57, 0.62)
		g.omni_range = 0.45
		g.light_energy = 0.5
		g.light_color = accent
		add_child(g)
	# spill of the glare-shield annunciators
	var a := OmniLight3D.new()
	a.position = wp(0.9, 0.3, 0.74)
	a.omni_range = 0.25
	a.light_energy = 0.25
	a.light_color = Color(1.0, 0.75, 0.4)
	add_child(a)


# ------------------------------------------------------------------ kit helpers

## A bevelled plate whose front face covers layout rect r at depth d (grown by `margin` layout units),
## extending `thick` metres back.
func plate(r: Rect2, d: float, thick: float, key: String, margin := 0.0, bevel := 0.006) -> void:
	var g := r.grow(margin)
	var c := g.get_center()
	k.box(key, Vector3(c.x * d * T, -c.y * d * T, -d - thick / 2.0), Vector3(g.size.x * d * T, g.size.y * d * T, thick), bevel)


func bx(key: String, size: Vector3, bevel: float, pos: Vector3, rot := Vector3.ZERO) -> void:
	k.push(Transform3D(Basis.from_euler(rot), pos))
	k.box(key, Vector3.ZERO, size, bevel)
	k.pop()


## Vertex tint for the next parts (the "paint" / "glow" surfaces take their colour from it).
func col(c: Color) -> void:
	k.tint(c, 0.0)


## Rod with rounded ends (finger segments, cables).
func capsule(key: String, a: Vector3, b: Vector3, r: float, segs := 10) -> void:
	k.rod(key, a, b, r, segs, false)
	k.sphere(key, a, Vector3.ONE * r, 4, segs)
	k.sphere(key, b, Vector3.ONE * r, 4, segs)


## Basis whose +Y is `y` (lathes along an arbitrary axis).
static func basis_y(y: Vector3) -> Basis:
	y = y.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))


## A hex-head screw at p, standing out along +Z (towards the pilot).
func screw(p: Vector3, r := 0.0035) -> void:
	k.push(Transform3D(Y2Z, p))
	k.cyl("steel", Vector3.ZERO, r, r * 0.92, r * 0.55, 6, true, false)
	k.pop()
	col(Color(0.15, 0.15, 0.15))
	bx("paint", Vector3(r * 1.3, r * 0.22, 0.0008), 0.0, p + Vector3(0, 0, r * 0.55), Vector3(0, 0, 0.7))
	col(Color.WHITE)


## Screws in the corners of layout rect r at depth d (inset `inset` layout units).
func corner_screws(r: Rect2, d: float, inset: float, rad := 0.0035) -> void:
	var g := r.grow(-inset)
	for c: Vector2 in [g.position, Vector2(g.end.x, g.position.y), g.end, Vector2(g.position.x, g.end.y)]:
		screw(wp(c.x, c.y, d), rad)


## Small emissive lamp (front face towards the pilot).
func lamp(p: Vector3, size: Vector3, c: Color) -> void:
	col(c)
	k.box("glow", p, size, minf(size.x, size.y) * 0.2)
	col(Color.WHITE)


## Painted stencil lettering on a camera-facing surface (Label3D, lit like the paint).
func stencil(text: String, p: Vector3, height: float, c := Color(0.86, 0.86, 0.8, 0.6), align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if _stencil_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Roboto Condensed", "Arial Narrow", "Sans-Serif"])
		f.font_weight = 600
		_stencil_font = f
	var l := Label3D.new()
	l.text = text
	l.font = _stencil_font
	l.font_size = 48
	l.pixel_size = height / 48.0
	l.modulate = c
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.horizontal_alignment = align
	l.position = p
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	add_child(l)


## Hazard stripes (yellow / black diagonals) over layout rect r at depth d.
func hazard(r: Rect2, d: float, n: int) -> void:
	col(Color(0.06, 0.06, 0.06))
	plate(r, d + 0.001, 0.002, "paint", 0.0, 0.0)
	col(Color(0.85, 0.66, 0.12))
	var w := r.size.x / n
	for i in n:
		var c := wp(r.position.x + (i + 0.5) * w, r.get_center().y, d - 0.0005)
		bx("paint", Vector3(w * d * T * 0.5, r.size.y * d * T * 1.25, 0.0015), 0.0, c, Vector3(0, 0, deg_to_rad(-35)))
	col(Color.WHITE)


## Vent grille: dark frame over layout rect r at depth d with `n` slats.
func vent(r: Rect2, d: float, n: int, vertical := true) -> void:
	plate(r, d, 0.006, "plastic", 0.0, 0.0015)
	for i in n:
		var f := (i + 0.5) / n
		var c := wp(r.position.x + f * r.size.x, r.get_center().y, d - 0.003) if vertical \
			else wp(r.get_center().x, r.position.y + f * r.size.y, d - 0.003)
		var size := Vector3(r.size.x / n * d * T * 0.45, r.size.y * d * T * 0.8, 0.004) if vertical \
			else Vector3(r.size.x * d * T * 0.88, r.size.y / n * d * T * 0.45, 0.004)
		bx("hull_plain", size, 0.0008, c, Vector3(deg_to_rad(25) if not vertical else 0.0, deg_to_rad(25) if vertical else 0.0, 0))


## Cable along points (world), with clamps at the listed point indices.
func cable(pts: Array, r: float, clamps: Array = [], key := "rubber") -> void:
	var radii := []
	for p in pts:
		radii.append(r)
	k.tube(key, pts, radii, 8)
	for i in clamps:
		var p: Vector3 = pts[i]
		var dir: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		k.push(Transform3D(basis_y(dir), p))
		k.cyl("steel", Vector3(0, -r * 1.2, 0), r * 1.45, r * 1.45, r * 2.4, 8, true, false)
		k.pop()


# ------------------------------------------------------------------ canopy

func _frame() -> void:
	var v: Rect2 = RemadeCockpit.VIEW
	# header above the windscreen
	plate(Rect2(-4, -1.6, 8, 1.6 + v.position.y), 0.95, 0.05, "hull", 0.0, 0.012)
	# inner rim along the windscreen top edge, a rubber seal in its lower half
	plate(Rect2(-4, v.position.y - 0.035, 8, 0.035), 0.93, 0.03, "trim", 0.0, 0.008)
	plate(Rect2(-4, v.position.y - 0.012, 8, 0.012), 0.926, 0.006, "rubber", 0.0, 0.002)
	# comm window bezel + screen, screws in the bezel corners
	plate(RemadeCockpit.COMM, 0.92, 0.03, "plastic", 0.03, 0.01)
	plate(RemadeCockpit.COMM, 0.915, 0.01, "screen")
	corner_screws(RemadeCockpit.COMM.grow(0.03), 0.92, 0.014, 0.003)
	# shield gauge and armour icon wells
	plate(RemadeCockpit.SHIELD, 0.925, 0.02, "plastic", 0.02, 0.006)
	plate(RemadeCockpit.ARMOUR_INV, 0.925, 0.02, "plastic", 0.015, 0.006)
	plate(RemadeCockpit.ARMOUR_ON, 0.925, 0.02, "plastic", 0.015, 0.006)
	for s: float in [-1.0, 1.0]:
		# the original's T struts: posts from the comm bezel down to the rim, carrying the gauge row
		plate(Rect2(s * 0.63 - 0.012, -0.9, 0.024, 0.105), 0.928, 0.015, "trim", 0.0, 0.003)
		screw(wp(s * 0.63, -0.81, 0.928), 0.0026)
		# canopy frame ribs (were painted seams), screwed to the header
		for xs: float in [1.1, 1.6]:
			plate(Rect2(s * xs - 0.02, -1.6, 0.04, 1.6 + v.position.y - 0.035), 0.944, 0.012, "hull_plain", 0.0, 0.004)
			for y: float in [-0.985, -0.925, -0.865]:
				screw(wp(s * xs, y, 0.944), 0.003)
		# recessed insets between the ribs: a vent grille left, the canopy lock lamps right
		var inset := Rect2(s * 1.35 - 0.2, -0.955, 0.4, 0.085)
		plate(inset, 0.948, 0.004, "hull_plain", 0.008, 0.002)
		if s < 0:
			vent(Rect2(inset.position.x + 0.03, inset.position.y + 0.012, 0.24, inset.size.y - 0.024), 0.947, 9)
			stencil("AIR 2", wp(inset.end.x - 0.06, inset.get_center().y + 0.012, 0.9465), 0.011)
		else:
			for i in 3:
				var c: Color = [Color(0.3, 1.0, 0.35), Color(0.3, 1.0, 0.35), accent][i]
				lamp(wp(inset.position.x + 0.05 + i * 0.05, inset.get_center().y - 0.012, 0.946), Vector3(0.012, 0.007, 0.003), c)
			stencil("CANOPY LOCK", wp(inset.position.x + 0.1, inset.get_center().y + 0.03, 0.9465), 0.0095)
			corner_screws(inset, 0.947, 0.012, 0.0025)
		# outer insets (visible on wide screens)
		var outer := Rect2(s * 1.85 - 0.2, -0.96, 0.4, 0.1)
		plate(outer, 0.948, 0.004, "hull_plain", 0.0, 0.002)
		corner_screws(outer, 0.947, 0.015, 0.0028)
		stencil("FR-%d" % (7 if s < 0 else 8), wp(s * 1.7, -0.9, 0.9465), 0.012, Color(0.9, 0.9, 0.85, 0.45))
		# cable run along the header bow, clamped at the ribs, into the comm bezel
		for c in 2:
			var y := -0.838 - c * 0.016
			var pts := []
			for x: float in [2.4, 1.6, 1.35, 1.1, 1.0, 0.985]:
				pts.append(wp(s * x, y, 0.936 + (0.012 if x < 0.99 else 0.0)))
			cable(pts, 0.0048 - c * 0.001, [1, 3] if c == 0 else [], "rubber" if c == 0 else "plastic")
	# centre mirror housing (the original's camera pod on the top bar): lens, ring and a red tally lamp
	var pod := wp(0, v.position.y - 0.02, 0.9) + Vector3(0, 0, 0.02)
	k.box("hull_plain", pod, Vector3(0.1, 0.05, 0.08), 0.015)
	k.push(Transform3D(Y2Z, pod + Vector3(0, 0, 0.04)))
	k.cyl("trim", Vector3.ZERO, 0.014, 0.013, 0.004, 20, true)
	k.cyl("screen", Vector3(0, 0.001, 0), 0.0105, 0.0105, 0.004, 20, true)
	k.pop()
	lamp(pod + Vector3(0.033, 0.012, 0.0405), Vector3(0.005, 0.005, 0.002), Color(1, 0.15, 0.1))
	# slanted pillars at the lower corners (details stay inside their outline: the windscreen is not reduced)
	for s: float in [-1.0, 1.0]:
		var top := wp(s * 2.0, 0.05, 0.97)
		var bot := wp(s * 1.5, v.end.y + 0.05, 0.97)
		var dir := (bot - top).normalized()
		var len := top.distance_to(bot) + 0.2
		var mid := (top + bot) / 2.0
		var rz := atan2(dir.x, -dir.y)
		bx("hull", Vector3(0.11, len, 0.07), 0.014, mid, Vector3(0, 0, rz))
		bx("trim", Vector3(0.02, len, 0.02), 0.005, mid + Vector3(0, 0, 0.04), Vector3(0, 0, rz))
		var side := Vector3(cos(rz), sin(rz), 0)  # across the pillar
		for i in 9:
			var p := mid + dir * (i - 4) * len / 10.0 + Vector3(0, 0, 0.036)
			screw(p + side * 0.032, 0.0042)
			screw(p - side * 0.032, 0.0042)
		col(Color(0.88, 0.88, 0.82))
		bx("paint", Vector3(0.006, 0.05, 0.001), 0.0, mid - dir * 0.22 + side * 0.032 + Vector3(0, 0, 0.0365), Vector3(0, 0, rz))
		col(Color.WHITE)


# ------------------------------------------------------------------ console

func _console() -> void:
	var v: Rect2 = RemadeCockpit.VIEW
	# glare shield: a hood whose far edge is the windscreen's bottom edge
	var y_top := -v.end.y * 1.0 * T
	k.box("hull", Vector3(0, y_top - 0.015, -0.9), Vector3(4.0, 0.03, 0.2), 0.01)
	k.box("trim", Vector3(0, y_top - 0.004, -1.0), Vector3(4.0, 0.012, 0.015), 0.004)
	# its front fascia: toggles, a guarded master switch and the annunciator strip (layout y 0.25..0.32)
	var fd := 0.789  # fascia front depth
	k.box("hull_plain", Vector3(0, y_top - 0.027, -0.795), Vector3(4.0, 0.03, 0.012), 0.004)
	_fascia(fd)
	# the instrument face, leaning back
	bx("hull", Vector3(4.0, 0.9, 0.04), 0.01, Vector3(0, y_top - 0.42, -0.8), Vector3(deg_to_rad(-28), 0, 0))
	# display housings (screens are flat to the view so the 2D content fits exactly)
	for r: Rect2 in [RemadeCockpit.CONTROL, RemadeCockpit.RADAR]:
		plate(r, 0.66, 0.16, "hull", 0.07, 0.02)
		plate(r, 0.65, 0.03, "plastic", 0.03, 0.008)
		plate(r, 0.647, 0.004, "trim", 0.007, 0.0015)  # bright lip round the glass
		plate(r, 0.645, 0.01, "screen", 0.0, 0.002)
		corner_screws(r.grow(0.07), 0.66, 0.022, 0.0034)
	plate(RemadeCockpit.CHARGE, 0.65, 0.02, "plastic", 0.012, 0.004)
	plate(RemadeCockpit.COMPASS, 0.65, 0.03, "plastic", 0.015, 0.006)
	for s: float in [-1.0, 1.0]:
		var c := RemadeCockpit.COMPASS
		screw(wp(c.position.x - 0.004 if s < 0 else c.end.x + 0.004, c.get_center().y, 0.65), 0.0024)
	for r: Rect2 in [RemadeCockpit.WEAPONS, RemadeCockpit.OBJECTS, RemadeCockpit.STORE, RemadeCockpit.EJECT, RemadeCockpit.RADAR_PLUS, RemadeCockpit.RADAR_MINUS, RemadeCockpit.RADAR_CHANGE]:
		plate(r, 0.66, 0.04, "hull_plain", 0.012, 0.008)
		col(Color(0.45, 0.45, 0.45))
		plate(r, 0.645, 0.012, "plastic", -0.008, 0.006)
		col(Color.WHITE)
	# side modules carrying the side buttons, with switch guards beside each button
	var left := RemadeCockpit.STORE.merge(RemadeCockpit.EJECT)
	var right := RemadeCockpit.RADAR_PLUS.merge(RemadeCockpit.RADAR_CHANGE)
	for r: Rect2 in [left, right]:
		plate(r, 0.7, 0.2, "hull", 0.05, 0.015)
		corner_screws(r.grow(0.05), 0.7, 0.014, 0.003)
	for r: Rect2 in [RemadeCockpit.STORE, RemadeCockpit.EJECT, RemadeCockpit.RADAR_PLUS, RemadeCockpit.RADAR_MINUS, RemadeCockpit.RADAR_CHANGE]:
		for s: float in [-1.0, 1.0]:
			var gx := r.position.x - 0.026 if s < 0 else r.end.x + 0.014
			plate(Rect2(gx, r.position.y + 0.005, 0.012, r.size.y - 0.01), 0.638, 0.03, "trim", 0.0, 0.003)
	hazard(Rect2(left.position.x - 0.04, left.position.y - 0.046, left.size.x + 0.08, 0.022), 0.698, 9)
	stencil("RANGE", wp(right.get_center().x, right.position.y - 0.03, 0.697), 0.0085)
	# vents beside the displays (as on the original frame)
	for base: Vector2 in [Vector2(-0.52, 0.8), Vector2(0.52, 0.8)]:
		vent(Rect2(base.x - 0.075, base.y - 0.04, 0.15, 0.08), 0.662, 6)
	# status LEDs on the housings
	for r: Rect2 in [RemadeCockpit.CONTROL, RemadeCockpit.RADAR]:
		for i in 3:
			var p := wp(r.position.x + 0.03 + i * 0.035, r.position.y - 0.045, 0.62)
			lamp(p, Vector3(0.008, 0.004, 0.004), [accent, Color(0.3, 1, 0.3), Color(1, 0.12, 0.08)][i])
	# cable looms dropping from under the heat / oxygen gauges into the floor, beside the pedestal
	for s: float in [-1.0, 1.0]:
		for c in 3:
			var x0 := s * (0.4 + c * 0.018)
			cable([wp(x0, 0.7, 0.67), wp(x0, 0.78, 0.672), wp(s * (0.38 + c * 0.012), 0.9, 0.69), wp(s * (0.37 + c * 0.01), 1.1, 0.71)],
				0.0042 - c * 0.0006, [1] if c == 0 else [], ["rubber", "plastic", "rubber"][c])


## The glare shield's front fascia (depth fd): toggles and a guarded switch left, annunciators right.
func _fascia(fd: float) -> void:
	var y := 0.285
	# left: six toggles with a lamp each and a guarded master switch outboard
	for i in 6:
		var x := -1.05 + i * 0.075
		var p := wp(x, y + 0.008, fd)
		bx("plastic", Vector3(0.016, 0.022, 0.003), 0.001, p + Vector3(0, 0, -0.001))
		k.push(Transform3D(Y2Z, p + Vector3(0, 0, 0.0005)))
		k.cyl("steel", Vector3.ZERO, 0.0042, 0.0042, 0.003, 6, true, false)
		k.pop()
		var up := i % 3 != 2  # one of each three is off
		var tip := p + Vector3(0, 0.0055 if up else -0.0055, 0.014)
		k.rod("steel", p + Vector3(0, 0, 0.003), tip, 0.0014, 8, false, 0.0011)
		k.sphere("steel", tip, Vector3.ONE * 0.0022, 4, 8)
		lamp(wp(x, y - 0.024, fd - 0.0005), Vector3(0.004, 0.0022, 0.002), Color(0.3, 1, 0.35) if up else Color(0.3, 0.06, 0.04))
	var g := wp(-1.24, y + 0.004, fd)
	col(Color(0.06, 0.06, 0.06))
	bx("paint", Vector3(0.03, 0.03, 0.002), 0.0005, g)
	col(Color(0.85, 0.66, 0.12))
	for i in 3:
		bx("paint", Vector3(0.004, 0.034, 0.0006), 0.0, g + Vector3(-0.01 + i * 0.01, 0, 0.0012), Vector3(0, 0, deg_to_rad(-40)))
	col(Color(0.62, 0.07, 0.05))  # red flip cover, hinged at the top, a little open
	bx("paint", Vector3(0.018, 0.024, 0.009), 0.002, g + Vector3(0, -0.001, 0.007), Vector3(deg_to_rad(-14), 0, 0))
	col(Color.WHITE)
	k.rod("steel", g + Vector3(-0.011, 0.012, 0.004), g + Vector3(0.011, 0.012, 0.004), 0.0018, 8)
	stencil("MASTER", wp(-1.24, y + 0.03, fd - 0.0005), 0.0065)
	# right: annunciator strip, two rows of lamps in a dark bezel (some lit, some dark)
	var a := Rect2(0.62, y - 0.024, 0.56, 0.05)
	plate(a, fd - 0.002, 0.004, "plastic", 0.006, 0.0015)
	corner_screws(a.grow(0.006), fd - 0.002, 0.008, 0.0022)
	var lit := [accent, Color(0.3, 1, 0.35), null, Color(1.0, 0.68, 0.2), null, accent, null,
		null, Color(0.3, 1, 0.35), null, null, accent, Color(0.3, 1, 0.35), null]
	for i in 14:
		var cx := a.position.x + 0.04 + (i % 7) * 0.08
		var cy := a.position.y + 0.013 + (i / 7) * 0.024
		var p := wp(cx, cy, fd - 0.0045)
		if lit[i] != null:
			lamp(p, Vector3(0.03, 0.0075, 0.002), Color(lit[i]).lerp(Color.WHITE, 0.15))
		else:
			col(Color(0.5, 0.5, 0.5))
			bx("plastic", Vector3(0.03, 0.0075, 0.002), 0.0006, p)
			col(Color.WHITE)


## Outboard of the side modules (seen on wide screens): riveted side consoles, a vent, a fuse panel,
## a grab handle and the cable conduit coming down from the canopy.
func _side_panels() -> void:
	for s: float in [-1.0, 1.0]:
		var r := Rect2(1.47 if s > 0 else -1.77, 0.36, 0.3, 0.7)
		plate(r, 0.78, 0.12, "hull", 0.0, 0.012)
		corner_screws(r, 0.78, 0.02, 0.0036)
		if s < 0:
			vent(Rect2(r.position.x + 0.05, r.position.y + 0.06, 0.2, 0.16), 0.779, 7, false)
			stencil("ECS", wp(r.position.x + 0.15, r.position.y + 0.26, 0.7785), 0.012)
			var fp := Rect2(r.position.x + 0.05, r.position.y + 0.33, 0.2, 0.14)
			plate(fp, 0.778, 0.004, "plastic", 0.0, 0.0015)
			for i in 6:
				var p := wp(fp.position.x + 0.04 + (i % 3) * 0.06, fp.position.y + 0.045 + (i / 3) * 0.055, 0.776)
				k.push(Transform3D(Y2Z, p))
				k.cyl("plastic", Vector3.ZERO, 0.0045, 0.004, 0.006, 10, true)
				k.pop()
				lamp(p + Vector3(0, 0, 0.0062), Vector3(0.003, 0.003, 0.001), Color(0.3, 1, 0.35) if i != 4 else Color(1, 0.65, 0.2))
		else:
			# grab handle on two standoffs
			var h0 := wp(r.position.x + 0.07, r.position.y + 0.12, 0.776)
			var h1 := wp(r.position.x + 0.07, r.position.y + 0.5, 0.776)
			for p: Vector3 in [h0, h1]:
				k.rod("trim", p, p + Vector3(0, 0, 0.03), 0.006, 10)
			capsule("rubber", h0 + Vector3(0, 0, 0.03), h1 + Vector3(0, 0, 0.03), 0.0075)
			hazard(Rect2(r.position.x + 0.16, r.position.y + 0.08, 0.1, 0.03), 0.778, 4)
			vent(Rect2(r.position.x + 0.15, r.position.y + 0.16, 0.12, 0.34), 0.779, 4)
		# conduit from the canopy down the console side
		var x := r.position.x + (0.27 if s < 0 else 0.03)
		cable([wp(x, 0.25, 0.8), wp(x, 0.45, 0.772), wp(x, 0.8, 0.772), wp(x, 1.15, 0.775)], 0.0075, [1, 2])


# ------------------------------------------------------------------ centre pedestal

func _pedestal() -> void:
	var body := Rect2(-0.36, 0.28, 0.72, 1.2)
	plate(body, 0.7, 0.35, "hull", 0.0, 0.03)
	col(Color(0.45, 0.45, 0.45))
	plate(Rect2(-0.26, 0.5, 0.52, 1.0), 0.68, 0.05, "hull_plain", 0.0, 0.02)
	col(Color.WHITE)
	corner_screws(Rect2(-0.26, 0.5, 0.52, 0.5), 0.68, 0.03, 0.004)
	# heat / oxygen gauge slots on the pedestal flanks
	for r: Rect2 in [RemadeCockpit.HEAT, RemadeCockpit.OXYGEN]:
		plate(r, 0.64, 0.05, "hull", 0.03, 0.01)
		plate(r, 0.633, 0.003, "trim", 0.008, 0.001)
		plate(r, 0.63, 0.01, "plastic", 0.004, 0.003)
	plate(RemadeCockpit.ENERGY, 0.6, 0.03, "plastic", 0.015, 0.005)
	plate(RemadeCockpit.ENERGY, 0.61, 0.06, "hull", 0.04, 0.01)
	for s: float in [-1.0, 1.0]:
		screw(wp(s * (RemadeCockpit.ENERGY.end.x + 0.022), RemadeCockpit.ENERGY.get_center().y, 0.61), 0.003)
	# three status lamps between the rest / help knobs
	for i in 3:
		lamp(wp(-0.05 + i * 0.05, 0.305, 0.699), Vector3(0.006, 0.004, 0.003), [Color(0.3, 1, 0.35), accent, Color(0.3, 1, 0.35)][i])
	# the three knobs (rest / dialogue / help): collar, knurled rubber cap, pointer, a printed scale
	for kn: Vector2 in [RemadeCockpit.KNOB_REST, RemadeCockpit.KNOB_TALK, RemadeCockpit.KNOB_HELP]:
		var c: Vector3 = wp(kn.x, kn.y, 0.64)
		var rad: float = RemadeCockpit.KNOB_R * 0.64 * T
		k.rod("trim", c - Vector3(0, 0, 0.03), c, rad * 1.18, 32, true)
		k.rod("rubber", c, c + Vector3(0, 0, 0.012), rad, 32, true, rad * 0.94)
		for i in 24:
			var ang := TAU * i / 24.0
			k.push(Transform3D(Basis(Vector3.BACK, ang), c + Vector3(cos(ang), sin(ang), 0) * rad * 0.975 + Vector3(0, 0, 0.0058)))
			k.box("rubber", Vector3.ZERO, Vector3(0.0028, 0.0026, 0.0112), 0.0005)
			k.pop()
		col(Color(0.9, 0.9, 0.85))
		bx("paint", Vector3(0.0022, rad * 0.32, 0.0008), 0.0, c + Vector3(0, rad * 0.72, 0.0121))
		var cp := wp(kn.x, kn.y, 0.699)
		for i in 9:
			var ang := deg_to_rad(-60.0 - i * 30.0)  # 270 degrees around the bottom, open at the top
			var dirv := Vector3(cos(ang), sin(ang), 0)
			k.push(Transform3D(Basis(Vector3.BACK, ang), cp + dirv * 0.037))
			k.box("paint", Vector3.ZERO, Vector3(0.006 if i % 4 == 0 else 0.0035, 0.0016, 0.0008), 0.0)
			k.pop()
		col(Color.WHITE)
	# pipes from the knobs into the pedestal
	for s: float in [-1.0, 1.0]:
		var a := wp(s * 0.24, 0.36, 0.64) + Vector3(-s * 0.02, 0, -0.01)
		var b := wp(s * 0.1, 0.45, 0.66)
		k.rod("trim", a, b, 0.006, 12)
		k.push(Transform3D(basis_y(b - a), b))
		k.cyl("steel", Vector3(0, -0.006, 0), 0.0085, 0.0085, 0.008, 6, true, false)  # union nut
		k.pop()
	# hydraulic struts on the pedestal face either side of the yoke column
	for s: float in [-1.0, 1.0]:
		var p0 := wp(s * 0.2, 0.55, 0.675)
		var p1 := wp(s * 0.2, 0.85, 0.675)
		k.rod("hull_plain", p0, p0.lerp(p1, 0.55), 0.008, 12, true)
		k.rod("steel", p0.lerp(p1, 0.5), p1, 0.0045, 12, true)
		for p: Vector3 in [p0, p1]:
			k.push(Transform3D(Y2Z, p - Vector3(0, 0, 0.006)))
			k.cyl("trim", Vector3.ZERO, 0.009, 0.009, 0.008, 12, true)
			k.pop()


func _yoke_and_hands() -> void:
	var d := 0.44
	var grip_l: Vector3 = wp(RemadeCockpit.HAND_L.x, RemadeCockpit.HAND_L.y, d)
	var grip_r: Vector3 = wp(RemadeCockpit.HAND_R.x, RemadeCockpit.HAND_R.y, d)
	var yaw := deg_to_rad(14)
	var inner := 0.075  # half-length of each grip
	var ends := []
	for s: float in [-1.0, 1.0]:
		var g: Vector3 = grip_l if s < 0 else grip_r
		# grip axis runs from the inner end (towards the centre) to the outer end
		var axis := Vector3(s * cos(yaw), 0, sin(yaw))
		var a := g - axis * inner
		var b := g + axis * inner
		# moulded rubber grip with finger ridges
		var prof := []
		for i in 13:
			var t := float(i) / 12.0
			prof.append(Vector2(0.017 + (0.0016 if i % 3 == 1 else 0.0), t * inner * 2.0))
		k.push(Transform3D(basis_y(axis), a))
		k.lathe("rubber", prof, 20, true)
		k.pop()
		k.rod("trim", b, b + axis * 0.012, 0.021, 24, true, 0.019)
		var cap := b + axis * 0.012
		k.push(Transform3D(basis_y(axis), cap))
		k.cyl("steel", Vector3.ZERO, 0.012, 0.01, 0.004, 16, true)
		k.pop()
		# thumb controls on top of the outer ends: fire button right, hat switch left
		var top := b - axis * 0.004 + Vector3(0, 0.019, 0)
		if s > 0:
			k.rod("plastic", top, top + Vector3(0, 0.005, 0), 0.0075, 16, true)
			k.push(Transform3D(Basis.IDENTITY, top + Vector3(0, 0.005, 0)))
			col(Color(1, 0.12, 0.08))
			k.cyl("glow", Vector3.ZERO, 0.0058, 0.0052, 0.003, 16, true)
			col(Color.WHITE)
			k.pop()
		else:
			k.rod("plastic", top, top + Vector3(0, 0.004, 0), 0.0085, 8, true)
			k.rod("steel", top + Vector3(0, 0.004, 0), top + Vector3(0, 0.011, 0.001), 0.0026, 8, true, 0.002)
			k.sphere("rubber", top + Vector3(0, 0.0115, 0.001), Vector3.ONE * 0.0042, 4, 10)
		ends.append(a)
	# cross bar, hub and column into the pedestal
	var mid: Vector3 = (ends[0] + ends[1]) / 2.0 + Vector3(0, 0.0, -0.03)
	for e: Vector3 in ends:
		k.rod("trim", e, mid, 0.014, 20, true)
	k.push(Transform3D(Y2Z, mid - Vector3(0, 0, 0.018)))
	k.cyl("hull_plain", Vector3.ZERO, 0.032, 0.03, 0.03, 24, true)
	k.cyl("trim", Vector3(0, 0.03, 0), 0.022, 0.02, 0.003, 24, true)
	k.pop()
	for i in 4:
		var ang := TAU * (i + 0.5) / 4.0
		screw(mid + Vector3(cos(ang), sin(ang), 0) * 0.026 + Vector3(0, 0, 0.012), 0.0024)
	var col_end := wp(0, 0.62, 0.69)
	k.rod("hull_plain", mid, col_end, 0.022, 20, true, 0.03)
	# rubber gaiter (bellows) where the column enters the pedestal
	var prof := []
	for i in 11:
		prof.append(Vector2(0.05 + (0.006 if i % 2 == 1 else 0.0) + i * 0.0005, -float(i) / 10.0 * 0.05))
	prof.reverse()
	k.push(Transform3D(Y2Z, col_end))
	k.lathe("rubber", prof, 28, false)
	k.pop()
	k.push(Transform3D(Basis.IDENTITY, mid + Vector3(0, 0.01, 0)))
	col(Color(1, 0.12, 0.08))
	k.cyl("glow", Vector3.ZERO, 0.008, 0.006, 0.02, 12, true)  # trigger
	col(Color.WHITE)
	k.pop()
	for s: float in [-1.0, 1.0]:
		var g: Vector3 = grip_l if s < 0 else grip_r
		var b := Basis.from_euler(Vector3(0, -s * yaw, 0)) * Basis(Vector3.RIGHT, deg_to_rad(-6))  # knuckles a little forward
		k.push(Transform3D(b, g))
		_hand(s)
		k.pop()


## An armoured glove gripping a bar along local X (overhand), forearm toward +Z (the pilot).
## side -1 = left hand (thumb on +X, towards the centre), +1 = right.
func _hand(side: float) -> void:
	var r := 0.017
	var th := -side  # thumb side
	var tilt := Vector3(deg_to_rad(12), 0, 0)
	# glove body (a flattened ellipsoid), two back plates with screws, a status light
	k.push(Transform3D(Basis.from_euler(tilt), Vector3(th * 0.002, r + 0.016, 0.034)))
	k.sphere("cloth", Vector3.ZERO, Vector3(0.049, 0.024, 0.05), 10, 18)
	k.pop()
	bx("armour", Vector3(0.074, 0.008, 0.03), 0.004, Vector3(th * 0.003, r + 0.037, 0.05), tilt)
	bx("armour", Vector3(0.08, 0.008, 0.026), 0.004, Vector3(th * 0.001, r + 0.035, 0.02), tilt + Vector3(deg_to_rad(-6), 0, 0))
	# a raised rib down the middle of the back plate and two screws
	bx("trim", Vector3(0.006, 0.004, 0.05), 0.0015, Vector3(th * 0.006, r + 0.042, 0.036), tilt + Vector3(deg_to_rad(-3), 0, 0))
	for x: float in [-0.028, 0.028]:
		k.push(Transform3D(Basis.from_euler(tilt), Vector3(th * 0.003 + x, r + 0.0415, 0.056)))
		k.cyl("steel", Vector3.ZERO, 0.0025, 0.0023, 0.0015, 6, true, false)
		k.pop()
	lamp(Vector3(-th * 0.022, r + 0.042, 0.052), Vector3(0.01, 0.004, 0.01), accent)
	# four fingers wrapped over and under the bar
	for i in 4:
		var x := th * (0.0315 - i * 0.021)
		var kk: float = [1.0, 1.04, 0.98, 0.88][i]
		var rr: float = [0.0105, 0.0105, 0.01, 0.0092][i]
		var p0 := Vector3(x, r + 0.016, 0.004)
		var p1 := Vector3(x, r + 0.012, -0.024 * kk)
		var p2 := Vector3(x, -0.002, -r - 0.014 * kk)
		var p3 := Vector3(x, -r - 0.009, -0.004)
		capsule("cloth", p0, p1, rr)
		capsule("cloth", p1, p2, rr * 0.96)
		capsule("cloth", p2, p3, rr * 0.9)
		# knuckle guard, an armour scale on the first and a smaller one on the middle phalanx
		bx("armour", Vector3(rr * 1.9, 0.012, 0.016), 0.004, p0 + Vector3(0, rr * 0.55, 0.002))
		bx("armour", Vector3(rr * 1.7, 0.005, 0.016 * kk), 0.002, (p0 + p1) / 2.0 + Vector3(0, rr * 0.85, -0.004), Vector3(deg_to_rad(8), 0, 0))
		var d12 := (p2 - p1).normalized()
		var m12 := (p1 + p2) / 2.0
		var out := Vector3(0, m12.y, m12.z).normalized()  # away from the bar (local X axis)
		out = (out - d12 * out.dot(d12)).normalized()
		k.push(Transform3D(Basis(out.cross(d12), out, d12), m12 + out * rr * 0.85))
		k.box("armour", Vector3.ZERO, Vector3(rr * 1.5, 0.004, 0.011), 0.0015)
		k.pop()
	# thumb around the inner side, with a plate on its back
	var t0 := Vector3(th * 0.042, r + 0.008, 0.04)
	var t1 := Vector3(th * 0.056, 0.0, 0.012)
	var t2 := Vector3(th * 0.05, -r - 0.004, -0.006)
	capsule("cloth", t0, t1, 0.012)
	capsule("cloth", t1, t2, 0.011)
	bx("armour", Vector3(0.006, 0.02, 0.022), 0.002, (t0 + t1) / 2.0 + Vector3(th * 0.01, 0.002, 0), Vector3(deg_to_rad(-40), 0, 0))
	# wrist cuff and forearm, going back and steeply down to the elbow: the wrist stays below the line
	# of sight from the eye to the knuckles, so the back of the hand is seen
	var w0 := Vector3(0, r + 0.008, 0.07)
	var f1 := Vector3(side * 0.24, -0.3, 0.26)  # elbows out: the forearms enter from the lower corners
	var dirv := (f1 - w0).normalized()
	var w1 := w0 + dirv * 0.045
	k.rod("cloth", w0 - dirv * 0.01, w1, 0.028, 28, true, 0.032)   # wrist
	k.rod("armour", w1 - dirv * 0.012, w1 + dirv * 0.03, 0.034, 28, true, 0.037)  # cuff
	k.rod("trim", w1 + dirv * 0.03, w1 + dirv * 0.034, 0.0375, 28, true, 0.0375)  # cuff ring
	# cuff readout: a small lit strip on top of the cuff
	var cu := w1 + dirv * 0.008
	var upv := (Vector3.UP - dirv * Vector3.UP.dot(dirv)).normalized()
	k.push(Transform3D(basis_y(upv), cu + upv * 0.0355))
	k.box("plastic", Vector3.ZERO, Vector3(0.016, 0.003, 0.016), 0.001)
	col(accent)
	k.box("glow", Vector3(0, 0.0016, 0), Vector3(0.011, 0.0008, 0.004), 0.0)
	col(Color.WHITE)
	k.pop()
	k.rod("cloth", w1, f1, 0.035, 28, true, 0.05)
	for t: float in [0.12, 0.34]:
		k.rod("armour", w1.lerp(f1, t), w1.lerp(f1, t + 0.13), 0.039 + t * 0.03, 28, true, 0.041 + t * 0.03)
		k.rod("trim", w1.lerp(f1, t + 0.13), w1.lerp(f1, t + 0.135), 0.0418 + t * 0.03, 28, true, 0.0418 + t * 0.03)
