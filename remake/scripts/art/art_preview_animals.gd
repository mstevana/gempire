extends Node3D
## Animal art preview + build runner (scene: res://scenes/art_preview_animals.tscn). User args (after `--`):
##   --build                    build the part meshes, creature materials, OEUF and STEAK, then quit
##   --mode=sheet               every variant of a planet in a grid, blockout next to the art (default)
##          close               a few variants, perspective close-up (--variants=0,5 --yaw= --pitch= --dist=)
##          anim                one variant in animation keys (walk cycle / hop / flap / head dip)
##          mix                 every head x every body x every locomotion (the attachment scheme)
##          ingame              the real level (WorldLoader + environment) with live animals near the start
##   --world=1|4                variants of MONDE<w>B (default 4)
##   --variants=0,3,7 | --range=0-35   subset;  --art-only  hide the blockouts;  --cols=N
##   --walk=1.2                 make every creature walk (m/s) in sheet/close modes
##   --tint=7                   FX tint (EGA colour) on every second creature, as main.gd apply_fx does
##   --outline=15               FX outline (bits 1/12, EGA colour) on every creature, as main.gd apply_fx does
##                              (--outline_rest=1: the old rest-pose shell, for comparison)
##   --screenshot=C:/x.png      (always pass --quit-after)

const AnimalArt := preload("res://scripts/art/animal_art.gd")
const AnimalParts := preload("res://scripts/art/animal_parts.gd")
const EnvArt := preload("res://scripts/art/environment_art.gd")
const ArtBuilder := preload("res://scripts/art/art_builder.gd")
const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Mats := preload("res://scripts/art/materials.gd")
const ModelsAnimals := preload("res://scripts/art/models_animals.gd")

var _args := {}
var _movers := []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if _args.has("build"):
		_build()
		get_tree().quit()
		return
	if _args.has("bench"):
		_bench()
		get_tree().quit()
		return
	var world := int(_args.get("world", "4"))
	var mode: String = _args.get("mode", "sheet")
	if mode == "ingame":
		_ingame(world)
	else:
		_studio(world, mode)
	Screenshot.maybe_capture(self, int(_args.get("frames", "40")))


func _build() -> void:
	var t0 := Time.get_ticks_msec()
	Mats.build_all(false)
	AnimalArt.build_all()
	for n in ModelsAnimals.MODELS:
		var kit := MeshKit.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(n)
		var scr: GDScript = ModelsAnimals
		var opts = scr.call(ModelsAnimals.MODELS[n], kit, rng)
		ArtBuilder.save_model(n, kit, opts if opts is Dictionary else {})
	# per-combination sizes
	var worst := 0
	for w in [1, 4]:
		for v in variants(w):
			worst = maxi(worst, AnimalArt.tris(AnimalArt.combo_mesh(v.models)))
	print("animals: built in %d ms, worst combination %d triangles" % [Time.get_ticks_msec() - t0, worst])


## Timing of the runtime path: first build of each combination (merge), cached builds, rig update.
func _bench() -> void:
	var vs := variants(4)
	var t0 := Time.get_ticks_usec()
	var nodes := []
	for i in 8:
		nodes.append(AnimalArt.build(vs[i * 9]))
	var t1 := Time.get_ticks_usec()
	for i in 8:
		nodes.append(AnimalArt.build(vs[i * 9]))
	var t2 := Time.get_ticks_usec()
	for n in nodes:
		add_child(n)
		(n as Node3D).position = Vector3(randf() * 10, 0, randf() * 10)
	var t3 := Time.get_ticks_usec()
	for f in 100:
		for n in nodes.slice(0, 8):
			n._process(0.016)
	var t4 := Time.get_ticks_usec()
	print("bench: 8 first builds %.1f ms (incl. part loads + merges), 8 cached builds %.2f ms, rig update %.3f ms / frame for 8 animals" % [(t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t4 - t3) / 100000.0])
	var t5 := Time.get_ticks_usec()
	for part in ["TETE05", "CORPS03", "PIEDSA"]:
		AnimalArt.build_part(part)
	print("bench: procedural fallback (no .res) %.1f ms for 3 parts" % ((Time.get_ticks_usec() - t5) / 1000.0))


static func variants(world: int) -> Array:
	var f := FileAccess.open("res://data/worlds/MONDE%dB_entities.json" % world, FileAccess.READ)
	if f == null:
		return []
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	return d.get("animal_variants_e", [])


func _select(all: Array) -> Array:
	var out := []
	if _args.has("variants"):
		for s in String(_args.variants).split(",", false):
			var i := int(s)
			if i >= 0 and i < all.size():
				out.append([i, all[i]])
	elif _args.has("range"):
		var r := String(_args.range).split("-")
		for i in range(int(r[0]), mini(int(r[1]) + 1, all.size())):
			out.append([i, all[i]])
	else:
		for i in all.size():
			out.append([i, all[i]])
	return out


