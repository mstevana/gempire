extends Node
## AGE pass gates (GRILLE01 -> GRILLE02, id 415): open gates must LOOK open. User bug 2026-10-13: "the 'access
## forbidden without pass' gates look closed even when open". The original's GRILLE02 (the morph's destination,
## frame 31 = label 1 = open) has its four bars at the end posts and both rails at the top; the remake's art drew
## it as the closed bars plus an energised field, and a cached re-entry / a save's load lost the morph pair, so
## a later opening never moved the art at all. Through the REAL game (AgeMain, the level scripts on their ticks,
## the pass used on its reader through AgeCombat.use_on, as a click with the pass switched on):
##   M1_00 checkpoint (BARRAGE, T102's message): the Centre pass (item 62, kind 18) on reader BADGTOUR obj#212
##     (T103) opens gate obj#68 (art: bars in the posts, rails up, green LED; F2: the blend = GRILLE02; not
##     solid) and keeps obj#144 closed; drawn smoothly between ticks in the remake look, per tick in F2; the inner
##     reader obj#217 (T104) swaps them; a cached re-entry (the re-entry code closes every 415: SOLID_ON, var 0)
##     draws them closed, and the pass opens them again with the art moving (the morph pair restored); the same
##     after a save's load (JSON round trip).
##   M2_00: the army pass (item 73, kind 17) on CLIKFLIC obj#157 (T92) opens obj#204; the re-entry code does not
##     close it, so after a cached re-entry and a save's load it stays passable and its art is drawn open
##     (AgeLevelRuntime.show_restored_gates; F2 keeps the original's own model until the next morph). The save's
##     load needs the actors in the save (AgeSave._runtime: AgeMain's runtime is scripts.runtime).
## Run: godot --headless --path . res://tests/test_age_gates.tscn -- --game=age

var failures := 0
var checks := 0
const MIN_CHECKS := 30
var st: AgeState
var host: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	if Game.id != "age":
		_check("run with -- --game=age (current game: %s)" % Game.id, false)
		_finish()
		return
	var stage := Node.new()
	stage.name = "Stage"
	get_tree().root.add_child(stage)
	get_tree().current_scene = stage
	st = Game.state()
	st.new_game()
	AgeScriptStats.of(st).reset()
	_god()
	AgeMain.enter_level("M1_00")
	_check("M1_00 entered", await _arrive("M1_00"))
	for step in [_m1_open, _m1_swap, _m1_reentry, _m1_save_load, _m2_open, _m2_reentry, _m2_save_load]:
		if failures > 0:
			print("  FAIL stopped before %s" % step.get_method())
			break
		await step.call()
	_finish()


# ------------------------------------------------------------------ M1_00

func _m1_open() -> void:
	var g68 := _obj(68)
	var g144 := _obj(144)
	_check("M1_00 fresh: gates 68 / 144 are GRILLE01 art roots with the morph rig, solid, drawn closed (%.2f / %.2f)" % [_open_of(g68), _open_of(g144)],
		_bar(g68) != null and _bar(g144) != null and g68.solid and g144.solid and _open_of(g68) < 0.02 and _open_of(g144) < 0.02)
	_check("GRILLE02 (the open model) has its bars at the ends and its rails at the top", _grille02_is_open())
	host.set_classic_look(false)
	var samples := await _use_pass(62, 212, Vector2(0, 1800), 180.0, g68)
	_check("Centre pass on BADGTOUR obj#212 (T103): gate 68 frame 31, not solid, var 1", g68.morph_frame_shown == 31.0 and not g68.solid and g68.var_byte == 1)
	_check("gate 68 drawn open (remake): bars in the posts, rails up, green LED (%.2f)" % _open_of(g68), _is_open_pose(g68))
	_check("gate 144 stays closed and solid (%.2f)" % _open_of(g144), _open_of(g144) < 0.02 and g144.solid)
	_check("the opening is drawn smoothly between ticks: %d distinct poses, monotonic (%s)" % [samples.size(), _fmt(samples)],
		samples.size() >= 12 and _monotonic(samples, 1.0))
	await _check_classic(g68, true, "gate 68 open")


