extends Node
## Visual check (not a test suite): the classic cockpit's conversation screen (ClassicDialogue, the original
## EMPSPK screen with the software-rendered head) and the remake's head beside the original head.
## Run (windowed, for the remake head): godot --path . res://tests/classic_talk_shot.tscn -- --sandbox
##   --out=C:/path/prefix [--talk=302] [--world=1]
## -> <prefix>_head_full_{calm,angry,fearful,blink,mouth,shake}.png (remake head | original head window),
##    <prefix>_dialogue_{start,hover,npc_line,end}.png, <prefix>_dialogue_portraits.png (the 9 expressions),
##    <prefix>_dialogue_pointer{,_clipped,_frames}.png (the original pointer), the transitions
##    <prefix>_dialogue_{fade_out_cockpit,fade_in,wipe_in,wipe_out}.png (half way; fade_out_cockpit is the window),
##    the cockpit's palette fade (ClassicFade, the window) <prefix>_fade_palette_out_{16,32,48}.png and, after the
##    talk, <prefix>_fade_palette_in_{16,40}.png,
##    and with --yesno (planet 2, a Scarlet soldier): <prefix>_dialogue_yes_no.png.

const MainScene := preload("res://scenes/main.tscn")
const SCALE := 3

var out := ""


func _ready() -> void:
	var planet := 1
	var npc_obj := 302
	var yesno := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--world="):
			planet = int(a.substr(8))
		elif a.begins_with("--talk="):
			npc_obj = int(a.substr(7))
		elif a == "--yesno":
			yesno = true
	var m := MainScene.instantiate()
	m.planet = planet
	m.test_mode = true
	add_child(m)
	await get_tree().process_frame
	m.stats.godmode = true
	m.npc_ai.set_process(false)
	m.animals.spawning = false
	for i in 20:
		await get_tree().process_frame
	if yesno:
		await _yes_no(m)
		Music.quit(0)
		return
	var npc: Dictionary = GameState.npcs[npc_obj]
	var head_def: Dictionary = m.dialogue_db.head_for(int(npc.npc_type))
	var states := {"calm": [0, 0], "angry": [10, 0], "fearful": [0, 10], "blink": [3, 3], "mouth": [3, 3], "shake": [3, 3]}
	# 1) the remake's head (classic look off), same moods
	m.hud.cockpit.set_mode(Cockpit.Mode.REMADE)
	var vp := SubViewport.new()
	vp.size = Vector2i(316, 316)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var th := DialogueUI.setup_head_viewport(vp)
	TalkingHead.freeze = true
	th.set_head(head_def)
	var remake := {}
	for s in states:
		th.rotation = Vector3.ZERO
		th.set_mood(states[s][0], states[s][1], true)
		th.set_pose_override({"blink": 0.6 if s == "blink" else 0.0, "jaw": 1.0 if s == "mouth" else 0.0})
		if s == "shake":
			th.play([{"axis": "y", "steps": 4, "deg_per_step": 3}])
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		remake[s] = vp.get_texture().get_image()
	vp.queue_free()
	TalkingHead.freeze = false
	# 2) the classic cockpit's conversation screen
	m.hud.cockpit.set_mode(Cockpit.Mode.CLASSIC)
	await get_tree().process_frame
	m._debug_talk = npc_obj
	# as if the Dialogue button had been clicked: the click frame, the pointer on the button
	ClassicPointer.frame = 8
	ClassicPointer.last_at = Vector2i(ClassicCockpit.load_rects()[ClassicCockpit.R.DIALOGUE].get_center())
	m._start_talk(npc_obj)
	var ui: DialogueUI = m._dialogue
	var cd: ClassicDialogue = ui.classic
	cd.set_process(false)   # ticks and retraces driven here
	# the opening transition: the cockpit's palette fade (entries 0..15 only: the sky / ground ramps and the ground
	# dots stay lit), the conversation palette fade, the wipe
	for k in [16, 32, 48]:
		while cd.cockpit_fade and cd.cockpit_fade.k < k:
			cd.vsync()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		_save(shot, "fade_palette_out_%d" % k)
		if k == 32:
			_save(shot, "dialogue_fade_out_cockpit")
	cd.finish_transition_to(ClassicDialogue.Phase.FADE_IN)
	for i in 12:
		cd.vsync()
	_save_screen(cd, "dialogue_fade_in")
	cd.finish_transition_to(ClassicDialogue.Phase.WIPE_IN)
	for i in 60:
		cd.vsync()
	_save_screen(cd, "dialogue_wipe_in")
	cd.finish_transition()
	cd.head.rng.seed = 1
	for i in 40:
		cd.tick()
	_save_screen(cd, "dialogue_start")
	# the head states, cropped from the screen beside the remake's
	for s in states:
		var h := cd.head
		h.anim.clear()
		h.setup(head_def, int(npc.npc_type), ClassicDialogue._sheet, ClassicDialogue._rects)
		h.target = ClassicHead.target_of(states[s][0], states[s][1])
		h.shown = h.target
		h.eye = 0
		h.eye_step = 16
		h.eye_wait = 30
		h.mouth = 64
		h.mouth_on = false
		h.talk = 0
		h.rng.seed = 7
		match s:
			"blink":
				h.eye = 16
				h.eye_wait = 0   # this frame: 32, half closed
			"mouth":
				h.mouth = 16
				h.mouth_step = -16
				h.mouth_on = true
				h.talk = 6       # this frame: 0, open
			"shake":
				h.queue(ClassicHead.parse_face_anim("A4a8A4"))
				for i in 4:
					h.frame()   # 4 steps of 3 degrees applied: 12 degrees
		h.frame()
		cd._blit_head()
		var crop := cd.image().get_region(Rect2i(224, 62, 87, 95))
		crop.resize(crop.get_width() * 4, crop.get_height() * 4, Image.INTERPOLATE_NEAREST)
		var r: Image = remake[s]
		r.convert(Image.FORMAT_RGB8)
		r.resize(crop.get_height(), crop.get_height(), Image.INTERPOLATE_BILINEAR)
		var img := Image.create(r.get_width() + crop.get_width() + 12, crop.get_height(), false, Image.FORMAT_RGB8)
		img.fill(Color(0.2, 0.2, 0.2))
		img.blit_rect(r, Rect2i(Vector2i.ZERO, r.get_size()), Vector2i.ZERO)
		img.blit_rect(crop, Rect2i(Vector2i.ZERO, crop.get_size()), Vector2i(r.get_width() + 12, 0))
		_save(img, "head_full_" + s)
	# portraits: the 9 grid boxes
	var strip := Image.create(9 * (74 * 3 + 6), 81 * 3, false, Image.FORMAT_RGB8)
	for g in 9:
		cd.grid = g
		cd._portrait()
		var pr := cd.image().get_region(Rect2i(15, 52, 74, 81))
		pr.resize(74 * 3, 81 * 3, Image.INTERPOLATE_NEAREST)
		strip.blit_rect(pr, Rect2i(Vector2i.ZERO, pr.get_size()), Vector2i(g * (74 * 3 + 6), 0))
	_save(strip, "dialogue_portraits")
	cd.grid = 4
	cd._portrait()
	# hover: the pointer on the friendly mask previews the player's line
	cd.move_pointer(ClassicDialogue.MASK_CENTRES[0])
	for i in 2:
		cd.tick()
	_save_screen(cd, "dialogue_hover")
	_pointer_shots(cd)
	cd.move_pointer(ClassicDialogue.MASK_CENTRES[0])
	for i in 2:
		cd.tick()
	# click: the line is said, the NPC answers, mouth half open
	cd.click()
	for i in 5:
		cd.tick()
	_save_screen(cd, "dialogue_npc_line")
	# play on until the end
	for n in 40:
		if cd.conv.ended:
			break
		for i in 20:
			cd.tick()
		if cd.mode == ClassicDialogue.Mode.WAIT_PRESS or cd.mode == ClassicDialogue.Mode.WAIT_RELEASE0:
			cd.click()
			continue
		cd.move_pointer(ClassicDialogue.MASK_CENTRES[[4, 0, 2, 4, 6][n % 5]])
		cd.tick()
		cd.click()
	for i in 3:
		cd.tick()
	_save_screen(cd, "dialogue_end")
	# leaving: beeps, colour 0 to black, the roll-up wipe half way
	for i in 6:
		if cd.phase != ClassicDialogue.Phase.RUN:
			break
		cd.click(2 if i % 2 == 0 else 1)
		for j in 3:
			cd.tick()
	cd.finish_transition_to(ClassicDialogue.Phase.WIPE_OUT)
	for i in 85:
		cd.vsync()
	_save_screen(cd, "dialogue_wipe_out")
	# the cockpit coming back: the bare EMPFD frame (3D window colour 0) fading in from black (17E4:3622..3687)
	cd.finish_transition_to(ClassicDialogue.Phase.CLOSED)
	var f: ClassicFade = cd.cockpit_fade
	if f:
		f.set_process(false)
		for k in [16, 40]:
			while f.k < k:
				f.step()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			_save(get_viewport().get_texture().get_image(), "fade_palette_in_%d" % k)
		f.finish()
	Music.quit(0)


