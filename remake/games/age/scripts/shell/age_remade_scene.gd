class_name AgeRemadeScene
extends RemadeScene
## The remade AGE cockpit's 3D set (rendered once into AgeRemadeHud's transparent SubViewport): the original
## 2OMPTEUR layout redesigned in the gritty style of GE's remade cockpit (RemadeScene: the same kit helpers,
## the shared material library with edge wear, panel seams, rivets, screws, stencils, cables). AGE's formec
## is a worn brass-and-gunmetal machine (the original dashboard is painted in warm brass ramps): a riveted
## header carrying the comm strip, the gauge wells (thermometer, oxygen, combat dose, survival) and the compass
## and clock wells; the windscreen with its rim and slanted pillars; a console with the radar housing left,
## the two preselected-object wells over the 2 x 3 button bank (missile, inventory, menu / outside view,
## documentation, communication), the stasis-screen double gauge with its four rocker buttons, the empty /
## throw buttons and the selector screen with the info line right; side modules, vents, hazard stripes, cable
## looms, soot and grime patches. Layout units: AgeRemadeHud (screen half-heights, y down).
## Rule as in GE: nothing reaches into AgeRemadeHud.VIEW (the windscreen) except the pillars' outline.

const SOOT := Color(0.09, 0.075, 0.06)


func build(planet: int) -> void:
	var pc := colours(planet)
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
	_header()
	_pillars()
	_age_console()
	_sides()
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


## Hull tint and display accent per area digit (AGE's 1 city, 2 fortress, 4 desert / robot complex): worn
## brass and amber, the original dashboard's warm ramp.
static func colours(p: int) -> Array:
	match p:
		2: return [Color(0.46, 0.38, 0.32), Color(1.0, 0.55, 0.25)]
		4: return [Color(0.52, 0.45, 0.32), Color(1.0, 0.72, 0.3)]
	return [Color(0.5, 0.42, 0.3), Color(1.0, 0.66, 0.26)]


## A grime / soot patch (thin dark plate) over layout rect r at depth d.
func soot(r: Rect2, d: float, c := SOOT) -> void:
	col(c)
	plate(r, d - 0.0008, 0.0012, "paint", 0.0, 0.0)
	col(Color.WHITE)


# ------------------------------------------------------------------ header (the top strip)

