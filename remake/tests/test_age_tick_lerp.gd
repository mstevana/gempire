extends Node
## AGE drawing between ticks (AgeTickLerp, README "AGE drawing between ticks"), on M1_00 with the scripts on:
##   * the bridge lifts (#91 / #92, zone 119) rising with the player: between two ticks the drawn lift, its art's
##     platform rise and the riding player lie strictly between the two tick poses, the game state stays on the
##     tick values; at the end of the ride the player stands at its object's tick pose;
##   * a small move is drawn halfway at alpha 0.5; a jump (> JUMP_UNITS), an appearance and a large turn are drawn
##     at once (no smear); a move outside the ticks drops the object (its own code draws it);
##   * the classic look (F2) draws the tick poses (the original's one picture per tick);
##   * the gameplay's Beings / creatures turn between ticks too (AgeGameplay._interpolate);
##   * cost: record (per tick) and apply (per frame) over real-time play, printed;
##   * the arrival flight (M3_00's band in AgeRoomHost, 2026-10-11): its camera and ships drawn between ticks in the
##     remake looks (they moved 14 times a second), tick poses in F2; the intro's threaded preload taken back;
##     the host prebuilt during the intro's still pictures (AgeRoomHost.prebuild_tick) and adopted at the cut.
## Run: godot --headless --path . res://tests/test_age_tick_lerp.tscn -- --game=age   (run_tests.sh adds --game=age)

var failures := 0
var checks := 0
const MIN_CHECKS := 20


func _ready() -> void:
	await get_tree().process_frame
	if Game.id != "age":
		_check("run with -- --game=age (current game: %s)" % Game.id, false)
		_finish()
		return
	await _run()
	_finish()


func _finish() -> void:
	if checks < MIN_CHECKS:
		print("  FAIL only %d of %d checks ran (a script error aborted part of the suite?)" % [checks, MIN_CHECKS])
		failures += 1
	print("RESULT: %s" % ("PASS" if failures == 0 else "%d FAILURES" % failures))
	Music.quit(failures)


func _check(what: String, ok: bool) -> void:
	checks += 1
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1


static func _between(x: float, a: float, b: float) -> bool:
	return x > minf(a, b) + 1e-4 and x < maxf(a, b) - 1e-4


func _host(level := "M1_00") -> AgeMain:
	var st: AgeState = Game.state()
	st.new_game()
	AgeScriptStats.of(st).reset()
	var m: AgeMain = load("res://games/age/scenes/age_main.tscn").instantiate()
	m.manual = true
	m.scripts_on = true
	add_child(m)
	m.build(level)
	m.set_classic_look(false)
	return m


