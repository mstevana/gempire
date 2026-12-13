extends Node
## Measurement tool (not a test suite): frame cost of the AGE art pass group 2 (art/README.md "AGE art", group 2)
## at the level starts, remake look. "before" = every group-2 art root showing its original instead
## (force_original(true): the lit original mesh / the remake-look billboard of the frames, i.e. the level as it was
## before this art), "after" = the art. Background tool windows are capped at 20 fps, so the cost is the main
## viewport's measured render time (CPU submit + GPU), which does not depend on the frame rate.
## Run (windowed, real renderer):
##   ./godot_bg.sh --path . --resolution 1600x900 --quit-after 90000 res://tests/age_art_g2_perf.tscn -- --game=age
##     --sandbox [--levels=M1_00,M4_00] [--frames=120]
## Per level: four view directions at the player start, before / after alternated 3 times (best of each).

const MainScene := preload("res://games/age/scenes/age_main.tscn")
const LEVELS := ["M1_00", "M1_01", "M2_00", "M2_09", "M4_00", "M4_01"]


func _roots(n: Node, out: Array) -> void:
	for c in n.get_children():
		var s: Script = c.get_script()
		if s and String(s.resource_path).contains("/age_g2_") and c.has_method("force_original"):
			out.append(c)
		else:
			_roots(c, out)


func _ready() -> void:
	var levels: Array = LEVELS
	var frames := 120
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--levels="):
			levels = Array(a.substr(9).split(","))
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var summary: Array[String] = []
	for lv: String in levels:
		var st := Game.state() as AgeState
		st.set_clock(90)
		var host: AgeMain = MainScene.instantiate()
		host.manual = true
		add_child(host)
		host.build(lv)
		host.set_classic_look(false)
		if host.gameplay:
			host.gameplay.set_process(false)
		for c in host.get_children():
			if c is CanvasLayer:
				c.visible = false
		var roots := []
		_roots(host, roots)
		var base_yaw := host.player.rotation.y
		for i in 40:
			await get_tree().process_frame
		var res := {"before": [INF, INF], "after": [INF, INF]}
		for rep in 3:
			for mode in ["before", "after"]:
				for r in roots:
					r.force_original(mode == "before")
				var cpu := 0.0
				var gpu := 0.0
				for yaw in [0.0, 90.0, 180.0, 270.0]:
					host.player.rotation.y = base_yaw + deg_to_rad(yaw)
					for i in 10:
						await get_tree().process_frame
					var c := 0.0
					var g := 0.0
					for i in frames:
						await get_tree().process_frame
						c += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
						g += RenderingServer.viewport_get_measured_render_time_gpu(vp)
					cpu += c / frames
					gpu += g / frames
				res[mode][0] = minf(res[mode][0], cpu / 4.0)
				res[mode][1] = minf(res[mode][1], gpu / 4.0)
		var line := "%s: %d group-2 roots; render CPU %.2f -> %.2f ms (%+.2f), GPU %.2f -> %.2f ms (%+.2f)" % [lv, roots.size(),
			res.before[0], res.after[0], res.after[0] - res.before[0], res.before[1], res.after[1], res.after[1] - res.before[1]]
		print(line)
		summary.append(line)
		host.queue_free()
		for i in 5:
			await get_tree().process_frame
	print("AGE art g2 perf (render CPU + GPU of the main viewport):")
	for l in summary:
		print("  ", l)
	get_tree().quit()
