extends Node
## Screenshots of the dashboard's 3D object views (AgeItemView: the selector screen and the preselected objects)
## in the classic look (as DOSBox's `dosbox_age_shot_lines.png`: M1_00 at night, heading 224, the Laser E armed)
## and the remade cockpit, plus the classic dashboard's 320x200 frame alone (for side-by-sides).
##   ./godot_bg.sh --path . res://tests/age_item_view_shot.tscn --quit-after 6000 -- --game=age --sandbox [--out=dir]
##       [--item=N --armed=0|1 --tag=name]   (another selector item, e.g. 29 = Tekno pass, switched off: step 6)
## Writes <out>/age_item_view_{classic,classic_320,remade}[_tag].png (default: the scratch folder user://).

var out := "user://"
var host: AgeMain
var item := 7
var armed := 2
var tag := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--item="):
			item = int(a.substr(7))
		elif a.begins_with("--armed="):
			armed = 2 if a.substr(8) == "1" else 0
		elif a.begins_with("--tag="):
			tag = "_" + a.substr(6)
	DisplayServer.window_set_size(Vector2i(1280, 800))
	await get_tree().process_frame
	var st := Game.state() as AgeState
	st.new_game()
	st.set_clock(270)
	host = AgeMain.new()
	host.manual = true
	add_child(host)
	host.build("M1_00")
	for k in 5:
		await get_tree().process_frame
	var sel := AgeSelector.of(st)
	for i in [item, 1, 2]:
		st.put_item(i)
	sel.selector = item  # default 7: Laser E
	sel.pre1 = 1         # Oxygen
	sel.pre2 = 2         # T.K.
	sel.armed = armed
	var sh: AgeShell = host.shell
	sh.set_mode("classic", false)
	for k in 20:
		await get_tree().process_frame
	await _shot("classic")
	var c := sh.classic_hud
	var img := get_viewport().get_texture().get_image()
	var f := c.frame_rect
	var small := Image.create(320, 200, false, Image.FORMAT_RGB8)
	for y in 200:
		for x in 320:
			var p := f.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * f.size / Vector2(320, 200)
			var q := Vector2i(p * Vector2(img.get_size()) / get_viewport().get_visible_rect().size)
			small.set_pixel(x, y, img.get_pixelv(q.clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE)))
	small.save_png(_path("classic_320"))
	print("[item_view] selector model %s, view size %s, frame %s" % [c.item_views[0].model_name, c.item_views[0].sub.size, f])
	sh.set_mode("remade", false)
	for k in 40:
		await get_tree().process_frame
	await _shot("remade")
	get_tree().quit()


func _path(name: String) -> String:
	var p := out.path_join("age_item_view_%s%s.png" % [name, tag])
	return ProjectSettings.globalize_path(p) if p.begins_with("res://") or p.begins_with("user://") else p


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_path(name))
	print("saved ", _path(name))
