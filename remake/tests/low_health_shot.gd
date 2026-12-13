extends Node
## Screenshots of the low-health vignette (scripts/fx/low_health_vignette.gd) in the remake looks (modern HUD and
## remade cockpit) at 25 % and 5 % health: art/screenshots/low_health_vignette_<game>_<look>_<25|05>.png.
## Run (windowed, through godot_bg.sh):
##   ./godot_bg.sh --path . --quit-after 6000 res://tests/low_health_shot.tscn -- --sandbox            (GE)
##   ./godot_bg.sh --path . --quit-after 6000 res://tests/low_health_shot.tscn -- --game=age --sandbox (AGE)
##   [--out=dir]  (default res://art/screenshots/)
## Nothing is saved (Display.fixed); user files go to a private test folder (UserPaths).

const MainScene := preload("res://scenes/main.tscn")
const LEVELS := [0.25, 0.05]

var out := "res://art/screenshots/"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	Display.fixed = true
	Display.low_health_vignette = true
	await get_tree().process_frame
	if Game.id == "age":
		await _age()
	else:
		await _ge()
	Music.quit(0)


func _ge() -> void:
	for look in ["modern", "remade"]:
		var m := MainScene.instantiate()
		m.planet = 1
		m.test_mode = true
		add_child(m)
		for i in 90:  # past the arrival effect, which refills the stats
			await get_tree().process_frame
		m.hud.cockpit.set_mode(Cockpit.Mode.REMADE if look == "remade" else Cockpit.Mode.MODERN)
		m.stats.godmode = false
		for f in LEVELS:
			var life := roundi(f * SurvivalStats.MAX[3])
			for i in 150:
				m.stats.life = life
				await get_tree().process_frame
			await _shot(m.low_health, "ge_%s_%02d" % [look, roundi(f * 100)])
		m.queue_free()
		await get_tree().process_frame


func _age() -> void:
	(Game.state() as AgeState).new_game()
	for look in ["modern", "remade"]:
		var host := AgeMain.new()
		host.manual = true
		add_child(host)
		host.build("M1_00")
		host.shell.set_mode(look, false)
		host.gameplay.flash_on_hit = false
		var stats := AgeScriptStats.of(host.state)
		for f in LEVELS:
			var surv := roundi(f * AgeStats.SURVIVAL_MAX)
			for i in 150:
				stats.set_stat(3, surv)
				await get_tree().process_frame
			await _shot(host.shell.low_health, "age_%s_%02d" % [look, roundi(f * 100)])
		host.queue_free()
		await get_tree().process_frame


## At the pulse's brightest point, so the pictures compare.
func _shot(v: LowHealthVignette, name: String) -> void:
	v._phase = 0.0
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var p := out.path_join("low_health_vignette_%s.png" % name)
	img.save_png(ProjectSettings.globalize_path(p) if p.begins_with("res://") else p)
	print("saved %s (strength %.2f)" % [p, v.strength])