func _run() -> void:
	var m := _host()
	for i in 3:
		await get_tree().process_frame
	var rt: AgeLevelRuntime = m.scripts.runtime if m.scripts else null
	var tl: AgeTickLerp = m.scripts.tick_lerp if m.scripts else null
	if rt == null or tl == null:
		_check("M1_00: scripts runtime and AgeTickLerp attached", false)
		m.queue_free()
		return
	tl.manual = true
	rt.process_ticks = false
	tl.frame(0.0)
	# ---- the lifts rising with the player
	var a: WorldObj = m.loader.objects[91]
	var me := m.player_obj()
	me.pos = Vector3(3310, -15, 3116)
	m.scripts._player_to(me)
	var seen := false
	var lift_ok := true
	var ride_ok := true
	var state_ok := true
	var rise_ok := true
	var art: Node = a.root.get_child(0)
	var cams := PackedFloat32Array()
	var lifts := PackedFloat32Array()
	var ride_seen := 0
	for t in 60:
		var y0 := a.pos.y
		var p0 := me.pos.y
		await rt.step()
		tl.frame(0.0)
		if not tl.moving.has(a.index):
			continue
		seen = true
		var y1 := a.pos.y
		for al in [0.0, 0.25, 0.5, 0.75]:
			tl.frame(al)
			var dy := a.root.position.y
			if al > 0.0:
				lift_ok = lift_ok and _between(dy, -y0 / 16.0, -y1 / 16.0) \
					and absf(dy - lerpf(-y0, -y1, al) / 16.0) < 1e-3
			state_ok = state_ok and a.pos.y == y1
			if rt.riding:
				# the player's own object is hidden in the cockpit view: it must still be drawn between the ticks
				# (placed at once, the camera stepped once a tick: user report 2026-10-11 "the lift is stuttering")
				ride_seen += int(tl.moving.has(me.index))
				var eye_y := m.player.global_position.y + m.player.eye
				if al > 0.0 and tl.moving.has(me.index):   # (the test's own placement above is a jump: the first tick)
					ride_ok = ride_ok and _between(eye_y, -p0 / 16.0, -me.pos.y / 16.0)
				if ride_seen > 0:   # from the tick the carried player first moves (the attach tick moves only the lift)
					cams.append(eye_y)
					lifts.append(dy)
			if art and art.has_method("lift_rise"):
				rise_ok = rise_ok and absf(art._object_rise() - (dy + a.init_pos.y / 16.0)) < 1e-4
	_check("M1_00 lift #91 rising: drawn between its two tick heights at alpha 0.25 / 0.5 / 0.75 (linear), the state on the ticks (y %.0f)" % a.pos.y,
		seen and lift_ok and state_ok)
	_check("M1_00 lift: the riding player drawn between its tick heights (%d riding frames with the player's own object interpolated); the lift art's rise follows the drawn lift" % ride_seen,
		seen and ride_ok and rise_ok and ride_seen > 20)
	# smooth ride, 4 frames a tick (60 fps): the camera rises every frame the lift moves (no backward step, no
	# repeated height, no step over 1.5 x the median) at a constant height over the drawn lift (in sync)
	var back := 0
	var rep := 0
	var steps := []
	var off_min := INF
	var off_max := -INF
	for i in range(1, cams.size()):
		if absf(lifts[i] - lifts[i - 1]) < 1e-6:
			continue
		var d := cams[i] - cams[i - 1]
		back += int(d < -1e-6)
		rep += int(absf(d) < 1e-6)
		steps.append(absf(d))
		off_min = minf(off_min, cams[i] - lifts[i])
		off_max = maxf(off_max, cams[i] - lifts[i])
	steps.sort()
	var med: float = steps[steps.size() / 2] if not steps.is_empty() else 0.0
	var mx: float = steps[-1] if not steps.is_empty() else 0.0
	_check("M1_00 lift ride per frame: %d frames, camera step median %.4f m max %.4f m, backward %d, repeated %d, camera over the drawn lift %.4f..%.4f m (smooth, in sync)" % [steps.size(), med, mx, back, rep, off_min, off_max],
		steps.size() > 40 and back == 0 and rep == 0 and med > 0.0 and mx <= med * 1.5 + 1e-5 and off_max - off_min < 1e-3)
	tl.frame(1.0)
	_check("M1_00 lift: ride over, the player at its object's tick pose (eye %.0f units = %.3f m)" % [-me.pos.y, m.player.global_position.y + m.player.eye],
		not rt.riding and me.pos.y == -50.0 and absf(m.player.global_position.y + m.player.eye - 50.0 / 16.0) < 1e-3)
	# ---- synthetic moves on a still object
	var o: WorldObj = null
	for w in m.loader.objects:
		if w.root and not w.hidden and not w.in_store and w.id != 1 and w.index > 100 and tl.moving.is_empty():
			var has_actor := false
			for ac in rt.actors.actors:
				if ac.obj == w:
					has_actor = true
					break
			if not has_actor:
				o = w
				break
	if o == null:
		_check("M1_00: a still object for the synthetic moves", false)
		m.queue_free()
		return
	var base := o.pos
	o.pos = base + Vector3(16, 0, 0)
	o.sync()
	await rt.step()
	tl.frame(0.5)
	var mid := WorldLoader.to_godot([base.x + 8, base.y, base.z])
	_check("still object #%d moved 16 units in a tick: drawn halfway at alpha 0.5 (%.3f m off)" % [o.index, o.root.position.distance_to(mid)],
		tl.moving.has(o.index) and o.root.position.distance_to(mid) < 1e-3 and o.pos == base + Vector3(16, 0, 0))
	o.pos = base + Vector3(16 + 1000, 0, 0)
	o.sync()
	await rt.step()
	tl.frame(0.1)
	var at := WorldLoader.to_godot([o.pos.x, o.pos.y, o.pos.z])
	_check("teleport (1000 units in a tick): drawn at once at the new place, no smear", not tl.moving.has(o.index) and o.root.position.distance_to(at) < 1e-4)
	o.hidden = true
	o.sync()
	await rt.step()
	tl.frame(0.5)
	o.hidden = false
	o.pos = base
	o.sync()
	await rt.step()
	tl.frame(0.1)
	at = WorldLoader.to_godot([base.x, base.y, base.z])
	_check("appearance (hidden -> shown, moved): drawn at once", not tl.moving.has(o.index) and o.root.position.distance_to(at) < 1e-4)
	o.m = o.m * Basis(Vector3.UP, deg_to_rad(150))
	o.sync()
	await rt.step()
	tl.frame(0.5)
	var turned := AgeTickLerp.xform(o.pos, o.m)
	_check("a 150-degree turn in a tick: drawn at once", not tl.moving.has(o.index) and o.root.basis.is_equal_approx(turned.basis))
	o.m = o.m * Basis(Vector3.UP, deg_to_rad(30))
	o.sync()
	await rt.step()
	tl.frame(0.5)
	var q0 := turned.basis.get_rotation_quaternion()
	var q1 := AgeTickLerp.xform(o.pos, o.m).basis.get_rotation_quaternion()
	var qd := o.root.basis.get_rotation_quaternion()
	_check("a 30-degree turn: drawn half turned (%.1f / %.1f degrees)" % [rad_to_deg(q0.angle_to(qd)), rad_to_deg(qd.angle_to(q1))],
		absf(rad_to_deg(q0.angle_to(qd)) - 15.0) < 0.5 and absf(rad_to_deg(qd.angle_to(q1)) - 15.0) < 0.5)
	o.pos = base + Vector3(8, 0, 0)
	o.sync()
	await rt.step()
	tl.frame(0.3)
	o.pos = base + Vector3(40, 0, 0)   # moved outside the ticks (e.g. the gameplay)
	o.sync()
	tl.frame(0.6)
	at = WorldLoader.to_godot([o.pos.x, o.pos.y, o.pos.z])
	_check("moved outside the ticks: dropped, its own sync stands", not tl.moving.has(o.index) and o.root.position.distance_to(at) < 1e-4)
	# ---- classic look: tick poses
	o.pos = base + Vector3(16, 0, 0)
	o.sync()
	await rt.step()
	tl.frame(0.5)
	var was_moving := tl.moving.has(o.index)
	m.set_classic_look(true)
	tl.frame(0.5)
	at = WorldLoader.to_godot([o.pos.x, o.pos.y, o.pos.z])
	o.pos = base
	o.sync()
	await rt.step()
	tl.frame(0.5)
	var at2 := WorldLoader.to_godot([base.x, base.y, base.z])
	_check("classic look (F2): no interpolation, the tick poses (the original draws one picture per tick)",
		was_moving and not tl.active() and tl.moving.is_empty() and o.root.position.distance_to(at2) < 1e-4)
	m.set_classic_look(false)
	o.pos = base
	o.sync()
	# ---- a morph step is drawn between ticks (the art's morph rig; the plain mesh keeps the tick frames)
	o.morph_src = o.model
	o.morph_dst = o.model
	o.set_morph_frame(0)
	await rt.step()
	tl.frame(0.0)
	o.set_morph_frame(8)
	await rt.step()
	tl.frame(0.5)
	var e: Array = tl.moving.get(o.index, [])
	_check("a morph step (frame 0 -> 8): drawn between ticks (t %s)" % [str(e.slice(2)) if e.size() == 4 else "-"],
		e.size() == 4 and is_equal_approx(float(e[2]), 0.0) and is_equal_approx(float(e[3]), 0.25))
	o.set_morph_frame(31)
	await rt.step()
	tl.frame(0.5)
	_check("a morph frame set (8 -> 31): drawn at once", not tl.moving.has(o.index))
	o.morph_src = null
	o.morph_dst = null
	await rt.step()
	tl.frame(0.0)
	# ---- the gameplay's creatures turn between ticks
	var g: AgeGameplay = m.gameplay
	var c: WorldObj = o
	g._interp[c.index] = [c.pos, c.pos, c.m, c.m * Basis(Vector3.UP, deg_to_rad(12))]
	g._acc = AgeGameplay.TICK * 0.5
	g._interpolate()
	var qa := AgeTickLerp.xform(c.pos, c.m).basis.get_rotation_quaternion()
	var qg := c.root.basis.get_rotation_quaternion()
	_check("gameplay Beings / creatures: a 12-degree turn drawn halfway (%.1f degrees)" % rad_to_deg(qa.angle_to(qg)), absf(rad_to_deg(qa.angle_to(qg)) - 6.0) < 0.3)
	g._interp.erase(c.index)
	c.sync()
	m.queue_free()
	await get_tree().process_frame
	# ---- cost in real-time play (the scripts tick themselves), every 3D level from its start
	var cost_ok := true
	var total_ticks := 0
	for lv in ["M1_00", "M1_01", "M2_00", "M4_00", "M4_01"]:
		var h := _host(lv)
		for i in 3:
			await get_tree().process_frame
		var r: AgeLevelRuntime = h.scripts.runtime
		var tk: AgeTickLerp = h.scripts.tick_lerp
		var rec_sum := 0
		var rec_n := 0
		var rec_max := 0
		var app_sum := 0
		var app_n := 0
		var app_max := 0
		var last := r.ticks
		var most := 0
		var t_end := Time.get_ticks_msec() + 3000
		while Time.get_ticks_msec() < t_end:
			await get_tree().process_frame
			if r.ticks != last:
				last = r.ticks
				rec_sum += tk.record_us
				rec_n += 1
				rec_max = maxi(rec_max, tk.record_us)
			app_sum += tk.apply_us
			app_n += 1
			app_max = maxi(app_max, tk.apply_us)
			most = maxi(most, tk.moving.size())
		print("  cost %s: %d objects; record per tick avg %d us (max %d, %d ticks); apply per frame avg %d us (max %d, %d frames); up to %d objects drawn between ticks; largest tick move drawn %.1f units"
			% [lv, h.loader.objects.size(), rec_sum / maxi(rec_n, 1), rec_max, rec_n, app_sum / maxi(app_n, 1), app_max, app_n, most, tk.max_step])
		cost_ok = cost_ok and rec_sum / maxi(rec_n, 1) < 2000 and app_sum / maxi(app_n, 1) < 2000
		total_ticks += rec_n
		h.queue_free()
		await get_tree().process_frame
	_check("cost measured over %d ticks on 5 levels (record and apply avg < 2 ms)" % total_ticks, total_ticks > 50 and cost_ok)
	await _band()