func _header() -> void:
	var v: Rect2 = AgeRemadeHud.VIEW
	plate(Rect2(-4, -1.6, 8, 1.6 + v.position.y), 0.95, 0.05, "hull", 0.0, 0.012)
	# rim along the windscreen top, rubber seal
	plate(Rect2(-4, v.position.y - 0.035, 8, 0.035), 0.93, 0.03, "trim", 0.0, 0.008)
	plate(Rect2(-4, v.position.y - 0.012, 8, 0.012), 0.926, 0.006, "rubber", 0.0, 0.002)
	# comm strip bezel (the message window), with the two message-counter lamps at its ends
	var cm: Rect2 = AgeRemadeHud.COMM
	plate(cm, 0.92, 0.03, "plastic", 0.02, 0.01)
	plate(cm, 0.915, 0.01, "screen")
	corner_screws(cm.grow(0.02), 0.92, 0.01, 0.0026)
	for s: float in [-1.0, 1.0]:
		var lp := Vector2(cm.position.x - 0.045 if s < 0 else cm.end.x + 0.045, cm.get_center().y)
		plate(Rect2(lp - Vector2(0.025, 0.025), Vector2(0.05, 0.05)), 0.922, 0.02, "trim", 0.004, 0.004)
		lamp(wp(lp.x, lp.y, 0.918), Vector3(0.012, 0.012, 0.004), Color(0.25, 0.75, 0.75))
	# gauge wells (thermometer, oxygen, combat dose, survival), each with its counter lamp housing
	for r: Rect2 in [AgeRemadeHud.HEAT, AgeRemadeHud.OXYGEN, AgeRemadeHud.COMBAT, AgeRemadeHud.SURVIVAL]:
		plate(r, 0.925, 0.02, "plastic", 0.008, 0.004)
		plate(r, 0.921, 0.004, "trim", 0.003, 0.0015)
		plate(r, 0.919, 0.006, "screen")
	for r: Rect2 in AgeRemadeHud.COUNTERS:
		plate(r, 0.924, 0.02, "hull_plain", 0.006, 0.004)
		plate(r, 0.92, 0.006, "screen")
	# compass and clock wells, screwed
	for r: Rect2 in [AgeRemadeHud.COMPASS, AgeRemadeHud.CLOCK]:
		plate(r, 0.925, 0.03, "plastic", 0.02, 0.008)
		plate(r, 0.92, 0.01, "screen")
		corner_screws(r.grow(0.02), 0.925, 0.012, 0.0028)
	# frame ribs between the gauge groups, screwed to the header
	for x: float in [-1.42, -0.98, 0.98, 1.42, 1.9]:
		for s: float in [-1.0, 1.0]:
			if x > 1.5 and s < 0:
				continue
			var xx := x * s
			plate(Rect2(xx - 0.02, -1.6, 0.04, 1.6 + v.position.y - 0.035), 0.944, 0.012, "hull_plain", 0.0, 0.004)
			for y: float in [-0.99, -0.92, -0.85]:
				screw(wp(xx, y, 0.944), 0.003)
	# vents and the canopy-lock lamps between the ribs (wide screens)
	vent(Rect2(-1.86, -0.97, 0.4, 0.07), 0.947, 11)
	stencil("AIR 4", wp(-1.66, -0.875, 0.9465), 0.011)
	for i in 3:
		lamp(wp(1.55 + i * 0.05, -0.95, 0.946), Vector3(0.012, 0.007, 0.003), [Color(0.3, 1.0, 0.35), accent, Color(1, 0.2, 0.1)][i])
	stencil("STASIS LOCK", wp(1.65, -0.9, 0.9465), 0.0095)
	stencil("FORMEC  MK-II", wp(-0.0, v.position.y - 0.055, 0.9465), 0.012, Color(0.9, 0.85, 0.7, 0.4))
	# cable runs along the header bow, clamped at the ribs
	for s: float in [-1.0, 1.0]:
		for c in 2:
			var y := v.position.y - 0.06 - c * 0.016
			var pts := []
			for x: float in [2.4, 1.9, 1.42, 1.2, 1.05, 1.02]:
				pts.append(wp(s * x, y, 0.936 + (0.012 if x < 1.03 else 0.0)))
			cable(pts, 0.0048 - c * 0.001, [1, 2] if c == 0 else [], "rubber" if c == 0 else "plastic")
	# grime: soot over the vent, a streak under the comm strip, worn patches round the compass
	soot(Rect2(-1.86, -0.895, 0.4, 0.03), 0.946)
	soot(Rect2(-0.5, cm.end.y + 0.035, 0.7, 0.012), 0.947, Color(0.12, 0.1, 0.08))
	soot(Rect2(AgeRemadeHud.COMPASS.position.x - 0.03, AgeRemadeHud.COMPASS.end.y + 0.025, 0.2, 0.014), 0.947)


func _pillars() -> void:
	var v: Rect2 = AgeRemadeHud.VIEW
	for s: float in [-1.0, 1.0]:
		var top := wp(s * 2.05, v.position.y + 0.05, 0.97)
		var bot := wp(s * 1.55, v.end.y + 0.05, 0.97)
		var dir := (bot - top).normalized()
		var len := top.distance_to(bot) + 0.2
		var mid := (top + bot) / 2.0
		var rz := atan2(dir.x, -dir.y)
		bx("hull", Vector3(0.11, len, 0.07), 0.014, mid, Vector3(0, 0, rz))
		bx("trim", Vector3(0.02, len, 0.02), 0.005, mid + Vector3(0, 0, 0.04), Vector3(0, 0, rz))
		var side := Vector3(cos(rz), sin(rz), 0)
		for i in 9:
			var p := mid + dir * (i - 4) * len / 10.0 + Vector3(0, 0, 0.036)
			screw(p + side * 0.032, 0.0042)
			screw(p - side * 0.032, 0.0042)
		hazard_strip(mid - dir * 0.25 + Vector3(0, 0, 0.0365), dir, side, rz)


## Short hazard band across a pillar.
func hazard_strip(c: Vector3, dir: Vector3, _side: Vector3, rz: float) -> void:
	col(Color(0.06, 0.06, 0.06))
	bx("paint", Vector3(0.09, 0.05, 0.001), 0.0, c, Vector3(0, 0, rz))
	col(Color(0.85, 0.66, 0.12))
	for i in 3:
		bx("paint", Vector3(0.012, 0.06, 0.0006), 0.0, c + dir * (i - 1) * 0.016 + Vector3(0, 0, 0.0008), Vector3(0, 0, rz + deg_to_rad(40)))
	col(Color.WHITE)


# ------------------------------------------------------------------ console (the panel)

