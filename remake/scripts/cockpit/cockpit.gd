class_name Cockpit
extends Control
## Cockpit presentation, owned by the HUD (first child, so prompts/text screens draw above it).
## F2 cycles MODERN (floating HUD) -> CLASSIC (original EMPFD frame) -> REMADE (procedural 3D cockpit);
## the choice is stored per game in user://<game>/settings.cfg [display] cockpit (Game.settings_path). `-- --hud=modern|classic|remade` overrides
## it for one run without saving (screenshots).
##
## The 3D view: the player camera keeps rendering full-screen and the frame is drawn over it with the
## windscreen left transparent. In the cockpit modes the camera switches to an off-axis frustum (same focal
## length as its 75° perspective) whose centre lies at the windscreen centre, so the crosshair drawn there,
## the interaction ray (camera -Z) and the shots all agree.

signal mode_changed(mode: int)

enum Mode {MODERN, CLASSIC, REMADE}
const NAMES := ["modern", "classic", "remade"]
const LABELS := ["Modern HUD", "Classic cockpit", "Remade cockpit"]
const TOGGLE_KEY := KEY_F2

var hud: Hud
var mode := Mode.MODERN
var classic: ClassicCockpit
var remade: RemadeCockpit
var _cam_state := []
## Classic cockpit projection (the original's, 2701:00D5 / 2701:0979 for the models, 2243:12A5 for the
## backdrop, 2D3F:0091 for the ground dots, all with the same two .3DW header words):
## - centre row: 45 + (pitch * 45 >> 7) of the 90-row view, the pitch being world +0x3A (36 on planet 1, 42 on
##   2 / 4, so rows 57 / 59 at rest). It is a screen-space shear, not a camera rotation (the cockpit matrix is
##   yaw only, 2243:1506): the original's look up / down (keys ±16 per tick, clamped -160..500, eased back to
##   the load value [0x313E] by 20 per tick, 07A4:0157..0542) only moves this centre. At rest it sits 12 / 14
##   rows below the middle, so the view shows more sky. Main sets it from the loaded world's header.
## - focal: world +0x3C, set to 128 after the .DAT loads (1B7D:07A1), in pixels for both axes.
const CLASSIC_FOCAL := 128.0
const CLASSIC_ROWS := 90.0
var classic_pitch := 0

## Cockpit buttons. The original's HUD is clickable in pointer mode (RMB toggles [0x9AC], 1B7D:1B2D; hit
## tests in 07A4:113B) on the 22 HELP.RXY regions, labelled by EMPIRE%c.HLP (Ctrl+H help, 12CE:2899..2A40).
## Remake: the pointer_mode action (RMB) frees the cursor in the cockpit modes; hovering shows the region's
## label, a click does what the matching key does. HELP.RXY order -> action ("" = display only):
## F3 arm, F9 armour inventory, F10 armour on/off, F1 store (the inventory here), F2 eject, F4 weapons,
## F5 objects, F6/F7 radar +/-, F8 next radar, H menu, Z rest (held), C dialogue; the 3D window goes back
## to mouse look.
const HOTSPOT_ACTIONS := ["", "arm", "", "", "cycle_armour", "toggle_armour", "", "inventory", "drop_item",
	"cycle_weapon", "cycle_tool", "radar_zoom_in", "radar_zoom_out", "cycle_radar", "", "menu", "rest", "interact",
	"", "", "", "look"]
## The remade cockpit relabels the store/eject buttons as E "take" and F "use" (remade_cockpit.gd): there they
## do that, with the action's own name as tooltip.
const REMADE_OVERRIDES := {7: "interact", 8: "use_item"}
## Cursor freed on the cockpit buttons.
var pointer := false
## HELP.RXY region under the cursor (-1 none).
var hover := -1
var _tip: Control
var _rest_held := false
static var _help_cache := {}


