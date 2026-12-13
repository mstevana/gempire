extends Node3D
## AGE art group 4 preview: per model a 2x2 sheet of four views (front 3/4, back 3/4, side, top) with the
## original model (flat, in the level's VGA palette) on the left and the remake art on the right.
## Run (windowed, from remake/):
##   ./godot_bg.sh --path . res://tests/age_art_g4_preview.tscn --quit-after 20000 -- --game=age --sandbox
##     --models=VIADUC,SAPIN [--level=M1_00] [--mode=pair|art|blockout] [--out=dir] [--anim=idle|move|attack|hit|death]
##     [--anim_t=0.4] [--classic] [--views=4|1] [--yaw=30 --pitch=20 (views=1)]

var out := "C:/tmp/"
var mode := "pair"
var level := "M1_00"
var anim := ""
var anim_t := 0.4
var views := 4
var yaw1 := 30.0
var pitch1 := 18.0
var classic := false
var zoom := 1.0
var palette: AgePalette
var cam: Camera3D


func _ready() -> void:
	var models := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--models="):
			models = a.substr(9).to_upper().split(",", false)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--mode="):
			mode = a.substr(7)
		elif a.begins_with("--level="):
			level = a.substr(8).to_upper()
		elif a.begins_with("--anim="):
			anim = a.substr(7)
		elif a.begins_with("--anim_t="):
			anim_t = float(a.substr(9))
		elif a.begins_with("--views="):
			views = int(a.substr(8))
		elif a.begins_with("--yaw="):
			yaw1 = float(a.substr(6))
		elif a.begins_with("--pitch="):
			pitch1 = float(a.substr(8))
		elif a.begins_with("--zoom="):
			zoom = float(a.substr(7))
		elif a == "--classic":
			classic = true
	palette = AgePalette.for_level(level)
	Model3D.vga_palette = palette.colors
	Model3D.vga_material = palette.material(true)
	SpriteBillboard.classic = classic
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.35, 0.45, 0.6)
	sky.sky_horizon_color = Color(0.75, 0.72, 0.68)
	sky.ground_horizon_color = Color(0.5, 0.46, 0.4)
	sky.ground_bottom_color = Color(0.25, 0.23, 0.2)
	e.sky.sky_material = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.1
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.42, 0.4, 0.36)
	gm.roughness = 0.95
	pm.material = gm
	ground.mesh = pm
	ground.position.y = -0.002
	add_child(ground)
	cam = Camera3D.new()
	cam.fov = 40
	cam.near = 0.02
	cam.far = 1000
	add_child(cam)
	cam.current = true
	await get_tree().process_frame
	for m in models:
		await _model(m)
	get_tree().quit(0)


func _blockout(name: String) -> Node3D:
	var m := Model3D.load_model(name + ".3D")
	if m == null:
		return Node3D.new()
	if m.is_sprite():
		var b := SpriteBillboard.create(m)
		return b
	var mi := MeshInstance3D.new()
	mi.mesh = m.build_mesh()
	mi.material_override = palette.material(false)
	return mi


func _model(name: String) -> void:
	var m := Model3D.load_model(name + ".3D")
	var box := m.aabb() if m and not m.is_sprite() else AABB(Vector3(-0.8, 0, -0.8), Vector3(1.6, 2.2, 1.6))
	var size := maxf(box.size.x, maxf(box.size.y, box.size.z))
	size = maxf(size, 0.3)
	var gap := size * 0.65 + box.size.x * 0.5
	var nodes := []
	if mode != "art":
		var b := _blockout(name)
		add_child(b)
		b.position.x = -gap if mode == "pair" else 0.0
		nodes.append(b)
	if mode != "blockout":
		var path := Game.def.art_scene(name + ".3D")
		if ResourceLoader.exists(path):
			var a: Node3D = (load(path) as PackedScene).instantiate()
			add_child(a)
			a.position.x = gap if mode == "pair" else 0.0
			if a.has_method("set_classic_look"):
				a.set_classic_look(classic)
			if anim != "":
				_pose(a, anim, anim_t)
			nodes.append(a)
		else:
			print("no art for ", name)
	var centre := box.get_center()
	centre.x = 0.0
	var span := size + (gap * 2.0 if mode == "pair" else 0.0)
	var dist := span * 1.25 / tan(deg_to_rad(cam.fov * 0.5)) * 0.4 / zoom
	var vs := [[30.0, 18.0], [210.0, 22.0], [95.0, 4.0], [0.0, 80.0]] if views == 4 else [[yaw1, pitch1]]
	var tiles := []
	for v in vs:
		var yaw := deg_to_rad(v[0])
		var pitch := deg_to_rad(v[1])
		var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
		cam.global_position = centre + dir * dist
		cam.look_at(centre, Vector3.UP if v[1] < 80.0 else Vector3.FORWARD)
		for k in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		tiles.append(get_viewport().get_texture().get_image())
	var img: Image = tiles[0]
	if tiles.size() == 4:
		var w := img.get_width() / 2
		var h := img.get_height() / 2
		var sheet := Image.create(w * 2, h * 2, false, img.get_format())
		for i in 4:
			var t: Image = tiles[i]
			t.resize(w, h, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(t, Rect2i(0, 0, w, h), Vector2i((i % 2) * w, (i / 2) * h))
		img = sheet
	var file := out.path_join("%s%s%s.png" % [name.to_lower(), "_" + anim if anim != "" else "", "_classic" if classic else ""])
	img.save_png(file)
	print("saved ", file)
	for n in nodes:
		n.queue_free()
	await get_tree().process_frame


## Poses an art root for state s at phase t: group 4's rig (set_anim_state) or the shared sprite root
## (age_g1_being.gd pose_override: move / wind / hit / dead).
static func _pose(a: Node, s: String, t: float) -> void:
	if a.has_method("set_anim_state"):
		a.set_anim_state(s, t)
	elif "pose_override" in a:
		var d := {"t": 1.3}
		match s:
			"move": d["move"] = 1.0
			"attack": d["wind"] = 1.0
			"hit": d["hit"] = 0.5
			"death": d["dead"] = 1.0
		a.set("pose_override", d)
