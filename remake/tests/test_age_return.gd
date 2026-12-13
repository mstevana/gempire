extends Node
## AGE: where the player stands after a level change, through the REAL scene hosts (AgeMain / AgeRoomHost changed
## by the scripts' EXTERN 4 / 5 through AgeTravel.leave and AgeMain.enter_level). The original's rule
## (format_level_dat.md §5 / §8; 116C:0991 / 116C:0B69 / 116C:2551): a level left with EXTERN 4 is cached in
## SAVED.GAM with the player's position and the camera object's transform; re-entering it puts them back, then
## A(WORLD, re-entry code) + A(WORLD, 89) run (M1_00 label 40 / 41 may MOVE the player). A level left with
## EXTERN 5, or a cache already read back, enters fresh: the level's start, then A(WORLD, 99). Only M1_00 is
## ever left with EXTERN 4 (bar door T75, Tekno factory T109, the audience label 13, the arrest label 15).
## User bug 2026-10-13: "after I exited the bar, I was teleported to the starting point" (the host built the
## FORMEC at the start and never followed the restored id-1 object).
## Run: godot --headless --path . res://tests/test_age_return.tscn -- --game=age

var failures := 0
var checks := 0
const MIN_CHECKS := 19
var st: AgeState
var host: Node
var start_pos := Vector3.ZERO
var start_h := 0.0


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
	_check("M1_00 entered fresh", await _arrive("M1_00"))
	var ps: Transform3D = host.loader.player_start
	start_pos = WorldLoader.to_original(ps.origin)
	start_h = -rad_to_deg(ps.basis.get_euler().y)
	_check("fresh M1_00: the player at the level start (%s)" % _pose(), _at(start_pos, start_h))
	for step in [_bar_with_save, _tekno, _audience, _palace_door, _church, _desert_robots]:
		if failures > 0:
			print("  FAIL stopped before %s" % step.get_method())
			break
		await step.call()
	_finish()


## The bar: the door (CLIPRIS obj#235, T75: EXTERN 4 6 0) -> M6_00; a save in the bar, loaded back; label 87
## (EXTERN 5 1 0) -> M1_00 restored: the player where they left, with their heading (re-entry code 100).
func _bar_with_save() -> void:
	await _place(-120.0, 1180.0, 30.0)
	var left := _orig()
	var lh := _heading()
	await _rt().vm.action(-235, 99)
	_check("bar door T75 -> M6_00, M1_00 cached", await _arrive("M6_00") and st.has_cache("M1_00"))
	# a save in the bar and its load (the file's JSON round trip): the M1_00 cache travels with it
	var d = JSON.parse_string(JSON.stringify(AgeSave.capture(host)))
	st.cache.clear()
	var lv := AgeSave.prepare(d)
	AgeMain.enter_level(lv)
	var back_in := await _arrive("M6_00", 20.0, true)
	if back_in:
		AgeSave.apply(host, d)
	_check("save in the bar, loaded: back in M6_00 with the M1_00 cache", back_in and st.has_cache("M1_00"))
	await _rt().vm.label(87)
	var back := await _arrive("M1_00")
	_check("bar label 87 (EXTERN 5 1 0) -> M1_00 restored: the player where they left (%s, left %s / %d)" % [_pose(), left, lh],
		back and _at(left, lh) and not _at(start_pos, start_h, 50.0) and not st.has_cache("M1_00"))
	_check("re-entry code 100 kept, the cache consumed", st.reentry_code == 100 and not st.has_cache("M1_00"))
	await _wait(1.0)
	_check("still there a second later (the host keeps the id-1 object on the player): %s" % _pose(), _at(left, lh))


## The Tekno factory door (obj#230, T109 action 20: EXTERN 4 6 1) -> M6_01; label 120 (EXTERN 5 1 0) -> M1_00
## restored at the door.
func _tekno() -> void:
	await _place(3356.0, 3990.0, 0.0)
	var left := _orig()
	var lh := _heading()
	await _rt().vm.action(-230, 20)
	_check("Tekno door T109 -> M6_01, M1_00 cached", await _arrive("M6_01") and st.has_cache("M1_00"))
	await _rt().vm.label(120)
	var back := await _arrive("M1_00")
	_check("M6_01 label 120 -> M1_00 restored at the Tekno door (%s, left %s / %d)" % [_pose(), left, lh], back and _at(left, lh))


## The audience (label 13: gvar40 = 1, EXTERN 4 6 2) -> M6_02; EXTERN 5 1 0 -> M1_00 restored, then label 40
## (89, gvar40 1) MOVEs the player to (0, -15, 0) (the restored pose is overridden by the script, as the original).
func _audience() -> void:
	await _place(-2000.0, 2000.0, 90.0)
	await _rt().vm.label(13)
	_check("label 13 -> M6_02, M1_00 cached, gvar40 = 1", await _arrive("M6_02") and st.has_cache("M1_00") and st.get_var(40) == 1)
	_rt().request_level("M1_00", false)
	var back := await _arrive("M1_00")
	var o := _orig()
	_check("M6_02 -> M1_00 restored, label 40: the player at (0, 0) (%s), gvar40 = 0" % _pose(),
		back and Vector2(o.x, o.z).length() < 5.0 and st.get_var(40) == 0)


