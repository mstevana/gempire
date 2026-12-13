extends Node
## Screenshots of AGE's combat and creatures in both looks (art/screenshots/age_gameplay_*.png).
## Run (windowed): godot --path . res://tests/age_gameplay_shot.tscn --quit-after 6000 -- --game=age --sandbox
##   [--out=dir]   (default res://art/screenshots/)

var out := "res://art/screenshots/"
var host: AgeMain


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	await get_tree().process_frame
	(Game.state() as AgeState).new_game()
	for look in ["remake", "classic"]:
		await _creatures("M1_00", 6, look, "creature_krab")
		await _creatures("M4_00", 3, look, "creature_bouyonkub")
		await _laser(look)
		await _npc_shot(look)
	await _grenade()
	Music.quit(0)


func _build(level: String, classic: bool) -> void:
	if host:
		host.queue_free()
		await get_tree().process_frame
	host = AgeMain.new()
	host.manual = true
	add_child(host)
	host.build(level)
	var sh = host.get("shell")
	if sh and sh.has_method("set_mode"):
		sh.set_mode("classic" if classic else "modern", false)
	else:
		host.set_classic_look(classic)
	host.gameplay.flash_on_hit = false
	for k in 10:
		await get_tree().process_frame


## Puts the player `dist` units from object o (original x, z), looking at it.
func _face(o: WorldObj, dist: float, side := Vector2(0.3, -1.0)) -> void:
	var d := side.normalized() * dist
	var at := Vector2(o.pos.x + d.x, o.pos.z + d.y)
	var g := WorldLoader.to_godot([at.x, 0, at.y])
	host.player.global_position = Vector3(g.x, host.player.global_position.y, g.z)
	var t := WorldLoader.to_godot([o.pos.x, 0, o.pos.z])
	host.player.rotation.y = atan2(-(t.x - g.x), -(t.z - g.z))
	host.player.camera.rotation.x = deg_to_rad(-4)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var p := out.path_join("age_gameplay_%s.png" % name)
	img.save_png(p if p.begins_with("res://") == false else ProjectSettings.globalize_path(p))
	print("saved ", p)


func _creatures(level: String, id: int, look: String, name: String) -> void:
	await _build(level, look == "classic")
	var c := host.gameplay.combat
	var rec := {}
	for r in c.creatures:
		if int(r.id) == id:
			rec = r
			break
	if rec.is_empty():
		return
	var o := c._obj(int(rec.obj_index))
	o.hidden = false
	o.sync()
	_face(o, 110)
	for k in 30:
		await get_tree().process_frame
	_face(o, 110)
	await _shot("%s_%s" % [name, look])


func _target_npc() -> WorldObj:
	var c := host.gameplay.combat
	var o := c._obj(197)  # a hostile express guard (MOTO2)
	o.hidden = false
	o.sync()
	return o


func _laser(look: String) -> void:
	await _build("M1_00", look == "classic")
	var g := host.gameplay
	var o := _target_npc()
	_face(o, 140)
	for k in 6:
		await get_tree().process_frame
	g.selector.take(84)  # Laser A (kind 13, the heavy beam)
	g.selector.select(84)
	g.stats.reset()
	# aim at the Being: the window centre is the aim; turn so it is under it
	g.selector.armed = 2   # F1: only an armed weapon fires (07B9:0749 / 1FBF)
	g.fire()
	await get_tree().process_frame
	await _shot("laser_%s" % look)


func _npc_shot(look: String) -> void:
	await _build("M1_00", look == "classic")
	var g := host.gameplay
	var o := _target_npc()
	_face(o, 80, Vector2(1.0, -0.4))
	var n := g.combat.npc_of(197)
	n.rt_dormant = 0
	n.rt_fire_count = int(n.fire_period) - 1
	var seen := false
	for k in 240:
		await get_tree().process_frame
		if int(n.rt_fire_delay) != 0:
			seen = true
		elif seen:
			break
	for k in 3:
		await get_tree().process_frame
	await _shot("npc_shot_%s" % look)


func _grenade() -> void:
	await _build("M1_00", false)
	var g := host.gameplay
	var o := _target_npc()
	_face(o, 160)
	for k in 6:
		await get_tree().process_frame
	g.selector.take(63)
	g.selector.select(63)
	g.selector.armed = 2   # F1: only an armed weapon fires (07B9:0749 / 1FBF)
	g.fire()
	for k in 12:
		await get_tree().process_frame
	await _shot("grenade_remake")
