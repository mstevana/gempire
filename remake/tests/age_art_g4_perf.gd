extends Node
## Frame cost of AGE art group 4 at the level starts (art/README.md "AGE art (group 4)"): each level is built
## at its start view (remake look, scripts off, gameplay paused) with the group-4 art and without it (those
## models drawn as before the pass: blockout / billboard), interleaved rounds, median frame time and main
## viewport GPU time per round, the best round kept. Windowed (it needs the GPU), vsync off:
##   ./godot_bg.sh --path . res://tests/age_art_g4_perf.tscn --quit-after 200000 -- --game=age --sandbox [--rounds=3]
##     [--levels=M1_00,M2_00] [--frames=300]

var rounds := 3
var frames := 300
var levels := PackedStringArray(["M1_00", "M1_01", "M2_00", "M4_00", "M4_01"])
var _base_map := {}
var _none_map := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rounds="):
			rounds = int(a.substr(9))
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
		elif a.begins_with("--levels="):
			levels = a.substr(9).to_upper().split(",", false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().process_frame
	(Game.state() as AgeState).new_game()
	_base_map = Game.def.art_map.duplicate(true)
	_none_map = _base_map.duplicate(true)
	var models: Dictionary = _none_map.get("models", {})
	for n in preload("res://scripts/art/age/age_g4_build.gd").catalog():
		models[String(n)] = "res://none_%s.tscn" % String(n).to_lower()
	_none_map["models"] = models
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for level in levels:
		var best := {"art": [INF, INF], "none": [INF, INF]}
		for r in rounds:
			for mode in (["art", "none"] if r % 2 == 0 else ["none", "art"]):
				Game.def.art_map = _base_map if mode == "art" else _none_map
				var res: Array = await _measure(level)
				if res[0] < best[mode][0]:
					best[mode] = res
		Game.def.art_map = _base_map
		print("PERF %s: frame %.2f -> %.2f ms (%+.2f), GPU %.2f -> %.2f ms (%+.2f)" % [level, best.none[0], best.art[0], best.art[0] - best.none[0],
			best.none[1], best.art[1], best.art[1] - best.none[1]])
	get_tree().quit(0)


func _measure(level: String) -> Array:
	var host := AgeMain.new()
	host.manual = true
	add_child(host)
	host.build(level)
	host.set_classic_look(false)
	for k in 90:
		await get_tree().process_frame
	var vp := get_viewport().get_viewport_rid()
	var dts := []
	var gpus := []
	var t0 := Time.get_ticks_usec()
	for k in frames:
		await get_tree().process_frame
		var t1 := Time.get_ticks_usec()
		dts.append((t1 - t0) / 1000.0)
		t0 = t1
		gpus.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	dts.sort()
	gpus.sort()
	host.queue_free()
	for k in 3:
		await get_tree().process_frame
	return [dts[dts.size() / 2], gpus[gpus.size() / 2]]
