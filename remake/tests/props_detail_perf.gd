extends Node
## Measurement tool (not a test suite): frame cost of the props / vehicles detail pass at the planet start areas.
## Run windowed (real renderer, 1600x900, vsync off):
##   godot --path . --quit-after 6000 res://tests/props_detail_perf.tscn -- [--views=w1a,w1b,w2a,w4a] [--frames=600]
## Each view loads the planet (main.tscn in test mode, god mode), poses the player (original x, z and yaw / pitch
## in degrees, like `--at` / `--look`), waits for the warm-up and the arrival bands, then averages the CPU frame
## time and the main viewport's GPU time over the frames. Prints "PERF <view> frame_ms=.. gpu_ms=..".

const MainScene := preload("res://scenes/main.tscn")
## view -> [planet, x, z, yaw, pitch]
const VIEWS := {
	"w1a": [1, 50, 71, 100, 35],      # planet 1 start, the two flying craft overhead
	"w1b": [1, 50, 71, 180, 0],       # planet 1 start, towards the dispenser and the compound
	"w2a": [2, 0, -30, 180, 0],       # planet 2 start (arrival hall, looking out)
	"w2b": [2, 760, -1020, 145, 8],   # planet 2, a flying craft
	"w4a": [4, -256, 64, 90, 0],      # planet 4 start, the terminal
}


func _ready() -> void:
	var views := ["w1a", "w1b", "w2a", "w2b", "w4a"]
	var frames := 600
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--views="):
			views = Array(a.substr(8).split(",", false))
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for v: String in views:
		var spec: Array = VIEWS[v]
		var m := MainScene.instantiate()
		m.planet = spec[0]
		m.test_mode = true
		add_child(m)
		await get_tree().process_frame
		m.stats.godmode = true
		for i in 200:
			await get_tree().process_frame
		var p: Node3D = m.hud.player
		var g := WorldLoader.to_godot([spec[1], 0, spec[2]])
		p.global_position = Vector3(g.x, p.global_position.y, g.z)
		p.rotation.y = deg_to_rad(-float(spec[3]))
		p.camera.rotation.x = deg_to_rad(float(spec[4]))
		for i in 120:
			await get_tree().process_frame
		var r := await _measure(frames)
		print("PERF %s frame_ms=%.3f gpu_ms=%.3f draw_calls=%d primitives=%d" % [v, r[0], r[1], r[2], r[3]])
		m.queue_free()
		for i in 5:
			await get_tree().process_frame
	get_tree().quit()


func _measure(n: int) -> Array:
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var t := 0.0
	var g := 0.0
	for i in n:
		await get_tree().process_frame
		t += get_process_delta_time()
		g += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	var dc := RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var pr := RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	return [t / n * 1000.0, g / n, dc, pr]
