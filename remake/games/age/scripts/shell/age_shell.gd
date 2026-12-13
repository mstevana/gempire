class_name AgeShell
extends Node
## AGE's presentation shell, attached to a level host (AgeMain for the 3D levels, AgeRoomHost for the 2D rooms;
## `AgeShell.attach(host)`): everything around the level that GE's main.gd / Hud / Cockpit do for GE, with AGE's
## own pieces (README "AGE shell"):
##   * cockpit / HUD, F2 = modern -> classic -> remade (saved per game in [display] cockpit, the same setting as
##     the rooms; `--hud=` overrides it for one run): AgeModernHud (floating), AgeClassicHud (the original
##     2OMPTEUR dashboard on the 320x200 indexed screen, the original look; the host's classic look is switched
##     with it), AgeRemadeHud (the remade cockpit). The 3D camera gets an off-axis frustum centred on the
##     view of the classic / remade dashboard. 2D rooms draw no HUD (the original's 2D mode has none): only the
##     message box.
##   * pointer mode (right button, as GE's cockpit): the dashboard's 34 HELP.RXY regions are clickable and
##     labelled with the documentation computer's TABLEAU titles (the original's own help texts); a click does
##     what the original's button does (HOTSPOT_ACTIONS), through the host's gameplay API when it has one.
##   * the message line: the runtime's message_line (monologues, MSG) or host.show_message; replaces the
##     scripts' placeholder strip; every line goes to the message log (L).
##   * sounds: AgeSound on the runtime's SOUND requests (taking over the scripts' stand-in) and the host
##     events (dashboard click, stat alarms).
##   * the Esc menu (the shared PauseMenu: save / load with AGE's payload AgeSave, autosaves, options, keys,
##     message log, new game, switch game, quit; no GE objective / journal), the focus pause, quick save /
##     load (F5 / F9, F9 twice in play), autosave on entering a 3D level and before every level change, and the
##     death / ending menu (the epitaph room M9_00 after 3 s; the ending M2_01 on a click, see `end_input`) with
##     "Load last autosave" first.
##   * F4 = the documentation computer (AgeDocsComputer), as the original's F4 / HUD button.
##   * the scripts' yes / no question (IF_YESNO; `ask_yes_no`, AgeYesNo): the world frozen until a key / pad /
##     (remake looks) a click answers.
## Tests set `test_mode` (no timers, no focus pause, no autosave).

signal mode_changed(mode: String)

const MODES := ["modern", "classic", "remade"]
const TOGGLE_KEY := KEY_F2
const DOCS_KEY := KEY_F4
## Radar scale (1DEE:000D..01B6): positions >> 6 = 64 original units a pixel, the range box 27 << 6 = 1728 units
## on each axis around the player (the classic panel's 27 px half width; the remake HUDs scale from these too).
const RADAR_SHIFT := 6
const RADAR_UNITS_PER_PX := 64.0
const RADAR_RANGE := 1728.0
## Most dots collected (1DEE:0451, list [0x2B56] / colours [0x341A]).
const RADAR_MAX := 20
const DEATH_LEVEL := "M9_00"
const END_LEVEL := "M2_01"
const ARRIVAL_LEVEL := "M3_00"
const DEATH_MENU_S := 3.0
const AUTOSAVE_DELAY_S := 1.5
const QUICK_LOAD_CONFIRM := 2.0
## HELP.RXY region -> action ("" = display only): 10..12 the message counters / window = next line (the
## original's Backspace), 13 the 3D view = back to mouse look, 14 / 33 radar on / off, 15 / 16 preselected
## objects (swap with the selector), 17 selector (F1), 18 empty (F9), 19 throw (F10), 20 missile (F2),
## 21 inventory (F5), 22 game menu, 23 outside view (F3), 24 documentation (F4), 25 communication (F6),
## 26 / 29 screen + / weapon power + ... (F7 / F8: one number, so 28 = screen + and 29 = screen -).
## The HELP.RXY region of the 3D view (pointer-mode clicks there act at the pointer: click_view).
const VIEW_HOTSPOT := 13
const HOTSPOT_ACTIONS := ["", "", "", "", "", "", "", "", "", "", "next_line", "next_line", "next_line", "look",
	"radar", "preselect_1", "preselect_2", "selector", "empty", "throw", "missile", "inventory", "menu", "outside",
	"docs", "communication", "screen_up", "screen_down", "screen_up", "screen_down", "", "", "", "radar"]

static var instance: AgeShell

var host: Node
var mode := "modern"
var hud := AgeHudState.new()
var layer: CanvasLayer
var classic_hud: AgeClassicHud
var remade_hud: AgeRemadeHud
var modern_hud: AgeModernHud
var menu: PauseMenu
var sound: AgeSound
var docs: AgeDocsComputer
var runtime: Node
var is_2d := false
var pointer := false
var hover := -1
var dead := false
var ended := false
var test_mode := false
var radar_on := true
## The message line shown (text, speaker) and its time left when no runtime drives it.
var message := ""
var speaker := ""
var _msg_left := 0.0
var _tip: Control
var _overlay: AgeScreen      # 2D rooms: the classic message box
var _overlay_label: Label    # 2D rooms: the remake message box
var _cam_state := []
var _band_state := []
var _radar_t := 0.0
var _autosave_t := -1.0
var _death_t := -1.0
var _quick_load_at := -1000.0
var _labels := {}
var _alarm_was := false
## Remake addition (README "Quality-of-life additions"): red view borders while survival is below 30 % (3D only).
var low_health: LowHealthVignette
## The scripts' yes / no question (IF_YESNO; AgeYesNo, `ask_yes_no`): the panel of the remake looks.
var yes_no_ui: AgeYesNo
var _yes_no_mouse := -1   # the mouse mode before the question (3D: captured), restored after it