func _m1_swap() -> void:
	var g68 := _obj(68)
	var g144 := _obj(144)
	await _use_pass(62, 217, Vector2(0, 1670), 180.0, g144)
	_check("Centre pass on the inner reader obj#217 (T104): gate 144 open (%.2f, not solid), gate 68 closed again (%.2f)" % [_open_of(g144), _open_of(g68)],
		_is_open_pose(g144) and not g144.solid and _open_of(g68) < 0.02 and g68.morph_frame_shown == 0.0)


## A cached re-entry (EXTERN 4 to M1_00 itself, AgeTravel.leave): the re-entry code (89) makes every id 415 solid
## with var 0, so all are drawn closed; the pass then opens gate 68 with the art moving.
func _m1_reentry() -> void:
	await _place(0.0, 1800.0, 180.0)
	AgeTravel.leave(_rt(), "M1_00", true)
	_check("M1_00 left cached and re-entered", await _arrive("M1_00", 20.0, true) and not st.has_cache("M1_00"))
	var g68 := _obj(68)
	var g144 := _obj(144)
	_check("re-entry: the morph pair came back (gate 144 at frame %d), both gates solid and drawn closed (%.2f / %.2f)" % [g144.morph_frame, _open_of(g68), _open_of(g144)],
		g144.morph_src != null and g144.morph_frame == 31.0 and g68.solid and g144.solid and _open_of(g68) < 0.02 and _open_of(g144) < 0.02)
	await _check_classic(g144, false, "re-entry gate 144 (the original's own model until the next morph)")
	await _use_pass(62, 212, Vector2(0, 1800), 180.0, g68)
	_check("re-entry, then the pass on obj#212: gate 68 drawn open (%.2f), not solid" % _open_of(g68), _is_open_pose(g68) and not g68.solid)
	await _check_classic(g68, true, "re-entry gate 68 opened")


func _m1_save_load() -> void:
	var g68 := _obj(68)
	_check("before the save: gate 68 open", _is_open_pose(g68))
	await _save_load("M1_00")
	g68 = _obj(68)
	_check("save / load: gate 68 solid again (re-entry code) and drawn closed (%.2f)" % _open_of(g68), g68.solid and _open_of(g68) < 0.02)
	await _use_pass(62, 212, Vector2(0, 1800), 180.0, g68)
	_check("after the load the pass opens gate 68 again, drawn open (%.2f), not solid" % _open_of(g68), _is_open_pose(g68) and not g68.solid)


# ------------------------------------------------------------------ M2_00

func _m2_open() -> void:
	AgeMain.enter_level("M2_00")
	_check("M2_00 entered", await _arrive("M2_00"))
	# the fresh entry's arrival (obj#1 sequence 6, the player frozen until ES 3): let it end first
	Engine.time_scale = 8.0
	var t0 := Time.get_ticks_msec()
	while (_rt().frozen or host.scripts.drives_player() or _rt().actors.is_playing(6)) and Time.get_ticks_msec() - t0 < 40000:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	await _wait(0.5)
	_check("M2_00: the arrival over, the player free (%.1f s)" % ((Time.get_ticks_msec() - t0) / 1000.0), not _rt().frozen)
	var g204 := _obj(204)
	var g92 := _obj(92)
	_check("M2_00: gates 204 / 92 are GRILLE01 art roots, drawn closed", _bar(g204) != null and _bar(g92) != null and _open_of(g204) < 0.02 and _open_of(g92) < 0.02)
	host.set_classic_look(false)
	await _use_pass(73, 157, Vector2(-2000, 260), 0.0, g204)
	_check("army pass on CLIKFLIC obj#157 (T92): gate 204 drawn open (%.2f), not solid, the pass taken" % _open_of(g204),
		_is_open_pose(g204) and not g204.solid and not AgeSelector.of(st).is_carried(73))
	await _check_classic(g204, true, "M2_00 gate 204 open")


