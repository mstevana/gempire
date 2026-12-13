extends Node
## Door-art check in the real game: loads main.scn on a planet, stands the player in front of a morphing
## object, fires its ACTION event (the same call test_logic.gd uses to open door 154) and saves screenshots
## while it opens, then again when the event closes it. It also casts a ray through the doorway at each shot
## and prints whether the collision blocks (it must follow the morph: blocked closed, clear open).
## Not a test suite. Always pass --quit-after:
##   godot --path . --quit-after 2400 res://scenes/art_preview_door.tscn -- --world=1 --id=154 [--nth=0]
##         [--dist=6] [--side=1|-1] [--times=0,0.35,0.7,2.2] [--close] --out=C:/path/prefix

const MainScene := preload("res://scenes/main.tscn")

var _args := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var m := MainScene.instantiate()
	m.planet = int(_args.get("world", "1"))
	m.test_mode = true
	add_child(m)
	await get_tree().process_frame
	m.stats.godmode = true
	m.npc_ai.set_process(false)
	var objs: Array = m.world.resolve(int(_args.get("id", "154")))
	var door: WorldObj = objs[clampi(int(_args.get("nth", "0")), 0, objs.size() - 1)]
	var base: Vector3 = door.root.global_position
	var f: Vector3 = door.root.global_basis.z
	f = Vector3(f.x, 0, f.z).normalized()
	var at: Vector3 = base + f * float(_args.get("dist", "6")) * float(_args.get("side", "-1"))
	m.player.global_position = at + Vector3(0, 0.1, 0)
	m.player.look_at(Vector3(base.x, m.player.global_position.y, base.z), Vector3.UP)
	for i in 40:
		await get_tree().process_frame
	var out: String = _args.get("out", "")
	var times := String(_args.get("times", "0,0.35,0.7,2.2")).split(",")
	m.vm.object_event(EventVM.Ev.ACTION, door, 99)
	var t0 := Time.get_ticks_msec()
	for i in times.size():
		while (Time.get_ticks_msec() - t0) * 0.001 < float(times[i]):
			await get_tree().process_frame
		await _shot(m, door, base, at, "%s_open%d.png" % [out, i] if out != "" else "")
	if _args.has("close"):
		m.vm.object_event(EventVM.Ev.ACTION, door, 99)
		t0 = Time.get_ticks_msec()
		for i in times.size():
			while (Time.get_ticks_msec() - t0) * 0.001 < float(times[i]):
				await get_tree().process_frame
			await _shot(m, door, base, at, "%s_close%d.png" % [out, i] if out != "" else "")
	get_tree().quit()


func _shot(m: Node, door: WorldObj, base: Vector3, at: Vector3, path: String) -> void:
	await RenderingServer.frame_post_draw
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.0, 0), base + (base - at).normalized() * 1.0 + Vector3(0, 1.0, 0))
	q.exclude = [m.player.get_rid()]
	q.collision_mask = WorldLoader.WALL_LAYER
	var hit: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(q)
	var rig := "t=%.2f" % door.visual.morph_t() if door.visual and door.visual.has_method("morph_t") else "no rig"
	print("door %s #%d: frame %.0f, %s, solid %s, ray through the doorway: %s" % [door.model_name, door.index,
		door.morph_frame, rig, door.solid, "BLOCKED by %s" % hit.collider.name if hit else "clear"])
	if path != "":
		get_viewport().get_texture().get_image().save_png(path)
