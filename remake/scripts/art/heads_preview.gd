extends Control
## Talking-head contact sheet (scene: res://art/heads/heads_preview.tscn). One cell per library x mood
## extreme, each rendered through the dialogue's own head viewport setup (DialogueUI.setup_head_viewport).
## User args (after `--`):
##   --libs=FIGUR,FIGURB     libraries (default: all 8)
##   --moods=calm,fear,anger,both   rows (default: all 4 extremes)
##   --mode=art|blockout     (default art; falls back to blockout per library when no art exists)
##   --yaw=deg --pitch=deg   turn the heads (3/4 views)
##   --blink=0..1 --jaw=0..1 --pucker=0..1   pin the procedural channels (default 0)
##   --cell=300              cell size in pixels
##   --out=C:/path.png       save the sheet and quit (always pass --quit-after too)

const LIBS := ["FIGUR", "FIGURB", "FIGURC", "FIGURD", "FIGURJ", "FIGURK", "FIGURL", "FIGURM"]
const MOODS := {"calm": Vector2i(0, 0), "fear": Vector2i(0, 10), "anger": Vector2i(10, 0), "both": Vector2i(10, 10)}

var _args := {}
var _vps: Array[SubViewport] = []
var _cols := 0
var _rows := 0
var _cell := 300


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv := a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1]
	var libs: PackedStringArray = String(_args.get("libs", ",".join(LIBS))).to_upper().split(",", false)
	var moods: PackedStringArray = String(_args.get("moods", "calm,fear,anger,both")).split(",", false)
	_cell = int(_args.get("cell", "300"))
	TalkingHead.force_blockout = _args.get("mode", "art") == "blockout"
	TalkingHead.freeze = true
	_cols = libs.size()
	_rows = moods.size()
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.035, 0.06)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var grid := GridContainer.new()
	grid.columns = _cols
	add_child(grid)
	var pose := {"blink": float(_args.get("blink", "0")), "jaw": float(_args.get("jaw", "0")),
		"pucker": float(_args.get("pucker", "0"))}
	for m in moods:
		for lib in libs:
			var vpc := SubViewportContainer.new()
			vpc.custom_minimum_size = Vector2(_cell, _cell)
			var vp := SubViewport.new()
			vp.size = Vector2i(_cell, _cell)
			vp.own_world_3d = true
			vp.transparent_bg = false
			Display.register_aa(vp, Display.AA_ROLE_DETAIL)
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			vpc.add_child(vp)
			grid.add_child(vpc)
			var th := DialogueUI.setup_head_viewport(vp)
			var env: WorldEnvironment = null
			for c in vp.get_children():
				if c is WorldEnvironment:
					env = c
			if env:
				env.environment.background_mode = Environment.BG_COLOR
				env.environment.background_color = Color(0.05, 0.06, 0.09)
			for c in vp.get_children():
				if c is Camera3D:
					c.fov = float(_args.get("fov", "40"))
					c.position.y = float(_args.get("cy", "0"))
					c.position.x = float(_args.get("cx", "0"))
			th.set_head({"library": lib + ".STL", "morph_targets": {
				"A_low_P_low": lib + "1.3D", "A_low_P_high": lib + "2.3D",
				"A_high_P_low": lib + "3.3D", "A_high_P_high": lib + "4.3D"}})
			var mv: Vector2i = MOODS.get(m, Vector2i.ZERO)
			th.set_mood(mv.x, mv.y, true)
			th.set_pose_override(pose)
			if _args.has("hide"):
				for nm in String(_args.hide).split(",", false):
					for n in th.find_children(nm, "", true, false):
						(n as Node3D).visible = false
			th.rotation = Vector3(deg_to_rad(float(_args.get("pitch", "0"))), deg_to_rad(float(_args.get("yaw", "0"))), 0)
			var label := Label.new()
			label.text = "%s  %s" % [lib, m]
			label.add_theme_font_size_override("font_size", 13)
			label.add_theme_color_override("font_color", Color(0.75, 0.8, 0.9))
			label.position = Vector2(6, 4)
			vpc.add_child(label)
			_vps.append(vp)
	if _args.has("out"):
		_capture.call_deferred(String(_args.out))


func _capture(path: String) -> void:
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var sheet := Image.create(_cols * _cell, _rows * _cell, false, Image.FORMAT_RGBA8)
	for i in _vps.size():
		var img := _vps[i].get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((i % _cols) * _cell, (i / _cols) * _cell))
	sheet.save_png(path)
	print("heads: saved %s" % path)
	get_tree().quit()
