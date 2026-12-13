extends Node3D
## Lays out every original model on a grid for inspection. Run scenes/model_browser.tscn.
## With --screenshot=<path> on the command line it saves one frame and quits.

const SPACING := 4.0


func _ready() -> void:
	var names := []
	for f in DirAccess.get_files_at(Model3D.model_dir()):
		if f.ends_with(".3D"):
			names.append(f)
	names.sort()
	var cols := int(ceil(sqrt(names.size())))
	for i in names.size():
		var node := Model3D.instantiate(names[i])
		var m := Model3D.load_model(names[i])
		if m and m.vertices.size() > 0:
			var box := m.aabb()
			var size := maxf(box.size.x, maxf(box.size.y, box.size.z))
			if size > 0.0:
				node.scale = Vector3.ONE * (3.0 / size)
				node.position = -box.get_center() * node.scale
		var holder := Node3D.new()
		holder.position = Vector3((i % cols) * SPACING, 0, (i / cols) * SPACING)
		holder.rotation.y = 0.6
		holder.add_child(node)
		var label := Label3D.new()
		label.text = names[i].get_basename()
		label.position = Vector3(0, -2.0, 0)
		label.pixel_size = 0.006
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		holder.add_child(label)
		add_child(holder)

	var extent := cols * SPACING
	var cam := Camera3D.new()
	cam.position = Vector3(extent / 2 - 2, extent * 0.75, extent * 1.05)
	cam.look_at_from_position(cam.position, Vector3(extent / 2 - 2, 0, extent / 2 - 2))
	add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.16, 0.17, 0.23)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.55, 0.6)
	add_child(env)
	Screenshot.maybe_capture(self)