## Attaches the shell to a level host (once).
static func attach(h: Node) -> AgeShell:
	var existing := h.get_node_or_null("AgeShell") as AgeShell
	if existing:
		return existing
	var s := AgeShell.new()
	s.name = "AgeShell"
	s.host = h
	h.add_child(s)
	return s


func _ready() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	if host == null:
		host = get_parent()
	test_mode = test_mode or String(get_tree().current_scene.scene_file_path if get_tree().current_scene else "").begins_with("res://tests/")
	var pl = host.get("player")
	is_2d = pl == null
	sound = AgeSound.new()
	sound.name = "Sound"
	sound.host = host
	add_child(sound)
	layer = CanvasLayer.new()
	layer.name = "ShellHud"
	layer.layer = 2
	add_child(layer)
	if is_2d:
		_build_2d_overlay()
	else:
		modern_hud = AgeModernHud.new()
		modern_hud.hud_state = hud
		layer.add_child(modern_hud)
		classic_hud = AgeClassicHud.new()
		classic_hud.hud_state = hud
		layer.add_child(classic_hud)
		remade_hud = AgeRemadeHud.new()
		remade_hud.hud_state = hud
		remade_hud.host = host
		layer.add_child(remade_hud)
		_tip = Control.new()
		_tip.set_anchors_preset(Control.PRESET_FULL_RECT)
		_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tip.draw.connect(_draw_tip)
		layer.add_child(_tip)
		# remake addition (QoL): the view's borders fade to red while survival < 30 %, on a layer under the HUD
		low_health = LowHealthVignette.attach(self, low_health_state, layer.layer - 1)
	yes_no_ui = AgeYesNo.new()
	yes_no_ui.name = "YesNo"
	layer.add_child(yes_no_ui)
	menu = PauseMenu.new()
	menu.name = "Menu"
	add_child(menu)
	menu.save_requested.connect(save_game)
	menu.load_requested.connect(load_game)
	menu.new_game_requested.connect(new_game)
	menu.can_save = can_save
	menu.visibility_changed.connect(_on_menu_visibility)
	_hook_host()
	mode = _load_mode()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hud="):
			var n := a.substr(6)
			if n in MODES:
				mode = n
	_apply_mode.call_deferred()
	if not AgeSave.pending.is_empty():
		_apply_pending.call_deferred()
	elif not is_2d and not test_mode:
		_autosave_t = AUTOSAVE_DELAY_S
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--docs=") and not is_2d:   # screenshots: `--docs=section[:item]` opens the docs computer
			_open_docs_at.call_deferred(a.substr(7))
		elif a == "--inventory" and not is_2d:   # screenshots: the inventory screen open
			(func(): await get_tree().process_frame; open_inventory()).call_deferred()
		elif a.begins_with("--pointer-hotspot=") and not is_2d:   # screenshots: pointer mode on region N
			_debug_hotspot = int(a.substr(18))
			_pointer_later.call_deferred()
	if _level() == DEATH_LEVEL:
		ended = true
		_death_t = DEATH_MENU_S
	elif _level() == END_LEVEL:
		ended = true   # no timer: the ending waits for the player (end_input)


func _exit_tree() -> void:
	if instance == self:
		instance = null


func _level() -> String:
	return String(host.get("level")) if host and host.get("level") != null else ""


func _state() -> AgeState:
	var s = host.get("state") if host else null
	if s == null and Game.id == "age":
		s = Game.state()
	return s as AgeState


# ------------------------------------------------------------------ host hooks

## Takes over the host's menu (Esc), its placeholder HUD / strip and the scripts' stand-in sound, and listens to
## the runtime when it exists (found again every frame until it does: the scripts start after the host's build).
func _hook_host() -> void:
	var pl = host.get("player")
	if pl and pl.has_signal("menu_requested"):
		for c in pl.menu_requested.get_connections():
			pl.menu_requested.disconnect(c.callable)
		pl.menu_requested.connect(open_menu)
	var st := _state()
	if st and not st.travel_requested.is_connected(_on_travel):
		st.travel_requested.connect(_on_travel)
	_hide_placeholders()
	_hook_runtime()


func _find_runtime() -> Node:
	if host == null:
		return null
	var rt = host.get("runtime")
	if rt == null:
		var sc = host.get("scripts")
		if sc:
			rt = sc.get("runtime")
	return rt


func _hook_runtime() -> void:
	var rt := _find_runtime()
	if rt == null or rt == runtime:
		return
	runtime = rt
	if rt.has_signal("message_line"):
		rt.message_line.connect(_on_line)
	if rt.has_signal("sound_requested"):
		for c in rt.sound_requested.get_connections():   # the scripts' stand-in (AgeScriptSound)
			rt.sound_requested.disconnect(c.callable)
		rt.sound_requested.connect(_on_sound)
	if rt.has_signal("player_died"):
		rt.player_died.connect(_on_died)
	if rt.has_signal("level_requested"):
		rt.level_requested.connect(func(_l, _c): autosave_before_leaving())
	if "yes_no_host" in rt:
		rt.yes_no_host = self   # IF_YESNO asks through the shell (ask_yes_no)
	_hide_placeholders()


## The scripts' placeholder strip and the host's level title / message label give way to the shell's HUD.
func _hide_placeholders() -> void:
	for path in ["Hud", "Scripts/MessageStrip"]:
		var n := host.get_node_or_null(path)
		if n is CanvasLayer:
			for c in n.get_children():
				if c is CanvasItem:
					c.visible = false
		elif n is CanvasItem:
			n.visible = false
	for n in host.find_children("MessageStrip", "", true, false):
		if n is CanvasItem:
			(n as CanvasItem).visible = false
			(n as CanvasItem).modulate.a = 0.0


