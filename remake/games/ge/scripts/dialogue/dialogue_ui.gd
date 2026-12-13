class_name DialogueUI
extends CanvasLayer
## Conversation screen: talking head, NPC line, and the five tone "masks" (corners + centre of a
## 3x3 grid, as in the original). Hovering a tone previews the player's line.

signal closed

const NPC_DELAY := 0.7
## Grid position of each tone button (original mask layout).
const LAYOUT := {0: Vector2i(0, 0), 2: Vector2i(2, 0), 4: Vector2i(1, 1), 6: Vector2i(0, 2), 8: Vector2i(2, 2)}
## Remake: tone hotkeys tone_1..tone_5 (keys 1-5, numpad 7/9/5/1/3, pad LB/RB/Y/LT/RT) pick these masks in
## reading order; pad D-pad / arrows move between the masks (FOCUS_LINKS), A / Enter picks the focused one.
const TONE_ORDER := [0, 2, 4, 6, 8]
## mask -> [left, up, right, down] neighbour masks (the centre sits between the corners)
const FOCUS_LINKS := {0: [0, 0, 2, 4], 2: [0, 2, 2, 4], 4: [0, 0, 8, 6], 6: [6, 4, 8, 6], 8: [6, 4, 8, 8]}

var conv: Conversation
var head: TalkingHead
var _title: Label
var _npc_text: Label
var _player_text: Label
var _mood: Label
var _item_text: Label
var _buttons := {}
var _yes_no: HBoxContainer
## Scrollable transcript (this talk and earlier ones with the same NPC).
var transcript: RichTextLabel
var _npc_key := ""
var _npc_timer := -1.0
var _voice: AudioStreamPlayer
## the last voice played, [file, rate] (for tests)
var last_voice: Array = []
var _trigger_down := {}  # tone action -> its trigger is squeezed (pad LT / RT tone hotkeys)
## Classic cockpit (= the original look, ClassicModels.active): the original conversation screen
## (ClassicDialogue) replaces this screen's widgets; the Conversation is the same. Swapped live (F2).
var classic: ClassicDialogue
var _remake_nodes: Array[CanvasItem] = []
var _head_vp: SubViewport
var _db: DialogueDB


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS  # the world is frozen during a conversation, as in the original
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.06, 0.82)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_remake_nodes.append(bg)

	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 32)
	root.offset_left = 60; root.offset_right = -60; root.offset_top = 60; root.offset_bottom = -60
	add_child(root)
	_remake_nodes.append(root)

	# talking head in its own 3D viewport, rendered in screen pixels (not canvas units: the canvas stretch /
	# UI scale would blur it) and shown by a TextureRect
	var vpc := TextureRect.new()
	vpc.custom_minimum_size = Vector2(520, 520)
	vpc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vpc.stretch_mode = TextureRect.STRETCH_SCALE
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = false  # opaque portrait backdrop (a transparent MSAA viewport garbled the helmet paint)
	vp.size = Vector2i(520, 520)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	Display.register_aa(vp, Display.AA_ROLE_DETAIL)   # >= MSAA 4x in the MSAA modes (hair: alpha to coverage); F2 hides it
	vpc.add_child(vp)
	vpc.texture = vp.get_texture()
	vpc.resized.connect(func(): vp.size = Vector2i((vpc.size * Display.pixel_scale()).round()).maxi(16))
	head = setup_head_viewport(vp)
	_head_vp = vp
	root.add_child(vpc)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 18)
	root.add_child(col)
	_title = _label(col, 30, Color(0.95, 0.8, 0.45))
	_mood = _label(col, 16, Color(0.6, 0.65, 0.75))
	_npc_text = _label(col, 26, Color.WHITE)
	_npc_text.custom_minimum_size.y = 140
	_item_text = _label(col, 22, Color(1.0, 0.85, 0.35))  # remake: items received / given in this talk
	_player_text = _label(col, 22, Color(0.55, 0.85, 1.0))
	_player_text.custom_minimum_size.y = 90

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	col.add_child(grid)
	var cells := {}
	for b in LAYOUT:
		cells[LAYOUT[b].y * 3 + LAYOUT[b].x] = b
	for i in 9:
		if cells.has(i):
			var b: int = cells[i]
			var btn := Button.new()
			btn.text = Conversation.button_name(b)
			btn.custom_minimum_size = Vector2(170, 52)
			btn.pressed.connect(_on_tone.bind(b))
			btn.mouse_entered.connect(_on_hover.bind(b))
			btn.mouse_exited.connect(func(): _player_text.text = "")
			btn.focus_entered.connect(_on_hover.bind(b))  # pad / keyboard focus previews like hovering
			grid.add_child(btn)
			_buttons[b] = btn
		else:
			grid.add_child(Control.new())
	for b in FOCUS_LINKS:
		var l: Array = FOCUS_LINKS[b]
		_buttons[b].focus_neighbor_left = _buttons[b].get_path_to(_buttons[l[0]])
		_buttons[b].focus_neighbor_top = _buttons[b].get_path_to(_buttons[l[1]])
		_buttons[b].focus_neighbor_right = _buttons[b].get_path_to(_buttons[l[2]])
		_buttons[b].focus_neighbor_bottom = _buttons[b].get_path_to(_buttons[l[3]])

	_yes_no = HBoxContainer.new()
	_yes_no.add_theme_constant_override("separation", 12)
	for yes in [true, false]:
		var btn := Button.new()
		btn.text = I18n.ui("yes") if yes else I18n.ui("no")
		btn.custom_minimum_size = Vector2(120, 48)
		btn.pressed.connect(_on_yes_no.bind(yes))
		_yes_no.add_child(btn)
	_yes_no.visible = false
	col.add_child(_yes_no)

	var hint := _label(col, 14, Color(0.5, 0.5, 0.55))
	hint.text = I18n.ui("dialogue_hint")

	# remake addition (IDEAS E1): transcript of this conversation, earlier talks with this NPC dimmed above
	# it; scroll back with the wheel. Also kept in the message log (MessageLog).
	transcript = RichTextLabel.new()
	transcript.bbcode_enabled = true
	transcript.scroll_following = true
	transcript.size_flags_vertical = Control.SIZE_EXPAND_FILL
	transcript.custom_minimum_size.y = 90
	transcript.add_theme_font_size_override("normal_font_size", 15)
	transcript.add_theme_font_size_override("bold_font_size", 14)
	col.add_child(transcript)


