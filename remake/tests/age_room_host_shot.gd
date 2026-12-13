extends Node
## Timed screenshots of an AGE 2D level in its real host (AgeRoomHost: room, level scripts, message box, M3_00's 3D
## band), for side-by-sides with the original in DOSBox (art/screenshots/dosbox_age_*).
##   ./godot_bg.sh --path . res://tests/age_room_host_shot.tscn --quit-after 90000 -- --game=age --sandbox
##       --level=M3_00 --times=0.3,4,10 --out=C:/dir/prefix [--hud=classic|modern|remade] [--click=i@t,...]
## Writes <prefix>_<t>s.png at each time (seconds after the host is built; the window is 1600x900), and prints the
## runtime's tick count and message line at each shot. --click=i@t clicks hotspot i (AgeRoom.activate) at t seconds.

var times: Array = []
var out := ""
var clicks: Array = []   # [[index, t]]
var host: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--times="):
			for s in a.substr(8).split(","):
				times.append(float(s))
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--click="):
			for s in a.substr(8).split(","):
				var p := s.split("@")
				clicks.append([int(p[0]), float(p[1])])
	times.sort()
	DisplayServer.window_set_size(Vector2i(1600, 900))
	host = load("res://games/age/scenes/age_room_host.tscn").instantiate()
	add_child(host)
	var t0 := Time.get_ticks_msec()
	var ci := 0
	for t in times:
		while (Time.get_ticks_msec() - t0) / 1000.0 < t:
			if ci < clicks.size() and (Time.get_ticks_msec() - t0) / 1000.0 >= clicks[ci][1]:
				_click(int(clicks[ci][0]))
				ci += 1
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path := "%s_%ss.png" % [out, String.num(t, 1)]
		get_viewport().get_texture().get_image().save_png(path)
		var rt = host.get("runtime")
		var msg := ""
		var shell := host.get_node_or_null("AgeShell")
		if shell and "message" in shell:
			msg = String(shell.message)
		print("[shot] %s t=%.1f ticks=%s msg=%s" % [path, t, str(rt.get("ticks")) if rt else "-", msg])
	get_tree().quit()


func _click(i: int) -> void:
	var room = host.get("room")
	if room and room.has_method("activate"):
		room.activate(i)
	elif room and room.vm:
		room.vm.fire_action(-(1000 + i), int(room.get("click_action")))
