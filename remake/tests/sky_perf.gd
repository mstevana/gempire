extends Node
## Measurement tool (not a test suite): frame-time cost of the sky / horizon pass (SkyArt alien sky + HorizonArt
## layered ranges) against the former look (the old sky shader + the old single hill ring, both still built for
## this A/B) at the planet's outdoor spot, in four view directions.
## Run (windowed, real renderer, vsync off):
##   godot --path . --resolution 1600x900 --quit-after 40000 res://tests/sky_perf.tscn -- --world=1|2|4 [--frames=240]
## Each direction alternates new / old three times and keeps the fastest of each. "new" = as shipped; "old" = legacy sky material + old hill ring, horizon hidden. new - old = the pass's cost.

const MainScene := preload("res://scenes/main.tscn")
const EnvArt := preload("res://scripts/art/environment_art.gd")
const SkyShot := preload("res://tests/sky_shot.gd")


func _ready() -> void:
	var planet := 1
	var frames := 240
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--world="):
			planet = int(a.substr(8))
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var m := MainScene.instantiate()
	m.planet = planet
	m.test_mode = true
	add_child(m)
	await get_tree().process_frame
	m.stats.godmode = true
	m.npc_ai.set_process(false)
	m.animals.spawning = false
	var d: Dictionary = m._env_art
	var env: Environment = m.environment
	var horizon: Node3D = d.backdrop_node
	print("PERF w%d horizon build %.1f ms" % [planet, horizon.get_meta("build_ms", -1.0)])
	# the former look, for the A/B
	var bounds: Rect2 = m.loader.bounds
	var center := Vector3(bounds.get_center().x, 0, -bounds.get_center().y) * Model3D.unit_scale
	var radius := maxf(bounds.size.length() * 0.5 * Model3D.unit_scale, 60.0)
	var old_ring: Node3D = EnvArt._backdrop(planet, EnvArt.PRESETS[planet], center, radius)
	old_ring.visible = false
	m.loader.add_child(old_ring)
	var new_sky: Material = env.sky.sky_material
	var old_sky: Material = d.legacy_sky_material
	var p: Player = m.player
	var at: Vector2 = SkyShot.SPOTS[planet]
	var g := WorldLoader.to_godot([at.x, 0, at.y])
	p.global_position = Vector3(g.x, p.global_position.y, g.z)
	for i in 300:
		await get_tree().process_frame
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var tot := [0.0, 0.0, 0.0, 0.0]
	for yaw in [0.0, 90.0, 180.0, 270.0]:
		p.rotation.y = deg_to_rad(-yaw)
		p.camera.rotation.x = deg_to_rad(4.0)
		# new / old alternated three times, the fastest of each kept (the machine's background noise only adds)
		var r := [INF, INF, INF, INF]
		for rep in 3:
			for mode in 2:
				var on := mode == 0
				horizon.visible = on
				old_ring.visible = not on
				env.sky.sky_material = new_sky if on else old_sky
				for i in 30:
					await get_tree().process_frame
				var q := await _measure(frames / 3)
				r[mode * 2] = minf(r[mode * 2], q[0])
				r[mode * 2 + 1] = minf(r[mode * 2 + 1], q[1])
		print("PERF w%d yaw=%3d new frame_ms=%.3f gpu_ms=%.3f | old frame_ms=%.3f gpu_ms=%.3f | cost frame %.3f gpu %.3f" % [
			planet, int(yaw), r[0], r[1], r[2], r[3], r[0] - r[2], r[1] - r[3]])
		for k in 4:
			tot[k] += r[k] / 4.0
	print("PERF w%d MEAN new frame_ms=%.3f gpu_ms=%.3f | old frame_ms=%.3f gpu_ms=%.3f | cost frame %.3f gpu %.3f" % [
		planet, tot[0], tot[1], tot[2], tot[3], tot[0] - tot[2], tot[1] - tot[3]])
	Music.quit()


func _measure(n: int) -> Array:
	var vp := get_viewport().get_viewport_rid()
	var t := 0.0
	var g := 0.0
	for i in n:
		await get_tree().process_frame
		t += get_process_delta_time()
		g += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	return [t / n * 1000.0, g / n]
