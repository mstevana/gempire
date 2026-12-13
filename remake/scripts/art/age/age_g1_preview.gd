extends Node3D
## AGE art preview (group 1 of the AGE art pass): each model's original (left: the AGE model flat in its level's
## VGA palette, or a sprite's sharpest frame) next to its remake art (right), in daylight on the level's ground.
##   ./godot_bg.sh --path . --quit-after 400 res://scripts/art/age/age_g1_preview.tscn -- --game=age --sandbox
##       --models=BAR,CASINO [--level=M1_00] [--mode=pair|art|orig] [--yaw=35 --pitch=18 --dist=1.0]
##       [--pose=idle|move|wind|hit|dead|sheet] [--t=1.0] [--gap=1.5] [--lift=0] --screenshot=C:/x.png
## `--pose=sheet` shows the sprite models' five animation states side by side (idle, move, wind-up, hit, death).

var _args := {}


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
	var names := String(_args.get("models", "BAR")).to_upper().split(",", false)
	var mode: String = _args.get("mode", "pair")
	var pose: String = _args.get("pose", "idle")
	var gap := float(_args.get("gap", "1.5"))
	var lift := float(_args.get("lift", "0"))
	var x := 0.0
	var total := AABB()
	var first := true
	for n in names:
		var file := AgeG1Build_model_file(n)
		var m := Model3D.load_model(file)
		var items: Array = []
		if mode != "art":
			if m and m.is_sprite():
				var b := SpriteBillboard.create(m)
				items.append(b)
			elif m:
				var mi := MeshInstance3D.new()
				mi.mesh = m.build_mesh()
				mi.material_override = pal.material(false)
				items.append(mi)
		if mode != "orig":
			var path := Game.def.art_scene(n)
			if ResourceLoader.exists(path):
				var states := ["idle"] if pose != "sheet" else ["idle", "move", "wind", "hit", "dead"]
				for s in states:
					var a: Node3D = (load(path) as PackedScene).instantiate()
					if a.has_method("_animate"):
						a.set("pose_override", _pose(s))
					items.append(a)
		for it: Node3D in items:
			var box := _box(it, m)
			var w := maxf(box.size.x, 0.3)
			it.position = Vector3(-x - box.end.x, lift, 0)   # seen from the front (-Z): left to right
			add_child(it)
			var b2 := AABB(box.position + it.position, box.size)
			total = b2 if first else total.merge(b2)
			first = false
			x += w + gap
	_camera(total)
	Screenshot.maybe_capture(self, int(_args.get("frames", "30")))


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


static func AgeG1Build_model_file(n: String) -> String:
	for ext in [".3D", ".3DB"]:
		if FileAccess.file_exists(Model3D.model_dir() + n + ext):
			return n + ext
	return n + ".3D"


func _box(it: Node3D, m: Model3D) -> AABB:
	if m and not m.is_sprite():
		return m.aabb()
	var h := 1.8
	if m and m.is_sprite():
		var info: Dictionary = SpriteBillboard._sprites().get(m.name.to_upper(), {})
		var fr: Array = info.get("frames", [])
		if not fr.is_empty():
			var sz: Array = fr[0].get("size", [56, 66])
			h = float(sz[1]) * float(fr[0].get("max_depth", 85)) / 200.0 * Model3D.unit_scale
			return AABB(Vector3(-h * float(sz[0]) / float(sz[1]) * 0.5, 0, -0.5), Vector3(h * float(sz[0]) / float(sz[1]), h, 1.0))
	return AABB(Vector3(-0.6, 0, -0.6), Vector3(1.2, h, 1.2))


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
	sun.rotation_degrees = Vector3(-48, float(_args.get("sun", "-35")), 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	var gc := pal.color(0xF8)
	gm.albedo_color = gc.lerp(Color(0.45, 0.42, 0.38), float(_args.get("ground_mix", "0.85")))
	gm.roughness = 0.95
	g.material_override = gm
	g.position.y = -0.002
	add_child(g)


func _camera(box: AABB) -> void:
	var cam := Camera3D.new()
	var c := box.get_center()
	var r := maxf(box.size.length() * 0.6, 0.6) * float(_args.get("dist", "1.0"))
	var yaw := deg_to_rad(float(_args.get("yaw", "25")))
	var pitch := deg_to_rad(float(_args.get("pitch", "15")))
	cam.position = c + Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)) * r * 1.6
	cam.fov = float(_args.get("fov", "45"))
	if _args.has("cam"):
		var v := String(_args.cam).split(",")
		cam.position = Vector3(float(v[0]), float(v[1]), float(v[2]))
	if _args.has("look"):
		var v2 := String(_args.look).split(",")
		c = Vector3(float(v2[0]), float(v2[1]), float(v2[2]))
	add_child(cam)
	cam.look_at(c, Vector3.UP)
	cam.make_current()