func _studio(world: int, mode: String) -> void:
	var d: Dictionary = EnvArt.build(int(_args.get("planet", str(world))), Vector3.ZERO, 200.0)
	var we := WorldEnvironment.new()
	we.environment = d.environment
	add_child(we)
	add_child(d.sun)
	if _args.has("studio"):
		# neutral lighting to judge materials: clear sky, warm key sun
		var env := Environment.new()
		env.background_mode = Environment.BG_SKY
		env.sky = Sky.new()
		var sm := ProceduralSkyMaterial.new()
		env.sky.sky_material = sm
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.8
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.ssao_enabled = true
		env.glow_enabled = true
		we.environment = env
		(d.sun as DirectionalLight3D).rotation = Vector3(deg_to_rad(-40), deg_to_rad(30), 0)
		(d.sun as DirectionalLight3D).light_energy = 1.4
		(d.sun as DirectionalLight3D).shadow_enabled = true
	var sel := _select(variants(world))
	var items := []   # [label, variant or null, pose]
	if mode == "mix":
		var hs := String(_args.get("heads", "TETE01,TETE03,TETE05,TETE07,TETE09,TETE11")).split(",")
		var bs := String(_args.get("bodies", "CORPS01,CORPS02,CORPS03,CORPS04")).split(",")
		var ls := String(_args.get("locos", "PATTES01,PIEDSA,AILES02")).split(",")
		for h in hs:
			for b in bs:
				for l in ls:
					items.append(["%s %s %s" % [h, b, l], {"models": [h + ".3D", b + ".3D", l + ".3D"], "behaviour_mode": 0}, {}])
	elif mode == "anim":
		var v: Dictionary = sel[0][1]
		var keys := [
			["rest", {}], ["walk 0", {"phase": 0.0, "gait": 1.0}], ["walk .25", {"phase": 0.25, "gait": 1.0}],
			["walk .5", {"phase": 0.5, "gait": 1.0}], ["walk .75", {"phase": 0.75, "gait": 1.0}],
			["head dip", {"dip": float(AnimalParts.HEAD_DIP.get(AnimalParts.canonical(v.models[0]), 0.6)), "jaw": 1.0}],
			["tuck 1", {"tuck": 1.0}], ["push", {"tuck": -0.45}], ["flap up", {"flap": 0.75, "flap_amount": 1.0}],
			["flap down", {"flap": 0.25, "flap_amount": 1.0}], ["glide", {"flap_amount": 0.0}]]
		var which: String = _args.get("keys", "all")
		for kk in keys:
			var is_walk: bool = String(kk[0]).begins_with("walk") or kk[0] == "rest"
			if (which == "walk" and not is_walk) or (which == "misc" and is_walk):
				continue
			var p: Dictionary = kk[1]
			p["still"] = true
			items.append([kk[0], v, p])
	else:
		for s in sel:
			var v: Dictionary = s[1]
			var names := PackedStringArray()
			for m in v.models:
				names.append(String(m).get_basename())
			items.append(["%d: %s g%d" % [s[0], " ".join(names), int(v.get("behaviour_mode", 0))], v, {}])
	var pair := mode == "sheet" and not _args.has("art-only")
	var cell := Vector2(7.2 if pair else (3.0 if mode == "anim" else 4.2), 5.2)
	var pitch0 := deg_to_rad(float(_args.get("pitch", "32")))
	var cols := items.size()
	var close := mode == "close" or mode == "anim" or _args.has("persp")
	if not close:
		# fill a 16:9 frame: minimise the ortho size over the column count
		var best := INF
		for c in range(1, items.size() + 1):
			var rows := ceili(items.size() / float(c))
			var sz := maxf(rows * cell.y * sin(pitch0) + 3.2 * cos(pitch0) + 1.0, c * cell.x / (16.0 / 9.0))
			if sz < best:
				best = sz
				cols = c
	cols = int(_args.get("cols", str(cols)))
	var total := AABB()
	var first := true
	var yaw := deg_to_rad(float(_args.get("face", "55")))
	for i in items.size():
		var it: Array = items[i]
		var cx := (i % cols) * cell.x
		var cz := (i / cols) * cell.y
		var origin := Vector3(cx, 0, cz)
		var v: Dictionary = it[1]
		if pair:
			var bo := MeshInstance3D.new()
			bo.mesh = AnimalArt.merged_model(v.models).build_mesh()
			bo.material_override = Palette.blockout_material
			bo.position = origin + Vector3(-1.6, 0, 0)
			bo.rotation.y = yaw
			add_child(bo)
		var a := AnimalArt.build(v)
		a.position = origin + (Vector3(1.8, 0, 0) if pair else Vector3.ZERO)
		a.rotation.y = yaw
		add_child(a)
		if not (it[2] as Dictionary).is_empty():
			a.pose(it[2])
		elif _args.has("walk"):
			a.set_motion(float(_args.walk))
		if _args.has("tint") and i % 2 == 1:
			FxTint.apply(a, Palette.color(int(_args.tint)), true)   # what main.gd apply_fx does (FX 3/6/7/8/9)
		if _args.has("outline"):   # what main.gd apply_fx does (FX 1/12)
			var om := ShaderMaterial.new()
			var plain: Shader = load("res://shaders/fx_outline.gdshader")
			om.shader = plain if _args.has("outline_rest") else FxTint.outline_shader(a, plain)
			om.set_shader_parameter("color", Palette.color(int(_args.outline)))
			(a.get_node("Detail") as GeometryInstance3D).material_overlay = om
		var label := Label3D.new()
		label.text = it[0]
		label.pixel_size = float(_args.get("label", "0.006"))
		label.position = origin + Vector3(0, 2.9, 1.0)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.outline_size = 6
		add_child(label)
		var b := AABB(origin + Vector3(-cell.x * 0.5, 0, -cell.y * 0.4), Vector3(cell.x, 3.2, cell.y * 0.8))
		total = b if first else total.merge(b)
		first = false
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(total.size.x + 60, total.size.z + 60)
	ground.mesh = plane
	if d.get("ground_material"):
		ground.material_override = d.ground_material
	ground.position = Vector3(total.get_center().x, -0.002, total.get_center().z)
	add_child(ground)
	var cam := Camera3D.new()
	var cyaw := deg_to_rad(float(_args.get("yaw", "0")))
	var pitch := deg_to_rad(float(_args.get("pitch", "32" if not close else "12")))
	var dir := Vector3(sin(cyaw) * cos(pitch), sin(pitch), cos(cyaw) * cos(pitch))
	var target := total.get_center() + Vector3(0, float(_args.get("ty", "0")), 0)
	add_child(cam)
	if close:
		cam.fov = 35
		target.y = 1.1 + float(_args.get("ty", "0"))
		var dist := (maxf(total.size.x, 4.0) * 0.5 / tan(deg_to_rad(cam.fov * 0.5 * 16.0 / 9.0)) + 2.0) * float(_args.get("dist", "1.0"))
		cam.look_at_from_position(target + dir * dist, target)
	else:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		var aspect := 16.0 / 9.0
		cam.size = maxf(total.size.z * sin(pitch) + 3.2 * cos(pitch) + 1.0, total.size.x / aspect) * 1.02 * float(_args.get("dist", "1.0"))
		cam.look_at_from_position(target + dir * 150.0, target)
	cam.far = 1000
	cam.make_current()