## The arrival flight: AgeRoomHost's band camera between its tick poses (remake), on them (F2).
func _band() -> void:
	var st: AgeState = Game.state()
	st.new_game()
	AgeScriptStats.of(st).reset()
	AgeRoomHost.preload_level("M3_00")
	var queued := AgeRoomHost._preload_paths.size()
	AgeMain.pending_level = "M3_00"
	var h: AgeRoomHost = load("res://games/age/scenes/age_room_host.tscn").instantiate()
	add_child(h)
	for i in 3:
		await get_tree().process_frame
	h.set_classic_look(false)
	var taken := AgeRoomHost._preload_paths.is_empty()
	_check("M3_00: the intro's preload (%d scenes) taken back by the build (%s), AgeTickLerp on the band (%s)"
			% [queued, taken, h.tick_lerp != null], queued >= 5 and taken and h.tick_lerp != null
			and h.tick_lerp.world == h.band_world)
	var rt := h.runtime
	# remake look: between two ticks the camera moves along the segment previous tick -> last tick
	var between := 0
	var off_path := 0
	var frames := 0
	var t_end := Time.get_ticks_msec() + 2500
	var last_tick := rt.ticks
	var last_x := h.band_camera.transform
	while Time.get_ticks_msec() < t_end:
		await get_tree().process_frame
		frames += 1
		var x := h.band_camera.transform
		var want: Transform3D = h._cam_prev.interpolate_with(h._cam_cur, h.tick_lerp.alpha())
		if not x.origin.is_equal_approx(want.origin):
			off_path += 1
		if rt.ticks == last_tick and not x.origin.is_equal_approx(last_x.origin):
			between += 1
		last_tick = rt.ticks
		last_x = x
	_check("remake look: the flight's camera moves between ticks (%d of %d frames without a new tick moved it), always on its lerp (%d off)"
			% [between, frames, off_path], between > 10 and off_path == 0)
	# F2: the tick poses
	h.set_classic_look(true)
	var not_tick := 0
	frames = 0
	t_end = Time.get_ticks_msec() + 1000
	while Time.get_ticks_msec() < t_end:
		await get_tree().process_frame
		frames += 1
		var c := rt.camera_obj()
		if c and not h.band_camera.transform.is_equal_approx(AgeTickLerp.xform(c.pos, c.m)):
			not_tick += 1
	_check("F2: the camera on its tick pose in every frame (%d of %d off)" % [not_tick, frames], not_tick == 0 and frames > 10)
	h.queue_free()
	await get_tree().process_frame
	await _prebuild()


