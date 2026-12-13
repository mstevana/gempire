extends Node
## Visual check (not a test suite) of the display / HUD-help / message-log additions.
## Run: godot --path . --quit-after 1500 res://tests/qol_shot.tscn -- --shot=C:/path/x.png
##      --what=hud|options|log|dialogue [--cockpit=0|1|2] [--ui=1.25] [--planet=N]
## Nothing is saved (Display.fixed); user files go to a private test folder (UserPaths).

const MainScene := preload("res://scenes/main.tscn")


func _ready() -> void:
	var path := ""
	var what := "hud"
	var planet := 1
	var cockpit := -1
	Display.fixed = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			path = a.substr(7)
		elif a.begins_with("--what="):
			what = a.substr(7)
		elif a.begins_with("--planet="):
			planet = int(a.substr(9))
		elif a.begins_with("--cockpit="):
			cockpit = int(a.substr(10))
		elif a.begins_with("--ui="):
			Display.ui_scale = float(a.substr(5))
	Display.meter_numbers = true
	Display.early_warnings = true
	Display.apply()
	var m := MainScene.instantiate()
	m.planet = planet
	m.test_mode = true
	add_child(m)
	for i in 90:  # past the arrival effect, which refills the stats
		await get_tree().process_frame
	if cockpit >= 0:
		m.hud.cockpit.set_mode(cockpit)
	m.stats.godmode = false
	m.stats.oxygen = 3
	m.stats.temperature = 15
	m.stats.life = 90
	MessageLog.clear()
	m.hud.show_message(GameState.engine_text("temp_high"))
	match what:
		"options":
			m.menu.open()
			m.menu._open_options()
			await get_tree().process_frame
			var om: OptionsMenu = null
			for c in m.menu.get_children():
				if c is OptionsMenu:
					om = c
			var sc: ScrollContainer = null
			for c in om.get_children():
				if c is ScrollContainer:
					sc = c
			await get_tree().process_frame
			sc.ensure_control_visible(om.display_controls["window_mode"])
			await get_tree().process_frame
			sc.scroll_vertical += 260
		"log", "dialogue":
			MessageLog.add_prompt("?")
			MessageLog.answer_prompt(true)
			var db := DialogueDB.open(planet, GameState.version)
			var npc: Dictionary = {}
			for k in GameState.npcs:
				if Conversation.can_talk(GameState.npcs[k]):
					npc = GameState.npcs[k]
					break
			var ui := DialogueUI.new()
			add_child(ui)
			ui.open(db, npc)
			for tone in [0, 4]:
				ui._on_tone(tone)
				if not ui.conv.ended and not ui.conv.is_player_turn():
					ui.conv.npc_turn()
			if what == "log":
				ui._close()
				m.hud.show_message(GameState.engine_text("no_oxygen"))
				m.hud.open_message_log()
	for i in 40:
		await get_tree().process_frame
	if path != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path)
	get_tree().paused = false
	get_tree().quit()
