extends Node
## Screenshots of AGE art group 4 (art/README.md "AGE art", group 4) in the real AGE levels: each shot builds
## the level in AgeMain (manual, scripts off, gameplay paused, remake look unless "classic"), places a free
## camera around a placed object (or a spawned copy of a model) and saves a PNG. HUD layers are hidden.
## Run (windowed, from remake/):
##   ./godot_bg.sh --path . res://tests/age_art_g4_shot.tscn --quit-after 60000 -- --game=age --sandbox
##     --spec=<shots.json> [--out=dir] [--only=NAME,NAME] [--suffix=before|after]
## shots.json: [{"name": "VIADUC", "tag": "", "level": "M1_00", "obj": 12 | "model": "SAPIN" (first placed one) |
##   "spawn": {"model": "TNT", "at": [x, y, z] (original units; omitted = near the player start), "yaw": deg},
##   "dist": m, "h": m, "yaw": deg (0 = in front of the model, its -Z side), "aim": m (look-at height),
##   "fov": deg, "classic": bool, "clock": 0..359, "anim": "idle|move|attack|hit|death" (art roots with
##   set_anim_state), "raise": {"id": 605, "units": 35} (every object with that id moved up, e.g. the PONT01
##   bridge lifts; later shots without it put them back)}, ...]. File: <out>/age_art_g4_<name lower><tag>_<suffix>.png.

var out := "res://art/screenshots/"
var suffix := "after"
var host: AgeMain
var _level := ""
var _classic := false
var cam: Camera3D
var _raised: Array = []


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
	await get_tree().process_frame
	if suffix == "before":
		# the state before the art pass: every group-4 model drawn without its art scene (blockout / billboard)
		var over := {}
		for n in preload("res://scripts/art/age/age_g4_build.gd").catalog():
			over[String(n) + ".3D"] = "res://none_%s.tscn" % String(n).to_lower()
			over[String(n)] = over[String(n) + ".3D"]
		var am: Dictionary = Game.def.art_map.duplicate(true)
		var models: Dictionary = am.get("models", {})
		models.merge(over, true)
		am["models"] = models
		Game.def.art_map = am
	(Game.state() as AgeState).new_game()
	var shots = JSON.parse_string(FileAccess.get_file_as_string(spec))
	if not shots is Array:
		push_error("age_art_g4_shot: bad spec %s" % spec)
		get_tree().quit(1)
		return
	# group by level so each level is built once (and per look)
	shots.sort_custom(func(a, b): return String(a.level) + str(a.get("classic", false)) < String(b.level) + str(b.get("classic", false)))
	for s in shots:
		if not only.is_empty() and String(s.name).to_upper() not in only:
			continue
		await _take(s)
	get_tree().quit(0)


func _build(level: String, classic: bool, clock: int) -> void:
	if host and level == _level and classic == _classic:
		return
	if host:
		host.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	_level = level
	_classic = classic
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
	for o in _raised:
		if is_instance_valid(o.root):
			o.pos = o.init_pos
			o.sync()
	_raised.clear()
	if s.has("raise"):
		for o in host.loader.objects:
			if o.id == int(s.raise.get("id", -1)):
				o.pos = o.init_pos - Vector3(0, float(s.raise.get("units", 0)), 0)
				o.sync()
				_raised.append(o)
	var node: Node3D = null
	if s.has("obj"):
		var o: WorldObj = host.loader.objects[int(s.obj)]
		o.hidden = false
		o.in_store = false
		o.sync()
		node = o.root
	elif s.has("model"):
		for o in host.loader.objects:
			if o.model_name.get_basename() == String(s.model).to_upper() and not o.in_store:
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
		if v is MeshInstance3D and (v as MeshInstance3D).get_meta("art_replacement", false) == false:
			(v as MeshInstance3D).material_override = host.palette.material(not _classic)
		if sp.has("at"):
			holder.position = WorldLoader.to_godot(sp.at)
		else:
			var stt := host.loader.player_start
			holder.position = Vector3(stt.origin.x, stt.origin.y - host.player.eye, stt.origin.z) - stt.basis.z * 4.0
		holder.rotation.y = deg_to_rad(float(sp.get("yaw", 0)))
		if v.has_method("set_classic_look"):
			v.set_classic_look(_classic)
		node = holder
	if node == null:
		push_warning("age_art_g4_shot: nothing for %s" % s.name)
		return
	if s.has("anim"):
		var art := node.get_child(0) if node.get_child_count() > 0 else null
		if art:
			preload("res://tests/age_art_g4_preview.gd")._pose(art, String(s.anim), float(s.get("anim_t", 0.4)))
	var dist := float(s.get("dist", 6.0))
	var h := float(s.get("h", 1.5))
	var yaw := deg_to_rad(float(s.get("yaw", 20.0)))
	var aim := float(s.get("aim", 0.8))
	var b := node.global_transform.basis.orthonormalized()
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
	var file := "age_art_g4_%s%s_%s.png" % [String(s.name).to_lower(), String(s.get("tag", "")), suffix]
	var path := out.path_join(file)
	if path.begins_with("res://"):
		path = ProjectSettings.globalize_path(path)
	img.save_png(path)
	print("saved ", path)
	if s.has("spawn") and node:
		node.queue_free()