## The flight's host built ahead step by step (as the intro's menu does), then adopted as the current scene.
func _prebuild() -> void:
	var st: AgeState = Game.state()
	st.new_game()
	AgeScriptStats.of(st).reset()
	AgeRoomHost.preload_level("M3_00")
	var steps := []
	var worst := 0.0
	for i in 60:
		var t0 := Time.get_ticks_usec()
		AgeRoomHost.prebuild_tick(self, "M3_00", true)
		worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
		steps.append(AgeRoomHost.prebuild_progress())
		await get_tree().process_frame
		if AgeRoomHost.prebuild_progress() >= 5:
			break
	var pre := AgeRoomHost.prebuilt
	_check("prebuild: one step a frame (%s), done with the room, band world and environment, hidden and inert (worst step %.0f ms)"
			% [steps, worst], pre != null and AgeRoomHost.prebuild_progress() == 5 and pre.room != null
			and pre.band_world != null and pre.band_env_art != null and pre.runtime == null and not pre.visible
			and pre.process_mode == Node.PROCESS_MODE_DISABLED)
	# the cut: AgeMain.enter_level takes it; adopt() makes it the current scene (a stand-in scene here)
	var stand_in := Node.new()
	get_tree().root.add_child(stand_in)
	var old_scene := get_tree().current_scene
	get_tree().current_scene = stand_in
	AgeMain.pending_level = "M3_00"
	var h := AgeRoomHost.take_prebuilt("M3_00")
	var world_before := h.band_world if h else null
	var t0 := Time.get_ticks_usec()
	if h:
		h.adopt()
	var cut_ms := (Time.get_ticks_usec() - t0) / 1000.0
	for i in 5:
		await get_tree().process_frame
	_check("adopted at the cut in %.1f ms: current scene %s, the prebuilt band kept (%s), runtime started (ticks %d), visible, nothing left to take (%s)"
			% [cut_ms, get_tree().current_scene.name if get_tree().current_scene else "-", h != null and h.band_world == world_before,
			h.runtime.ticks if h and h.runtime else -1, AgeRoomHost.prebuilt == null],
		h != null and get_tree().current_scene == h and h.band_world == world_before and h.runtime != null
		and h.tick_lerp != null and h.visible and not is_instance_valid(stand_in) and AgeRoomHost.prebuilt == null)
	get_tree().current_scene = old_scene
	if h:
		h.queue_free()
	await get_tree().process_frame