func _age_console() -> void:
	var v: Rect2 = AgeRemadeHud.VIEW
	var y_top := -v.end.y * 1.0 * T
	# glare shield hood and its fascia
	k.box("hull", Vector3(0, y_top - 0.015, -0.9), Vector3(4.0, 0.03, 0.2), 0.01)
	k.box("trim", Vector3(0, y_top - 0.004, -1.0), Vector3(4.0, 0.012, 0.015), 0.004)
	k.box("hull_plain", Vector3(0, y_top - 0.027, -0.795), Vector3(4.0, 0.03, 0.012), 0.004)
	# annunciators on the fascia: a row of small lamps, some dark
	for i in 10:
		var x := -0.6 + i * 0.13
		var p := wp(x, v.end.y + 0.03, 0.785)
		if i % 3 == 1:
			col(Color(0.45, 0.45, 0.45))
			bx("plastic", Vector3(0.03, 0.007, 0.002), 0.0006, p)
			col(Color.WHITE)
		else:
			lamp(p, Vector3(0.03, 0.007, 0.002), [accent, Color(0.3, 1, 0.35), Color(1, 0.2, 0.1)][i % 3])
	# the instrument face, leaning back
	bx("hull", Vector3(4.0, 0.9, 0.04), 0.01, Vector3(0, y_top - 0.42, -0.8), Vector3(deg_to_rad(-28), 0, 0))
	# radar and selector housings (screens flat to the view so the 2D content fits)
	for r: Rect2 in [AgeRemadeHud.RADAR, AgeRemadeHud.SELECTOR]:
		plate(r, 0.66, 0.16, "hull", 0.07, 0.02)
		plate(r, 0.65, 0.03, "plastic", 0.03, 0.008)
		plate(r, 0.647, 0.004, "trim", 0.007, 0.0015)
		plate(r, 0.645, 0.01, "screen", 0.0, 0.002)
		corner_screws(r.grow(0.07), 0.66, 0.022, 0.0034)
		for i in 3:
			lamp(wp(r.position.x + 0.03 + i * 0.035, r.position.y - 0.045, 0.62), Vector3(0.008, 0.004, 0.004),
				[accent, Color(0.3, 1, 0.3), Color(1, 0.12, 0.08)][i])
	plate(AgeRemadeHud.INFO, 0.65, 0.02, "plastic", 0.012, 0.004)
	plate(AgeRemadeHud.INFO, 0.645, 0.006, "screen")
	stencil("RADAR", wp(AgeRemadeHud.RADAR.get_center().x, AgeRemadeHud.RADAR.end.y + 0.1, 0.657), 0.011)
	stencil("SELECTOR", wp(AgeRemadeHud.SELECTOR.get_center().x, AgeRemadeHud.SELECTOR.position.y - 0.08, 0.657), 0.011)
	# centre block: preselected wells over the 2 x 3 button bank
	var bank := AgeRemadeHud.PRE[0].merge(AgeRemadeHud.PRE[1]).merge(AgeRemadeHud.BUTTONS[5])
	plate(bank.grow(0.05), 0.69, 0.14, "hull", 0.0, 0.016)
	corner_screws(bank.grow(0.05), 0.69, 0.018, 0.0034)
	for r: Rect2 in AgeRemadeHud.PRE:
		plate(r, 0.66, 0.05, "plastic", 0.02, 0.008)
		plate(r, 0.655, 0.008, "screen")
	for r: Rect2 in AgeRemadeHud.BUTTONS:
		plate(r, 0.67, 0.04, "hull_plain", 0.012, 0.008)
		col(Color(0.4, 0.38, 0.34))
		plate(r, 0.655, 0.012, "plastic", -0.01, 0.006)
		col(Color.WHITE)
	# button guards between the columns
	for i in 2:
		var gx: float = (AgeRemadeHud.BUTTONS[i].end.x + AgeRemadeHud.BUTTONS[i + 1].position.x) / 2.0
		plate(Rect2(gx - 0.006, AgeRemadeHud.BUTTONS[0].position.y, 0.012, AgeRemadeHud.BUTTONS[3].end.y - AgeRemadeHud.BUTTONS[0].position.y), 0.648, 0.03, "trim", 0.0, 0.003)
	# stasis-screen gauge with its four rockers (+ / - screen, - / + weapon power)
	var sg := AgeRemadeHud.STASIS
	plate(sg, 0.66, 0.08, "hull", 0.04, 0.012)
	plate(sg, 0.652, 0.008, "screen")
	for r: Rect2 in AgeRemadeHud.STASIS_BUTTONS:
		plate(r, 0.658, 0.03, "hull_plain", 0.006, 0.005)
		col(Color(0.42, 0.4, 0.36))
		plate(r, 0.646, 0.01, "plastic", -0.006, 0.004)
		col(Color.WHITE)
	stencil("STASIS", wp(sg.get_center().x, sg.position.y - 0.085, 0.657), 0.0085)
	# empty / throw buttons beside the selector
	for r: Rect2 in [AgeRemadeHud.EMPTY, AgeRemadeHud.THROW]:
		plate(r, 0.67, 0.04, "hull_plain", 0.01, 0.006)
		col(Color(0.42, 0.4, 0.36))
		plate(r, 0.655, 0.012, "plastic", -0.008, 0.005)
		col(Color.WHITE)
	hazard(Rect2(AgeRemadeHud.EMPTY.position.x - 0.01, AgeRemadeHud.EMPTY.position.y - 0.05, 0.12, 0.022), 0.668, 5)
	# vents left of the radar and right of the selector, pipes under the console
	vent(Rect2(AgeRemadeHud.RADAR.position.x - 0.2, 0.46, 0.1, 0.3), 0.662, 5)
	vent(Rect2(AgeRemadeHud.SELECTOR.end.x + 0.1, 0.46, 0.1, 0.3), 0.662, 5)
	for s: float in [-1.0, 1.0]:
		for c in 3:
			var x0 := s * (0.36 + c * 0.02)
			cable([wp(x0, 0.95, 0.67), wp(x0, 1.0, 0.672), wp(s * (0.34 + c * 0.014), 1.1, 0.69), wp(s * (0.33 + c * 0.01), 1.25, 0.71)],
				0.0042 - c * 0.0006, [1] if c == 0 else [], ["rubber", "plastic", "rubber"][c])
	# grime: soot under the radar vent, oily streaks down the face, scuffs round the button bank
	soot(Rect2(AgeRemadeHud.RADAR.position.x - 0.2, 0.77, 0.1, 0.06), 0.661)
	soot(Rect2(-0.62, 0.95, 0.08, 0.05), 0.659, Color(0.07, 0.06, 0.05))
	soot(Rect2(bank.position.x - 0.04, bank.end.y + 0.06, bank.size.x + 0.08, 0.015), 0.689)


