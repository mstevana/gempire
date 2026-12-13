extends Node
## Talking-head build runner (scene: res://art/heads/heads_build.tscn). Writes, per FIGUR library,
## res://art/heads/<lib>.scn (self-contained). Always run with --quit-after:
##
##   godot --path remake --quit-after 3000 res://art/heads/heads_build.tscn -- [--libs=FIGURB,FIGURD]
##
## Characters: heads.gd, geometry kit: heads_kit.gd, runtime rig: heads_rig.gd, preview: heads_preview.gd.

const FaceKit := preload("res://scripts/art/heads_kit.gd")
const Heads := preload("res://scripts/art/heads.gd")
const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Mats := preload("res://scripts/art/materials.gd")
const TextureBaker := preload("res://scripts/art/texture_baker.gd")

const DIR := "res://art/heads/"
const OFFSET := Vector3(0.0, 0.012, 0.0)
const GEAR_KEYS := ["paint", "plastic", "steel", "rubber", "cloth", "glass", "glow", "glow_soft"]


func _ready() -> void:
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--libs="):
			only = a.substr(7).to_upper().split(",", false)
	var t0 := Time.get_ticks_msec()
	TextureBaker.bake_all(false)
	var mats := materials()
	var eye := FaceKit.eye_mesh(mats.eye)
	for lib in Heads.LIBS:
		if not only.is_empty() and lib not in only:
			continue
		var t1 := Time.get_ticks_msec()
		build(lib, mats, eye)
		print("heads: %s built in %d ms" % [lib, Time.get_ticks_msec() - t1])
	print("heads: done in %d ms" % (Time.get_ticks_msec() - t0))
	get_tree().quit()


static func _save(res: Resource, path: String) -> void:
	res.resource_path = ""
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("heads: cannot save %s (%d)" % [path, err])
	res.take_over_path(path)


static func materials() -> Dictionary:
	var noise := load(TextureBaker.NOISE_PATH)
	var nrm := load(TextureBaker.NORMAL_PATH)
	var d := {}
	var skin := ShaderMaterial.new()
	skin.shader = load("res://shaders/head_skin.gdshader")
	skin.set_shader_parameter("noise_tex", noise)
	skin.set_shader_parameter("normal_tex", nrm)
	d.skin = skin
	var hair := ShaderMaterial.new()
	hair.shader = load("res://shaders/head_hair.gdshader")
	hair.set_shader_parameter("noise_tex", noise)
	d.hair = hair
	var eye := ShaderMaterial.new()
	eye.shader = load("res://shaders/head_eye.gdshader")
	eye.set_shader_parameter("noise_tex", noise)
	eye.set_shader_parameter("eye_radius", FaceKit.EYE_R)
	d.eye = eye
	var teeth := StandardMaterial3D.new()
	teeth.vertex_color_use_as_albedo = true
	teeth.roughness = 0.42
	teeth.metallic_specular = 0.3
	d.teeth = teeth
	var mouth := StandardMaterial3D.new()
	mouth.vertex_color_use_as_albedo = true
	mouth.roughness = 0.35
	d.mouth = mouth
	# Gear: the shared triplanar `surface` materials (world props use the same ones), with head-appropriate
	# weathering: no grime / streaks / rust (those are tuned for buildings standing on the ground), light
	# edge wear that reveals only a little metal. Heads are scaled x66 in the viewport, so model space is
	# metres and tex_scale needs no rescale.
	# History: the gear used plain StandardMaterial3D presets for a while because `surface` showed large
	# dark "leopard" blotches in the game's dialogue. Root cause (2026-09-29): surface.gdshader's vertex()
	# derived a varying (the per-instance texture offset) from MODEL_MATRIX / an instance uniform, which made
	# the depth-prepass and colour-pass position maths differ slightly; the colour pass then failed the depth
	# test in per-triangle patches and the backdrop showed through. The offset is now computed in fragment()
	# (surface, formec_livery). Separately, full-strength edge wear turned whole fins dark (metal reflecting
	# the dark backdrop): hence the light wear below.
	var tweaks := {
		"paint": {"wear_amount": 0.15, "wear_metallic": 0.5},
		"plastic": {"wear_amount": 0.12},
		"steel": {},
		"rubber": {},
		"cloth": {},
	}
	for key in GEAR_KEYS:
		var m: Material = Mats.get_mat(key).duplicate()
		if tweaks.has(key) and m is ShaderMaterial:
			var sm := m as ShaderMaterial
			for p in ["grime_amount", "streak_amount", "rust_amount"]:
				sm.set_shader_parameter(p, 0.0)
			for p in tweaks[key]:
				sm.set_shader_parameter(p, tweaks[key][p])
		d["gear_" + key] = m
	# everything (meshes, materials) is embedded in one binary scene per head: no cross-file UIDs to go stale
	return d