## Fills a head viewport (camera, three-point portrait lighting, environment) and returns its TalkingHead.
## Shared with the head contact-sheet tool (scripts/art/heads_preview.gd) so both frame the head alike.
static func setup_head_viewport(vp: SubViewport) -> TalkingHead:
	vp.msaa_3d = Viewport.MSAA_4X  # soft hair strands (alpha to coverage)
	var th := TalkingHead.new()
	vp.add_child(th)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0, 34)
	cam.fov = 40
	cam.near = 1.0
	cam.far = 200.0
	vp.add_child(cam)
	# key: warm, high front-left, soft shadows (brows / nose / helmet rim)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(-0.55, -0.5, 0)
	key.light_color = Color(1.0, 0.93, 0.84)
	key.light_energy = 1.25
	key.shadow_enabled = true
	key.shadow_blur = 1.5
	key.directional_shadow_max_distance = 55.0
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.shadow_bias = 0.08
	key.shadow_normal_bias = 1.5
	vp.add_child(key)
	# fill: cool, low front-right
	var fill := DirectionalLight3D.new()
	fill.rotation = Vector3(-0.1, 0.9, 0)
	fill.light_color = Color(0.62, 0.72, 1.0)
	fill.light_energy = 0.38
	vp.add_child(fill)
	# rim: from behind-above, separates the helmet from the dark backdrop
	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(-0.35, PI - 0.7, 0)
	rim.light_color = Color(0.75, 0.88, 1.0)
	rim.light_energy = 1.6
	vp.add_child(rim)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.035, 0.045, 0.07)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.36, 0.38, 0.44)
	env.environment.ambient_light_energy = 1.0
	# a soft studio sky, used only for reflections (glossy visors, steel, wet eyes)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.35, 0.42, 0.55)
	sky_mat.sky_horizon_color = Color(0.55, 0.55, 0.58)
	sky_mat.ground_horizon_color = Color(0.3, 0.28, 0.26)
	sky_mat.ground_bottom_color = Color(0.08, 0.08, 0.09)
	env.environment.sky = Sky.new()
	env.environment.sky.sky_material = sky_mat
	env.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment.tonemap_white = 6.0
	vp.add_child(env)
	th.environment = env.environment  # the classic look swaps backdrop and tone mapping (TalkingHead._apply_look)
	return th


