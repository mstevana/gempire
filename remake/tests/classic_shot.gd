extends Node
## Visual check (not a test suite): the same frame in the remade cockpit and in the classic cockpit (the original
## look: original models, flat sky and ground, no remake overlays; main.set_classic_look).
## Run: godot --path . --quit-after 1500 res://tests/classic_shot.tscn -- --out=C:/path/prefix [--world=1|2|4]
##   [--at=x,z (original units)] [--look=yaw,pitch] [--inside=MODEL[:n]] (stand in the n-th object of that model)
##   [--npc=n] (6 m in front of the n-th living NPC, facing it; --npc-dist=m, --npc-side=deg round it) [--animal=variant] (one spawned 5 m ahead)
##   [--outside] (outside view: the own pod) [--weapon=dtype] (select the first weapon item of that damage type:
##   the own pod's turret follows it) [--modern] [--hand=tool|weapon] [--armed] (the current hand, armed)
##   [--view-range=N] (ViewRange.current; above 525 the classic look draws the ground dots, ClassicGroundDots)
##   [--radar=mode] (the detector item whose param is that T258A mode, put in the inventory and selected)
##   [--zoom=n] (radar zoom [0xE2C]) [--turbo-fog=n] ([0x128C], the far-object interlace threshold range x n >> 4)
##   -> <prefix>_remade.png, <prefix>_classic.png
##   [--pointer=x,y] (pointer mode, the cursor at x,y of the classic 320x200 frame; classic only) ->
##   <prefix>_{plain,weapon,tool,click}.png: the original pointer sprite (ClassicPointer) as the classic cockpit
##   draws it (frame 0; crosshair with a weapon armed and tool symbol with a tool armed over the view rows 31..120;
##   the click flash, frame 8), and <prefix>_zoom.png (the four, cropped round the pointer, 6x).

const MainScene := preload("res://scenes/main.tscn")


func _ready() -> void:
	var out := ""
	var planet := 1
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--world="):
			planet = int(a.substr(8))
	var m := MainScene.instantiate()
	m.planet = planet
	m.test_mode = true
	add_child(m)
	await get_tree().process_frame
	m.stats.godmode = true
	m.npc_ai.set_process(false)
	m.animals.spawning = false
	var p: Player = m.player
	for a in args:
		if a.begins_with("--at="):
			var v := a.substr(5).split_floats(",")
			var g := WorldLoader.to_godot([v[0], 0, v[1]])
			p.global_position = Vector3(g.x, p.global_position.y, g.z)
		elif a.begins_with("--inside="):
			var spec := a.substr(9).split(":")
			var nth := int(spec[1]) if spec.size() > 1 else 0
			for wo in m.loader.objects:
				if wo.model_name.get_basename() == spec[0] and not wo.hidden and not wo.in_store:
					if nth == 0:
						p.global_position = Vector3(wo.root.global_position.x, p.global_position.y, wo.root.global_position.z)
						break
					nth -= 1
		elif a.begins_with("--npc="):
			var nth := int(a.substr(6))
			for wo in m.loader.objects:
				if wo.visual and wo.visual.name.begins_with("FORMEC01") and not wo.hidden and not wo.in_store:
					if nth == 0:
						var t: Vector3 = wo.root.global_position
						var f: Vector3 = -wo.root.global_basis.z
						var dist := 6.0
						var side := 0.0
						for b in args:
							if b.begins_with("--npc-dist="):
								dist = float(b.substr(11))
							elif b.begins_with("--npc-side="):
								side = deg_to_rad(float(b.substr(11)))
						f = Vector3(f.x, 0, f.z).normalized().rotated(Vector3.UP, side)
						p.global_position = t + f * dist + Vector3(0, 0.1, 0)
						p.look_at(Vector3(t.x, p.global_position.y, t.z), Vector3.UP)
						var pod = wo.visual
						print("npc pod: role ", pod.get("role"), " turret ", pod.get("turret"), " obj ", wo.index)
						break
					nth -= 1
	for a in args:
		if a.begins_with("--look="):
			var v := a.substr(7).split_floats(",")
			p.rotation.y = deg_to_rad(-v[0])
			if v.size() > 1:
				p.camera.rotation.x = deg_to_rad(v[1])
		elif a.begins_with("--view-range="):
			ViewRange.current = int(a.substr(13))
		elif a.begins_with("--radar="):
			for i in GameState.items.size():
				var it: Dictionary = GameState.items[i]
				if int(it.get("holder", -1)) == 4 and int(it.get("param", -1)) == int(a.substr(8)):
					it.in_inventory = 1
					GameState.hand.radar = i
					break
		elif a.begins_with("--zoom="):
			m.hud.radar.zoom = int(a.substr(7))
		elif a.begins_with("--turbo-fog="):
			m.far_fog = int(a.substr(12))
		elif a.begins_with("--weapon="):
			for i in GameState.items.size():
				if int(GameState.items[i].get("holder", -1)) == 1 and int(GameState.items[i].get("kind", -1)) == int(a.substr(9)):
					GameState.hand.weapon = i
					break
		elif a.begins_with("--hand="):   # the current hand (tool / weapon): the classic control screen shows its item
			m._current_hand = a.substr(7)
		elif a == "--armed":
			m._armed_hand = m._current_hand
		elif a == "--outside":
			p.set_external(true)
		elif a.begins_with("--animal="):
			var variants: Array = GameState.world_data.get("animal_variants_e", [])
			var v: Dictionary = variants[clampi(int(a.substr(9)), 0, variants.size() - 1)]
			var ahead := p.global_position - p.global_basis.z * 4.0
			var at := WorldLoader.to_original(ahead)
			m.animals._spawn_at(Vector3(at.x, 0, at.z), v)
	for i in 40:
		await get_tree().process_frame
	get_tree().paused = true  # the same frame in both looks
	print("player at ", WorldLoader.to_original(p.global_position), " view range ", ViewRange.current)
	var ck: Cockpit = m.hud.cockpit
	var first := Cockpit.Mode.MODERN if "--modern" in args else Cockpit.Mode.REMADE
	for a in args:
		if a.begins_with("--pointer="):
			var v := a.substr(10).split_floats(",")
			await _pointer_shots(m, ck, Vector2i(int(v[0]), int(v[1])), out)
			get_tree().paused = false
			Music.quit(0)
			return
	if "--far-list" in args:   # debug: the objects the far-object interlace flags (classic look), with depth - R
		ck.set_mode(Cockpit.Mode.CLASSIC)
		m._classic_frame()
		var cam: Camera3D = p.camera
		var c := WorldLoader.to_original(cam.global_position)
		var fwd := WorldLoader.to_original(cam.global_position - cam.global_basis.z) - c
		fwd.y = 0.0
		fwd = fwd.normalized()
		for wo in m.loader.objects:
			if wo.visual and wo.visual.is_visible_in_tree():
				var d: Vector3 = wo.pos - c
				var depth := d.x * fwd.x + d.z * fwd.z
				if depth > 0.0 and absf(d.x * fwd.z - d.z * fwd.x) < depth * 1.5:
					print("far-list %s #%d at %s depth %d R %d -> %s" % [wo.model_name, wo.index, wo.pos, depth,
						m._radius(wo), "far" if int(depth) - int(m._radius(wo)) > m.far_threshold() else "near"])
	for mode in [first, Cockpit.Mode.CLASSIC]:
		ck.set_mode(mode)
		m.hud.show_message(" ")
		for i in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if out != "":
			var path := "%s_%s.png" % [out, "classic" if mode == Cockpit.Mode.CLASSIC else Cockpit.NAMES[mode]]
			get_viewport().get_texture().get_image().save_png(path)
			print("saved ", path)
	get_tree().paused = false
	Music.quit(0)