## The 22 region labels (EMPIRE%c.HLP "NN:text" lines; English: data/lang/en/HELP.txt).
static func help_labels() -> Array:
	var path := I18n.story_path("HELP")
	if not _help_cache.has(path):
		var out := []
		out.resize(22)
		out.fill("")
		for line in FileAccess.get_file_as_string(path).split("\n"):
			var l := line.strip_edges()
			if l.length() > 3 and l[2] == ":" and l.substr(0, 2).is_valid_int():
				var i := l.substr(0, 2).to_int()
				if i >= 0 and i < out.size():
					out[i] = l.substr(3)
		_help_cache[path] = out
	return _help_cache[path]


## Tooltip text of a region: its label, plus the remake key of its action.
func hotspot_text(i: int) -> String:
	var labels := help_labels()
	if i < 0 or i >= labels.size():
		return ""
	var a := action_of(i)
	var label := I18n.ui("act_" + a) if mode == Mode.REMADE and REMADE_OVERRIDES.has(i) else String(labels[i])
	var key := ""
	match a:
		"": key = ""
		"arm": key = Controls.key_label("use_item")
		"menu": key = "Esc"
		"look": key = Controls.key_label("pointer_mode")
		_: key = Controls.key_label(a)
	return label + ("  [%s]" % key if key != "" else "")


## Action of region i in the current mode ("" = display only).
func action_of(i: int) -> String:
	if mode == Mode.REMADE and REMADE_OVERRIDES.has(i):
		return REMADE_OVERRIDES[i]
	return HOTSPOT_ACTIONS[i] if i >= 0 and i < HOTSPOT_ACTIONS.size() else ""


## Screen rects of the HELP.RXY regions in the current mode (empty in the modern HUD).
func hotspots() -> Array:
	match mode:
		Mode.CLASSIC: return classic.hotspots()
		Mode.REMADE: return remade.hotspots()
	return []


## Region under a screen point (-1 none); the 3D window (21) is tested last.
func hotspot_at(p: Vector2) -> int:
	var rs := hotspots()
	for i in rs.size():
		if i != 21 and rs[i].has_area() and rs[i].has_point(p):
			return i
	return 21 if rs.size() > 21 and rs[21].has_point(p) else -1


func _can_point() -> bool:
	return mode != Mode.MODERN and hud != null and hud.player != null and is_instance_valid(hud.player) \
		and hud.player.controls_enabled and not get_tree().paused


## Frees (on) or recaptures (off) the mouse cursor for the cockpit buttons.
func set_pointer(on: bool) -> void:
	pointer = on and _can_point()
	hover = -1
	if not pointer and _rest_held:
		_rest_held = false
		Input.action_release("rest")
	Display.mouse(Input.MOUSE_MODE_VISIBLE if pointer else Input.MOUSE_MODE_CAPTURED)
	_tip.queue_redraw()


## A click on region i: the same as the matching key.
func press_hotspot(i: int) -> void:
	var a := action_of(i)
	var player := hud.player if hud else null
	if a == "" or player == null:
		return
	match a:
		"look":
			set_pointer(false)
		"arm":  # F3 on the control screen (07A4:0816)
			var host := player.get_parent()
			if host and host.has_method("arm_current_hand"):
				host.arm_current_hand()
		"menu":
			player.menu_requested.emit()
		"interact":
			if player.controls_enabled:
				player.interact_pressed.emit(player.target())
		"use_item":
			if player.controls_enabled:
				player.use_pressed.emit(player.target())
		"rest":  # held while the button is held
			_rest_held = true
			Input.action_press("rest")
		_:
			for pressed in [true, false]:
				var ev := InputEventAction.new()
				ev.action = a
				ev.pressed = pressed
				Input.parse_input_event(ev)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	classic = Game.def.classic_part("cockpit").new()  # the game's original cockpit (GameDefinition.classic)
	classic.cockpit = self
	add_child(classic)
	remade = RemadeCockpit.new()
	remade.cockpit = self
	add_child(remade)
	_tip = Control.new()
	_tip.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.draw.connect(_draw_tip)
	add_child(_tip)
	mode = _load_mode()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hud="):
			var i := NAMES.find(a.substr(6))
			if i >= 0:
				mode = i as Mode
	get_viewport().size_changed.connect(_apply)
	_apply.call_deferred()
	_debug_pose.call_deferred()


