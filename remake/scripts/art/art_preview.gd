extends Node3D
## Art preview: each model's original blockout (left) next to its realistic replacement (right).
## User args (after `--`):
##   --models=MAISON,MURH2      models to show (default: every model that has an art/ replacement)
##   --mode=pair|art|blockout   what to show (default pair)
##   --yaw=35 --pitch=18 --dist=1.0 (distance multiplier) --planet=1|2|4 (environment preset)
##   --screenshot=C:/path.png   save one frame and quit (always pass --quit-after too)
##   --morph=0,0.5,1           morphing models (doors...): blockout + art at each morph t (0 = source, 1 = dest)
##                              with --mode=art|blockout to show one of them only
##   --hatch=0,0.5,0.9          eggs (OEUF, repeat it in --models): hatching progress per art item (egg_art.gd)
##   --formec                   FORMEC01 blockout + every NPC role variant of the hover-pod, configured
##                              like the game does (formec_pod.gd configure()) with sample NPCs
##                              [--hunt=1: NPCs hunting, turrets aim at the camera] [--tint=i --tint_colour=c]
##                              [--turrets=1: one pod per weapon turret family, --cols=7 per row, --role_npc=k
##                              (sample index for the body, default 0)]
##   --outline=15               FX outline (bits 1/12, EGA colour) on every art item, as main.gd apply_fx does
##                              (FxTint.set_outline); --outline_old=1: the old overlay on Detail only, unswayed
##   --sway=0.6                 foliage wind sway (metres at the tip) of every foliage material, to check that
##                              the outline follows it
##   --lift=0.3                 raise every item by this many metres (projectiles centred on their origin)
##   --labels=0                 no name labels (small models)

const GAP := 1.5

var _args := {}
var _hatch_i := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv := a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1]
	var names: PackedStringArray
	if _args.has("models"):
		names = String(_args.models).to_upper().split(",", false)
	else:
		for f in DirAccess.get_files_at("res://art/"):
			if f.ends_with(".tscn"):
				names.append(f.get_basename().to_upper())
	var mode: String = _args.get("mode", "pair")
	var planet := int(_args.get("planet", "1"))
	_setup_environment(planet)
	if _args.has("formec") or "--formec" in OS.get_cmdline_user_args():
		_formec_lineup()
		return
	if _args.has("morph"):
		_morph_lineup(names, mode)
		return

	var x := 0.0
	var total := AABB()
	var first := true
	for n in names:
		var m := Model3D.load_model(n + ".3D")
		if m == null:
			continue
		var box := m.aabb()
		var w := maxf(box.size.x, 0.5)
		var items := []
		if mode != "art":
			items.append(["blockout", _blockout(n)])
		if mode != "blockout":
			var p := "res://art/%s.tscn" % n.to_lower()
			if ResourceLoader.exists(p):
				var inst := (load(p) as PackedScene).instantiate()
				if _args.has("hatch") and inst.has_method("set_hatch"):
					var hs := String(_args.hatch).split(",")
					var h := float(hs[mini(_hatch_i, hs.size() - 1)])
					_hatch_i += 1
					inst.set_hatch(roundi((1.0 - h) * 100.0), 100, true)
				items.append(["art", inst])
		for it in items:
			var node: Node3D = it[1]
			node.position = Vector3(x - box.position.x, float(_args.get("lift", "0")), 0)
			add_child(node)
			if it[0] == "art":
				_outline(node)
			var b := AABB(box.position + node.position, box.size)
			total = b if first else total.merge(b)
			first = false
			if _args.get("labels", "1") != "0":
				var label := Label3D.new()
				label.text = "%s (%s)" % [n, it[0]]
				label.pixel_size = 0.004 * maxf(1.0, w / 3.0)
				label.position = node.position + Vector3(box.get_center().x, box.end.y + 0.3, box.end.z)
				label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				label.no_depth_test = true
				add_child(label)
			x += w + GAP
	if first:
		total = AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
	_add_ground(total)
	_add_camera(total)
	Screenshot.maybe_capture(self, 30)


## --outline: what main.gd apply_fx does for FX bits 1/12 on an art replacement.
func _outline(node: Node3D) -> void:
	if not _args.has("outline"):
		return
	var colour := Palette.color(int(_args.outline))
	var plain: Shader = load("res://shaders/fx_outline.gdshader")
	var d := node.get_node_or_null("Detail") as GeometryInstance3D
	if _args.has("outline_old"):
		if d:
			var om := ShaderMaterial.new()
			om.shader = plain
			om.set_shader_parameter("color", colour)
			d.material_overlay = om
		return
	FxTint.set_outline(node, d if d else node as GeometryInstance3D, colour, true, plain)


func _blockout(n: String) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Model3D.load_model(n + ".3D").build_mesh()
	mi.material_override = Palette.blockout_material
	return mi


