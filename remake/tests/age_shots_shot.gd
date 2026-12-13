extends Node
## Screenshots of every AGE weapon's shot look (art/screenshots/age_shots_<weapon>.png; README "AGE gameplay"
## Looks): the player's weapons in flight and at the hit (remake look), the Beings' / creatures' shot types, the
## grenade and mine explosions, a thrown item, the original look's lines and hit picture, the missile camera.
## Run (windowed, off-screen): ./godot_bg.sh --path . res://tests/age_shots_shot.tscn --quit-after 9000 -- --game=age --sandbox
##   [--out=dir] (default res://art/screenshots/)   [--only=name,name]

var out := "res://art/screenshots/"
var only := []
var host: AgeMain


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
	await get_tree().process_frame
	(Game.state() as AgeState).new_game()
	# player weapons: [name, item, frames after the shot for the picture]
	for w in [["spherogel", 75, 4], ["spherogel_hit", 75, 10], ["gas", 8, 4], ["gas_hit", 8, 16], ["fusion", 9, 4],
			["fusion_hit", 9, 10], ["laser_light", 7, 1], ["laser_heavy", 84, 1], ["grenade", 63, 8], ["grenade_burst", 63, 30]]:
		if _wanted(w[0]):
			await _player(w[0], int(w[1]), int(w[2]))
	for t in [["npc_plasma", 5], ["npc_laser", 12], ["npc_heavy_laser", 13], ["npc_stunner", 9], ["npc_spherogel", 1],
			["creature_gas", 3], ["npc_grenade", 7]]:
		if _wanted(t[0]):
			await _npc(t[0], int(t[1]))
	if _wanted("mine"):
		await _mine()
	if _wanted("thrown"):
		await _thrown()
	if _wanted("classic"):
		await _player("classic", 84, 1, true)
	if _wanted("missile"):
		await _missile()
	Music.quit(0)


func _wanted(n: String) -> bool:
	return only.is_empty() or n in only


func _build(classic := false) -> void:
	if host:
		host.queue_free()
		await get_tree().process_frame
	host = AgeMain.new()
	host.manual = true
	add_child(host)
	host.build("M1_00")
	var sh = host.get("shell")
	if sh and sh.has_method("set_mode"):
		sh.set_mode("classic" if classic else "modern", false)
	host.gameplay.flash_on_hit = false
	host.gameplay.combat.debug_alt = false
	for k in 10:
		await get_tree().process_frame


func _face(o: WorldObj, dist: float, side := Vector2(0.3, -1.0)) -> void:
	var d := side.normalized() * dist
	var at := Vector2(o.pos.x + d.x, o.pos.z + d.y)
	var g := WorldLoader.to_godot([at.x, 0, at.y])
	host.player.global_position = Vector3(g.x, host.player.global_position.y, g.z)
	var t := WorldLoader.to_godot([o.pos.x, 0, o.pos.z])
	host.player.rotation.y = atan2(-(t.x - g.x), -(t.z - g.z))
	host.player.camera.rotation.x = deg_to_rad(-3)


func _target() -> WorldObj:
	var o := host.gameplay.combat._obj(197)  # a hostile express guard (MOTO2)
	o.hidden = false
	o.sync()
	return o


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var p := out.path_join("age_shots_%s.png" % name)
	img.save_png(ProjectSettings.globalize_path(p) if p.begins_with("res://") else p)
	print("saved ", p)


func _player(name: String, item: int, frames: int, classic := false) -> void:
	await _build(classic)
	var g := host.gameplay
	var o := _target()
	_face(o, 130)
	for k in 8:
		await get_tree().process_frame
	_face(o, 130)
	g.stats.reset()
	g.selector.take(item)
	g.selector.select(item)
	g.selector.armed = 2   # F1: only an armed weapon fires (07B9:0749 / 1FBF)
	g.fire()
	for k in frames:
		await get_tree().process_frame
	await _shot(name)


func _npc(name: String, kind: int) -> void:
	await _build()
	var g := host.gameplay
	var o := _target()
	_face(o, 90, Vector2(1.0, -0.4))
	for k in 8:
		await get_tree().process_frame
	_face(o, 90, Vector2(1.0, -0.4))
	g._on_windup(o)
	for k in 6:
		await get_tree().process_frame
	g._on_shot(o, kind)
	for k in 5:
		await get_tree().process_frame
	await _shot(name)


func _mine() -> void:
	await _build()
	var o := _target()
	_face(o, 160)
	for k in 8:
		await get_tree().process_frame
	_face(o, 160)
	host.gameplay._blast(o.pos, 2.5)
	for k in 14:
		await get_tree().process_frame
	await _shot("mine")


func _thrown() -> void:
	await _build()
	var g := host.gameplay
	var o := _target()
	_face(o, 90)
	host.player.rotation.y += deg_to_rad(25)
	host.player.camera.rotation.x = deg_to_rad(-12)
	for k in 8:
		await get_tree().process_frame
	g.selector.take(54)
	g.selector.select(54)
	g.throw()
	for k in 9:
		await get_tree().process_frame
	await _shot("thrown")


func _missile() -> void:
	await _build()
	var g := host.gameplay
	g.selector.take(84)
	g.selector.select(84)
	g.selector.toggle()
	g.start_missile()
	g.missile.pointer_x = 175
	for k in 160:
		await get_tree().process_frame
	await _shot("missile_camera")
	g.end_missile()