## M2_00's re-entry code leaves the gates as they were: gate 204 stays passable, so it is drawn open.
func _m2_reentry() -> void:
	AgeTravel.leave(_rt(), "M2_00", true)
	_check("M2_00 left cached and re-entered", await _arrive("M2_00", 20.0, true))
	await _wait(0.5)
	var g204 := _obj(204)
	_check("re-entry: gate 204 not solid, frame 31 kept, art drawn open (%.2f)" % _open_of(g204),
		not g204.solid and g204.morph_frame == 31.0 and _is_open_pose(g204))
	_check("re-entry: gate 92 solid and drawn closed (%.2f)" % _open_of(_obj(92)), _obj(92).solid and _open_of(_obj(92)) < 0.02)
	await _check_classic(g204, false, "M2_00 re-entry gate 204 (the original's own model)")
	host.set_classic_look(false)
	_check("back in the remake look: gate 204 still drawn open (%.2f)" % _open_of(g204), _is_open_pose(g204))


func _m2_save_load() -> void:
	await _save_load("M2_00")
	await _wait(0.5)
	var g204 := _obj(204)
	_check("save / load: gate 204 not solid, art drawn open (%.2f; solid %s, frame %d shown %d, pair %s)" % [_open_of(g204), g204.solid, g204.morph_frame, g204.morph_frame_shown, g204.morph_src != null],
		not g204.solid and _is_open_pose(g204))


# ------------------------------------------------------------------ helpers

## Uses carried item `item` (taken if needed) on reader `reader` from original (x, z) facing h (AgeCombat.use_on,
## what a click with the switched-on pass does), then lets the morph run; returns the gate's distinct drawn
## opening amounts per frame while it moved (remake look).
func _use_pass(item: int, reader: int, at: Vector2, h: float, gate: WorldObj) -> Array:
	var sel := AgeSelector.of(st)
	if not sel.is_carried(item):
		sel.take(item)
	await _place(at.x, at.y, h)
	host.gameplay._switched(sel.select(item))
	if sel.armed == 0:
		host.gameplay.toggle_selector()
	var used: bool = host.gameplay.combat.use_on(reader)
	if not used:
		print("   use_on(%d) refused (player %s)" % [reader, _orig()])
	var samples := []
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2500:
		await get_tree().process_frame
		var v := _open_of(gate)
		if samples.is_empty() or absf(v - float(samples.back())) > 0.0005:
			samples.append(v)
	host.gameplay.empty_selector()
	return samples


func _save_load(level: String) -> void:
	var d = JSON.parse_string(JSON.stringify(AgeSave.capture(host)))
	st.cache.clear()
	var lv := AgeSave.prepare(d)
	AgeMain.enter_level(lv)
	var back := await _arrive(level, 20.0, true)
	if back:
		AgeSave.apply(host, d)
	_check("save in %s, loaded (JSON round trip)" % level, back and lv == level)


## The F2 look: the original model, drawn per tick: the blend is GRILLE02's shape when open (frame 31), the
## level's own model otherwise; the art is hidden.
func _check_classic(g: WorldObj, open: bool, what: String) -> void:
	host.set_classic_look(true)
	await get_tree().process_frame
	var det: Node3D = g.visual.get_node_or_null("Detail")
	var vis_ok: bool = g.visual.layers == 1 and det != null and not det.visible
	var shape_ok := false
	if open:
		var dst := Model3D.load_model("GRILLE02.3D")
		shape_ok = g._morphed != null and g._morphed.vertices.size() == dst.vertices.size()
		for i in dst.vertices.size():
			shape_ok = shape_ok and g._morphed.vertices[i].is_equal_approx(dst.vertices[i])
	else:
		shape_ok = g._morphed == null or g._morphed.vertices == g.morph_src.vertices
	_check("F2 %s: the original drawn (art hidden), %s" % [what, "GRILLE02's open shape" if open else "the closed GRILLE01 shape"], vis_ok and shape_ok)
	host.set_classic_look(false)
	await get_tree().process_frame