func _setup_environment(planet: int) -> void:
	if _args.has("sway"):
		for key in ["foliage", "foliage_glow"]:
			var fm = load("res://scripts/art/materials.gd").get_mat(key)
			if fm is ShaderMaterial:
				(fm as ShaderMaterial).set_shader_parameter("sway", float(_args.sway))
	var env_script := load("res://scripts/art/environment_art.gd") if ResourceLoader.exists("res://scripts/art/environment_art.gd") else null
	if env_script:
		var d: Dictionary = env_script.build(planet, Vector3.ZERO, 120.0)
		var we := WorldEnvironment.new()
		we.environment = d.environment
		add_child(we)
		add_child(d.sun)
		if d.has("backdrop"):
			add_child(d.backdrop)
		set_meta("ground_material", d.get("ground_material"))
		return
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = true
	var we2 := WorldEnvironment.new()
	we2.environment = env
	add_child(we2)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 2.6, 0)
	sun.shadow_enabled = true
	add_child(sun)


func _add_ground(total: AABB) -> void:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(total.size.x + 40, total.size.z + 40)
	mi.mesh = plane
	var gm = get_meta("ground_material") if has_meta("ground_material") else null
	if gm:
		mi.material_override = gm
	else:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.42, 0.37, 0.31)
		mi.material_override = mat
	mi.position = Vector3(total.get_center().x, -0.001, total.get_center().z)
	add_child(mi)


func _add_camera(total: AABB) -> void:
	var cam := Camera3D.new()
	cam.fov = 40
	var yaw := deg_to_rad(float(_args.get("yaw", "25")))
	var pitch := deg_to_rad(float(_args.get("pitch", "15")))
	var radius := total.size.length() * 0.5
	var dist := radius / tan(deg_to_rad(cam.fov * 0.5)) * float(_args.get("dist", "1.0")) * 0.85
	var target := total.get_center()
	if _args.has("target_y"):
		target.y = float(_args.target_y)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.far = 2000
	add_child(cam)
	cam.look_at_from_position(target + dir * dist, target)
	cam.make_current()


## Sample NPCs (from MONDE1B/2B entities) covering every FORMEC01 role variant.
const FORMEC_SAMPLES := [
	["Scarlet soldier", {"obj_index": 37, "name_str": 33, "npc_type": 1, "colour": 6, "weapon_type": 12, "armour_class": 6}],
	["Scarlet soldier", {"obj_index": 38, "name_str": 33, "npc_type": 1, "colour": 6, "weapon_type": 7, "armour_class": 1}],
	["Green soldier", {"obj_index": 281, "name_str": 33, "npc_type": 4, "colour": 5, "weapon_type": 3, "armour_class": 6}],
	["Customs officer", {"obj_index": 299, "name_str": 31, "npc_type": 3, "colour": 8, "weapon_type": 12, "armour_class": 0}],
	["Police officer", {"obj_index": 278, "name_str": 65, "npc_type": 3, "colour": 8, "weapon_type": 11, "armour_class": 6}],
	["Merchant", {"obj_index": 311, "name_str": 32, "npc_type": 6, "colour": 15, "weapon_type": 4, "armour_class": 0}],
	["Merchant", {"obj_index": 19, "name_str": 32, "npc_type": 7, "colour": 15, "weapon_type": 4, "armour_class": 0}],
	["Citizen", {"obj_index": 302, "name_str": 37, "npc_type": 0, "colour": 1, "weapon_type": 3, "armour_class": 0}],
]


func _formec_lineup() -> void:
	if _args.has("grid"):
		_formec_grid(int(_args.grid))
		return
	var gap := float(_args.get("gap", "1.9"))
	var items := [["FORMEC01 (blockout)", _blockout("FORMEC01"), {}]]
	var cols := 1000
	if _args.has("turrets"):
		# every turret family (formec_pod.gd TURRETS) on the same body, labelled with its weapon types
		items.clear()
		cols = int(_args.get("cols", "7"))
		var Pod: GDScript = load("res://scripts/art/formec_pod.gd")
		var by_dtype: Dictionary = Pod.TURRET_BY_DTYPE
		var base: Dictionary = FORMEC_SAMPLES[int(_args.get("role_npc", "0"))][1]
		for key in Pod.TURRETS:
			var types := []
			for d in by_dtype:
				if by_dtype[d] == key:
					types.append(str(d))
			var npc: Dictionary = base.duplicate()
			npc.weapon_type = int(types[0])
			npc.armour_class = 0
			items.append(["%s (%s)" % [key, ",".join(types)], (load("res://art/formec01.tscn") as PackedScene).instantiate(), npc])
	else:
		for smp in FORMEC_SAMPLES:
			items.append([smp[0], (load("res://art/formec01.tscn") as PackedScene).instantiate(), smp[1]])
	var only := String(_args.get("only", ""))
	var x := 0.0
	var total := AABB()
	for i in items.size():
		if only != "" and str(i) not in only.split(","):
			continue
		var node: Node3D = items[i][1]
		var row := i / cols
		if i % cols == 0:
			x = 0.0
		node.position = Vector3(x, 0, row * 2.4)
		add_child(node)
		if not (items[i][2] as Dictionary).is_empty() and node.has_method("configure"):
			var npc: Dictionary = (items[i][2] as Dictionary).duplicate()
			if _args.has("hunt"):
				npc["ai_state"] = 1   # turrets track the camera (formec_pod.gd _aim_turret)
			node.configure(npc)
		var label := Label3D.new()
		label.text = items[i][0]
		label.pixel_size = 0.0022
		label.position = Vector3(x, 1.95, row * 2.4)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		add_child(label)
		var b := AABB(Vector3(x - 0.7, 0, row * 2.4 - 0.8), Vector3(1.4, 1.7, 1.6))
		total = b if total.size == Vector3.ZERO else total.merge(b)
		x += gap
	if _args.has("tint"):
		# what main.gd apply_fx does to a hit / dead NPC: FX tint (EGA colour, --tint_colour=N, default 7)
		var victim: Node3D = items[int(_args.tint)][1]
		FxTint.apply(victim, Palette.color(int(_args.get("tint_colour", "7"))), true)
	for it in items:
		if it[1] is Node3D and (it[1] as Node3D).has_meta("art_replacement"):
			_outline(it[1])
	_add_ground(total)
	_add_camera(total)
	Screenshot.maybe_capture(self, int(_args.get("frames", "30")))


