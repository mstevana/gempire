extends Node
## Visual check (not a test suite): the inventory panel, the journal, the Esc menu's objective line, and the
## interaction prompt on an NPC (in reach / out of reach) or on an object with a touch trigger.
## Run: godot --path . --quit-after 900 res://tests/journal_inv_shot.tscn -- --shot=C:/path/x.png
##      --what=inventory|journal|menu|prompt|prompt_far|prompt_use [--lang=fr|de|en]
## The journal shot turns "Show hints" on and reveals one level, in the run's own user folder (UserPaths).

const MainScene := preload("res://scenes/main.tscn")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var path := ""
	var what := "inventory"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			path = a.substr(7)
		elif a.begins_with("--what="):
			what = a.substr(7)
		elif a.begins_with("--lang="):
			GameState.set_language(a.substr(7))
	Journal.reset()
	var m := MainScene.instantiate()
	m.planet = 1
	m.test_mode = true
	add_child(m)
	for i in 5:
		await get_tree().process_frame
	m.stats.godmode = true
	match what:
		"inventory":
			for it in GameState.items:
				if int(it.index) in [2, 26, 27, 28, 11, 12, 3, 39, 41, 9, 0, 18]:
					it.in_inventory = 1
			GameState.item(12).charge = 17
			GameState.hand.weapon = 26
			GameState.hand.armour = 9
			GameState.hand.radar = 0
			m.hud.toggle_inventory()
		"journal", "menu":
			Journal.add_story("PRESENT")
			Journal.add_story("INTER1")
			Journal.add(1, "", GameState.message(41))
			for n in GameState.npc_table.slice(0, 2):
				Journal.add(1, String(n.title), "(%s)" % I18n.ui("journal_no_clues"))
			if what == "journal":
				Journal.set_hints_enabled(true)
				Journal.reveal_hint(m)
				m.open_journal()
			else:
				m.menu.open()
		_:
			var wo: WorldObj = null
			var d := 45.0 if what == "prompt" else 110.0
			if what == "prompt_use":
				wo = m.loader.objects[2]
				d = 40.0
			else:
				for n in GameState.npc_table:
					if int(n.hp) > 0 and not m.loader.objects[int(n.obj_index)].hidden:
						wo = m.loader.objects[int(n.obj_index)]
						break
				m.npc_ai.set_process(false)
				m.npc_ai.set_physics_process(false)
			var g := WorldLoader.to_godot(wo.pos + Vector3(d, 0, 0))
			m.player.global_position = Vector3(g.x, 0.1, g.z)
			var t := WorldLoader.to_godot(wo.pos)
			m.player.look_at(Vector3(t.x, m.player.global_position.y, t.z), Vector3.UP)
			m.player.camera.rotation.x = -0.12
	for i in 40:
		await get_tree().process_frame
	if path != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path)
	get_tree().paused = false
	get_tree().quit()
