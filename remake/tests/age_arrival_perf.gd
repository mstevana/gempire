extends Node
## Measurement tool (not a test suite): the real path of a new AGE game into the arrival flight: AgeMain -> the
## intro (AgeIntro, left after --intro-s seconds as a key press would) -> AgeMain.enter_level(M3_00) -> AgeRoomHost
## and its 3D band, then the flight. A monitor node outside the current scene measures every frame, so the
## scene changes are measured as the player sees them:
##   ./godot_bg.sh --path . --quit-after 400000 res://tests/age_arrival_perf.tscn -- --game=age --sandbox
##       [--hud=modern|classic|remade] [--city=0|1] [--intro-s=4] [--menu-s=3] [--seconds=56] [--win=2560x1377] [--vsync]
##       [--no-prebuild] [--tree] [--shot=path.png (2 s into the flight)]
## The intro is left as a player does: Esc after --intro-s, the menu for --menu-s, then "Start of game".
## Prints the transition (from leaving the intro to the band's first drawn frame: wall time, frames, the worst
## frame) and the flight's frame times (average, 1% low, worst), the camera's updates per second and the slow
## frames with their pipeline compilations.

var intro_s := 4.0
var seconds := 56.0
var _monitor := false


func _ready() -> void:
	if has_meta("monitor"):
		_monitor = true
		_run.call_deferred()
		return
	var city := -1
	var vsync := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--city="):
			city = int(a.substr(7))
		elif a == "--vsync":
			vsync = true
		elif a.begins_with("--win="):
			var wh := a.substr(6).split("x")
			DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
	Display.fixed = true
	if city >= 0:
		Display.rust_glow_city = city == 1
	if not vsync:
		Engine.max_fps = 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var m := Node.new()
	m.set_script(get_script())
	m.set_meta("monitor", true)
	m.name = "ArrivalPerfMonitor"
	m.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child.call_deferred(m)
	get_tree().change_scene_to_file.call_deferred(Game.def.main_scene)


