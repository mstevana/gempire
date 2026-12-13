extends Node
## Visual check (not a test suite): the ground detail (GroundDetail) from a pose, in the remake look and
## optionally in the classic look (which must show the original flat colours, no relief / scatter).
## Run: godot --path . --resolution 1600x900 --quit-after 2000 res://tests/ground_shot.tscn -- --out=C:/path/prefix
##   --world=1|2|4 [--at=x,z (original units)] [--look=yaw,pitch] [--classic] [--plain] (GroundDetail off)
##   [--outside] (outside view: the own pod) [--frames=N]
##   -> <prefix>.png (and <prefix>_classic.png with --classic)
##   [--walk=N] (ground stability: walk forward at walking speed, one frame per 1/60 s, saving N frames
##   <prefix>_000.png..) [--frozen] (with --walk: the camera stays put and only the ground detail follows a
##   viewer walking up to it, so consecutive frames differ only where the ground itself changes with the view)
##   [--step=m] (with --walk: metres per frame instead of walking speed; a tiny step shows shading that boils)

const MainScene := preload("res://scenes/main.tscn")


func _ready() -> void:
	var out := ""
	var planet := 1
	var frames := 90
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--world="):
			planet = int(a.substr(8))
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
	var m := MainScene.instantiate()
	m.planet = planet
	m.test_mode = true
	add_child(m)
	await get_tree().process_frame
	m.stats.godmode = true
	m.npc_ai.set_process(false)
	m.animals.spawning = false
	var p: Player = m.player
	for a in args:
		if a.begins_with("--at="):
			var v := a.substr(5).split_floats(",")
			var g := WorldLoader.to_godot([v[0], 0, v[1]])
			p.global_position = Vector3(g.x, p.global_position.y, g.z)
		elif a.begins_with("--look="):
			var v := a.substr(7).split_floats(",")
			p.rotation.y = deg_to_rad(-v[0])
			if v.size() > 1:
				p.camera.rotation.x = deg_to_rad(v[1])
	if "--outside" in args:
		p.set_external(true)
	var gd: GroundDetail = m.loader.get_node_or_null("GroundDetail")
	if "--plain" in args and gd:
		gd.set_detail(false)
	for i in frames:
		await get_tree().process_frame
	if DisplayServer.get_name() == "headless":  # nothing is drawn (build timing runs only)
		Music.quit()
		return
	for a in args:
		if a.begins_with("--walk="):
			var step := p.walk_speed / 60.0
			for b in args:
				if b.begins_with("--step="):
					step = float(b.substr(7))
			await _walk(p, int(a.substr(7)), out, step, gd if "--frozen" in args else null)
			Music.quit()
			return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + ".png")
	if "--classic" in args:
		m.hud.cockpit.set_mode(Cockpit.Mode.CLASSIC)
		for i in 30:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "_classic.png")
	Music.quit()


## Walks the player straight ahead at walking speed (scripted steps of exactly 1/60 s per frame, physics off so
## nothing else moves it) and saves every frame.
func _walk(p: Player, n: int, out: String, step_m: float, frozen: GroundDetail = null) -> void:
	p.set_physics_process(false)
	var fwd := -p.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var step := fwd * step_m
	var cam := p.camera.global_position
	if frozen:
		frozen.set_process(false)
	for i in n:
		if frozen:
			frozen.follow(cam - step * (n - 1 - i))
		else:
			p.global_position += step
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%03d.png" % [out, i])
