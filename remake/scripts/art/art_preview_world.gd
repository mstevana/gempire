extends Node3D
## Real-world art check: loads a planet with the real WorldLoader (so every art replacement is placed exactly as
## in the game) plus environment_art, and frames a camera. No gameplay runs. User args (after `--`):
##   --world=1|2|4
##   --at=<object index>     orbit camera around that object  (--dist=8 --yaw=30 --pitch=12 --height=1.6)
##   --model=MAISON          orbit the first placement of that model (--nth=2 for the 3rd one)
##   --cam=x,y,z --look=x,y,z  explicit camera (Godot metres)
##   --morph=F               pose every morphing object (models_doors.gd PAIRS) at morph frame F (0..31)
##   --start                 eye-height view from the player start
##   --fov=60  --screenshot=C:/path.png (always pass --quit-after)

const EnvArt := preload("res://scripts/art/environment_art.gd")

var _args := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var planet := int(_args.get("world", "1"))
	GameState.load_planet(planet)
	var loader := WorldLoader.new()
	add_child(loader)
	loader.load_world("res://data/worlds/MONDE%d.json" % planet)
	# exactly the wiring proposed for main.gd
	var d: Dictionary = EnvArt.build(planet)
	var we := WorldEnvironment.new()
	we.environment = d.environment
	add_child(we)
	add_child(d.sun)
	EnvArt.dress_world(planet, loader, d)
	CardGates.dress_readers(loader)  # the card readers' gate numbers (main.gd does the same)
	preload("res://scripts/art/scatter_clip.gd").apply(loader.objects)  # as main.gd: ground scatter kept out of buildings
	if _args.has("morph"):
		var pairs: Dictionary = (load("res://scripts/art/models_doors.gd").PAIRS as Dictionary).merged(load("res://scripts/art/models_doors.gd").FLORA_PAIRS)
		for wo in loader.objects:
			var n := wo.model_name.get_basename()
			if pairs.has(n):
				wo.morph_src = Model3D.load_model(n + ".3D")
				wo.morph_dst = Model3D.load_model(String(pairs[n]) + ".3D")
				wo.set_morph_frame(float(_args.morph))

	var cam := Camera3D.new()
	cam.fov = float(_args.get("fov", "60"))
	cam.far = 3000
	add_child(cam)
	var target := Vector3.ZERO
	var eye := Vector3(0, 30, 30)
	var obj: WorldObj = null
	if _args.has("at"):
		obj = loader.objects[int(_args.at)]
	elif _args.has("model"):
		var nth := int(_args.get("nth", "0"))
		for wo in loader.objects:
			if wo.model_name.get_basename() == String(_args.model).to_upper() and not wo.in_store:
				if nth == 0:
					obj = wo
					break
				nth -= 1
	if obj:
		var p := obj.root.global_position
		var yaw := deg_to_rad(float(_args.get("yaw", "30"))) + obj.root.global_basis.get_euler().y
		var pitch := deg_to_rad(float(_args.get("pitch", "12")))
		var dist := float(_args.get("dist", "8"))
		target = p + Vector3(0, float(_args.get("height", "1.6")), 0)
		eye = target + Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)) * dist
	elif _args.has("start"):
		var st := loader.player_start
		eye = Vector3(st.origin.x, 1.6, st.origin.z)
		var fwd := -st.basis.z
		target = eye + Vector3(fwd.x, 0, fwd.z).normalized() * 10.0
	elif _args.has("cam"):
		eye = _vec(_args.cam)
		target = _vec(_args.get("look", "0,0,0"))
	cam.look_at_from_position(eye, target)
	cam.make_current()
	print("preview_world: eye=%s target=%s" % [eye, target])
	Screenshot.maybe_capture(self, 40)


func _vec(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
