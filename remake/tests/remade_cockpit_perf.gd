extends Node
## Measurement tool (not a test suite): cost of the remade cockpit's 3D set.
## Run (windowed, real renderer): godot --path . --quit-after 3000 res://tests/remade_cockpit_perf.tscn -- [--world=1|2|4]
## Prints: RemadeScene.build() time and mesh/triangle counts, the GPU time of the set's SubViewport while it renders
## (its first frames, then it freezes), and the steady frame time (CPU frame + main-viewport GPU) over 300 frames
## in the remade cockpit vs the modern HUD, vsync off.

const MainScene := preload("res://scenes/main.tscn")


func _ready() -> void:
	var planet := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--world="):
			planet = int(a.substr(8))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	# build cost alone (same as the prebuild in ShaderWarmup)
	var t0 := Time.get_ticks_usec()
	var probe := RemadeScene.new()
	probe.build(planet)
	var build_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var meshes := 0
	var tris := 0
	for n in probe.find_children("*", "MeshInstance3D", true, false):
		meshes += 1
		var mesh: Mesh = (n as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(s)
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			tris += (idx.size() if idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	probe.free()
	print("PERF build_ms=%.1f mesh_instances=%d triangles=%d" % [build_ms, meshes, tris])
	var m := MainScene.instantiate()
	m.planet = planet
	m.test_mode = true
	add_child(m)
	await get_tree().process_frame
	m.stats.godmode = true
	var ck: Cockpit = m.hud.cockpit
	for i in 240:  # warm-up, arrival bands
		await get_tree().process_frame
	ck.set_mode(Cockpit.Mode.MODERN)
	var modern := await _measure(900)
	ck.set_mode(Cockpit.Mode.REMADE)
	# set render: GPU time of the SubViewport while it updates
	var sub: SubViewport = ck.remade._sub
	RenderingServer.viewport_set_measure_render_time(sub.get_viewport_rid(), true)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var gpu_sub := 0.0
	var nsub := 0
	for i in 40:
		await get_tree().process_frame
		var g := RenderingServer.viewport_get_measured_render_time_gpu(sub.get_viewport_rid())
		if g > 0.0 and i > 5:
			gpu_sub += g
			nsub += 1
	for i in 30:
		await get_tree().process_frame
	var remade := await _measure(900)
	# how much of the windscreen the set leaves clear (transparent pixels of the frozen render in the VIEW rect)
	var img := sub.get_texture().get_image()
	var vr: Rect2 = ck.remade.view_rect()
	var k := float(img.get_height()) / get_viewport().get_visible_rect().size.y
	var clear := 0
	var total := 0
	for y in range(int(vr.position.y * k), int(vr.end.y * k), 2):
		for x in range(int(vr.position.x * k), int(vr.end.x * k), 2):
			total += 1
			if img.get_pixel(x, y).a < 0.1:
				clear += 1
	print("PERF windscreen_clear=%.4f (%d samples)" % [float(clear) / maxi(total, 1), total])
	print("PERF set_render_gpu_ms=%.3f (avg of %d frames while it renders, then frozen)" % [gpu_sub / maxf(nsub, 1), nsub])
	print("PERF modern frame_ms=%.3f main_gpu_ms=%.3f" % modern)
	print("PERF remade frame_ms=%.3f main_gpu_ms=%.3f" % remade)
	get_tree().quit()


func _measure(n: int) -> Array:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var t := 0.0
	var g := 0.0
	for i in n:
		await get_tree().process_frame
		t += get_process_delta_time()
		g += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	return [t / n * 1000.0, g / n]
