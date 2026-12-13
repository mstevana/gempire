extends Node
## Screenshots of AGE's scripted grenade blast (level label 16: EXPLOS01 morphing 915 -> 916 at the triggering
## object, NBC blank) in the remake look (AgeBlast: ExplosionFX + the EXPLOS01 art's shards) at a few moments,
## and in the classic look (the original morph only): art/screenshots/age_grenade_blast_<t>s.png, _classic_<t>s.png.
## The label is emulated (no event scripts): the kit is moved to a guard, shown, morphed 4 frames a 70 ms tick
## (603's `block_until_done 4`) and hidden, as 603's script does.
## Run: ./godot_bg.sh --path . res://tests/age_grenade_blast_shot.tscn --quit-after 12000 -- --game=age --sandbox
##   [--out=dir] (default res://art/screenshots/)

const MOMENTS := [0.08, 0.25, 0.5, 1.2, 3.0, 7.0]

var out := "res://art/screenshots/"
var host: AgeMain


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	await get_tree().process_frame
	(Game.state() as AgeState).new_game()
	await _run(false)
	await _run(true)
	Music.quit(0)


func _build(classic: bool) -> void:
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
	for k in 10:
		await get_tree().process_frame


func _run(classic: bool) -> void:
	await _build(classic)
	var o := host.gameplay.combat._obj(197)  # an express guard (MOTO2): the triggering object
	var kit: WorldObj = null
	for w in host.world.objects:
		if w and w.model_name.get_basename().to_upper() == "EXPLOS01" and w.index == 95:
			kit = w
	var d := Vector2(0.3, -1.0).normalized() * 300.0
	var g := WorldLoader.to_godot([o.pos.x + d.x, 0, o.pos.z + d.y])
	host.player.global_position = Vector3(g.x, host.player.global_position.y, g.z)
	var t := WorldLoader.to_godot([o.pos.x, 0, o.pos.z])
	host.player.rotation.y = atan2(-(t.x - g.x), -(t.z - g.z))
	host.player.camera.rotation.x = deg_to_rad(6)
	o.hidden = true
	o.sync()
	kit.hidden = true
	kit.sync()
	for k in 6:
		await get_tree().process_frame
	# label 16: MOVE_TO_OBJ, then 603: morph_setup 915 -> 916, morph_frame 0, show_self, 4 frames a tick, hide_self
	kit.pos = Vector3(o.pos.x, 0, o.pos.z)
	kit.morph_src = Model3D.load_model("EXPLOS01.3D")
	kit.morph_dst = Model3D.load_model("EXPLOS02.3D")
	kit.set_morph_frame(0)
	kit.hidden = false
	kit.sync()
	var t0 := Time.get_ticks_msec()
	var tick := 0
	var moments: Array = [0.25] if classic else MOMENTS
	var i := 0
	while i < moments.size():
		await get_tree().process_frame
		var s := (Time.get_ticks_msec() - t0) / 1000.0
		while tick < int(s / 0.07) and not kit.hidden:
			tick += 1
			if kit.morph_frame >= WorldObj.MORPH_MAX:
				kit.hidden = true
			else:
				kit.set_morph_frame(kit.morph_frame + 4)
			kit.sync()
		if s >= moments[i]:
			await _shot("age_grenade_blast_%s%.2fs" % ["classic_" if classic else "", moments[i]])
			i += 1


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var p := out.path_join(name + ".png")
	img.save_png(ProjectSettings.globalize_path(p) if p.begins_with("res://") else p)
	print("saved ", p)
