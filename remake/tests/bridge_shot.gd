extends Node
## Visual check (not a test suite): the planet 2 drawbridge PONT00 (obj 354) raised and blocking, then lowered
## after the key (trigger 20). The player is driven at it from the east; each picture shows where it stopped.
## Run: ./godot_bg.sh --path . --quit-after 2400 res://tests/bridge_shot.tscn -- --shot=C:/path/p2_bridge [--classic]

const MainScene := preload("res://scenes/main.tscn")


func _ready() -> void:
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			path = a.substr(7)
	var m := MainScene.instantiate()
	m.planet = 2
	m.test_mode = true
	add_child(m)
	await get_tree().process_frame
	m.stats.godmode = true
	m.npc_ai.set_process(false)
	await get_tree().create_timer(0.5).timeout
	var br: WorldObj = m.world.objects[354]
	for tag in ["blocked", "open"]:
		if tag == "open":
			m.vm.object_event(EventVM.Ev.ACTION, br, 8)
			await get_tree().create_timer(3.0).timeout
		var p: Player = m.player
		p.controls_enabled = false
		p.global_position = WorldLoader.to_godot(Vector3(760, 0, 900)) + Vector3(0, 0.05, 0)
		p.rotation = Vector3(0, PI / 2.0, 0)  # face original -x (west), across the hinge
		p.camera.rotation.x = 0.05
		# drive west at the player's speed for 4 s (the player's own move_and_slide)
		var dir := WorldLoader.to_godot(Vector3(500, 0, 900)) - WorldLoader.to_godot(Vector3(760, 0, 900))
		dir = dir.normalized()
		for i in 240:
			p.velocity = Vector3(dir.x * 3.6, p.velocity.y - 0.3, dir.z * 3.6)
			p.move_and_slide()
			await get_tree().physics_frame
		var at: Vector3 = p.global_position / Model3D.unit_scale
		# back to the start (6 m east of the hinge, by the hall) to frame the bridge
		p.global_position = WorldLoader.to_godot(Vector3(760, 0, 900)) + Vector3(0, 0.05, 0)
		p.velocity = Vector3.ZERO
		for i in 20:
			await get_tree().process_frame
		print("BRIDGE %s: solid %s frame %.0f, player driven west stopped at x %.0f (hinge x 665)" % [tag, br.solid, br.morph_frame, at.x])
		if path != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s.png" % [path, tag])
	get_tree().quit()