static func build(lib: String, mats: Dictionary, eye: ArrayMesh) -> void:
	var low := lib.to_lower()
	var fk := FaceKit.new(Heads.spec(lib))
	Heads.build_face(fk)
	# per-head skin material: the species' scales / spots / stripes and scatter colour
	var skin_mat: ShaderMaterial = (mats.skin as ShaderMaterial).duplicate()
	var fx: Dictionary = fk.spec.get("skin_fx", {})
	for key in fx:
		skin_mat.set_shader_parameter(key, fx[key])
	var fmats := mats.duplicate()
	fmats.skin = skin_mat
	var face := fk.commit(fmats)
	var k := MeshKit.new()
	Heads.build_gear(lib, k, fk)
	var gm := {}
	for key in GEAR_KEYS:
		gm[key] = mats["gear_" + key]
	var gear := k.commit(gm)
	print("heads: %s face %d tris (x%d blend shapes), gear %d tris" % [lib, _tris(face), face.get_blend_shape_count(), _tris(gear)])
	var lid_u := fk.lid_mesh(true, skin_mat, mats.hair)
	var lid_l := fk.lid_mesh(false, skin_mat, mats.hair)

	var root := Node3D.new()
	root.name = lib
	root.set_script(load("res://scripts/art/heads_rig.gd"))
	var lo: float = fk.spec.lid_open
	var lu := PackedFloat32Array(FaceKit.LID_UP)
	var ll := PackedFloat32Array(FaceKit.LID_LO)
	for i in lu.size():
		lu[i] += lo
		ll[i] -= lo * 0.4
	root.set("lid_up", lu)
	root.set("lid_lo", ll)
	root.set("pupil", PackedFloat32Array(FaceKit.PUPIL))
	var head := Node3D.new()
	head.name = "Head"
	head.position = OFFSET
	root.add_child(head)
	var fmi := MeshInstance3D.new()
	fmi.name = "Face"
	fmi.mesh = face
	head.add_child(fmi)
	var gmi := MeshInstance3D.new()
	gmi.name = "Gear"
	gmi.mesh = gear
	head.add_child(gmi)
	var sp := fk.spec
	for sg in [1.0, -1.0]:
		var e := Node3D.new()
		e.name = "EyeP" if sg > 0 else "EyeN"
		e.position = fk.eye_center(sg)
		e.rotation = Vector3(0, 0, sg * deg_to_rad(float(sp.eye_tilt)))
		e.scale = Vector3.ONE * float(sp.eye_s)
		head.add_child(e)
		var ball := MeshInstance3D.new()
		ball.name = "Ball"
		ball.mesh = eye
		e.add_child(ball)
		ball.set_instance_shader_parameter("iris_color", sp.iris)
		ball.set_instance_shader_parameter("iris_color2", sp.iris2)
		ball.set_instance_shader_parameter("pupil", FaceKit.PUPIL[0])
		var ex: Dictionary = sp.get("eye_fx", {})
		for key in ex:
			ball.set_instance_shader_parameter(key, ex[key])
		for nm in ["LidU", "LidL"]:
			var lid := MeshInstance3D.new()
			lid.name = nm
			lid.mesh = lid_u if nm == "LidU" else lid_l
			lid.rotation = Vector3(0, sg * deg_to_rad(10.0), 0)
			e.add_child(lid)
	_own(root, root)
	var ps := PackedScene.new()
	if ps.pack(root) != OK:
		push_error("heads: pack failed for %s" % lib)
	var err := ResourceSaver.save(ps, DIR + low + ".scn", ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("heads: cannot save %s.scn" % low)
	root.free()


static func _own(n: Node, owner_: Node) -> void:
	for c in n.get_children():
		c.owner = owner_
		_own(c, owner_)


static func _tris(m: ArrayMesh) -> int:
	var n := 0
	for i in m.get_surface_count():
		n += (m.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return n
