extends Node
## Visual check (not a test suite): the INTER briefing over its backdrop, or the death orbit.
## Run: godot --path . --quit-after 900 res://tests/rules_shot.tscn -- --shot=C:/path/x.png --what=inter1|inter2|inter4|death
##      [--lang=fr|de|en] [--planet=N]

const MainScene := preload("res://scenes/main.tscn")
const MainScript := preload("res://games/ge/scripts/main.gd")


func _ready() -> void:
	var path := ""
	var what := "inter1"
	var planet := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			path = a.substr(7)
		elif a.begins_with("--what="):
			what = a.substr(7)
		elif a.begins_with("--lang="):
			GameState.set_language(a.substr(7))
		elif a.begins_with("--planet="):
			planet = int(a.substr(9))
	var m := MainScene.instantiate()
	m.planet = planet
	m.test_mode = true
	add_child(m)
	await get_tree().process_frame
	if what.begins_with("inter"):
		var from := int(what.substr(5))
		var bd := MainScript.inter_backdrop(from)
		m._show_story("INTER%d" % from, bd[0], MainScript.INTER_PANEL, bd[1])
		for i in 30:
			await get_tree().process_frame
	else:
		m.stats.godmode = false
		m.stats.life = 0
		m.stats.clamp_stats()
		for i in 90:
			await get_tree().process_frame
	if path != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()