## Outboard side consoles (wide screens): fuse panel, grab handle, conduits.
func _sides() -> void:
	for s: float in [-1.0, 1.0]:
		var r := Rect2(1.5 if s > 0 else -1.82, 0.36, 0.32, 0.7)
		plate(r, 0.78, 0.12, "hull", 0.0, 0.012)
		corner_screws(r, 0.78, 0.02, 0.0036)
		if s < 0:
			var fp := Rect2(r.position.x + 0.05, r.position.y + 0.08, 0.22, 0.16)
			plate(fp, 0.778, 0.004, "plastic", 0.0, 0.0015)
			for i in 6:
				var p := wp(fp.position.x + 0.04 + (i % 3) * 0.07, fp.position.y + 0.05 + (i / 3) * 0.06, 0.776)
				k.push(Transform3D(Y2Z, p))
				k.cyl("plastic", Vector3.ZERO, 0.0045, 0.004, 0.006, 10, true)
				k.pop()
				lamp(p + Vector3(0, 0, 0.0062), Vector3(0.003, 0.003, 0.001), Color(0.3, 1, 0.35) if i != 2 else Color(1, 0.65, 0.2))
			stencil("FUSES", wp(fp.get_center().x, fp.end.y + 0.04, 0.7785), 0.011)
			vent(Rect2(r.position.x + 0.06, r.position.y + 0.36, 0.2, 0.2), 0.779, 7, false)
		else:
			var h0 := wp(r.position.x + 0.08, r.position.y + 0.12, 0.776)
			var h1 := wp(r.position.x + 0.08, r.position.y + 0.5, 0.776)
			for p: Vector3 in [h0, h1]:
				k.rod("trim", p, p + Vector3(0, 0, 0.03), 0.006, 10)
			capsule("rubber", h0 + Vector3(0, 0, 0.03), h1 + Vector3(0, 0, 0.03), 0.0075)
			hazard(Rect2(r.position.x + 0.17, r.position.y + 0.08, 0.1, 0.03), 0.778, 4)
			vent(Rect2(r.position.x + 0.16, r.position.y + 0.16, 0.12, 0.34), 0.779, 4)
		var x := r.position.x + (0.29 if s < 0 else 0.03)
		cable([wp(x, 0.25, 0.8), wp(x, 0.45, 0.772), wp(x, 0.8, 0.772), wp(x, 1.15, 0.775)], 0.0075, [1, 2])
		soot(Rect2(r.position.x + 0.02, r.end.y - 0.12, r.size.x - 0.04, 0.08), 0.779)