## Performance check: N configured pods (cycling the samples) in a grid, render stats printed after 120 frames.
func _formec_grid(n: int) -> void:
	var side := int(ceil(sqrt(float(n))))
	for i in n:
		var pod: Node3D = (load("res://art/formec01.tscn") as PackedScene).instantiate()
		pod.position = Vector3((i % side) * 3.0, 0, (i / side) * 3.0)
		pod.rotation.y = i * 0.7
		add_child(pod)
		var smp: Dictionary = (FORMEC_SAMPLES[i % FORMEC_SAMPLES.size()][1] as Dictionary).duplicate()
		smp.obj_index = 1000 + i
		pod.configure(smp)
	var total := AABB(Vector3(-2, 0, -2), Vector3(side * 3.0 + 1, 1.7, side * 3.0 + 1))
	_add_ground(total)
	_add_camera(total)
	for i in 120:
		await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	for i in 60:
		await get_tree().process_frame
	var ms := (Time.get_ticks_usec() - t0) / 60000.0
	print("formec grid: %d pods, draw calls %d, primitives %d, objects %d, frame %.2f ms, process %.3f ms" % [n,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), ms,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	Screenshot.maybe_capture(self, 1)
	if not "--screenshot" in " ".join(OS.get_cmdline_user_args()):
		get_tree().quit()


## Morph lineup: for each model with a morph pair (MorphModels.PAIRS), the blended blockout (what
## WorldObj.set_morph_frame builds) and the art rig posed at the same t, for every t of --morph.
func _morph_lineup(names: PackedStringArray, mode: String) -> void:
	var pairs: Dictionary = (load("res://scripts/art/models_doors.gd").PAIRS as Dictionary).merged(load("res://scripts/art/models_doors.gd").FLORA_PAIRS)
	var ts := String(_args.morph).split(",", false)
	var x := 0.0
	var total := AABB()
	var first := true
	for n in names:
		if not pairs.has(n):
			continue
		var src := Model3D.load_model(n + ".3D")
		var dst := Model3D.load_model(String(pairs[n]) + ".3D")
		var box := src.aabb().merge(dst.aabb())
		var w := maxf(box.size.x, 0.5)
		for ts_ in ts:
			var t := float(ts_)
			var items := []
			if mode != "art":
				var b := Model3D.new()
				b.faces = src.faces
				b.face_colors = src.face_colors
				for i in src.vertices.size():
					b.vertices.append(src.vertices[i].lerp(dst.vertices[i] if i < dst.vertices.size() else src.vertices[i], t))
				var mi := MeshInstance3D.new()
				mi.mesh = b.build_mesh()
				mi.material_override = Palette.blockout_material
				items.append(["blockout", mi])
			if mode != "blockout" and ResourceLoader.exists("res://art/%s.tscn" % n.to_lower()):
				items.append(["art", (load("res://art/%s.tscn" % n.to_lower()) as PackedScene).instantiate()])
			for it in items:
				var node: Node3D = it[1]
				node.position = Vector3(x - box.position.x, 0, 0)
				add_child(node)
				if node.has_method("set_morph"):
					node.set_morph(t, src.name, dst.name)
				if it[0] == "art":
					_outline(node)
				var bb := AABB(box.position + node.position, box.size)
				total = bb if first else total.merge(bb)
				first = false
				var label := Label3D.new()
				label.text = "%s t=%.2f (%s)" % [n, t, it[0]]
				label.pixel_size = 0.004 * maxf(1.0, w / 3.0)
				label.position = node.position + Vector3(box.get_center().x, box.end.y + 0.3, box.end.z)
				label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				label.no_depth_test = true
				add_child(label)
				x += w + GAP
	if first:
		total = AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
	_add_ground(total)
	_add_camera(total)
	Screenshot.maybe_capture(self, 30)
