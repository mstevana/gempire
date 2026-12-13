extends Node
## Screenshots of the M2_09 fortress interlude (AgeInterlude) at given points of its timeline, for side-by-sides
## with the original in DOSBox (art/screenshots/dosbox_age_interlude_*):
##   ./godot_bg.sh --path . res://tests/age_interlude_shot.tscn --quit-after 90000 -- --game=age --sandbox
##       --hud=classic|modern --steps=8,107,280 --out=C:/dir/prefix [--size=1280x800]
## `--steps`: AgeInterludePlay.pass_step calls from the start (loop passes and slide steps; the end = 689).
## Writes <prefix>_<steps>.png (the timeline is stepped, not timed: the shots are deterministic).

var steps: Array = []
var out := ""
var size := Vector2i(1280, 800)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--steps="):
			for s in a.substr(8).split(","):
				steps.append(int(s))
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--size="):
			var p := a.substr(7).split("x")
			size = Vector2i(int(p[0]), int(p[1]))
	steps.sort()
	DisplayServer.window_set_size(size)
	var s: AgeInterlude = load("res://games/age/scenes/age_interlude.tscn").instantiate()
	s.auto_enter = false
	add_child(s)
	await get_tree().process_frame
	s.play.running = false
	var done := 0
	for n in steps:
		while done < n and s.play.stage != AgeInterludePlay.Stage.DONE:
			s.play.pass_step()
			done += 1
		for i in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path := "%s_%d.png" % [out, n]
		get_viewport().get_texture().get_image().save_png(path)
		print("[shot] %s stage=%d passes=%d slide=%d,%d pitch=%d" % [path, s.play.stage, s.play.passes,
			s.play.slide_top, s.play.slide_panel, int(s.play.frame.get("pitch", 0))])
	get_tree().quit()