func _on_line(text: String, who: String) -> void:
	set_message(text, who, 0.0)
	if text != "" and AgeJournal.is_story_line(_state(), who, text):
		AgeJournal.add(_level(), who, text)  # the journal keeps every story line heard (remake, GE's D2)


func _on_sound(snd: int, count: int, rate: int, music_fx: bool) -> void:
	if music_fx:
		return
	sound.play(snd, count, rate)


func _on_died() -> void:
	dead = true
	if not is_2d:
		_death_t = DEATH_MENU_S + 1.0  # the runtime normally takes over with the epitaph room M9_00 first


func _on_travel(_level: String, _cache: bool) -> void:
	autosave_before_leaving()


## The message line: `text` with its speaker ("npc", "computer", "computer_alert", "" for MSG); `seconds` > 0
## clears it after that time (host.show_message; the runtime clears its own lines).
func set_message(text: String, who := "", seconds := 3.0) -> void:
	if text != "" and text != message:
		if who != "":
			MessageLog.add_line(who, text)
		else:
			MessageLog.add_message(text)
	message = text
	speaker = who
	_msg_left = seconds if text != "" else 0.0
	_update_2d_message()


## The host's show_message (AgeMain): 3 s (+3 s in a 2D scene), as the original's message line.
func show_message(text: String) -> void:
	set_message(text, "", 6.0 if is_2d else 3.0)


## IF_YESNO (AgeYesNo; README "AGE yes / no question"): the question is the message line's text (the MSG
## before the op); the world freezes (the tree pauses, as the original's blocking key loop) until a key / pad
## button / (remake looks) a click answers. Classic: nothing but the message line; modern / remade: the panel,
## the mouse cursor shown in 3D. The line stays up while the question is open. Every question and its answer go
## to the message log.
func ask_yes_no(_prompt := "") -> bool:
	if yes_no_ui == null:
		return true
	if yes_no_ui.open:
		return await yes_no_ui.answered   # (never two at once: the world is frozen)
	var q := message
	MessageLog.add_prompt(AgeYesNo.strip_hint(q).replace("\\", " ") if q != "" else "?")
	var was_paused := get_tree().paused
	get_tree().paused = true
	_yes_no_mouse = -1
	yes_no_ui.ask(q, mode == "classic")
	_yes_no_cursor()
	var yes: bool = await yes_no_ui.answered
	MessageLog.answer_prompt(yes)
	if _yes_no_mouse >= 0:
		Display.mouse(_yes_no_mouse as Input.MouseMode)
		_yes_no_mouse = -1
	if is_inside_tree():
		get_tree().paused = was_paused
	return yes


## True while a yes / no question waits for its answer.
func yes_no_open() -> bool:
	return yes_no_ui != null and yes_no_ui.open


## The remake looks answer with the mouse too: the cursor is shown in 3D while the panel is up.
func _yes_no_cursor() -> void:
	if is_2d or not yes_no_open() or mode == "classic" or pointer:
		return
	if _yes_no_mouse < 0:
		_yes_no_mouse = Input.mouse_mode
	Display.mouse(Input.MOUSE_MODE_VISIBLE)


func play_sound(index: int, count := 1, rate := 0, at = null) -> bool:
	return sound.play(index, count, rate, at)


# ------------------------------------------------------------------ modes

func _load_mode() -> String:
	var cfg := ConfigFile.new()
	cfg.load(Game.settings_path())
	var n := str(cfg.get_value("display", "cockpit", "modern"))
	return n if n in MODES else "modern"


func set_mode(n: String, save := true) -> void:
	if not n in MODES:
		return
	mode = n
	if save:
		var cfg := ConfigFile.new()
		cfg.load(Game.settings_path())
		cfg.set_value("display", "cockpit", mode)
		cfg.save(Game.settings_path())
	_apply_mode()


func cycle_mode() -> void:
	set_mode(MODES[(MODES.find(mode) + 1) % MODES.size()])


func _apply_mode() -> void:
	if not is_inside_tree():
		return
	if modern_hud:
		modern_hud.visible = mode == "modern"
		classic_hud.visible = mode == "classic"
		remade_hud.visible = mode == "remade"
		remade_hud.set_area(clampi(AgeState.level_code_of(_level()) / 100, 1, 9))
		var pal = host.get("palette")
		if pal and pal.get("texture"):
			classic_hud.set_palette(pal.texture)  # the level's live palette (day / night, script colours)
		if mode == "classic":
			classic_hud.redraw()
	if host.has_method("set_classic_look"):
		host.set_classic_look(mode == "classic")
	var room = host.get("room")
	if room and room.has_method("set_look"):
		room.set_look(mode)
	if _overlay:
		_overlay.visible = mode == "classic"
		_overlay_label.get_parent().visible = mode != "classic"
	_cam_state = []
	set_pointer(false)
	if yes_no_ui:
		yes_no_ui.set_classic(mode == "classic")
		_yes_no_cursor()
	mode_changed.emit(mode)


## Where the 3D world shows.
func view_rect() -> Rect2:
	match mode:
		"classic": return classic_hud.view_rect() if classic_hud else get_viewport().get_visible_rect()
		"remade": return remade_hud.view_rect() if remade_hud else get_viewport().get_visible_rect()
	return get_viewport().get_visible_rect()


