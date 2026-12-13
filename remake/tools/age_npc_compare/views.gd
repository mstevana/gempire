extends Node3D
## AGE NPC pass 3: batch renders of sprite Beings' remakes, one Godot run for many models (front, 3/4, pose strip).
##   ./godot_bg.sh --path . --quit-after 99999 res://tools/age_npc_compare/views.tscn -- --game=age --sandbox
##       --models=CRABE,ALIEN --out=C:/dir --tag=r1 [--views=front,q34,poses] [--level=M1_00]
## -> <out>/<M>_<tag>_front.png, _q34.png (camera 6 m away at 1.0 m height, fov 21: 2.224 m of view height at the
## model; q34 turned 35 degrees round it to the model's -X side... i.e. the camera's right), _poses.png (the
## original billboard + idle, move, wind-up, hit, death). Each model alone at the origin, front = -Z, idle pose t 1.3.

var _args := {}
const DIST := 6.0
const FOV := 21.0
const EYE := 1.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv := a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1]
	var level: String = _args.get("level", "M1_00")
	var pal := AgePalette.for_level(level)
	Model3D.vga_palette = pal.colors
	Model3D.vga_material = pal.material(false)
	SpriteBillboard.classic = false
	_environment(pal)
	_run.call_deferred()


func _run() -> void:
	var names := String(_args.get("models", "CRABE")).to_upper().split(",", false)
	var views := String(_args.get("views", "front,q34,poses")).split(",", false)
	var out: String = _args.get("out", "C:/tmp")
	var tag: String = _args.get("tag", "x")
	var cam := Camera3D.new()
	cam.fov = FOV
	add_child(cam)
	cam.make_current()
	for n in names:
		var path := Game.def.art_scene(n)
		if not ResourceLoader.exists(path):
			push_warning("no art " + n)
			continue
		var ps := load(path) as PackedScene
		for v in views:
			var items: Array[Node3D] = []
			if v == "poses":
				var m := Model3D.load_model(n + ".3D")
				if m and m.is_sprite():
					items.append(SpriteBillboard.create(m))
				for s in ["idle", "move", "wind", "hit", "dead"]:
					var a: Node3D = ps.instantiate()
					a.set("pose_override", _pose(s))
					items.append(a)
				var x := 0.0
				for it in items:
					it.position = Vector3(-x, 0, 0)
					add_child(it)
					x += 1.9
				var cx := -(x - 1.9) * 0.5
				cam.fov = 30.0
				cam.position = Vector3(cx, 2.2, -14.0)
				cam.look_at(Vector3(cx, 0.8, 0), Vector3.UP)
			else:
				var a: Node3D = ps.instantiate()
				a.set("pose_override", _pose("idle"))
				items.append(a)
				add_child(a)
				var yaw := deg_to_rad(35.0) if v == "q34" else 0.0
				cam.fov = FOV
				cam.position = Vector3(sin(yaw) * DIST, EYE, -cos(yaw) * DIST)
				cam.look_at(Vector3(0, EYE, 0), Vector3.UP)
			for i in 40:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s_%s.png" % [out, n, tag, v])
			for it in items:
				it.queue_free()
			await get_tree().process_frame
	get_tree().quit()


func _pose(s: String) -> Dictionary:
	var t := float(_args.get("t", "1.3"))
	match s:
		"move":
			return {"move": 1.0, "t": t}
		"wind":
			return {"wind": 1.0, "t": t}
		"hit":
			return {"hit": 0.5, "t": t}
		"dead":
			return {"dead": 1.0, "t": t}
	return {"t": t}


func _environment(pal: AgePalette) -> void:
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
	gm.albedo_color = pal.color(0xF8).lerp(Color(0.45, 0.42, 0.38), 0.85)
	gm.roughness = 0.95
	g.material_override = gm
	g.position.y = -0.002
	add_child(g)
