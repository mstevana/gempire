extends Node
## Measurement tool (not a test suite): frame-time cost of the AGE art pass's ground / sky / horizon / light
## (AgeEnvArt, games/age/scripts/art/age_env_art.gd) at the level start, remake look.
## Run (windowed, real renderer, vsync off):
##   ./godot_bg.sh --path . --resolution 1600x900 --quit-after 60000 res://tests/age_art_perf.tscn -- --game=age
##     --sandbox [--levels=M1_00,M4_00] [--frames=240] [--clock=90]
## Per level: four view directions at the player start; each measures the main viewport's render CPU time (frame
## setup + viewport) and GPU time with the art ("art") and with it switched off ("before": AgeEnvArt.set_classic(true)
## while the host stays in its remake look = the earlier procedural sky, plain sun, no horizon / ground detail;
## the ground plane keeps the AGE ground shader), alternated 3 times (best of each).
## `--rooms`: instead, the CPU cost of one animation step's composition in the AGE 2D rooms (AgeRoom._compose)
## with the remade animation sheets (high-resolution animation image + texture upload) and without them.

const MainScene := preload("res://games/age/scenes/age_main.tscn")
const LEVELS := ["M1_00", "M1_01", "M2_00", "M2_09", "M4_00", "M4_01"]


func _ready() -> void:
	var levels: Array = LEVELS
	var frames := 240
	var clock := 90
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--levels="):
			levels = Array(a.substr(9).split(","))
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
		elif a.begins_with("--clock="):
			clock = int(a.substr(8))
	# uncapped, vsync off (the 20 fps background cap was removed 2026-10-04): the GPU runs at full clocks; the costs
	# are the viewport's measured render times (CPU submit + GPU)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if "--parts" in OS.get_cmdline_user_args():
		await _parts(String(levels[0]), frames)
		get_tree().quit()
		return
	if "--rooms" in OS.get_cmdline_user_args():
		await _rooms()
		get_tree().quit()
		return
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var summary: Array[String] = []
	for lv: String in levels:
		var st := Game.state() as AgeState
		st.set_clock(clock)
		var host: AgeMain = MainScene.instantiate()
		host.manual = true
		add_child(host)
		host.build(lv)
		host.set_classic_look(false)
		for i in 120:
			await get_tree().process_frame
		var art: AgeEnvArt = host.env_art
		var tot := [0.0, 0.0, 0.0, 0.0]
		for yaw in [0.0, 90.0, 180.0, 270.0]:
			host.player.rotation.y = deg_to_rad(yaw)
			host.player.camera.rotation.x = deg_to_rad(-6.0)
			var best := [INF, INF, INF, INF]
			for rep in 3:
				if art:
					art.set_classic(false)
				for i in 20:
					await get_tree().process_frame
				var a := await _measure(frames)
				var b := [0.0, 0.0]
				if art:
					art.set_classic(true)
					for i in 20:
						await get_tree().process_frame
					b = await _measure(frames)
				best = [minf(best[0], a[0]), minf(best[1], a[1]), minf(best[2], b[0]), minf(best[3], b[1])]
			if art:
				art.set_classic(false)
			print("PERF %s yaw=%3d art cpu_ms=%.3f gpu_ms=%.3f | before cpu_ms=%.3f gpu_ms=%.3f | cost cpu %+.3f gpu %+.3f" % [
				lv, int(yaw), best[0], best[1], best[2], best[3], best[0] - best[2], best[1] - best[3]])
			for k in 4:
				tot[k] += best[k] / 4.0
		var line := "PERF %s MEAN art cpu_ms=%.3f gpu_ms=%.3f | before cpu_ms=%.3f gpu_ms=%.3f | cost cpu %+.3f gpu %+.3f | build %.0f ms" % [
			lv, tot[0], tot[1], tot[2], tot[3], tot[0] - tot[2], tot[1] - tot[3], art.build_ms if art else 0.0]
		print(line)
		summary.append(line)
		host.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	for l in summary:
		print(l)
	get_tree().quit()


## `--parts`: the GPU / CPU cost of each piece of the art at the first level's start (two view directions):
## everything, then without glow, the horizon, the ground detail (patch + scatter), the alien sky (a plain
## colour background) and the sun's shadows, one at a time.
func _parts(lv: String, frames: int) -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var host: AgeMain = MainScene.instantiate()
	host.manual = true
	add_child(host)
	host.build(lv)
	host.set_classic_look(false)
	var a: AgeEnvArt = host.env_art
	var env := a.environment
	for i in 120:
		await get_tree().process_frame
	var parts := {
		"all": func(on: bool) -> void: pass,
		"glow": func(on: bool) -> void: env.glow_enabled = on,
		"horizon": func(on: bool) -> void: a.horizon.visible = on,
		"ground_detail": func(on: bool) -> void: a.ground_detail.visible = on,
		"sky": func(on: bool) -> void: env.background_mode = Environment.BG_SKY if on else Environment.BG_COLOR,
		"shadows": func(on: bool) -> void: a.light.shadow_enabled = on,
		"fog": func(on: bool) -> void: env.fog_enabled = on,
	}
	for yaw in [40.0, 220.0]:
		host.player.rotation.y = deg_to_rad(yaw)
		var base := [INF, INF]
		for k in 2:
			for i in 20:
				await get_tree().process_frame
			var m := await _measure(frames)
			base = [minf(base[0], m[0]), minf(base[1], m[1])]
		for name: String in parts:
			if name == "all":
				continue
			var f: Callable = parts[name]
			f.call(false)
			var best := [INF, INF]
			for k in 2:
				for i in 20:
					await get_tree().process_frame
				var m := await _measure(frames)
				best = [minf(best[0], m[0]), minf(best[1], m[1])]
			f.call(true)
			print("PERF %s yaw=%d %s costs cpu %+.3f gpu %+.3f ms (all: cpu %.3f gpu %.3f)" % [lv, int(yaw), name,
				base[0] - best[0], base[1] - best[1], base[0], base[1]])
	host.queue_free()


func _rooms() -> void:
	for lv in ["M6_00", "M6_01", "M6_02", "M6_03", "M6_04"]:
		var r := AgeRoom.new()
		add_child(r)
		r.load_room(lv)
		r.enter()
		for i in 30:
			await get_tree().process_frame
		var res := []
		for on in [true, false]:
			var keep: Dictionary = r.remade_sheets
			if not on:
				r.remade_sheets = {}
			var t0 := Time.get_ticks_usec()
			for i in 50:
				r._compose()
			res.append((Time.get_ticks_usec() - t0) / 50000.0)
			r.remade_sheets = keep
		print("PERF room %s compose remade %.2f ms | original layers %.2f ms (%d visible layers, %d remade sheets)" % [
			lv, res[0], res[1], r.anims.visible().size(), r.remade_sheets.size()])
		r.queue_free()
		await get_tree().process_frame


func _measure(n: int) -> Array:
	var vp := get_viewport().get_viewport_rid()
	var t := 0.0
	var g := 0.0
	for i in n:
		await get_tree().process_frame
		t += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		g += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	return [t / n, g / n]
