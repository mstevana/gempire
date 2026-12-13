extends Node
## Screenshots of AGE art group 2 (art/README.md "AGE art", group 2) in the real AGE levels: each shot builds the
## level in AgeMain (manual, scripts off, gameplay paused, remake look unless "classic"), places a free camera
## around a placed object (or a spawned copy of a model) and saves a PNG with the HUD layers hidden.
## (Same scheme as tests/age_art_g3_shot.gd.) Run (windowed, from remake/):
##   ./godot_bg.sh --path . res://tests/age_art_g2_shot.tscn --quit-after 60000 -- --game=age --sandbox
##     --spec=<shots.json> [--out=dir] [--only=NAME,NAME] [--suffix=before|after] [--no-art]
## (--no-art: AGE's art folder is ignored for the run, so every model draws its original blockout / billboard: the
## "before" pictures.)
## shots.json: [{"name": "EGLISE", "tag": "_close", "level": "M1_00", "obj": 4 | "model": "EGLISE" (first placed
##   one; "nth": n) | "spawn": {"model": "EXPLOS01", "at": [x, y, z] original units, "yaw": deg},
##   "dist": m, "h": m (camera height above the object), "yaw": deg (0 = in front of the model, its -Z side),
##   "aim": m (look-at height), "fov": deg, "classic": bool, "clock": 0..359,
##   "anim": {"move": 0..1, "wind": 0..1, "hit": 0..1, "dead": 0..1, "t": s} (sprite remakes: pose_override),
##   "morph": 0..1 (set_morph on the art root), "frame": n (sprite frame of frame-driven remakes),
##   "hide": [obj index, ...] (objects hidden for the shot)}, ...]
## File: <out>/age_art_g2_<name lower><tag>_<suffix>.png.

var out := "res://art/screenshots/"
var suffix := "after"
var host: AgeMain
var _level := ""
var _classic := false
var _clock := -1
var cam: Camera3D


func _ready() -> void:
	var spec := ""
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--spec="):
			spec = a.substr(7)
		elif a.begins_with("--only="):
			only = a.substr(7).to_upper().split(",", false)
		elif a.begins_with("--suffix="):
			suffix = a.substr(9)
		elif a == "--no-art":
			Game.def.art_dir = "res://games/age/art_none/"   # in memory only: the art scenes are not found
	await get_tree().process_frame
	(Game.state() as AgeState).new_game()
	var shots = JSON.parse_string(FileAccess.get_file_as_string(spec))
	if not shots is Array:
		push_error("age_art_g2_shot: bad spec %s" % spec)
		get_tree().quit(1)
		return
	shots.sort_custom(func(a, b): return String(a.level) + str(a.get("classic", false)) + str(a.get("clock", 90)) < String(b.level) + str(b.get("classic", false)) + str(b.get("clock", 90)))
	for s in shots:
		if not only.is_empty() and String(s.name).to_upper() not in only and (String(s.name) + String(s.get("tag", ""))).to_upper() not in only:
			continue
		await _take(s)
	get_tree().quit(0)


func _build(level: String, classic: bool, clock: int) -> void:
	if host and level == _level and classic == _classic and clock == _clock:
		return
	if host:
		host.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	_level = level
	_classic = classic
	_clock = clock
	var st := Game.state() as AgeState
	st.set_clock(clock)
	host = AgeMain.new()
	host.manual = true
	add_child(host)
	host.build(level)
	var sh = host.get("shell")
	if sh and sh.has_method("set_mode"):
		sh.set_mode("classic" if classic else "modern", false)
	else:
		host.set_classic_look(classic)
	if host.gameplay:
		host.gameplay.set_process(false)
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 4000.0
	host.add_child(cam)
	for k in 40:
		await get_tree().process_frame