func _load_mode() -> Mode:
	var cfg := ConfigFile.new()
	if cfg.load(Game.settings_path()) == OK:  # per game (GameDefinition.game_settings)
		var i := NAMES.find(str(cfg.get_value("display", "cockpit", "modern")))
		if i >= 0:
			return i as Mode
	return Mode.MODERN


func _save_mode() -> void:
	var cfg := ConfigFile.new()
	cfg.load(Game.settings_path())  # keep the other settings (language)
	cfg.set_value("display", "cockpit", NAMES[mode])
	cfg.save(Game.settings_path())


func set_mode(m: int) -> void:
	mode = (m % 3) as Mode
	_save_mode()
	_apply()
	if hud:
		hud.show_message(I18n.ui("cockpit_" + NAMES[mode]).to_upper(), 1.5)


func cycle() -> void:
	set_mode(mode + 1)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == TOGGLE_KEY:
		cycle()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pointer_mode") and not event.is_echo() and (pointer or _can_point()):
		set_pointer(not pointer)
		get_viewport().set_input_as_handled()
		return
	if pointer and event is InputEventJoypadButton and event.pressed:
		set_pointer(false)  # remake: a pad has no cursor; its buttons already do what the cockpit buttons do
		# not handled: the button then does its own action (the view is back in look mode)
	if pointer and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			press_hotspot(hotspot_at(event.position))
		elif _rest_held:
			_rest_held = false
			Input.action_release("rest")
		get_viewport().set_input_as_handled()


func _apply() -> void:
	classic.visible = mode == Mode.CLASSIC
	remade.visible = mode == Mode.REMADE
	classic.layout()
	remade.layout()
	if hud:
		hud.apply_cockpit_layout(mode != Mode.MODERN, view_rect())
	_cam_state = []
	_update_camera()
	mode_changed.emit(mode)


## Screenshot helpers: `--at=x,z` (original units) moves the player, `--look=yaw,pitch` (degrees) turns it.
func _debug_pose() -> void:
	var args := OS.get_cmdline_user_args()
	if not Array(args).any(func(a: String): return a.get_slice("=", 0) in ["--at", "--look", "--hotspot", "--pointer"]):
		return
	for i in 300:   # the player comes with the world, a few frames after the cockpit
		if hud != null and hud.player != null and is_instance_valid(hud.player):
			break
		await get_tree().process_frame
	if hud == null or hud.player == null:
		return
	for a in args:
		if a.begins_with("--at="):
			var v := a.substr(5).split_floats(",")
			var g := WorldLoader.to_godot([v[0], 0, v[1]])
			hud.player.global_position = Vector3(g.x, hud.player.global_position.y, g.z)
		elif a.begins_with("--look="):
			var v := a.substr(7).split_floats(",")
			hud.player.rotation.y = deg_to_rad(-v[0])
			if v.size() > 1:
				hud.player.camera.rotation.x = deg_to_rad(v[1])
		elif a.begins_with("--hotspot="):  # screenshots: pointer mode with the cursor on HELP.RXY region N
			_debug_hotspot = a.substr(10).to_int()
		elif a.begins_with("--pointer="):  # screenshots: pointer mode with the cursor at x,y of the 320x200 frame
			var v := a.substr(10).split_floats(",")
			debug_point = Vector2i(int(v[0]), int(v[1])) if v.size() > 1 else Vector2i(160, 76)
	if _debug_hotspot >= 0 or debug_point.x >= 0:
		for i in 300:   # pointer mode needs a cockpit mode and the controls (not before the intro is over)
			if pointer:
				break
			if _can_point():
				set_pointer(true)
				break
			await get_tree().process_frame


## The part of the screen that shows the 3D world.
func view_rect() -> Rect2:
	match mode:
		Mode.CLASSIC: return classic.view_rect()
		Mode.REMADE: return remade.view_rect()
	return get_viewport_rect()


