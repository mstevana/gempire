extends Node
## Visual check (not a test suite): the world-1 PORTE3 doors must start closed (script 158 `19 0`).
## Run: godot --path . --quit-after 900 res://tests/porte3_shot.tscn -- --shot=C:/path/porte3.png [--door=N]

const MainScene := preload("res://scenes/main.tscn")


func _ready() -> void:
	var path := ""
	var which := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			path = a.substr(7)
		elif a.begins_with("--door="):
			which = int(a.substr(7))
	var m := MainScene.instantiate()
	m.planet = 1
	m.test_mode = true
	add_child(m)
	await get_tree().process_frame
	m.stats.godmode = true
	var doors: Array = m.world.resolve(158)
	var door: WorldObj = doors[clampi(which, 0, doors.size() - 1)]
	var f: Vector3 = door.root.global_basis.z
	var base: Vector3 = door.root.global_position
	# stand 6 m in front of the door (try both sides, keep the one with a free view), eye on the door
	for side in [1.0, -1.0]:
		var at: Vector3 = base + Vector3(f.x, 0, f.z).normalized() * 6.0 * side
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, Player.EYE_HEIGHT, 0), base + Vector3(0, Player.EYE_HEIGHT, 0))
		q.exclude = [door.root.get_rid(), m.player.get_rid()]
		m.player.global_position = at + Vector3(0, 0.1, 0)
		if m.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			break
	m.player.look_at(Vector3(base.x, m.player.global_position.y, base.z), Vector3.UP)
	m.npc_ai.set_process(false)
	for i in 60:
		await get_tree().process_frame
	print("PORTE3 door %d: frame %.0f, solid %s" % [door.index, door.morph_frame, door.solid])
	if path != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