## Where the view axis lands: the view's centre, except in the classic look where the original's projection
## centre row is 45 + (pitch * 45 >> 7) of the view (the world's pitch word +0x3A: -32 -> row 33, 12 rows above the
## middle; DOSBox 2026-10-04: M1_00's horizon on screen row 64 = view row 33 standing still, the crosshair box
## 63..69; GE's Cockpit.classic_centre_row).
func aim_point() -> Vector2:
	var v := view_rect()
	if mode != "classic":
		return v.get_center()
	return Vector2(v.get_center().x, v.position.y + v.size.y * (classic_centre_row() + 0.5) / 89.0)


## The classic view's projection centre row (0..88 of the 89-row view 31..119).
func classic_centre_row() -> int:
	var loader = host.get("loader")
	var pitch := 0
	if loader and loader.data is Dictionary:
		pitch = int(loader.data.get("header", {}).get("w3A", 0))
	return Cockpit.classic_centre_row(pitch)


## Off-axis frustum centred on the dashboard's view (classic: the original's focal, .3DW header w3C pixels of
## the 90-row view, the axis on the projection centre row; remade: the 75° focal), as GE's cockpits do.
func _update_camera() -> void:
	var pl = host.get("player")
	if pl == null or not is_instance_valid(pl):
		return
	var cam: Camera3D = pl.get("camera")
	if cam == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var view := view_rect()
	_update_row_bands(vp)
	var key := [mode, vp, cam.fov, view]
	if key == _cam_state:
		return
	_cam_state = key
	if mode == "modern" or vp.y <= 0 or view.size.y <= 0:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		return
	var h := 2.0 * cam.near * tan(deg_to_rad(cam.fov) / 2.0)
	if mode == "classic":
		var loader = host.get("loader")
		var f := 200.0
		if loader and loader.data is Dictionary:
			f = float(loader.data.get("header", {}).get("w3C", 200))
		var focal := f * view.size.y / 90.0
		h = cam.near * vp.y / focal
	var w := h * vp.x / vp.y
	var a := aim_point() / vp
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.size = h
	cam.frustum_offset = Vector2((0.5 - a.x) * w, (a.y - 0.5) * h)


## The classic palette material's screen-row grid (age_palette_flat.gdshader: gradient faces band per original
## screen row, 350F:04DF): the original rows spanning the viewport and the view row at its top (view row 0 =
## screen row 31). Off (0) outside the classic look.
func _update_row_bands(vp: Vector2) -> void:
	var pal = host.get("palette") if host else null
	if pal == null or not pal.has_method("material"):
		return
	var mat: ShaderMaterial = pal.material(false)
	if classic_hud:
		classic_hud.set_item_material(mat)  # the dashboard's 3D object views (own copy, own row grid)
	var rows := 0.0
	var row0 := 0.0
	if mode == "classic" and classic_hud and classic_hud.frame_rect.size.y > 0.0 and vp.y > 0.0:
		var px := classic_hud.frame_rect.size.y / float(AgeScreen.SH)
		var v: Array = AgeShellData.section("hud").get("view_lrtb", [0, 319, 31, 119])
		rows = vp.y / px
		row0 = -(classic_hud.frame_rect.position.y / px + float(v[2]))
	var key := [mat.get_instance_id(), rows, row0]
	if key == _band_state:
		return
	_band_state = key
	mat.set_shader_parameter("classic_rows", rows)
	mat.set_shader_parameter("classic_row0", row0)


# ------------------------------------------------------------------ per frame

func _process(delta: float) -> void:
	_hook_runtime()
	if runtime and runtime.get("monologue"):
		var mono = runtime.monologue
		hud.messages_waiting = mono.queue.size() if "queue" in mono else 0
	if _msg_left > 0.0 and not yes_no_open():   # the question stays on the line (the original's world is frozen)
		_msg_left -= delta
		if _msg_left <= 0.0:
			set_message("", "", 0.0)
	if not is_2d:
		hud.read(host)
		hud.message = message.replace("\\", " ")  # one row in 3D
		hud.speaker = speaker
		var sto := _state()
		if sto and AgeScriptStats.of(sto).get("radar_on") != null:
			radar_on = bool(AgeScriptStats.of(sto).get("radar_on"))  # single source: the stats' switch
		hud.radar_on = radar_on
		_radar_t -= delta
		if _radar_t <= 0.0:
			_radar_t = 1.0  # collected at most once a second (1DEE:0000)
			if not (host.has_method("hud_state") and host.hud_state().has("radar")):
				hud.radar = radar_dots()
			var ar: Array = sto.all_data.get("id_ranges", {}).get("raw", []) if sto else []
			hud.radar_fill = int(ar[0][0]) if ar.size() > 0 else 0
		if modern_hud:
			var d := get_node_or_null("/root/Display")
			if d:
				modern_hud.numbers = bool(d.get("meter_numbers"))
				modern_hud.warnings = bool(d.get("early_warnings"))
		_update_camera()
		_alarm_sound()
		if pointer:
			var h := hotspot_at(_mouse())
			if h != hover:
				hover = h
				_tip.queue_redraw()
			if mode == "classic":
				classic_hud.pointer_at = classic_hud.to_px(_mouse()).clamp(Vector2i(0, 0), Vector2i(319, 199))
				classic_hud.pointer_frame = int(Time.get_ticks_msec() / 100) % 12
			remade_hud.pointer = mode == "remade"
			remade_hud.hover = hover
		if classic_hud:
			classic_hud.hover_label = hotspot_label(hover) if pointer and hover >= 0 and hover != 13 and mode == "classic" else ""
	if get_tree().paused:
		return
	if _autosave_t > 0.0:
		_autosave_t -= delta
		if _autosave_t <= 0.0:
			autosave()
	if _death_t > 0.0 and not test_mode:
		_death_t -= delta
		if _death_t <= 0.0 and not menu.visible:
			menu.open(true)
	elif _death_t <= 0.0 and (dead or ended) and _level() == DEATH_LEVEL and not menu.visible and not test_mode:
		menu.open(true)  # closed while dead (Esc): it comes back