## Where the camera's forward axis lands on screen (the off-axis frustum's centre).
## Classic cockpit: the original's projection centre (column 160, row classic_centre_row), 12 / 14 rows below
## the view's middle at rest; the remake looks: the view's centre.
func projection_point() -> Vector2:
	var v := view_rect()
	if mode == Mode.CLASSIC:
		return Vector2(v.get_center().x, v.position.y + v.size.y * classic_centre_row(classic_pitch) / CLASSIC_ROWS)
	return v.get_center()


## The original's steer-mode sight sits at the middle of the 90-row view (box rows 42..48, dot row 45,
## 1B7D:1E68), above the projection centre. User decision (2026-10-04, GE DOSBox check step 5): the aim axis
## (interaction ray, shots, hover label, crosshair) goes through that sight in every look, so it points up
## from the camera's forward axis by atan((centre row - 45) / focal), the focal being the classic one at the
## current FOV setting (128 rows at 75 degrees): about 5.4 degrees on planet 1, 6.2 on planets 2 / 4 at rest.
const CLASSIC_SIGHT_ROW := 45.0


## tan of the aim axis' elevation above the camera's forward axis (see CLASSIC_SIGHT_ROW).
func aim_tan() -> float:
	return (classic_centre_row(classic_pitch) - CLASSIC_SIGHT_ROW) / _classic_focal_rows()


## The aim axis in the camera's local frame (unit vector, -Z forward).
func aim_dir_local() -> Vector3:
	return Vector3(0.0, aim_tan(), -1.0).normalized()


## The aim axis in world space for `cam`.
func aim_dir(cam: Camera3D) -> Vector3:
	return (cam.global_basis * aim_dir_local()).normalized()


## Where the aim axis lands on screen (crosshair, hover label, shots): in the classic cockpit the original's
## sight (the view's middle, column 160, row 45); in the remake looks the same direction, a little above the
## view's centre.
func aim_point() -> Vector2:
	return projection_point() - Vector2(0.0, aim_tan() * _focal_px())


## The classic focal in rows of the 90-row view at the current FOV setting (the setting scales it, as the
## original's focal keys did).
func _classic_focal_rows() -> float:
	return CLASSIC_FOCAL * tan(deg_to_rad(75.0) / 2.0) / tan(deg_to_rad(_fov()) / 2.0)


func _fov() -> float:
	if hud and hud.player and is_instance_valid(hud.player) and hud.player.camera:
		return hud.player.camera.fov
	return 75.0


## The vertical focal length in screen pixels of the current look.
func _focal_px() -> float:
	if mode == Mode.CLASSIC:
		return _classic_focal_rows() * view_rect().size.y / CLASSIC_ROWS
	return get_viewport_rect().size.y / (2.0 * tan(deg_to_rad(_fov()) / 2.0))


## The original's projection centre row in the 90-row view for a pitch word (world +0x3A): 45 + pitch * 45 >> 7
## (2243:12AD, 2701:01BE, 2701:0997; arithmetic shift, so it floors).
static func classic_centre_row(pitch: int) -> int:
	return 45 + ((pitch * 45) >> 7)


func _process(_delta: float) -> void:
	_update_camera()
	if pointer and not _can_point():
		if get_tree().paused:  # a menu or the dialogue owns the cursor now
			pointer = false
			hover = -1
			_tip.queue_redraw()
		else:  # F2 to the modern HUD, controls taken away (story screen, tractor beam)
			set_pointer(false)
	if pointer:
		var h := hotspot_at(_mouse())
		if h != hover:
			hover = h
			_tip.queue_redraw()


var _debug_hotspot := -1
## Screenshots / tests (`--pointer=x,y`): the cursor held at this pixel of the classic 320x200 frame (x < 0: off).
var debug_point := Vector2i(-1, -1)


func _mouse() -> Vector2:
	var rs := hotspots()
	if debug_point.x >= 0 and mode == Mode.CLASSIC:
		return classic.frame_rect.position + (Vector2(debug_point) + Vector2(0.5, 0.5)) * classic.px
	if _debug_hotspot >= 0 and _debug_hotspot < rs.size():
		return rs[_debug_hotspot].get_center()
	return get_viewport().get_mouse_position()