## The pointer: over a mask and cut at the panel's edge (zoomed crops of the centre panel), and its sprites.
func _pointer_shots(cd: ClassicDialogue) -> void:
	var crop := Rect2i(110, 56, 100, 90)
	var z := 6
	cd.move_pointer(ClassicDialogue.MASK_CENTRES[2] + Vector2i(-6, 3))
	cd.tick()
	var a := cd.image().get_region(crop)
	a.resize(crop.size.x * z, crop.size.y * z, Image.INTERPOLATE_NEAREST)
	_save(a, "dialogue_pointer")
	cd.move_pointer(Vector2i(0, 70))   # clamped to (126, 70): the left half and the rows above 66 are cut
	cd.tick()
	var b := cd.image().get_region(crop)
	b.resize(crop.size.x * z, crop.size.y * z, Image.INTERPOLATE_NEAREST)
	_save(b, "dialogue_pointer_clipped")
	# all sprites, in the conversation palette (left) and in planet 1's (right), on colour 8 / 0
	var n := 15
	var cell := 18
	var sheet := Image.create(n * cell * 2 + 8, cell, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.15, 0.15, 0.15))
	var cockpit_pal := ClassicModels.palette(1)
	for f in n:
		var s := ClassicPointer.sprite(f)
		for half in 2:
			var ox := f * cell + half * (n * cell + 8)
			for y in cell:
				for x in cell:
					sheet.set_pixel(ox + x, y, ClassicModels.dialogue_colour(8) if half == 0 else cockpit_pal[0])
			var size: Vector2i = s.size
			for y in size.y:
				for x in size.x:
					var c: int = s.px[y * size.x + x]
					if c != 0:
						sheet.set_pixel(ox + 1 + x, 1 + y, ClassicModels.dialogue_colour(c) if half == 0 else cockpit_pal[c])
	sheet.resize(sheet.get_width() * 6, sheet.get_height() * 6, Image.INTERPOLATE_NEAREST)
	_save(sheet, "dialogue_pointer_frames")


