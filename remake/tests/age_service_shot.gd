extends Node
## Screenshots of AGE's servicing (M1_00, a MEDIBL00 service cabin used: A(obj, 99) -> CALL 0 = label 0's
## PALETTE 4..14 red-orange ramp, 21 / 22 sky / ground flashes, freeze, VIEW_MODE 0; the cabin's sequence moves
## the player through it; its ES trigger: PALETTE 20 restore, "Service carried out!"). The original tints the view
## the same way (1631:1ED1 writes the DAC; VIEW_MODE 0 only hides the pointer, 0BE3:057C), README "AGE servicing".
##   ./godot_bg.sh --path . res://tests/age_service_shot.tscn --quit-after 90000 -- --game=age --sandbox
##       [--looks=classic,modern] [--obj=60] [--times=0,1.5,4] [--out=C:/dir/prefix]
## Writes <prefix>_<look>_<t>s.png at each time after the use, and <prefix>_<look>_done.png when the palette is
## restored (the sequence's end).

var out := "res://art/screenshots/age_service"
var looks := ["classic", "modern"]
var times := [0.0, 1.5, 4.0]
var obj := 60
var host: AgeMain


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--looks="):
			looks = Array(a.substr(8).split(","))
		elif a.begins_with("--obj="):
			obj = int(a.substr(6))
		elif a.begins_with("--times="):
			times = []
			for s in a.substr(8).split(","):
				times.append(float(s))
	DisplayServer.window_set_size(Vector2i(1600, 900))
	await get_tree().process_frame
	for look in looks:
		await _service(look)
	Music.quit(0)


func _service(look: String) -> void:
	(Game.state() as AgeState).new_game()
	(Game.state() as AgeState).set_clock(90)
	if host:
		host.queue_free()
		await get_tree().process_frame
	host = AgeMain.new()
	host.manual = true
	host.scripts_on = true
	add_child(host)
	host.build("M1_00")
	var sh = host.get("shell")
	if sh and sh.has_method("set_mode"):
		sh.set_mode(look, false)
	# stand in front of the cabin, facing it
	var wo: WorldObj = host.loader.objects[obj]
	var p: Vector3 = WorldLoader.to_godot([wo.pos.x, wo.pos.y, wo.pos.z])
	host.player.global_position = Vector3(p.x, host.player.global_position.y, p.z + 6.0)
	host.player.rotation.y = 0.0
	for k in 30:
		await get_tree().process_frame
	await _shot("%s_before" % look)
	host.scripts.runtime.object_action(obj, 99)
	var t0 := Time.get_ticks_msec()
	for t in times:
		while (Time.get_ticks_msec() - t0) / 1000.0 < float(t):
			await get_tree().process_frame
		await _shot("%s_%ss" % [look, String.num(float(t), 1)])
	var limit := Time.get_ticks_msec() + 30000
	while host.palette.overrides.has(4) and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	for k in 10:
		await get_tree().process_frame
	await _shot("%s_done" % look)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var p := "%s_%s.png" % [out, name]
	img.save_png(ProjectSettings.globalize_path(p) if p.begins_with("res://") else p)
	print("[shot] %s overrides=%s" % [p, host.palette.overrides.keys()])
