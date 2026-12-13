extends Node
## Measurement tool (not a test suite): frame times over the AGE arrival flight (M3_00's 3D band in the real
## AgeRoomHost, the flight that follows the intro). One run per process (compiled pipelines stay in the process):
##   ./godot_bg.sh --path . --resolution 2560x1440 --quit-after 200000 res://tests/age_band_perf.tscn -- --game=age
##       --sandbox [--hud=modern|classic|remade] [--city=0|1] [--seconds=56] [--vsync] [--no-warmup] [--csv=path]
## Vsync off and no FPS cap unless --vsync (the frame cost, not the refresh rate). Prints the build time, then for
## the flight: frames, average ms / fps, 1% low (average of the slowest 1 % of frames, as fps), worst frame,
## median, the slowest frames with their time, the pipeline compilations in them and the band's draw calls, the
## main / band viewports' measured CPU / GPU render times, the script process time, and 5 s buckets.

var seconds := 56.0
var csv := ""
var host: Node
var _vp_band: RID
var _vp_main: RID


func _ready() -> void:
	var city := -1
	var vsync := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seconds="):
			seconds = float(a.substr(10))
		elif a.begins_with("--city="):
			city = int(a.substr(7))
		elif a == "--vsync":
			vsync = true
		elif a.begins_with("--csv="):
			csv = a.substr(6)
		elif a.begins_with("--win="):
			var wh := a.substr(6).split("x")
			DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
	Display.fixed = true
	if city >= 0:
		Display.rust_glow_city = city == 1
	if not vsync:
		Engine.max_fps = 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await get_tree().process_frame
	await get_tree().process_frame
	var c0 := _compiles()
	var t0 := Time.get_ticks_usec()
	var ps: PackedScene = load("res://games/age/scenes/age_room_host.tscn")
	var t1 := Time.get_ticks_usec()
	host = ps.instantiate()
	var t2 := Time.get_ticks_usec()
	add_child(host)
	var build_ms := (Time.get_ticks_usec() - t0) / 1000.0
	print("BAND_PERF load %.0f ms, instantiate %.0f ms, add_child %.0f ms" % [(t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (Time.get_ticks_usec() - t2) / 1000.0])
	_vp_main = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp_main, true)
	var band: SubViewportContainer = host.get("band")
	var bvp: SubViewport = band.get_child(0) if band else null
	if bvp:
		_vp_band = bvp.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(_vp_band, true)
	print("BAND_PERF build steps %s" % str(host.get("build_times")))
	var env_art = host.get("band_env_art")
	var city_node = env_art.get("city") if env_art else null
	print("BAND_PERF build %.0f ms (env art %.0f ms, city %s %.0f ms), window %s, band vp %s, compiles at build %d, city %s"
		% [build_ms, float(env_art.get("build_ms")) if env_art else 0.0, "hit" if city_node and city_node.get("cache_hit") else "-",
		float(city_node.get("build_ms")) if city_node else 0.0, str(DisplayServer.window_get_size()),
		str(bvp.size) if bvp else "-", _compiles() - c0, str(Display.rust_glow_city)])
	var frames: Array = []   # [t_s, dt_ms, compiles, draw_calls_band, prims_band, proc_ms, main_cpu, main_gpu, band_cpu, band_gpu, ticks]
	var start := Time.get_ticks_usec()
	var last := start
	var lc := _compiles()
	var rt = host.get("runtime")
	var cam: Camera3D = host.get("band_camera")
	var last_cam := Transform3D()
	var cam_moves := 0
	var cam_jerk := 0.0   # the largest camera move in one frame over the median (m)
	var cam_steps: Array = []
	while (Time.get_ticks_usec() - start) / 1e6 < seconds:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var cc := _compiles()
		var dc := 0
		var pr := 0
		var bc := 0.0
		var bg := 0.0
		if _vp_band.is_valid():
			dc = RenderingServer.viewport_get_render_info(_vp_band, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,
				RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			pr = RenderingServer.viewport_get_render_info(_vp_band, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,
				RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
			bc = RenderingServer.viewport_get_measured_render_time_cpu(_vp_band)
			bg = RenderingServer.viewport_get_measured_render_time_gpu(_vp_band)
		frames.append([(now - start) / 1e6, (now - last) / 1000.0, cc - lc, dc, pr,
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			RenderingServer.viewport_get_measured_render_time_cpu(_vp_main),
			RenderingServer.viewport_get_measured_render_time_gpu(_vp_main), bc, bg,
			int(rt.get("ticks")) if rt and is_instance_valid(rt) else -1])
		last = now
		lc = cc
		if cam and is_instance_valid(cam):
			var x := cam.global_transform
			if not x.is_equal_approx(last_cam):
				cam_moves += 1
				cam_steps.append(x.origin.distance_to(last_cam.origin))
			last_cam = x
		if not is_instance_valid(host) or host.get("band") == null or host.get("_leaving") 				or (rt and not (rt.get("pending_level") as Dictionary).is_empty()):
			break   # the flight ended (ES 6 -> M1_00): the scene change would free this node
	print("BAND_PERF window %s, band vp %s" % [str(DisplayServer.window_get_size()), str(bvp.size) if bvp and is_instance_valid(bvp) else "-"])
	var sec := float(frames[-1][0]) if not frames.is_empty() else 1.0
	cam_steps.sort()
	print("BAND_PERF camera moved in %d of %d frames (%.1f updates / s); camera step median %.3f m, p99 %.3f m"
		% [cam_moves, frames.size(), cam_moves / maxf(sec, 0.001), float(cam_steps[cam_steps.size() / 2]) if cam_steps.size() > 0 else 0.0,
		float(cam_steps[cam_steps.size() * 99 / 100]) if cam_steps.size() > 0 else 0.0])
	_report(frames)
	get_tree().quit()


func _compiles() -> int:
	var n := 0
	for k in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]:
		n += RenderingServer.get_rendering_info(k)
	return n


static func _avg(a: Array, i: int) -> float:
	var s := 0.0
	for f in a:
		s += float(f[i])
	return s / maxf(1.0, a.size())


func _report(frames: Array) -> void:
	if frames.is_empty():
		print("BAND_PERF no frames")
		return
	var dts: Array = []
	for f in frames:
		dts.append(float(f[1]))
	var sorted := dts.duplicate()
	sorted.sort()
	var n := sorted.size()
	var total := 0.0
	for d in dts:
		total += d
	var k := maxi(1, n / 100)
	var worst_sum := 0.0
	for i in k:
		worst_sum += float(sorted[n - 1 - i])
	var comp := 0
	for f in frames:
		comp += int(f[2])
	print("BAND_PERF flight %d frames %.1f s: avg %.2f ms (%.0f fps), median %.2f ms, 1%% low %.1f fps (%.1f ms), worst %.1f ms, frames > 33 ms %d, compiles %d"
		% [n, total / 1000.0, total / n, 1000.0 * n / total, float(sorted[n / 2]), 1000.0 / (worst_sum / k), worst_sum / k,
		float(sorted[n - 1]), dts.filter(func(d): return d > 33.3).size(), comp])
	print("BAND_PERF avg main cpu %.2f gpu %.2f ms, band cpu %.2f gpu %.2f ms, process %.2f ms, band draw calls %.0f, prims %.0f"
		% [_avg(frames, 6), _avg(frames, 7), _avg(frames, 8), _avg(frames, 9), _avg(frames, 5), _avg(frames, 3), _avg(frames, 4)])
	# the slowest frames
	var idx: Array = range(n)
	idx.sort_custom(func(a, b): return float(frames[a][1]) > float(frames[b][1]))
	for j in mini(12, n):
		var f: Array = frames[idx[j]]
		print("BAND_PERF   slow #%d t=%.2fs %.1f ms compiles %d dc %d prims %d proc %.1f main %.1f/%.1f band %.1f/%.1f tick %d"
			% [idx[j], f[0], f[1], f[2], f[3], f[4], f[5], f[6], f[7], f[8], f[9], f[10]])
	# 5 s buckets
	var b := 0.0
	while b < float(frames[-1][0]):
		var fs := frames.filter(func(f): return float(f[0]) >= b and float(f[0]) < b + 5.0)
		if not fs.is_empty():
			var mx := 0.0
			for f in fs:
				mx = maxf(mx, float(f[1]))
			print("BAND_PERF   %2.0f-%2.0fs: %4d frames avg %.2f ms max %.1f, band gpu %.2f cpu %.2f, dc %.0f prims %.0f, proc %.2f"
				% [b, b + 5.0, fs.size(), _avg(fs, 1), mx, _avg(fs, 9), _avg(fs, 8), _avg(fs, 3), _avg(fs, 4), _avg(fs, 5)])
		b += 5.0
	if csv != "":
		var fa := FileAccess.open(csv, FileAccess.WRITE)
		if fa:
			fa.store_line("t,dt,compiles,dc,prims,proc,main_cpu,main_gpu,band_cpu,band_gpu,tick")
			for f in frames:
				fa.store_line(",".join(f.map(func(x): return str(x))))