## The palace's own door (obj#232, T112: EXTERN 5 6 2): not cached, so the way back is a fresh M1_00 (the start).
func _palace_door() -> void:
	await _place(4000.0, -3100.0, 0.0)
	await _rt().vm.action(-232, 99)
	_check("palace door T112 (EXTERN 5) -> M6_02, M1_00 not cached", await _arrive("M6_02") and not st.has_cache("M1_00"))
	_rt().request_level("M1_00", false)
	var back := await _arrive("M1_00")
	_check("M6_02 -> M1_00 fresh: the level start (%s)" % _pose(), back and _at(start_pos, start_h))


## The church door (obj#231, T110 action 19: gvar41 = 1, EXTERN 5 6 4) -> M6_04; label 0 with gvar23 2
## (EXTERN 5 1 0) -> a fresh M1_00. M1_00's 99 code has no END: it runs on into the 89 code (0076..0137), so
## a fresh entry too calls label 41 (gvar41 1): MOVE obj#1 (-3590, -15, -2960), outside the church, the start's
## heading kept, district 105, gvar41 = 0.
func _church() -> void:
	await _place(-3760.0, -3050.0, 0.0)
	await _rt().vm.action(-231, 19)
	_check("church door T110 (EXTERN 5) -> M6_04, M1_00 not cached", await _arrive("M6_04") and not st.has_cache("M1_00"))
	st.set_var(23, 2)
	await _rt().vm.label(0)
	var back := await _arrive("M1_00")
	_check("M6_04 label 0 (gvar23 2) -> M1_00 fresh, label 41: outside the church (%s), gvar41 = 0, re-entry 105" % _pose(),
		back and _at(Vector3(-3590, 0, -2960), start_h) and st.get_var(41) == 0 and st.reentry_code == 105)


## 3D -> 3D (all EXTERN 5, never cached): the ship's drop at the desert, the robot complex door and back to the
## ship's route: each level entered fresh at its own start (M4_00 99: label 15 only with gvar25 2).
func _desert_robots() -> void:
	_rt().request_level("M4_00", false)
	_check("-> M4_00 fresh", await _arrive("M4_00") and not st.has_cache("M4_00"))
	_check("M4_00 fresh (gvar25 %d): the level start (%s)" % [st.get_var(25), _pose()], _at_start())
	await _place(-300.0, -300.0, 45.0)
	_rt().request_level("M4_01", false)
	var ok := await _arrive("M4_01")
	_check("M4_00 -> M4_01 fresh: its start (%s)" % _pose(), ok and _at_start())
	_rt().request_level("M4_00", false)
	ok = await _arrive("M4_00")
	_check("M4_01 -> M4_00 fresh again (EXTERN 5: not where the player left): its start (%s)" % _pose(), ok and _at_start())


# ------------------------------------------------------------------ helpers

func _god() -> void:
	var s = AgeScriptStats.of(st)
	if "illimited_life" in s:
		s.illimited_life = true


func _rt() -> AgeLevelRuntime:
	if host is AgeMain:
		return host.scripts.runtime if host.scripts else null
	if host is AgeRoomHost:
		return host.runtime
	return null


func _arrive(level: String, limit := 20.0, fresh_scene := false) -> bool:
	var old = host
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(limit * 1000.0):
		await get_tree().process_frame
		var cs := get_tree().current_scene
		if cs == null or not ("level" in cs) or String(cs.level) != level:
			continue
		if fresh_scene and cs == old:
			continue
		host = cs
		var rt := _rt()
		if rt == null or rt.vm == null:
			continue
		for i in 6:
			await get_tree().process_frame
		print("-- %s (%.1f s) restored %s, re-entry %d" % [level, (Time.get_ticks_msec() - t0) / 1000.0, rt._restored, st.reentry_code])
		return true
	print("-- %s NOT reached (current %s)" % [level, get_tree().current_scene])
	return false


func _orig() -> Vector3:
	return WorldLoader.to_original(host.player.global_position)


## The original heading (0 = +z, 90 = +x), as the walkthrough's _place.
func _heading() -> float:
	return fposmod(-rad_to_deg(host.player.rotation.y), 360.0)


func _pose() -> String:
	var o := _orig()
	return "(%d, %d) h %d" % [o.x, o.z, _heading()]


func _at(p: Vector3, h: float, tol := 2.0) -> bool:
	var o := _orig()
	var dh := absf(fposmod(_heading() - h + 180.0, 360.0) - 180.0)
	return Vector2(o.x - p.x, o.z - p.z).length() <= tol and dh <= 1.0


func _at_start() -> bool:
	var ps: Transform3D = host.loader.player_start
	return _at(WorldLoader.to_original(ps.origin), -rad_to_deg(ps.basis.get_euler().y))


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


func _finish() -> void:
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran" % [checks, MIN_CHECKS])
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
