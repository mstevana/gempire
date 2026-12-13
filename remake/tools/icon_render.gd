extends Node3D
## Renders the app icon: the FORMEC01 hover-pod (the Warhound, res://art/formec01.tscn) in a three-quarter view
## on a transparent background. tools/make_icon.py turns the PNG into remake/icon.png + remake/icon.ico.
## Usage (from remake/): ./godot_bg.sh --path . --resolution 1024x1024 res://tools/icon_render.tscn -- --out=C:/path/formec.png
##   [--yaw=35 --pitch=20 --dist=4.2 --npc=0 (FORMEC_SAMPLES index of art_preview.gd)]

const Preview := preload("res://scripts/art/art_preview.gd")

var _args := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv := a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1]
	get_viewport().transparent_bg = true

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.65)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	_light(Vector3(-35, 40, 0), Color(1.0, 0.93, 0.82), 2.2, true)    # key, front left
	_light(Vector3(-15, -130, 0), Color(0.55, 0.7, 1.0), 0.8, false)  # fill, right
	_light(Vector3(-20, 170, 0), Color(1.0, 0.75, 0.45), 2.6, false)  # rim, behind

	var pod: Node3D = (load("res://art/formec01.tscn") as PackedScene).instantiate()
	add_child(pod)
	var npc: Dictionary = (Preview.FORMEC_SAMPLES[int(_args.get("npc", "0"))][1] as Dictionary).duplicate()
	if pod.has_method("configure"):
		pod.configure(npc)
	pod.set_process(false)   # no idle bob / turret aim: a still pose
	# the additive ground glow writes opaque alpha on a transparent background: make_icon.py paints its own
	var glow := pod.get_node_or_null("HoverGlow")
	if glow:
		glow.visible = false
	var turret := pod.get_node_or_null("Detail/Turret") as Node3D
	if turret and _args.has("turret_yaw"):
		turret.rotation = Vector3(0, deg_to_rad(float(_args.turret_yaw)), 0)

	var yaw := deg_to_rad(float(_args.get("yaw", "35")))
	var pitch := deg_to_rad(float(_args.get("pitch", "20")))
	var dist := float(_args.get("dist", "4.2"))
	var target := Vector3(0, 0.62, 0)
	var cam := Camera3D.new()
	cam.fov = 26.0
	add_child(cam)
	# front is -Z: look from the front three-quarter side
	cam.position = target + Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)) * dist
	cam.look_at(target)
	cam.make_current()

	for i in 8:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var out := String(_args.get("out", "user://formec_icon.png"))
	img.save_png(out)
	print("icon render saved: ", out)
	get_tree().quit()


func _light(rot_deg: Vector3, c: Color, energy: float, shadow: bool) -> void:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = rot_deg
	l.light_color = c
	l.light_energy = energy
	l.shadow_enabled = shadow
	add_child(l)