func _hide_layers(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasLayer:
			c.visible = false
		_hide_layers(c)


func _take(s: Dictionary) -> void:
	await _build(String(s.level), bool(s.get("classic", false)), int(s.get("clock", 90)))
	var node: Node3D = null
	for hi in s.get("hide", []):
		var ho: WorldObj = host.loader.objects[int(hi)]
		ho.hidden = true
		ho.sync()
	if s.has("obj"):
		var o: WorldObj = host.loader.objects[int(s.obj)]
		o.hidden = false
		o.in_store = false
		if s.has("at"):
			o.pos = Vector3(s.at[0], s.at[1], s.at[2])
		o.sync()
		node = o.root
	elif s.has("model"):
		var nth := int(s.get("nth", 0))
		for o in host.loader.objects:
			if o.model_name.get_basename() == String(s.model).to_upper() and not o.in_store:
				if nth > 0:
					nth -= 1
					continue
				o.hidden = false
				o.sync()
				node = o.root
				break
	elif s.has("spawn"):
		var sp: Dictionary = s.spawn
		var v := Model3D.instantiate(String(sp.model).to_upper() + ".3D")
		var holder := Node3D.new()
		holder.name = "Spawn_" + String(sp.model)
		host.add_child(holder)
		holder.add_child(v)
		if v is MeshInstance3D:
			(v as MeshInstance3D).material_override = host.palette.material(not _classic)
		if sp.has("at"):
			holder.position = WorldLoader.to_godot(sp.at)
		else:
			var stt := host.loader.player_start
			holder.position = Vector3(stt.origin.x, stt.origin.y - host.player.eye, stt.origin.z) - stt.basis.z * 4.0
		holder.rotation.y = deg_to_rad(float(sp.get("yaw", 0)))
		node = holder
	if node == null:
		push_warning("age_art_g2_shot: nothing for %s" % s.name)
		return
	var art: Node = node.get_child(0) if node.get_child_count() > 0 else null
	for c in node.get_children():
		if c.has_meta("art_replacement") or c is SpriteBillboard or c is MeshInstance3D:
			art = c
			break
	if art and s.has("anim") and "pose_override" in art:
		art.set("pose_override", s.anim)
	if art and s.has("frame") and art.has_method("set_frame"):
		art.set_frame(int(s.frame))
	if art and s.has("morph"):
		var t := float(s.morph)
		var o2: WorldObj = null
		for o in host.loader.objects:
			if o.root == node:
				o2 = o
		if o2 and o2.model:
			# the engine's morph (WorldObj.set_morph_frame): blended hull + the art's set_morph
			var dst_name := String(s.get("morph_dst", ""))
			if dst_name != "":
				o2.morph_src = o2.model
				o2.morph_dst = Model3D.load_model(dst_name.to_upper() + ".3D")
				o2.set_morph_frame(t * 32.0)
		elif art.has_method("set_morph"):
			art.set_morph(t, "", "")
	var dist := float(s.get("dist", 6.0))
	var h := float(s.get("h", 1.5))
	var yaw := deg_to_rad(float(s.get("yaw", 20.0)))
	var aim := float(s.get("aim", 0.8))
	var b := node.global_transform.basis.orthonormalized()
	b = Basis(Vector3.UP, b.get_euler().y)
	var local := Vector3(sin(yaw) * dist, 0, -cos(yaw) * dist)
	var base := node.global_position
	var p := base + b * local
	p.y = base.y + h
	cam.fov = float(s.get("fov", 60.0))
	cam.current = true
	_hide_layers(host)
	for k in int(s.get("frames", 24)):
		cam.global_position = p
		cam.look_at(base + Vector3(0, aim, 0) + b * Vector3(float(s.get("aim_x", 0.0)), 0, 0), Vector3.UP)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var file := "age_art_g2_%s%s_%s.png" % [String(s.name).to_lower(), String(s.get("tag", "")), suffix]
	var path := out.path_join(file)
	if path.begins_with("res://"):
		path = ProjectSettings.globalize_path(path)
	img.save_png(path)
	print("saved ", path)
	if s.has("spawn") and node:
		node.queue_free()
		await get_tree().process_frame