## Pointer mode: outline of the hovered region and its label beside the cursor.
func _draw_tip() -> void:
	if not pointer or hover < 0:
		return
	var rs := hotspots()
	if hover < rs.size() and hover != 21:
		_tip.draw_rect(rs[hover], Color(1.0, 0.85, 0.3, 0.9), false, 2.0)
	var text := hotspot_text(hover)
	if text == "":
		return
	var vp := get_viewport_rect().size
	var m := _mouse()
	var classic_look := mode == Mode.CLASSIC
	var fs := classic._text_font_scale if classic_look else 1.0
	var font := ThemeDB.fallback_font
	var font_size := int(clampf(vp.y / 45.0, 14.0, 28.0))
	var size := Vector2(PixelFont.width(text, fs), PixelFont.CELL * fs) if classic_look \
		else font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pad := Vector2(6, 4) * (fs if classic_look else 1.5)
	var box := Rect2(m + Vector2(18, 22), size + pad * 2.0)
	box.position.x = clampf(box.position.x, 0.0, maxf(0.0, vp.x - box.size.x))
	if box.end.y > vp.y:
		box.position.y = m.y - box.size.y - 8.0
	var bg := Color(0, 0, 0, 0.85)
	var fg := Color(1.0, 0.9, 0.55)
	if classic_look and classic.pal.size() > 15:
		bg = Color(classic.pal[0], 0.92)
		fg = classic.pal[15]
	_tip.draw_rect(box, bg)
	_tip.draw_rect(box, Color(fg, 0.7), false, maxf(1.0, fs * 0.5))
	if classic_look:
		PixelFont.draw(_tip, box.position + pad, text, fg, fs)
	else:
		_tip.draw_string(font, box.position + pad + Vector2(0, font.get_ascent(font_size)), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, fg)


func _update_camera() -> void:
	if hud == null or hud.player == null or not is_instance_valid(hud.player) or hud.player.camera == null:
		return
	var cam := hud.player.camera
	var vp := get_viewport_rect().size
	var view := view_rect()
	var state := [mode, vp, cam.fov, cam.near, view, classic_pitch]
	if state == _cam_state:
		return
	_cam_state = state
	var ray = hud.player.get("interact_ray")
	if ray is RayCast3D:  # the aim axis (CLASSIC_SIGHT_ROW); 60 m: reach / talk ranges are checked in original units
		(ray as RayCast3D).target_position = aim_dir_local() * 60.0
	if mode == Mode.MODERN or vp.y <= 0:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		return
	# off-axis frustum with the perspective camera's focal length (keep_aspect = height)
	var h := 2.0 * cam.near * tan(deg_to_rad(cam.fov) / 2.0)
	if mode == Mode.CLASSIC and view.size.y > 0.0:
		# the original's focal, 128 rows of the 90-row view, at the default 75° FOV setting; the setting
		# scales it from there, as the original's focal keys did (End / PgDn: +0x3C ±10 in 10..400, 07A4:007D).
		# Columns: true proportions (user decision 2026-10-03), so the original's picture, same focal on its
		# 1.2:1 pixels (2F39:03B1), is 1.2x narrower than this one (README "Classic projection").
		var focal := _classic_focal_rows() * view.size.y / CLASSIC_ROWS
		h = cam.near * vp.y / focal
	var w := h * vp.x / vp.y
	var a := projection_point() / vp
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.size = h
	cam.frustum_offset = Vector2((0.5 - a.x) * w, (a.y - 0.5) * h)
	if "--hud-check" in OS.get_cmdline_user_args():  # debug: where the camera / aim axes land vs the crosshair
		print("cockpit %s: axis at %s, aim at %s, crosshair at %s" % [NAMES[mode],
			cam.unproject_position(cam.global_position - cam.global_basis.z * 50.0),
			cam.unproject_position(cam.global_position + aim_dir(cam) * 50.0), aim_point()])