## The low-health vignette's view of the game (LowHealthVignette.probe): health = survival / 215 (the life stat;
## heat, oxygen and the combat dose don't trigger it); off in the classic look and on death / after the end;
## hidden under the menus / docs computer (paused) and during the missile flight (the view is the missile's camera).
func low_health_state() -> Dictionary:
	return {
		"health": float(hud.survival) / AgeHudState.SURVIVAL_MAX,
		"rect": view_rect(),
		"classic": mode == "classic",
		"covered": _missile(),
		"dead": dead or ended or hud.dead or hud.survival <= 0,
	}


## The stat alarm (gameplay_ge_age.md §3.2: temperature outside 5..15, oxygen out): LERT once as it begins.
func _alarm_sound() -> void:
	var on := hud.heat_alarm() or hud.oxygen <= 0
	if on and not _alarm_was and not test_mode:
		sound.engine("alarm")
	_alarm_was = on


## Radar dots from the level's objects (when the host gives none), as 1DEE:0000 collects them (reveng age/docs/
## gameplay_ge_age.md §7.5): every drawn object (instance flag 0x8000; the player's own object is hidden) whose id
## lies in one of ALL.DAT's radar ranges (flag 0x4000, 116C:24D4; entry k = colour k: 37 -> 1, creatures 2..30 ->
## 2, Beings 31..60 -> 3; the unused entries (0, 0) give an id-0 object colour 4) and within 1728 units of the
## player on both axes, in object order, at most 20. Each dot is turned heading-up with the original's integer
## maths (sin / cos tables x 16384, DS:10BC / DS:0DEC; >> 14 per product): X' = dz sin - dx cos, Z' = dx sin +
## dz cos, dropped unless |X'|, |Z'| <= 1728 too; returned as {x = -X' (to the right), z = Z' (ahead),
## colour} in original units (the classic panel puts it at (27 + (x >> 6), 25 - (z >> 6))).
func radar_dots() -> Array:
	var out := []
	var loader = host.get("loader")
	if loader == null:
		return out
	var st := _state()
	var ranges: Array = st.all_data.get("id_ranges", {}).get("raw", []) if st else []
	var me := player_index()
	if me < 0 or me >= loader.objects.size():
		return out
	var centre: Vector3 = (loader.objects[me] as WorldObj).pos  # the player's object, kept on him (AgeMain)
	var h := posmod(roundi(hud.heading), 360)
	var sn := radar_sin(h)
	var cs := radar_sin(h + 90)
	var rng := int(RADAR_RANGE)
	var picked := []
	for wo: WorldObj in loader.objects:
		if picked.size() >= RADAR_MAX:
			break
		if wo.hidden or wo.in_store or wo.index == me:
			continue
		var colour := 0
		for k in range(1, mini(ranges.size(), 16)):
			var r: Array = ranges[k]
			if wo.id >= int(r[0]) and wo.id <= int(r[1]):
				colour = k
				break
		if colour == 0:
			continue
		var dx := int(wo.pos.x) - int(centre.x)
		var dz := int(wo.pos.z) - int(centre.z)
		if absi(dx) > rng or absi(dz) > rng:
			continue
		picked.append([dx, dz, colour])
	for e in picked:
		var dx: int = e[0]
		var dz: int = e[1]
		var xr := ((dz * sn) >> 14) - ((dx * cs) >> 14)
		var zr := ((dx * sn) >> 14) + ((dz * cs) >> 14)
		if absi(xr) > rng or absi(zr) > rng:
			continue
		out.append({"x": -xr, "z": zr, "colour": e[2]})
	return out


## EMPIRE.EXE's sine table (DS:10BC; the cosine table DS:0DEC is the same shifted by 90 degrees, checked on the
## EXE): trunc(16384 sin d), except 30 (8192) and 330 (-8191), where the table's data differ from double
## precision.
static func radar_sin(deg: int) -> int:
	var d := posmod(deg, 360)
	if d == 30:
		return 8192
	if d == 330:
		return -8191
	return int(16384.0 * sin(deg_to_rad(float(d))))


func player_index() -> int:
	var loader = host.get("loader")
	return int(loader.player_start_index) if loader and "player_start_index" in loader else -1


# ------------------------------------------------------------------ input