func _grille02_is_open() -> bool:
	var a := Model3D.load_model("GRILLE01.3D")
	var b := Model3D.load_model("GRILLE02.3D")
	if a == null or b == null or a.vertices.size() != 13 or b.vertices.size() != 13:
		return false
	var ok := true
	for i in [5, 6, 7, 8, 9, 10, 11, 12]:   # bars: x +-15 / +-5 -> +-25 (the ends)
		ok = ok and absf(absf(b.vertices[i].x) - 25.0) < 0.5 and absf(a.vertices[i].x) < 16.0
	for i in [1, 2, 3, 4]:                  # rails: y 25 / 10 -> 35 (the top; the loader flips the file's y)
		ok = ok and absf(b.vertices[i].y - 35.0) < 0.5
	return ok


func _bar(g: WorldObj) -> Node3D:
	return g.visual.get_node_or_null("Detail/Bar6") if g and g.visual else null


## 0 = closed pose, 1 = open pose of the art (the outer-left bar's slide into the post).
func _open_of(g: WorldObj) -> float:
	var b := _bar(g)
	if b == null:
		return -1.0
	return (b.position.x - -0.94) / (-1.5 - -0.94)


func _is_open_pose(g: WorldObj) -> bool:
	var det: Node3D = g.visual.get_node_or_null("Detail")
	if det == null:
		return false
	var ok := absf(_open_of(g) - 1.0) < 0.02
	for n in ["Bar69", "Bar131", "Bar194"]:
		var b: Node3D = det.get_node_or_null(n)
		ok = ok and b != null and absf(absf(b.position.x) - 1.5) < 0.03
	var r: Node3D = det.get_node_or_null("Rail62")
	var led: Node3D = det.get_node_or_null("LedOpenF")
	return ok and r != null and r.position.y > 2.0 and led != null and led.visible and led.scale.x > 0.98


func _monotonic(a: Array, to: float) -> bool:
	for i in range(1, a.size()):
		if float(a[i]) < float(a[i - 1]) - 0.001:
			return false
	return not a.is_empty() and absf(float(a.back()) - to) < 0.02


func _fmt(a: Array) -> String:
	var s := []
	for v in a.slice(0, 14):
		s.append("%.2f" % v)
	return ", ".join(s) + (" ..." if a.size() > 14 else "")


func _finish() -> void:
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	get_tree().quit(0 if failures == 0 else 1)


func _check(what: String, ok: bool) -> void:
	checks += 1
	if ok:
		print("  ok   " + what)
	else:
		failures += 1
		print("  FAIL " + what)


func _rt() -> AgeLevelRuntime:
	if host is AgeMain:
		return host.scripts.runtime if host.scripts else null
	return null


## Waits until the current scene is the host of `level` with its scripts started (a new host when `fresh`).
func _arrive(level: String, limit := 20.0, fresh := false) -> bool:
	var old := host
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(limit * 1000.0):
		await get_tree().process_frame
		var cs := get_tree().current_scene
		if cs == null or not ("level" in cs) or String(cs.level) != level or (fresh and cs == old):
			continue
		host = cs
		var rt := _rt()
		if rt == null or rt.vm == null:
			continue
		for i in 6:
			await get_tree().process_frame
		print("-- %s (%.1f s)" % [level, (Time.get_ticks_msec() - t0) / 1000.0])
		return true
	print("-- %s NOT reached (current %s)" % [level, get_tree().current_scene])
	return false


func _god() -> void:
	var s = AgeScriptStats.of(st)
	if "illimited_life" in s:
		s.illimited_life = true


func _obj(i: int) -> WorldObj:
	return host.loader.objects[i]


func _orig() -> Vector3:
	return WorldLoader.to_original(host.player.global_position)


func _place(x: float, z: float, h: float) -> void:
	var y: float = host.player.global_position.y
	var g := WorldLoader.to_godot([x, 0.0, z])
	host.player.global_position = Vector3(g.x, y, g.z)
	host.player.rotation = Vector3(0, -deg_to_rad(h), 0)
	await get_tree().physics_frame
	await get_tree().process_frame
	await _wait(0.3)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