func _label(parent: Control, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func open(db: DialogueDB, npc: Dictionary) -> void:
	conv = Conversation.new()
	conv.line_shown.connect(_on_line)
	conv.yes_no_requested.connect(func():
		_yes_no.visible = true
		if classic:
			classic.on_yes_no())
	conv.mood_changed.connect(_on_mood)
	conv.finished.connect(_refresh)
	conv.voice.connect(_on_voice)
	conv.item_moved.connect(_on_item_moved)
	_item_text.text = ""
	head.set_head(db.head_for(npc.npc_type))
	head.set_mood(npc.A, npc.P, true)
	_db = db
	_title.text = npc.title
	_npc_key = "%d:%d" % [GameState.planet, int(npc.get("table_index", -1))]
	MessageLog.begin_talk(_npc_key, npc.title)
	_update_transcript()
	conv.start(db, npc)
	get_tree().paused = true
	_npc_timer = -1.0
	_refresh()
	Display.mouse(Input.MOUSE_MODE_VISIBLE)
	_sync_classic(true)


## Shows the original conversation screen while the classic look is on, this one otherwise.
## `opening`: the talk starts now (the original screen plays its opening transition).
func _sync_classic(opening := false) -> void:
	if conv == null or ClassicModels.active == (classic != null):
		return
	if ClassicModels.active:
		classic = ClassicDialogue.new()
		add_child(classic)
		classic.finished.connect(_close)
		classic.begin(self, conv, _db.head_for(int(conv.npc.npc_type)), opening)
	else:
		classic.queue_free()
		classic = null
		_npc_timer = -1.0
		_refresh()
	for n in _remake_nodes:
		n.visible = classic == null
	_head_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if classic else SubViewport.UPDATE_ALWAYS


func _on_line(speaker: String, text: String, face_anim: Array) -> void:
	if classic:
		classic.on_line(speaker, text, face_anim)
	if speaker == "npc":
		_npc_text.text = text
		head.play(face_anim)
		# mouth flaps for roughly the time the line takes to say
		head.speak(clampf(text.length() * 0.055, 0.6, 4.5) if text.strip_edges() != "" else 0.0)
	else:
		_player_text.text = "» " + text
	MessageLog.add_line(speaker, text)
	_update_transcript()


## Remake addition: names the item the player received / gave / had confiscated, on screen and in the transcript.
func _on_item_moved(kind: String, item_name: String) -> void:
	var t := I18n.ui("dialogue_" + kind) % item_name
	_item_text.text = t if _item_text.text == "" else _item_text.text + "
" + t
	MessageLog.add_line("item", t)
	_update_transcript()


func _update_transcript() -> void:
	if transcript == null:
		return
	var parts := PackedStringArray()
	for e in MessageLog.talks_with(_npc_key):
		if not e.lines.is_empty():
			parts.append("[color=#8c96a8]%s  %s[/color]" % [e.time, I18n.ui("log_earlier")])
			parts.append(MessageLog.talk_bbcode(e, true))
	var cur: Dictionary = MessageLog._talk
	if not cur.is_empty() and not cur.lines.is_empty():
		if not parts.is_empty():
			parts.append("[color=#8c96a8]%s  %s[/color]" % [cur.time, I18n.ui("log_now")])
		parts.append(MessageLog.talk_bbcode(cur))
	transcript.text = "\n".join(parts)


## The line's voice sample (17E4:06BC): one channel, a new line cuts the previous sample (3909:01E1).
func _on_voice(file: String, rate: int) -> void:
	var path := Game.data("sounds/%s.wav" % file)
	if not ResourceLoader.exists(path):
		return
	if _voice == null:
		_voice = AudioStreamPlayer.new()
		add_child(_voice)
	_voice.stop()
	get_tree().call_group("game_sound", "queue_free")  # the table sound playing too (17E4:06FC, main.stop_sound)
	_voice.stream = load(path)
	_voice.pitch_scale = clampf(float(rate) / _voice.stream.mix_rate, 0.25, 4.0) if _voice.stream is AudioStreamWAV else 1.0
	_voice.play()
	last_voice = [file, rate]


func _on_mood(a: int, p: int) -> void:
	head.set_mood(a, p)
	_mood.text = I18n.ui("dialogue_mood") % [a, p]


func _on_tone(b: int) -> void:
	if conv.ended:
		_close()
		return
	conv.choose(b)
	if conv.ended:
		_close()  # the player's own line ended the talk: the original leaves at once (17E4:34EF -> 3516)
		return
	_npc_timer = NPC_DELAY
	_refresh()


func _on_hover(b: int) -> void:
	if conv and conv.is_player_turn():
		var t := conv.preview(b)
		_player_text.text = ("» " + t) if t != "" else "…"


func _on_yes_no(yes: bool) -> void:
	_yes_no.visible = false
	MessageLog.add_line("player", I18n.ui("yes") if yes else I18n.ui("no"))
	_update_transcript()
	conv.answer_yes_no(yes)
	_npc_timer = NPC_DELAY
	_refresh()


func _process(delta: float) -> void:
	_sync_classic()
	if conv == null or conv.ended or classic:
		return
	if conv.wait_click:
		return  # an NPC-to-NPC goto: the next NPC line waits for a click (_input)
	# NPC lines run automatically, a beat after the player's line
	if not conv.is_player_turn() and conv.waiting_yes_no.is_empty():
		if _npc_timer < 0.0:
			_npc_timer = NPC_DELAY
		_npc_timer -= delta
		if _npc_timer <= 0.0:
			conv.npc_turn()
			_npc_timer = -1.0 if conv.is_player_turn() else NPC_DELAY
			if conv.wait_click and not conv.ended:
				DebugTools.speaker_tone(self, 3000.0, 0.05)  # 17E4:08A8
				_player_text.text = I18n.ui("dialogue_click")
			_refresh()


## The click that continues after an NPC-to-NPC goto (17E4:08B2 waits for a button, then beeps again).
func _input(event: InputEvent) -> void:
	if conv == null or not conv.wait_click or conv.ended or classic:
		return
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventKey and event.pressed and not event.echo and not event.is_action("toggle_mouse")) \
			or (event is InputEventJoypadButton and event.pressed and not event.is_action("toggle_mouse")
				and not event.is_action("ui_cancel")):  # remake: any pad button but Start / B (those leave)
		conv.wait_click = false
		DebugTools.speaker_tone(self, 3000.0, 0.05)
		_player_text.text = ""
		_npc_timer = 0.0
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	for b in _buttons:
		_buttons[b].disabled = not (conv.is_player_turn() or conv.ended)
		_buttons[b].text = I18n.ui("dialogue_leave") if conv.ended and b == 4 else Conversation.button_name(b)


func _unhandled_input(event: InputEvent) -> void:
	if classic:
		return  # the original screen takes its own input (ClassicDialogue._input)
	if event.is_action_pressed("toggle_mouse") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		_close()
		get_viewport().set_input_as_handled()
		return
	for i in TONE_ORDER.size():  # tone hotkeys: the same as clicking that mask (when it can be clicked)
		var action := "tone_%d" % (i + 1)
		if event is InputEventJoypadMotion and event.is_action(action):
			# a trigger sends many motion events per squeeze: act on the crossing only
			var down: bool = event.is_action_pressed(action)
			if down == _trigger_down.get(action, false):
				return
			_trigger_down[action] = down
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			var btn: Button = _buttons[TONE_ORDER[i]]
			if conv and not btn.disabled:
				btn.grab_focus()
				_on_tone(TONE_ORDER[i])
			return


func _close() -> void:
	if conv:
		conv.leave()  # every exit runs the cleanup, A == 0 -> 1 (17E4:3610)
	MessageLog.end_talk()
	get_tree().paused = false
	Display.mouse(Input.MOUSE_MODE_CAPTURED)
	closed.emit()
	queue_free()