func _ingame(world: int) -> void:
	GameState.load_planet(world)
	var loader := WorldLoader.new()
	add_child(loader)
	loader.load_world("res://data/worlds/MONDE%d.json" % world)
	var d: Dictionary = EnvArt.build(world)
	var we := WorldEnvironment.new()
	we.environment = d.environment
	add_child(we)
	add_child(d.sun)
	EnvArt.dress_world(world, loader, d)
	var st: Transform3D = loader.player_start
	var eye := Vector3(st.origin.x, 1.6, st.origin.z)
	var fwd := -st.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	if _args.has("turn"):
		fwd = fwd.rotated(Vector3.UP, deg_to_rad(float(_args.turn)))
	eye += fwd * float(_args.get("advance", "0"))
	if _args.has("eye"):
		var e := String(_args.eye).split(",")
		eye = Vector3(float(e[0]), 1.6, float(e[1]))
	var right := fwd.cross(Vector3.UP)
	var all := variants(world)
	var sel := _select(all) if (_args.has("variants") or _args.has("range")) else []
	if sel.is_empty():
		for i in [0, 9, 20, 33, 47, 70]:
			if i < all.size():
				sel.append([i, all[i]])
	var n := sel.size()
	for i in n:
		var v: Dictionary = sel[i][1]
		var body := StaticBody3D.new()   # like ai/animals.gd: the creature node hangs under a body
		var a := AnimalArt.build(v)
		body.add_child(a)
		var f := (float(i) / maxf(n - 1, 1)) - 0.5
		var dist := float(_args.get("dist", "9")) + absf(f) * 4.0
		body.position = eye + fwd * dist + right * f * float(_args.get("spread", "12"))
		body.position.y = 0.0
		body.look_at(eye * Vector3(1, 0, 1) + Vector3(0, 0, 0), Vector3.UP)
		body.rotate_y(-PI / 2 + randf_range(-0.9, 0.9))   # -X is the creature's front
		add_child(body)
		if i % 2 == 0:
			_movers.append([body, 1.3 if AnimalParts.KIND.get(AnimalParts.canonical(v.models[2])) != "hop" else 0.8, i])
	var cam := Camera3D.new()
	cam.fov = float(_args.get("fov", "60"))
	cam.far = 3000
	add_child(cam)
	cam.look_at_from_position(eye, eye + fwd * 10.0 + Vector3(0, -0.8, 0))
	cam.make_current()


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for m in _movers:
		var b: Node3D = m[0]
		# walk forward along -X, hoppers bounce like the original gait 2 (up to 20 units)
		b.position += -b.global_basis.x * float(m[1]) * delta
		b.rotate_y(0.15 * delta)
		if float(m[1]) < 1.0:
			b.position.y = absf(sin(t * 2.2 + m[2])) * 1.2