func _compiles() -> int:
	var n := 0
	for k in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]:
		n += RenderingServer.get_rendering_info(k)
	return n


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--intro-s="):
			intro_s = float(a.substr(10))
		elif a.begins_with("--seconds="):
			seconds = float(a.substr(10))
	var tree := get_tree()
	# 1. the intro
	var t_wait := Time.get_ticks_usec()
	while not (tree.current_scene is AgeIntro):
		await tree.process_frame
		if (Time.get_ticks_usec() - t_wait) / 1e6 > 30.0:
			print("ARRIVAL_PERF no intro")
			tree.quit()
			return
	var intro: AgeIntro = tree.current_scene
	var t_intro := Time.get_ticks_usec()
	var intro_frames: Array = []
	var last := t_intro
	while (Time.get_ticks_usec() - t_intro) / 1e6 < intro_s:
		await tree.process_frame
		var now := Time.get_ticks_usec()
		intro_frames.append((now - last) / 1000.0)
		last = now
	if "--exp-preload" in OS.get_cmdline_user_args():
		var keep := []
		var tp := Time.get_ticks_usec()
		keep.append(load(String(Game.def.systems.get("rooms"))))
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(AgeMain.world_path("M3_00")))
		for o in d.objects:
			var pth := Game.def.art_scene(String(o.model))
			if ResourceLoader.exists(pth):
				keep.append(load(pth))
		set_meta("keep", keep)
		print("ARRIVAL_PERF experiment: preloaded %d resources in %.0f ms" % [keep.size(), (Time.get_ticks_usec() - tp) / 1000.0])
	# 2. leave it (as a key press at the end does) and measure until the band draws
	# the player's way out: Esc (the menu), a look at it for --menu-s seconds, then "Start of game"
	var menu_s := 3.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--menu-s="):
			menu_s = float(a.substr(9))
	intro.set_stage("menu")
	var t_menu := Time.get_ticks_usec()
	var menu_worst := 0.0
	last = t_menu
	while (Time.get_ticks_usec() - t_menu) / 1e6 < menu_s:
		await tree.process_frame
		var now := Time.get_ticks_usec()
		menu_worst = maxf(menu_worst, (now - last) / 1000.0)
		last = now
	print("ARRIVAL_PERF menu %.1f s, worst frame there %.0f ms, prebuild step %d %s" % [menu_s, menu_worst,
		AgeRoomHost.prebuild_progress(), str(AgeRoomHost.prebuilt.build_times) if AgeRoomHost.prebuilt else "-"])
	var c0 := _compiles()
	var t_leave := Time.get_ticks_usec()
	intro.choose(1)
	var trans: Array = []
	last = t_leave
	var host: Node = null
	while true:
		await tree.process_frame
		var now := Time.get_ticks_usec()
		trans.append((now - last) / 1000.0)
		last = now
		var cs := tree.current_scene
		if cs and cs.get("band") != null and cs.get("runtime") != null:
			var bvp: SubViewport = (cs.get("band") as SubViewportContainer).get_child(0)
			if bvp.size.x > 8:
				host = cs
				break
		if (now - t_leave) / 1e6 > 30.0:
			break
	# a few frames more: the band's first drawn frames belong to the transition
	for i in 3:
		await tree.process_frame
		var now := Time.get_ticks_usec()
		trans.append((now - last) / 1000.0)
		last = now
	var tw := 0.0
	var tsum := 0.0
	for d in trans:
		tw = maxf(tw, d)
		tsum += d
	print("ARRIVAL_PERF intro %d frames avg %.2f ms; transition intro -> band %.0f ms in %d frames, worst frame %.0f ms (%s), compiles %d"
		% [intro_frames.size(), _sum(intro_frames) / maxf(1, intro_frames.size()), tsum, trans.size(), tw,
		" ".join(trans.map(func(d): return "%.0f" % d)), _compiles() - c0])
	if host:
		var ea = host.get("band_env_art")
		print("ARRIVAL_PERF build steps %s, env art %.0f ms" % [str(host.get("build_times")), float(ea.get("build_ms")) if ea else 0.0])
	if host == null:
		print("ARRIVAL_PERF no band")
		tree.quit()
		return
	# 3. the flight
	var rt = host.get("runtime")
	var cam: Camera3D = host.get("band_camera")
	var dts: Array = []
	var slow: Array = []
	var cam_moves := 0
	var last_cam := Transform3D()
	var t0 := Time.get_ticks_usec()
	last = t0
	var lc := _compiles()
	while (Time.get_ticks_usec() - t0) / 1e6 < seconds:
		await tree.process_frame
		var now := Time.get_ticks_usec()
		var d := (now - last) / 1000.0
		last = now
		var cc := _compiles()
		dts.append(d)
		slow.append([d, (now - t0) / 1e6, cc - lc])
		lc = cc
		if is_instance_valid(cam):
			if not cam.global_transform.is_equal_approx(last_cam):
				cam_moves += 1
			last_cam = cam.global_transform
		for sa in OS.get_cmdline_user_args():
			if sa.begins_with("--shot=") and dts.size() > 1 and float(slow[-2][1]) < 2.0 and (now - t0) / 1e6 >= 2.0:
				await RenderingServer.frame_post_draw
				tree.root.get_texture().get_image().save_png(sa.substr(7))
		if not is_instance_valid(host) or host.get("_leaving") or (rt and not (rt.get("pending_level") as Dictionary).is_empty()):
			break
	var sorted := dts.duplicate()
	sorted.sort()
	var n := sorted.size()
	var k := maxi(1, n / 100)
	var ws := 0.0
	for i in k:
		ws += float(sorted[n - 1 - i])
	var total := _sum(dts)
	var comp := 0
	for s in slow:
		comp += int(s[2])
	print("ARRIVAL_PERF flight %d frames %.1f s: avg %.2f ms (%.0f fps), median %.2f ms, 1%% low %.1f fps (%.1f ms), worst %.1f ms, frames > 33 ms %d, compiles %d, camera updates %.1f / s"
		% [n, total / 1000.0, total / n, 1000.0 * n / total, float(sorted[n / 2]), 1000.0 / (ws / k), ws / k,
		float(sorted[n - 1]), dts.filter(func(x): return x > 33.3).size(), comp, cam_moves / maxf(total / 1000.0, 0.001)])
	var kids := []
	for ch in tree.root.get_children():
		kids.append("%s(%s %s)" % [ch.name, ch.get_class(), ch.get_script().resource_path.get_file() if ch.get_script() else ""])
	print("ARRIVAL_PERF root children %s, nodes %d, main draw calls %d" % [kids, Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	if "--tree" in OS.get_cmdline_user_args() and is_instance_valid(host):
		_dump(host, 0)
	slow.sort_custom(func(a, b): return a[0] > b[0])
	for j in mini(6, slow.size()):
		print("ARRIVAL_PERF   slow t=%.2fs %.1f ms compiles %d" % [slow[j][1], slow[j][0], slow[j][2]])
	tree.quit()


static func _sum(a: Array) -> float:
	var s := 0.0
	for x in a:
		s += float(x)
	return s


func _count(n: Node) -> int:
	var c := 1
	for ch in n.get_children():
		c += _count(ch)
	return c


func _dump(n: Node, depth: int) -> void:
	if depth > 5:
		return
	print("ARRIVAL_TREE %s%s (%s) %d" % ["  ".repeat(depth), n.name, n.get_class(), _count(n)])
	for ch in n.get_children():
		if _count(ch) > 3:
			_dump(ch, depth + 1)
