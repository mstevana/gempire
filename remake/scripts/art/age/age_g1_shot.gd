extends Node
## Screenshots of group-1 AGE art in the real levels (AgeMain built in free walk: level scripts off, objects in
## their load positions, the remake look; HUD hidden). Before / after / classic of one or more objects:
##   ./godot_bg.sh --path . --quit-after 3000 res://scripts/art/age/age_g1_shot.tscn -- --game=age --sandbox
##       --level=M1_00 --shots=NAME@index[:dist[:height[:yaw[:look_h]]]];... --out=C:/dir/prefix --mode=before|after|classic|all
## Each shot: a camera `dist` m in front of the object (its -Z), `height` m up, turned `yaw` degrees round it,
## looking at its centre (+ look_h); saved as <out>_<name>_<mode>.png. "before" draws the original models (the
## art roots' hulls in the lit level palette, sprites as their remake-look billboards), as the game did before
## the art pass. --frames=N waits N frames before each picture (default 45).
## --perf: frame cost of the group-1 art at the level start (the player's own view, turned through 4 headings):
## before / after alternated for --rounds (default 6), 150 measured frames each, vsync off; prints the medians of
## the CPU frame time and the main viewport's GPU time.

var host: Node
var shots: Array = []
var out := ""
var modes: Array = ["after"]
var frames := 45
var cam: Camera3D
var perf := false
var rounds := 6


func _ready() -> void:
	Game.select("age")
	var level := "M1_00"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level="):
			level = a.substr(8)
		elif a.begins_with("--shots="):
			for s in a.substr(8).split(";", false):
				shots.append(s)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--mode="):
			var md := a.substr(7)
			modes = ["before", "after", "classic"] if md == "all" else Array(md.split(",", false))
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
		elif a == "--perf":
			perf = true
		elif a.begins_with("--rounds="):
			rounds = int(a.substr(9))
	host = load("res://games/age/scenes/age_main.tscn").instantiate()
	host.manual = true
	add_child(host)
	host.build(level)
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.far = 4000.0
	host.add_child(cam)
	_run.call_deferred()


func _hide_hud() -> void:
	var shell = host.get("shell")
	if shell:
		for c in (shell as Node).get_children():
			if c is CanvasLayer:
				(c as CanvasLayer).visible = false
		if shell.get("layer"):
			shell.layer.visible = false
	var gp = host.get("gameplay")
	if gp:
		(gp as Node).process_mode = Node.PROCESS_MODE_DISABLED


func _set_before(on: bool) -> void:
	for wo in host.loader.objects:
		var v: Node = wo.root.get_child(0) if wo.root and wo.root.get_child_count() > 0 else null
		if v == null or String(v.get_meta("age_art", "")) != "g1":
			continue
		if v is MeshInstance3D:
			v.set_process(not on)
			(v as MeshInstance3D).layers = 1 if on else 0
			for c in v.get_children():
				if c is Node3D and (c.name == &"Detail" or c.has_meta("art_part")):
					(c as Node3D).visible = not on
		else:
			v.set_process(not on)
			var d: Node3D = v.get_node_or_null("Detail")
			var fr: Node3D = v.get_node_or_null("Frame")
			if d:
				d.visible = not on
			if fr:
				fr.visible = on


func _obj(spec: String) -> Array:
	var parts := spec.split(":")
	var head := parts[0].split("@")
	var idx := int(head[1]) if head.size() > 1 else -1
	var nm := head[0]
	var wo: WorldObj = null
	for o in host.loader.objects:
		if (idx >= 0 and o.index == idx) or (idx < 0 and o.model_name.get_basename() == nm):
			wo = o
			break
	return [wo, nm, parts]


func _run() -> void:
	_hide_hud()
	await get_tree().process_frame
	if perf:
		await _perf()
		get_tree().quit()
		return
	for mode in modes:
		host.set_classic_look(mode == "classic")
		_set_before(mode == "before")
		for spec in shots:
			var r := _obj(spec)
			var wo: WorldObj = r[0]
			if wo == null:
				push_warning("age_g1_shot: no object for %s" % spec)
				continue
			var p: PackedStringArray = r[2]
			var m: Model3D = wo.model
			var box := AABB(Vector3(-0.5, 0, -0.5), Vector3(1, 1.8, 1)) if m == null or m.is_sprite() else m.aabb()
			var dist := float(p[1]) if p.size() > 1 and p[1] != "" else box.size.length() * 1.3 + 1.5
			var height := float(p[2]) if p.size() > 2 and p[2] != "" else 1.6
			var yaw := deg_to_rad(float(p[3])) if p.size() > 3 and p[3] != "" else 0.0
			var look_h := float(p[4]) if p.size() > 4 and p[4] != "" else 0.0
			var xf: Transform3D = wo.root.global_transform
			var centre := xf * box.get_center() + Vector3(0, look_h, 0)
			var fwd := (xf.basis * Vector3(0, 0, -1)).normalized().rotated(Vector3.UP, yaw)
			cam.global_position = Vector3(centre.x, xf.origin.y, centre.z) + fwd * dist + Vector3(0, height, 0)
			cam.look_at(centre, Vector3.UP)
			cam.make_current()
			for i in frames:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var path := "%s_%s_%s.png" % [out, String(r[1]).to_lower(), mode]
			img.save_png(path)
			print("age_g1_shot: ", path)
	get_tree().quit()


func _perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var pcam: Camera3D = host.player.camera
	pcam.make_current()
	var base_yaw: float = host.player.rotation.y
	var res := {"before": [[], []], "after": [[], []]}
	for r in rounds:
		for mode in ["before", "after"] if r % 2 == 0 else ["after", "before"]:
			_set_before(mode == "before")
			var cpu := []
			var gpu := []
			for h in 4:
				host.player.rotation.y = base_yaw + h * PI * 0.5
				for i in 20:
					await get_tree().process_frame
				var t0 := Time.get_ticks_usec()
				for i in 150:
					await get_tree().process_frame
					var t1 := Time.get_ticks_usec()
					cpu.append((t1 - t0) / 1000.0)
					gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
					t0 = t1
			cpu.sort()
			gpu.sort()
			res[mode][0].append(cpu[cpu.size() / 2])
			res[mode][1].append(gpu[gpu.size() / 2])
	for mode in ["before", "after"]:
		var c: Array = res[mode][0]
		var g: Array = res[mode][1]
		c.sort()
		g.sort()
		print("age_g1_perf %s %s: frame median %.2f ms (best %.2f), gpu median %.2f ms (best %.2f)  rounds=%s" % [host.level, mode,
			c[c.size() / 2], c[0], g[g.size() / 2], g[0], str(c)])
