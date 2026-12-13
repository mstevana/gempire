extends Node
## Screenshots of the frame-rate readout (FpsCounter) over a running game at several window sizes and UI scales:
##   ./godot_bg.sh --path . --quit-after 20000 res://tests/fps_counter_shot.tscn -- --game=age --sandbox
##       --out=C:/dir/prefix [--hud=classic|modern|remade] [--scene=ge|age_band|age_m1]
## Writes <prefix>_<w>x<h>_ui<scale>.png and prints the label's rect against the visible rect (top-right corner
## expected: right edge = visible width - MARGIN, top = MARGIN). Nothing is saved (Display.fixed).

var out := "C:/tmp/fps"
var scene := "age_band"
const SIZES := [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(2400, 1300)]
const SCALES := [1.0, 0.75, 1.5]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--scene="):
			scene = a.substr(8)
	Display.fixed = true
	match scene:
		"ge":
			add_child(load("res://scenes/main.tscn").instantiate())   # GE (no --game=age; pass --world=1 --skip-intro)
		"age_m1":
			AgeMain.pending_level = "M1_00"
			add_child(load("res://games/age/scenes/age_main.tscn").instantiate())
		_:
			add_child(load("res://games/age/scenes/age_room_host.tscn").instantiate())
	for i in 90:
		await get_tree().process_frame
	Display.set_show_fps(true)
	for sz in SIZES:
		for s in SCALES:
			DisplayServer.window_set_size(sz)
			Display.ui_scale = s
			Display.apply()
			for i in 30:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var l: Label = Display.fps_counter.label
			var vis := get_viewport().get_visible_rect()
			var r := l.get_global_rect()
			var ok := absf(r.end.x - (vis.end.x - FpsCounter.MARGIN)) < 1.0 and absf(r.position.y - FpsCounter.MARGIN) < 1.0
			var path := "%s_%dx%d_ui%s.png" % [out, sz.x, sz.y, String.num(s, 2)]
			get_viewport().get_texture().get_image().save_png(path)
			print("[fps] %s window %s ui %.2f visible %s label %s text '%s' %s" % [path, str(DisplayServer.window_get_size()),
				s, str(vis), str(r), l.text, "TOP-RIGHT" if ok else "MISPLACED"])
	get_tree().quit()
