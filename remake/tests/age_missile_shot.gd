extends Node
## Screenshots of AGE's missile flight (art/screenshots/age_missile_<prefix>_<view>.png; README "AGE leftovers"
## Missile camera): the launch, the flight in the three looks, a side view of the missile from a second camera,
## and the player's view just after the flight ends; `flight_<look>_bank` = steering hard left (steer -18, the
## original's 18-degree bank, DOSBox 2026-10-04). The host runs without the level scripts, so the launch script's
## grey palette (A(WORLD, 1) -> CALL 98: PALETTE 4..14) is applied here as the script would.
## Run (windowed, behind the other windows): ./godot_bg.sh --path . res://tests/age_missile_shot.tscn --quit-after 9000
##   -- --game=age --sandbox [--prefix=after] [--out=dir] [--only=launch,flight_modern,...]

var out := "res://art/screenshots/"
var prefix := "after"
var only := []
var host: AgeMain


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--prefix="):
			prefix = a.substr(9)
		elif a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
	await get_tree().process_frame
	(Game.state() as AgeState).new_game()
	for look in ["modern", "remade", "classic"]:
		if _wanted("flight_" + look):
			await _flight(look)
		if _wanted("flight_%s_bank" % look):
			await _flight(look, true)
	if _wanted("launch"):
		await _launch()
	if _wanted("side"):
		await _side()
	if _wanted("end"):
		await _end()
	Music.quit(0)


func _wanted(n: String) -> bool:
	return only.is_empty() or n in only


func _build(look := "modern") -> void:
	if host:
		host.queue_free()
		await get_tree().process_frame
	host = AgeMain.new()
	host.manual = true
	add_child(host)
	host.build("M1_00")
	var sh = host.get("shell")
	if sh and sh.has_method("set_mode"):
		sh.set_mode(look, false)
	host.gameplay.flash_on_hit = false
	for k in 10:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var p := out.path_join("age_missile_%s_%s.png" % [prefix, name])
	img.save_png(ProjectSettings.globalize_path(p) if p.begins_with("res://") else p)
	print("saved ", p)


func _launch_missile() -> void:
	var g := host.gameplay
	g.selector.take(84)
	g.selector.select(84)
	g.selector.toggle()
	g.start_missile()
	_grey_palette()


## The launch script's CALL 98 (label 98 of the level): PALETTE 4..14 greys (21 / 22 are the sky / ground
## flashes the missile view never draws).
func _grey_palette() -> void:
	for t in AgeData.level(host.level).get("triggers", []):
		if String(t.get("event", "")) == "label" and int(t.get("key", 0)) == 98:
			for l in t.get("script", []):
				var w := String(l).split(" ", false)
				if w.size() >= 6 and w[1] == "PALETTE" and int(w[2]) < 16:
					host.palette.set_entry(int(w[2]), Color8(int(w[3]) * 255 / 63, int(w[4]) * 255 / 63, int(w[5]) * 255 / 63))


func _flight(look: String, bank := false) -> void:
	await _build(look)
	_launch_missile()
	host.gameplay.missile.pointer_x = 172
	for k in 70:
		await get_tree().process_frame
	if bank:   # pointer far left: steer -18 at once, the view banks 18 degrees (horizon high on the left)
		host.gameplay.missile.pointer_x = 160 - 6 * 18
		var t0 := host.gameplay.missile.ticks
		while host.gameplay.missile.ticks < t0 + 4:   # four ticks: the drawn pose (between two) is at the full bank
			await get_tree().process_frame
		print("bank %d, heading %d" % [host.gameplay.missile.bank(), host.gameplay.missile.heading()])
	await _shot("flight_" + look + ("_bank" if bank else ""))
	host.gameplay.end_missile()


func _launch() -> void:
	await _build()
	_launch_missile()
	for k in 4:
		await get_tree().process_frame
	await _shot("launch")
	host.gameplay.end_missile()


## A second camera beside the flight path looking at the missile (the remake look's model, exhaust and glow).
func _side() -> void:
	await _build()
	_launch_missile()
	host.gameplay.missile.pointer_x = 166
	for k in 40:
		await get_tree().process_frame
	var g := host.gameplay
	var cam := Camera3D.new()
	cam.fov = 50
	host.add_child(cam)
	for k in 6:
		var t := g.missile.godot_transform(1.0)
		var fwd := -t.basis.z
		var side := fwd.cross(Vector3.UP).normalized()
		cam.global_position = t.origin + side * 1.6 + Vector3.UP * 0.35 + fwd * 0.9
		cam.look_at(t.origin - fwd * 0.6, Vector3.UP)
		cam.current = true
		await get_tree().process_frame
	await _shot("side")
	cam.queue_free()
	g.end_missile()


## The player's view right after the flight ends (the missile was ahead of the FORMEC).
func _end() -> void:
	await _build()
	_launch_missile()
	for k in 24:
		await get_tree().process_frame
	# the player turned toward the missile, so the view that comes back sees where it was
	var at: Vector3 = host.gameplay.missile_node.global_position if host.gameplay.get("missile_node") else Vector3.ZERO
	var me := host.player.global_position
	host.player.rotation.y = atan2(-(at.x - me.x), -(at.z - me.z))
	host.gameplay.end_missile()
	host.player.camera.look_at(at, Vector3.UP)
	for k in 3:
		await get_tree().process_frame
	await _shot("end")