func _input(event: InputEvent) -> void:
	if yes_no_open():
		_yes_no_input(event)
		return
	if _level() == END_LEVEL and is_2d and end_input(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == TOGGLE_KEY and not get_tree().paused:
			cycle_mode()
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode == DOCS_KEY and not get_tree().paused and not is_2d and not _missile():
			open_docs()
			get_viewport().set_input_as_handled()
			return
	if is_2d or get_tree().paused:
		return
	if _missile():
		# the missile camera flies: the right button ends it (14D0:05A4), the dashboard does nothing (07B9:13EE)
		if event.is_action_pressed("pointer_mode") and not event.is_echo():
			_host_call("end_missile", [])
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pointer_mode") and not event.is_echo() and mode != "modern":
		set_pointer(not pointer)
		get_viewport().set_input_as_handled()
		return
	if pointer and event is InputEventJoypadButton and event.pressed:
		set_pointer(false)
	if pointer and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if classic_hud:
			classic_hud.pointer_down = event.pressed
		if event.pressed:
			var i := hotspot_at(event.position)
			if i == VIEW_HOTSPOT:
				click_view(event.position)
			else:
				press_hotspot(i)
		get_viewport().set_input_as_handled()


## Input while the yes / no question is open: F2 still switches the look; a key / pad button answers (AgeYesNo.
## answer_of); every other key and pad button is swallowed (the original reads keys until one answers; no menu,
## no quick save mid-script). Mouse clicks reach the panel's buttons in the remake looks; the classic look ignores
## them (the original only waits for the buttons to be up).
func _yes_no_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == TOGGLE_KEY:
		cycle_mode()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouse:
		if mode == "classic" and event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		return
	var a := AgeYesNo.answer_of(event)
	get_viewport().set_input_as_handled()
	if a >= 0:
		yes_no_ui.answer(a == 1)


## The ending M2_01 (AGE step 8). The original never ends the game by itself: its room loop (0357:0E6D..0EB5)
## polls the mouse in M2_01 (and M9_00, 0BC7:00C4) and opens the game menu (0FA4:00E2: New / Load / Save /
## Quit / About / Pause; Quit returns to DOS) when a mouse button is down ([0x235A] != 0); the keyboard buffer is
## flushed every pass (21A9:0E9B), so keys do nothing; the ship's flight and the computer's lines go on, and the
## last line ("Congratulations, Major!") stays because DAG 900 ends with an empty line (AgeMonologue.next_line).
## The remake: no timed menu; a mouse click opens the ending menu (the original's game menu, "Load last autosave"
## first) at any time, as the original; closed (Esc), it waits for the next click. Remake addition so a
## keyboard / pad player is not stuck: Esc, Enter, Space or a pad button open it too, once the last line is up
## (`end_lines_done`), never before (the lines are the ending). Returns true when the event was used.
func end_input(event: InputEvent) -> bool:
	if get_tree().paused or menu == null or menu.visible or test_mode and not end_input_in_tests:
		return false
	var click: bool = event is InputEventMouseButton and event.pressed
	var key: bool = (event is InputEventKey and event.pressed and not event.echo
		and event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]) 		or (event is InputEventJoypadButton and event.pressed)
	if not click and not (key and end_lines_done()):
		if key:
			return true   # swallowed (the original flushes the keys), so Esc does not open the plain menu early
		return false
	end_menu_opens += 1
	open_menu()
	return true


## Tests: let end_input run in test_mode; the count of ending-menu openings.
var end_input_in_tests := false
var end_menu_opens := 0


## True once the ending's lines are over: the monologue queue is empty after at least one line was shown.
func end_lines_done() -> bool:
	if runtime == null or runtime.get("monologue") == null:
		return true
	var mono = runtime.monologue
	return mono.queue.is_empty() and mono.shown.size() > 0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("quick_save") and not event.is_echo():
		save_game(SaveGame.QUICK_SLOT)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("quick_load") and not event.is_echo():
		quick_load()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("message_log") and not event.is_echo() and not get_tree().paused:
		add_child(MessageLog.new())
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("journal") and not event.is_echo() and not get_tree().paused and not _missile():
		open_journal()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory") and not event.is_echo() and not get_tree().paused:
		if open_inventory():
			get_viewport().set_input_as_handled()
	elif is_2d and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		# 2D rooms: the arrival's Esc skips to the city (the host's); elsewhere the Esc menu
		if _level() != ARRIVAL_LEVEL and not get_tree().paused:
			open_menu()
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not test_mode and not UserPaths.is_background() \
			and not "--screenshot=" in " ".join(OS.get_cmdline_user_args()):
		pause_on_focus_loss()


## (GE QoL carried over) focus loss opens the Esc menu, unless the game is already paused.
func pause_on_focus_loss() -> bool:
	if menu == null or not PauseMenu.pause_on_focus_loss() or get_tree().paused or menu.visible:
		return false
	open_menu()
	return true


func _mouse() -> Vector2:
	var rs := hotspots()
	if _debug_hotspot >= 0 and _debug_hotspot < rs.size():
		return rs[_debug_hotspot].get_center()
	return get_viewport().get_mouse_position()


func set_pointer(on: bool) -> void:
	pointer = on and not is_2d and mode != "modern"
	hover = -1
	if classic_hud:
		classic_hud.pointer_at = Vector2i(-1, -1)
		classic_hud.pointer_down = false
	if remade_hud:
		remade_hud.pointer = pointer and mode == "remade"
		remade_hud.hover = -1
	if not is_2d:
		Display.mouse(Input.MOUSE_MODE_VISIBLE if pointer else Input.MOUSE_MODE_CAPTURED)
		if classic_hud and mode == "classic" and pointer:
			Display.mouse(Input.MOUSE_MODE_HIDDEN)  # the original pointer is drawn into the screen
	if _tip:
		_tip.queue_redraw()


## The dashboard regions in window coordinates (classic: HELP.RXY; remade: the matching housings).
func hotspots() -> Array:
	match mode:
		"classic": return classic_hud.hotspots()
		"remade": return remade_hud.hotspots()
	return []


func hotspot_at(p: Vector2) -> int:
	var rs := hotspots()
	for i in rs.size():
		if i != 13 and rs[i].has_area() and rs[i].has_point(p):
			return i
	return 13 if rs.size() > 13 and rs[13].has_point(p) else -1


## Region label: the TABLEAU title of the documentation computer in the current language.
func hotspot_label(i: int) -> String:
	var letter := AgeState._letter()
	if not _labels.has(letter):
		var m := {}
		for e in AgeDocsComputer.pages(letter).get("dashboard_help", []):
			m[int(e.get("help_rect", -1))] = String(e.get("title", ""))
		_labels[letter] = m
	return String(_labels[letter].get(i, ""))