## The classic cockpit's pointer (pointer mode) at `at` (original pixels) in four states, the frame chosen by the
## cockpit's own rule (ClassicPointer.cockpit_frame, 0A2F:083D) for each. The tree is paused (the same frame),
## so the cockpit's per-frame update is done here.
func _pointer_shots(m: Node, ck: Cockpit, at: Vector2i, out: String) -> void:
	ck.set_mode(Cockpit.Mode.CLASSIC)
	m.hud.show_message(" ")
	ck.debug_point = at
	ck.pointer = true   # set_pointer() refuses while paused; the cockpit's update would drop it again
	ck.set_process(false)
	var cp: ClassicPointer = null
	for ch in ck.classic.get_children():
		if ch is ClassicPointer:
			cp = ch
	cp.set_process(false)   # its frame is set here (no real mouse button)
	var crops: Array[Image] = []
	for v in [["plain", "", false], ["weapon", "weapon", false], ["tool", "tool", false], ["click", "", true]]:
		m._armed_hand = v[1]
		ClassicPointer.frame = ClassicPointer.cockpit_frame(0, 0, cp._armed(), v[2], cp.position_px())
		ck.hover = ck.hotspot_at(ck._mouse())
		ck._tip.queue_redraw()
		cp.queue_redraw()
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		print("pointer %s: frame %d at %s, %d pixels" % [v[0], ClassicPointer.frame, cp.position_px(), cp.pixels().size()])
		if out != "":
			var path := "%s_%s.png" % [out, v[0]]
			img.save_png(path)
			print("saved ", path)
		var c := ck.classic.to_screen(Rect2(Vector2(at) - Vector2(20, 14), Vector2(40, 28)))
		var crop := img.get_region(Rect2i(c))
		crop.resize(40 * 6, 28 * 6, Image.INTERPOLATE_NEAREST)
		crops.append(crop)
	m._armed_hand = ""
	if out != "":
		var sheet := Image.create(crops.size() * (40 * 6 + 8) - 8, 28 * 6, false, Image.FORMAT_RGBA8)
		sheet.fill(Color(0.2, 0.2, 0.2))
		for i in crops.size():
			crops[i].convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(crops[i], Rect2i(Vector2i.ZERO, crops[i].get_size()), Vector2i(i * (40 * 6 + 8), 0))
		sheet.save_png("%s_zoom.png" % out)
		print("saved %s_zoom.png" % out)
