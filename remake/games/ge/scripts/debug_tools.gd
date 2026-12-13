class_name DebugTools
extends Node
## The original's hidden debug menu (game_rules.md §2, 07A4:1616, 12CE:1B99). Hold C + A + I together
## (physical C, Q, I: "A" is the AZERTY key in the QWERTY Q position) to unlock it: five beeps and the
## programmer's credit line. Then the Esc menu shows "Debug" with the five cheats, and holding Alt shows
## each NPC's AI line `A:%02d P:%02d B:%02d T:%02d` (A, P, cooldown, state) above it.

signal unlocked_changed

const CREDIT := "Programming:MARCIACQ Mathieu.Menu Unlocked!"
const NAMES := ["debug_life", "debug_objects", "debug_collision", "debug_noclip", "debug_info"]

var host  # main.gd
var unlocked := false
var infinite_life := false
var view_collision := false
var no_collision := false
var _labels := {}  # npc obj index -> Label3D
var _collision_mat: StandardMaterial3D


func _process(_delta: float) -> void:
	if not unlocked and Input.is_physical_key_pressed(KEY_C) and Input.is_physical_key_pressed(KEY_Q) \
			and Input.is_physical_key_pressed(KEY_I):
		_unlock()
	if unlocked:
		_ai_lines(Input.is_physical_key_pressed(KEY_ALT))


func _unlock() -> void:
	unlocked = true
	host.hud.show_message(CREDIT, 4.0)
	for i in 5:  # five beeps (07A4:1616)
		_beep()
		await get_tree().create_timer(0.12).timeout
	unlocked_changed.emit()


func _beep() -> void:
	speaker_tone(self, 2000.0, 0.07)


## A PC-speaker square tone of `hz` for `seconds` (the original programs PIT channel 2: 359A:000A on,
## 359A:0004 off), played as a child of `parent`. Also used for the suffocation tone (300E:0036).
static func speaker_tone(parent: Node, hz: float, seconds: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 44100.0
	gen.buffer_length = seconds + 0.1
	var p := AudioStreamPlayer.new()
	p.stream = gen
	parent.add_child(p)
	p.play()
	var pb: AudioStreamGeneratorPlayback = p.get_stream_playback()
	if pb:
		for i in int(gen.mix_rate * seconds):
			var v := 0.25 if int(i * 2.0 * hz / gen.mix_rate) % 2 == 0 else -0.25
			pb.push_frame(Vector2(v, v))
	parent.get_tree().create_timer(seconds + 0.15).timeout.connect(p.queue_free)


## Cheat k (0..4) on/off; returns the new state.
func toggle(k: int) -> bool:
	match k:
		0:
			infinite_life = not infinite_life
			host.stats.godmode = infinite_life
			return infinite_life
		1:
			for it in GameState.items:  # sets every object's owned flag
				if int(it.holder) < 10 and not it.spare and int(it.in_inventory) == 0:
					it.in_inventory = 1
					# remake: the world copy goes away as on a pickup (the original leaves it standing)
					var idx := int(it.world_obj)
					if idx > 0 and idx < host.world.objects.size():
						var wo: WorldObj = host.world.objects[idx]
						wo.room = 0
						wo.hidden = true
						wo.sync()
			host._auto_radar()
			return true
		2:
			view_collision = not view_collision
			_show_collision(view_collision)
			return view_collision
		3:
			no_collision = not no_collision
			host.player.collision_mask = WorldLoader.GROUND_LAYER if no_collision else 1
			return no_collision
		4:
			host.vm.trace = not host.vm.trace  # every script event printed (the original's info mode)
			return host.vm.trace
	return false


func state(k: int) -> bool:
	return [infinite_life, false, view_collision, no_collision, host.vm.trace][k]


## Collision viewer (1F65:038E): the solid objects' original blockout shapes, drawn translucent red.
func _show_collision(on: bool) -> void:
	if _collision_mat == null:
		_collision_mat = StandardMaterial3D.new()
		_collision_mat.albedo_color = Color(1, 0.1, 0.1, 0.35)
		_collision_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_collision_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_collision_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_collision_mat.no_depth_test = true
	for wo in host.world.objects:
		if wo.collision == null or wo.visual == null:
			continue
		var art: bool = wo.visual.has_meta("art_replacement")
		if on and wo.solid and not wo.in_store:
			wo.visual.set_meta("dbg_layers", wo.visual.layers)
			wo.visual.set_meta("dbg_mat", wo.visual.material_override)
			wo.visual.layers = 1
			wo.visual.material_override = _collision_mat
		elif wo.visual.has_meta("dbg_layers"):
			wo.visual.layers = wo.visual.get_meta("dbg_layers")
			wo.visual.material_override = wo.visual.get_meta("dbg_mat")
			wo.visual.remove_meta("dbg_layers")
			wo.visual.remove_meta("dbg_mat")
			if not art:
				host.apply_fx(wo)


func _ai_lines(show: bool) -> void:
	for npc in GameState.npc_table:
		var idx := int(npc.obj_index)
		if idx >= host.world.objects.size():  # a freed host still ticking after another planet's table loaded
			continue
		var wo: WorldObj = host.world.objects[idx]
		var l: Label3D = _labels.get(idx)
		if not show or int(npc.hp) <= 0 or wo.in_store:
			if l:
				l.visible = false
			continue
		if l == null:
			l = Label3D.new()
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.no_depth_test = true
			l.font_size = 40
			l.pixel_size = 0.004
			l.modulate = Color(0.6, 1.0, 0.6)
			l.outline_size = 8
			host.add_child(l)
			_labels[idx] = l
		l.visible = true
		l.text = "A:%02d P:%02d B:%02d T:%02d" % [int(npc.A), int(npc.P), int(npc.cool), int(npc.ai_state)]
		l.global_position = wo.root.global_position + Vector3(0, 1.6, 0)
