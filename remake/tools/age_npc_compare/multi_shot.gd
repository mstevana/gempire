extends Node3D
## AGE NPC model pass 3: renders many models in ONE Godot run (one window), each alone at the origin, from a fixed
## camera at a known scale, so the pictures can be composed against the sprite frames / original .3D.
##   ./godot_bg.sh --path . res://tools/age_npc_compare/multi_shot.tscn -- --game=age --sandbox \
##       --models=GORE,ROBOT1 --out=C:/work --tag=r1 [--views=0,35] [--orig=1] [--strip=1] [--span=1.76] [--level=M1_00]
## Per model and view: <out>/<M>_<tag>_<yaw>.png (the remake turned by yaw; camera at (0, span/2, -d), fov 20, the
## vertical frame = span metres). --orig=1 also renders the original model (polygon models; F2 look) as
## <M>_orig_<yaw>.png. --strip=1 adds <M>_<tag>_strip.png: the original | idle | move | wind-up | hit | death.
## Prints "tris <M> <n>" (triangles of all the remake's meshes, LOD 0).

var _args := {}
var _pal: AgePalette


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv := a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1]
	_pal = AgePalette.for_level(String(_args.get("level", "M1_00")))
	Model3D.vga_palette = _pal.colors
	Model3D.vga_material = _pal.material(false)
	SpriteBillboard.classic = false
	_environment()
	_run.call_deferred()


func _run() -> void:
	var out := String(_args.get("out", "user://"))
	var tag := String(_args.get("tag", "r"))
	var views := String(_args.get("views", "0")).split(",", false)
	var spans := {}
	for s in String(_args.get("spans", "")).split(",", false):
		var kv := s.split(":")
		spans[kv[0].to_upper()] = float(kv[1])
	var cam := Camera3D.new()
	cam.fov = 20.0
	add_child(cam)
	cam.make_current()
	for n in String(_args.get("models", "GORE")).to_upper().split(",", false):
		var span := float(spans.get(n, float(_args.get("span", "1.76"))))
		var d := span * 0.5 / tan(deg_to_rad(10.0))
		cam.position = Vector3(0, span * 0.5 - 0.03 * span, -d)
		cam.look_at(Vector3(0, cam.position.y, 0), Vector3.UP)
		var file := _model_file(n)
		var m := Model3D.load_model(file)
		var path := Game.def.art_scene(n)
		if not ResourceLoader.exists(path):
			print("missing art ", n)
			continue
		var ps: PackedScene = load(path)
		for v in views:
			var a: Node3D = ps.instantiate()
			if a.has_method("_animate"):
				a.set("pose_override", {"t": 1.3})
			a.rotation_degrees.y = float(v)
			add_child(a)
			if a.has_method("set_anim_state"):
				a.call("set_anim_state", "idle", 0.5)
			await _shot("%s/%s_%s_%s.png" % [out, n, tag, v])
			if v == views[0]:
				print("tris %s %d" % [n, _tris(a)])
			a.queue_free()
			if _args.get("orig", "0") == "1" and m and not m.is_sprite():
				var mi := MeshInstance3D.new()
				mi.mesh = m.build_mesh()
				mi.material_override = _pal.material(false)
				mi.rotation_degrees.y = float(v)
				add_child(mi)
				await _shot("%s/%s_orig_%s.png" % [out, n, v])
				mi.queue_free()
		if _args.get("strip", "0") == "1":
			await _strip(n, m, ps, "%s/%s_%s_strip.png" % [out, n, tag], span)
	get_tree().quit()


func _strip(n: String, m: Model3D, ps: PackedScene, file: String, span: float) -> void:
	var items: Array[Node3D] = []
	if m and m.is_sprite():
		items.append(SpriteBillboard.create(m))
	elif m:
		var mi := MeshInstance3D.new()
		mi.mesh = m.build_mesh()
		mi.material_override = _pal.material(false)
		items.append(mi)
	for s in [{"t": 1.3}, {"move": 1.0, "t": 1.3}, {"wind": 1.0, "t": 1.3}, {"hit": 0.5, "t": 1.3}, {"dead": 1.0, "t": 1.3}]:
		var a: Node3D = ps.instantiate()
		if a.has_method("_animate"):
			a.set("pose_override", s)
		items.append(a)
	var w := span * 0.95
	var total := w * items.size()
	var g3 := ["idle", "move", "attack", "hit", "death"]
	var g3t := [0.5, 1.0, 1.0, 0.5, 1.0]
	for i in items.size():
		items[i].position = Vector3(total * 0.5 - w * (i + 0.5), 0, 0)
		add_child(items[i])
		var j := i - (items.size() - 5)
		if j >= 0 and items[i].has_method("set_anim_state"):
			items[i].call("set_anim_state", g3[j], g3t[j])
	var cam := get_viewport().get_camera_3d()
	var keep := cam.transform
	var d := total * 0.5 / tan(deg_to_rad(10.0)) / (16.0 / 9.0) * 1.05
	cam.position = Vector3(0, span * 0.5, -maxf(d, span * 0.5 / tan(deg_to_rad(10.0))))
	cam.look_at(Vector3(0, span * 0.5, 0), Vector3.UP)
	await _shot(file)
	cam.transform = keep
	for it in items:
		it.queue_free()


func _shot(file: String) -> void:
	for i in int(_args.get("frames", "24")):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(file)


func _tris(n: Node) -> int:
	var t := 0
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mesh: Mesh = (n as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			if idx != null and (idx as PackedInt32Array).size() > 0:
				t += (idx as PackedInt32Array).size() / 3
			else:
				t += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	for c in n.get_children():
		t += _tris(c)
	return t


static func _model_file(n: String) -> String:
	for ext in [".3D", ".3DB"]:
		if FileAccess.file_exists(Model3D.model_dir() + n + ext):
			return n + ext
	return n + ".3D"


func _environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.3, 0.45, 0.7)
	sm.sky_horizon_color = Color(0.72, 0.74, 0.76)
	sm.ground_horizon_color = Color(0.5, 0.48, 0.44)
	sm.ground_bottom_color = Color(0.3, 0.28, 0.25)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.glow_enabled = true
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, float(_args.get("sun", "155")), 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = _pal.color(0xF8).lerp(Color(0.45, 0.42, 0.38), 0.85)
	gm.roughness = 0.95
	g.material_override = gm
	g.position.y = -0.002
	add_child(g)