## Pointer mode, a left click on the 3D view (region 13): as the original (07B9:1D37 with [0x809] set) it acts at
## the pointer: fires the armed weapon at it, uses the switched-on tool or picks up / talks to / touches the
## object under it (AgeGameplay.click_view); CLIK1 when an object is under the pointer (07B9:1D8B). Pointer mode
## stays on; the right button goes back to steering (14D0:064E). Before 2026-10-08 the click left pointer mode.
func click_view(p: Vector2) -> Dictionary:
	var r = host.call("click_view", p) if host and host.has_method("click_view") else {}
	if r is Dictionary and bool(r.get("picked", false)):
		sound.engine("click")
	return r if r is Dictionary else {}


func press_hotspot(i: int) -> void:
	var a := String(HOTSPOT_ACTIONS[i]) if i >= 0 and i < HOTSPOT_ACTIONS.size() else ""
	if a == "":
		return
	if a != "look":
		sound.engine("click")
	match a:
		"look":
			set_pointer(false)
		"radar":
			radar_on = not radar_on
			var stt := _state()
			if stt and AgeScriptStats.of(stt).get("radar_on") != null:
				AgeScriptStats.of(stt).set("radar_on", radar_on)  # the gameplay's radar drain follows it
		"menu":
			open_menu()
		"docs":
			open_docs()
		"next_line":
			if runtime and runtime.has_method("talk"):
				runtime.talk()
		"inventory":
			open_inventory()
		"outside":
			_action("external_view")
		"communication":
			if not _host_call("communicate", []):
				_action("interact")
		"screen_up", "screen_down":
			var d := 1 if a == "screen_up" else -1
			if not _host_call("adjust_screen", [d]):
				var st := _state()
				if st:
					var stats: Object = AgeScriptStats.of(st)
					stats.set_stat(6, clampi(stats.get_stat(6) + d, 0, AgeHudState.SCREEN_MAX))
		"selector":
			_host_call("toggle_selector", [])
		"empty":
			_host_call("empty_selector", [])
		"throw":
			_host_call("throw_selector", [])
		"preselect_1", "preselect_2":
			_host_call("swap_preselected", [1 if a == "preselect_1" else 2])
		"missile":
			if not _host_call("missile_mode", []):
				show_message(hotspot_label(20))


func _missile() -> bool:
	return host != null and host.has_method("missile_active") and bool(host.missile_active())


func _host_call(method: String, args: Array) -> bool:
	if host and host.has_method(method):
		host.callv(method, args)
		return true
	return false


func _action(name: String) -> void:
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = name
		ev.pressed = pressed
		Input.parse_input_event(ev)


## Remade cockpit: the hovered region's outline is the HUD's; its label beside the cursor (classic: the label
## goes to the original's info window instead).
func _draw_tip() -> void:
	if not pointer or hover < 0 or mode != "remade":
		return
	var text := hotspot_label(hover)
	if text == "":
		return
	var font := ThemeDB.fallback_font
	var vp := get_viewport().get_visible_rect().size
	var fs := int(clampf(vp.y / 45.0, 14.0, 28.0))
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var m := _mouse()
	var box := Rect2(m + Vector2(18, 22), size + Vector2(18, 12))
	box.position.x = clampf(box.position.x, 0.0, maxf(0.0, vp.x - box.size.x))
	if box.end.y > vp.y:
		box.position.y = m.y - box.size.y - 8.0
	_tip.draw_rect(box, Color(0, 0, 0, 0.85))
	_tip.draw_rect(box, Color(1.0, 0.75, 0.4, 0.7), false, 1.5)
	_tip.draw_string(font, box.position + Vector2(9, 6 + font.get_ascent(fs)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.85, 0.55))


# ------------------------------------------------------------------ 2D rooms: the message box

## The original's 2D message box (0FA4:0A41..0B49): rows 0..15 of the screen cleared, the line split at the
## backslash into two rows drawn at y 0 and 8, centred on x 160, in the font's colour 1 (red; DOSBox 2026-10-04);
## classic = that on the indexed screen, remake = a plate.
const MSG_ROW_H := 8


func _build_2d_overlay() -> void:
	_overlay = AgeScreen.new()
	_overlay.clear(0, false)
	_overlay.set_palette(AgeShellData.palette_texture("2OMPTEUR"))
	layer.add_child(_overlay)
	_overlay.commit()
	var plate := PanelContainer.new()
	plate.set_anchors_preset(Control.PRESET_CENTER_TOP)
	plate.position = Vector2(-400, 12)
	plate.custom_minimum_size = Vector2(800, 0)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.02, 0.03, 0.75)
	sb.border_color = Color(1.0, 0.72, 0.35, 0.4)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(10)
	plate.add_theme_stylebox_override("panel", sb)
	_overlay_label = Label.new()
	_overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_label.add_theme_font_size_override("font_size", 20)
	plate.add_child(_overlay_label)
	layer.add_child(plate)


func _update_2d_message() -> void:
	if _overlay == null:
		return
	var rows := message_rows(message, speaker)
	_overlay.clear(0, false)
	for i in rows.size():
		_overlay.text_centred(160, i * MSG_ROW_H, rows[i], AgeClassicHud.C_FONT)
	_overlay.commit()
	_overlay_label.text = message.replace("\\", " ")
	_overlay_label.get_parent().visible = message != "" and mode != "classic"
	_overlay_label.add_theme_color_override("font_color", AgeMonologueStrip.COLORS.get(speaker, Color.WHITE)
		if ResourceLoader.exists("res://games/age/scripts/logic/age_monologue_strip.gd") else Color.WHITE)


