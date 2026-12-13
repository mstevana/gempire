extends Node
## Tool / windowed check (not in run_tests): a real-time ride on the M1_00 bridge lifts (#91 south / #92 north,
## zones 119 / 120) in the remake look, sampled every drawn frame after everything moved (priority 1000):
## the drawn camera, the lift's drawn root and its art's platform rise, the tick and alpha. Drives onto the south
## lift holding forward (as a player does), rides up, drives over the deck to the north lift, rides down.
## Prints per-frame step stats per phase (up / down): frames, backward steps, repeated (0) steps while moving,
## the largest step against the median, the camera vs platform offset spread (sync), and fails like a test.
## Run (windowed: real frames): ./godot_bg.sh --path . res://tests/age_lift_ride_probe.tscn --quit-after 60000 --
##   --game=age --sandbox [--city=0|1] [--csv=path]

var host: AgeMain
var rows: Array = []   # [t_ms, tick, alpha, riding, cam y, cam z, lift a y, lift b y, rise a, rise b, cam x]
var _on := false
var failures := 0


func _ready() -> void:
	process_priority = 1000
	var city := true
	var csv := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--city="):
			city = a.substr(7) != "0"
		elif a.begins_with("--csv="):
			csv = a.substr(6)
	Display.set_rust_glow_city(city)
	var st: AgeState = Game.state()
	st.new_game()
	AgeScriptStats.of(st).reset()
	host = load("res://games/age/scenes/age_main.tscn").instantiate()
	host.manual = true
	host.scripts_on = true
	add_child(host)
	host.build("M1_00")
	host.set_classic_look(false)
	for i in 30:
		await get_tree().process_frame
	var rt: AgeLevelRuntime = host.scripts.runtime
	var a: WorldObj = host.loader.objects[91]
	var b: WorldObj = host.loader.objects[92]
	# south of the south lift, heading +z (original), on the deck's road
	var y := host.player.global_position.y
	var g := WorldLoader.to_godot([3310.0, 0.0, 3050.0])
	host.player.global_position = Vector3(g.x, y, g.z)
	host.player.rotation = Vector3(0, 0, 0)
	await get_tree().physics_frame
	_on = true
	Input.action_press("move_forward")
	var t0 := Time.get_ticks_msec()
	# up: until both lifts are at 35 and the ride is over (or 20 s)
	while Time.get_ticks_msec() - t0 < 20000 and not (a.pos.y == -35.0 and b.pos.y == -35.0 and not rt.riding and rows.size() > 10):
		await get_tree().process_frame
	var up_end := rows.size()
	# over the deck and down: until both are at 0 and the ride is over
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 25000 and not (a.pos.y == 0.0 and b.pos.y == 0.0 and not rt.riding):
		await get_tree().process_frame
	for i in 20:
		await get_tree().process_frame
	Input.action_release("move_forward")
	_on = false
	print("PROBE frames %d (up %d), fps ~%.0f, lerp active %s" % [rows.size(), up_end, Engine.get_frames_per_second(), host.scripts.tick_lerp.active()])
	_stats("up", 0, up_end, 6)
	_stats("down", up_end, rows.size(), 7)
	if csv != "":
		var fa := FileAccess.open(csv, FileAccess.WRITE)
		fa.store_line("t_ms,tick,alpha,riding,cam_y,cam_z,lift_a_y,lift_b_y,rise_a,rise_b,cam_x")
		for r in rows:
			fa.store_line(",".join(PackedStringArray(r.map(func(v): return str(v)))))
		fa.close()
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	get_tree().quit(failures)


func _process(_d: float) -> void:
	if not _on or host == null:
		return
	var cam := get_viewport().get_camera_3d()
	var a: WorldObj = host.loader.objects[91]
	var b: WorldObj = host.loader.objects[92]
	var ra := 0.0
	var rb := 0.0
	for c in a.root.get_children():
		if c.has_method("lift_rise"):
			ra = c.lift_rise()
	for c in b.root.get_children():
		if c.has_method("lift_rise"):
			rb = c.lift_rise()
	var rt: AgeLevelRuntime = host.scripts.runtime
	if rt.riding and rows.size() % 40 == 0 and "--debug" in OS.get_cmdline_user_args():
		var me := host.player_obj()
		var gp = host.get("gameplay")
		print("DBG me #%d id %d root %s moving %s gp_interp %s excluded %s pos %s hidden %s" % [me.index, me.id, me.root, host.scripts.tick_lerp.moving.has(me.index), gp._interp.has(me.index) if gp else null, host.scripts.tick_lerp._excluded(me), me.pos, me.hidden])
	rows.append([Time.get_ticks_usec() / 1000.0, rt.ticks, host.scripts.tick_lerp.alpha(), int(rt.riding),
		cam.global_position.y, cam.global_position.z, a.root.position.y, b.root.position.y, ra, rb, cam.global_position.x])


## Per-frame steps of the camera height while a lift moves (rows i0..i1, lift column `col`).
func _stats(name: String, i0: int, i1: int, col: int) -> void:
	var steps := []
	var dir := 0.0
	var back := 0
	var zero := 0
	var sync_min := INF
	var sync_max := -INF
	var moving := 0
	for i in range(i0 + 1, i1):
		var lp: float = rows[i - 1][col]
		var lc: float = rows[i][col]
		var riding: bool = rows[i][3] == 1 and rows[i - 1][3] == 1
		if absf(lc - lp) < 1e-6 or not riding:
			continue   # the lift stands (waiting at the top / bottom while still carrying) or no ride
		moving += 1
		var d: float = rows[i][4] - rows[i - 1][4]
		steps.append(absf(d))
		if dir == 0.0 and absf(d) > 1e-6:
			dir = signf(d)
		if dir != 0.0 and d * dir < -1e-6:
			back += 1
		if absf(d) < 1e-6:
			zero += 1
		var off: float = rows[i][4] - lc
		sync_min = minf(sync_min, off)
		sync_max = maxf(sync_max, off)
	if steps.is_empty():
		print("PROBE %s: no riding frames" % name)
		failures += 1
		return
	var sorted := steps.duplicate()
	sorted.sort()
	var med: float = sorted[sorted.size() / 2]
	var mx: float = sorted[-1]
	# the whole phase (incl. the ride's start and end, driving on and off): no camera height jump
	var jump := 0.0
	for i in range(i0 + 1, i1):
		jump = maxf(jump, absf(float(rows[i][4]) - float(rows[i - 1][4])))
	var ok := back == 0 and zero <= 1 and mx <= med * 3.0 + 1e-4 and (sync_max - sync_min) < 0.01 and jump <= med * 3.0 + 1e-4
	print("PROBE %s: largest camera height step over the phase (start / end of the ride included) %.4f m" % [name, jump])
	print("PROBE %s: riding frames %d, steps median %.4f m max %.4f m (x%.1f), backward %d, repeated %d, camera-platform offset %.4f..%.4f m -> %s"
		% [name, moving, med, mx, mx / maxf(med, 1e-6), back, zero, sync_min, sync_max, "ok" if ok else "STUTTER"])
	if not ok:
		failures += 1
