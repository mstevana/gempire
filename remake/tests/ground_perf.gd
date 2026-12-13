extends Node
## Measurement tool (not a test suite): frame-time cost of the ground detail (EnvironmentArt GroundDetail:
## displaced near-player ground patch, rocks, pebbles, junk and alien grass) at a few spots of a planet.
## Run (windowed, real renderer, 1600x900, vsync off):
##   godot --path . --resolution 1600x900 --quit-after 40000 res://tests/ground_perf.tscn -- --world=1|2|4 [--frames=240]
## For each spot (SPOTS, the player start first) and four view directions it measures the steady frame time (CPU
## frame) and the main viewport's GPU time with everything drawn ("full"), then with the ground detail switched
## off ("bare": GroundDetail.set_detail(false): scatter hidden, flat ground plane, plain ground shading).
## full - bare = what the ground detail costs there. Without a GroundDetail (older builds) only "full" is printed.

const MainScene := preload("res://scenes/main.tscn")

## Spots per planet in original units (x, z); the player start is always measured first.
const SPOTS := {
	1: [Vector2(150, 300), Vector2(-450, -300)],
	2: [Vector2(0, 160), Vector2(300, 320)],
	4: [Vector2(-250, -160), Vector2(200, 200)],
}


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
	for i in 300:  # warm-up, arrival bands
		await get_tree().process_frame
	var gd: Node = m.loader.get_node_or_null("GroundDetail")
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var p: Player = m.player
	var spots: Array = [Vector2(WorldLoader.to_original(p.global_position).x, WorldLoader.to_original(p.global_position).z)]
	spots.append_array(SPOTS.get(planet, []))
	var tot := [0.0, 0.0, 0.0, 0.0]
	var n := 0
	for s: Vector2 in spots:
		var g := WorldLoader.to_godot([s.x, 0, s.y])
		p.global_position = Vector3(g.x, p.global_position.y, g.z)
		for yaw in [0.0, 90.0, 180.0, 270.0]:
			p.rotation.y = deg_to_rad(-yaw)
			p.camera.rotation.x = deg_to_rad(-8.0)
			for i in 30:
				await get_tree().process_frame
			var full := await _measure(frames)
			var bare := [0.0, 0.0]
			if gd:
				gd.call("set_detail", false)
				for i in 30:
					await get_tree().process_frame
				bare = await _measure(frames)
				gd.call("set_detail", true)
			print("PERF w%d at=%d,%d yaw=%3d full frame_ms=%.3f gpu_ms=%.3f | bare frame_ms=%.3f gpu_ms=%.3f | detail cost frame %.3f gpu %.3f" % [
				planet, int(s.x), int(s.y), int(yaw), full[0], full[1], bare[0], bare[1], full[0] - bare[0], full[1] - bare[1]])
			tot[0] += full[0]
			tot[1] += full[1]
			tot[2] += bare[0]
			tot[3] += bare[1]
			n += 1
	print("PERF w%d MEAN full frame_ms=%.3f gpu_ms=%.3f | bare frame_ms=%.3f gpu_ms=%.3f | detail cost frame %.3f gpu %.3f" % [
		planet, tot[0] / n, tot[1] / n, tot[2] / n, tot[3] / n, (tot[0] - tot[2]) / n, (tot[1] - tot[3]) / n])
	get_tree().quit()


func _measure(n: int) -> Array:
	var vp := get_viewport().get_viewport_rid()
	var t := 0.0
	var g := 0.0
	for i in n:
		await get_tree().process_frame
		t += get_process_delta_time()
		g += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	return [t / n * 1000.0, g / n]