## The text of a line as the original font draws it: the DAG's raw text (DIALOG?.DAG), split at the backslash into at
## most two rows: «» around a Being's line, the robot face / alert mark pair before (with a space) and after each
## row of a computer / alert line ("{robot} Many enemies...{robot}\{robot} But also some allies!{robot}").
static func message_rows(text: String, who: String) -> Array:
	if text == "":
		return []
	var rows := Array(text.split("\\")).slice(0, 2)
	var mark: String = {"computer": "{robot}", "computer_alert": "{alert}"}.get(who, "")
	for i in rows.size():
		if mark != "":
			rows[i] = mark + " " + rows[i] + mark
	if who == "npc":
		rows[0] = "«" + rows[0]
		rows[rows.size() - 1] = rows[rows.size() - 1] + "»"
	return rows


# ------------------------------------------------------------------ menu, saves

## (GE QoL carried over) "Objective: ..." under the Esc menu's title (AgeJournal; none after the end).
func objective_line() -> String:
	var o := AgeJournal.objective(_state(), _level())
	return "" if o == "" else AgeText.t("menu_objective") % o


## The inventory screen (I / pad Y, the INVENT. button; the original's F5, 1A7E:0293): AgeInventory. Not in a 2D
## scene, in missile mode (the dashboard does nothing there, 07B9:13EE), dead or after the end. Returns the screen
## or null. (Until 2026-10-08 nothing listened to the `inventory` action in AGE: the button and the key did nothing.)
func open_inventory() -> AgeInventory:
	if is_2d or dead or ended or _missile() or get_tree().paused or inventory_open():
		return null
	var g = host.get("gameplay") if host else null
	if g == null or g.get("selector") == null:
		return null
	if docs and docs.is_open():
		return null
	return AgeInventory.open_on(self, g.selector)


func inventory_open() -> bool:
	var n := get_node_or_null("Inventory")
	return n != null and not n.is_queued_for_deletion()


## The journal panel (J, or Esc -> Journal with `from_menu`: it returns to the menu). Returns the panel.
func open_journal(from_menu := false) -> Node:
	var j := AgeJournal.new()
	j.state = _state()
	j.level = _level()
	j.from_menu = from_menu
	if from_menu:
		menu.add_child(j)
	else:
		set_pointer(false)
		add_child(j)
	return j


func can_save() -> bool:
	# the original greys Save while dead, in a 2D scene and in missile mode (ALL_x.DAT 7..13)
	return not dead and not ended and not is_2d and not hud.missile


func open_menu() -> void:
	if menu == null or menu.visible:
		return
	if docs and docs.is_open():
		docs.close()
	set_pointer(false)
	menu.open(dead or ended)


func _on_menu_visibility() -> void:
	if not menu.visible:
		var n := _load_mode()   # Options may have changed the HUD type
		if n != mode:
			set_mode(n, false)
		var st := _state()
		if st and st.has_method("relocalize"):
			st.relocalize()
		_labels.clear()


func save_game(slot: int) -> bool:
	if not can_save():
		show_message(I18n.ui("cant_save"))
		return false
	var ok := SaveGame.write(host, slot)
	show_message(I18n.ui("game_saved" if ok else "save_failed"))
	return ok


## (GE QoL) the rotating autosave: on entering a 3D level and just before any level change; not while dead,
## after the end, in a 2D scene or in missile mode.
func autosave() -> int:
	if not SaveGame.autosave_enabled() or not can_save() or test_mode:
		return -1
	return SaveGame.write_autosave(host)


func autosave_before_leaving() -> void:
	_autosave_t = -1.0
	autosave()


func load_game(slot: int) -> void:
	var d := SaveGame.read(slot)
	if d.is_empty():
		show_message(I18n.ui("no_save"))
		return
	var lv := AgeSave.prepare(d)
	get_tree().paused = false
	AgeMain.enter_level(lv)


func quick_load() -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	var in_play := not dead and not ended and SaveGame.exists(SaveGame.QUICK_SLOT)
	if in_play and now - _quick_load_at > QUICK_LOAD_CONFIRM:
		_quick_load_at = now
		show_message(I18n.ui("confirm_quick_load"))
		return false
	_quick_load_at = -1000.0
	load_game(SaveGame.QUICK_SLOT)
	return SaveGame.exists(SaveGame.QUICK_SLOT)


## The second half of a load, on the level just built.
func _apply_pending() -> void:
	var d := AgeSave.pending
	if d.is_empty():
		return
	AgeSave.apply(host, d)
	if low_health:
		low_health.reset()  # a load starts with the vignette off (it fades in again if survival is low)
	show_message(I18n.ui("game_loaded") if I18n.ui("game_loaded") != "game_loaded" else "")


func new_game() -> void:
	var st := _state()
	if st:
		st.new_game()
		AgeScriptStats.of(st).reset()
	MessageLog.clear()
	AgeJournal.reset()
	AgeSave.pending = {}
	get_tree().paused = false
	AgeIntro.start_new_game()


# ------------------------------------------------------------------ documentation computer

var _debug_hotspot := -1


func _pointer_later() -> void:
	await get_tree().create_timer(0.5).timeout
	set_pointer(true)


func _open_docs_at(spec: String) -> void:
	await get_tree().process_frame
	open_docs()
	var p := spec.split(":")
	if p[0] != "welcome":
		docs.section = p[0]
	docs.item = int(p[1]) if p.size() > 1 else -1
	if p.size() > 2 and p[2] == "menu":
		docs.menu_open = true
	if docs.section == "initiation" and p.size() > 1:
		docs.item = -1
		docs.help_hover = int(p[1])
		docs.pointer_at = Vector2i(30, 5)
	docs._refresh_remake()
	docs.redraw()


func open_docs() -> void:
	if docs == null:
		docs = AgeDocsComputer.new()
		docs.shell = self
		add_child(docs)
	set_pointer(false)
	docs.open(mode == "classic")