func _yes_no(m: Node) -> void:
	m.hud.cockpit.set_mode(Cockpit.Mode.CLASSIC)
	var obj := -1
	for k in GameState.npcs:
		if int(GameState.npcs[k].npc_type) == 1 and int(GameState.npcs[k].hp) > 0 and Conversation.can_talk(GameState.npcs[k]):
			obj = k
			break
	m._debug_talk = obj
	m._start_talk(obj)
	var cd: ClassicDialogue = m._dialogue.classic
	cd.set_process(false)
	cd.finish_transition()
	for i in 20:
		cd.tick()
	cd.conv.scene = 2   # the faction question (DLG2 scene 2, step 5, *03)
	cd.conv.step = 5
	for i in 6:
		cd.tick()
	print("yes/no mode: ", cd.mode == ClassicDialogue.Mode.YESNO)
	_save_screen(cd, "dialogue_yes_no")


func _save_screen(cd: ClassicDialogue, name: String) -> void:
	var img := cd.image()
	img.resize(ClassicDialogue.SW * SCALE, ClassicDialogue.SH * SCALE, Image.INTERPOLATE_NEAREST)
	_save(img, name)


func _save(img: Image, name: String) -> void:
	if out == "":
		return
	var path := "%s_%s.png" % [out, name]
	img.save_png(path)
	print("saved ", path)
