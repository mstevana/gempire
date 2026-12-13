extends Node
## Display and HUD-help settings (autoload "Display"; remake additions, IDEAS B2/H2/C1/C2): window mode,
## vsync, FPS cap, 3D resolution scale, UI scale, meter numbers, early survival warnings and the low-health vignette. Saved in
## user://settings.cfg ([display] / [hud]) and applied at start. Alt+Enter toggles windowed / borderless.
##
## UI scale: the project stretches canvas items (base 1600x900, aspect "expand"), so every HUD, menu,
## dialogue and cockpit layout keeps its proportions at any window size; `ui_scale` multiplies that
## (Window.content_scale_factor). The cockpits fill the screen whatever the factor (they lay out from
## the visible rect); the modern HUD, menus, dialogue and message log grow or shrink with it.

static var SETTINGS := UserPaths.file("settings.cfg")  # same file as GameState.SETTINGS
enum { WINDOWED, BORDERLESS, EXCLUSIVE }
const WINDOW_MODES := ["opt_win_windowed", "opt_win_borderless", "opt_win_exclusive"]
const FPS_CAPS := [0, 30, 60, 120, 144, 240]
const UI_SCALE_MIN := 0.75
const UI_SCALE_MAX := 1.75
const RENDER_SCALE_MIN := 0.5

var window_mode := WINDOWED
var vsync := true
var max_fps := 0            # 0 = no cap
var render_scale := 1.0     # 3D resolution (FSR 1 below 1.0)
var ui_scale := 1.0
## Modern HUD: value / max next to each meter (remake addition, default on).
var meter_numbers := true
## Modern HUD: bars pulse before oxygen runs out / the temperature leaves 5..15 / life gets low (default on).
var early_warnings := true
## Remake looks: the 3D view's borders fade to red while health is below 30 % (LowHealthVignette; default on).
var low_health_vignette := true
## Remake looks, AGE capital (M1_00 / M3_00): the "rust-glow city" scenery (AgeCityArt: skyline, roadside blocks,
## street detail, golden-hour grade; user request 2026-10-08; default on). F3 toggles it in play. F2 never shows it.
var rust_glow_city := true
signal rust_glow_city_changed(on: bool)
## Frame-rate readout in the top-right corner (FpsCounter; user request 2026-10-11; default off). F12 toggles it
## in both games (F1..F11 are taken), also Options -> Display.
var show_fps := false
var fps_counter: FpsCounter
## Anti-aliasing of the 3D views (user request 2026-10-13; README "Anti-aliasing"). Default MSAA 4x = the look before
## the option (project.godot msaa_3d=2 is 4x). Applied live to the main viewport and to every SubViewport registered
## with register_aa (group AA_GROUP). The classic look (F2, `classic_look`) always draws without AA: the original
## is aliased VGA pixel art (interlace rows, palette bands, nearest sprites) and must stay crisp.
enum { AA_OFF, AA_FXAA, AA_SMAA, AA_MSAA2, AA_MSAA4, AA_MSAA8, AA_TAA, AA_FSR2 }
const AA_KEYS := ["off", "fxaa", "smaa", "msaa2", "msaa4", "msaa8", "taa", "fsr2"]
const AA_DEFAULT := AA_MSAA4
const AA_GROUP := &"aa_viewports"
## SubViewport roles (register_aa): WORLD = draws like the main view (warm-ups, AGE room / interlude bands: they
## share its pipelines or its look); DETAIL = small or frozen / on-demand renders (remade cockpit set, talking
## head, item views): the setting, but MSAA at least 4x in the MSAA modes and MSAA 4x under TAA / FSR 2 (no
## history to accumulate on a frozen or on-demand render; an animated head would ghost); CLASSIC = an original-look
## render (GE classic cockpit's hand view): never any AA.
enum { AA_ROLE_WORLD, AA_ROLE_DETAIL, AA_ROLE_CLASSIC }
var aa_mode := AA_DEFAULT
## The classic look (F2) is on in the running game (set by the game hosts' set_classic_look).
var classic_look := false
signal aa_changed
## Tests: nothing is saved.
var fixed := false
## The last mouse mode asked for through mouse() (see there).
var wanted_mouse: Input.MouseMode = Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	apply()
	fps_counter = FpsCounter.new()
	add_child(fps_counter)
	fps_counter.set_shown(show_fps)
	if UserPaths.is_background():
		_to_background()


## Tool / agent runs (UserPaths.is_background): keep the window out of the way. It never takes focus and is never
## on top; it stays ON SCREEN at its normal size (godot_bg.sh pushes it behind the other windows). It used to be
## moved off-screen (-20000), but the PC hard-froze four times on 2026-10-03 while such windows rendered (AMD
## Vulkan), so the user chose on-screen-behind instead.
func _to_background() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Every change of the mouse mode goes through here: in a tool / agent run the mouse is never captured or hidden.
## `wanted_mouse` keeps the last mode asked for (also in a background or headless run, where the real mode stays
## visible): tests check it, and the AGE 2D rooms compare it to theirs.
func mouse(mode: Input.MouseMode) -> void:
	wanted_mouse = mode
	if UserPaths.is_background() and mode != Input.MOUSE_MODE_VISIBLE:
		mode = Input.MOUSE_MODE_VISIBLE
	Input.mouse_mode = mode


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) != OK:
		return
	window_mode = clampi(int(cfg.get_value("display", "window_mode", window_mode)), WINDOWED, EXCLUSIVE)
	vsync = bool(cfg.get_value("display", "vsync", vsync))
	max_fps = int(cfg.get_value("display", "max_fps", max_fps))
	render_scale = clampf(float(cfg.get_value("display", "render_scale", render_scale)), RENDER_SCALE_MIN, 1.0)
	ui_scale = clampf(float(cfg.get_value("display", "ui_scale", ui_scale)), UI_SCALE_MIN, UI_SCALE_MAX)
	meter_numbers = bool(cfg.get_value("hud", "meter_numbers", meter_numbers))
	early_warnings = bool(cfg.get_value("hud", "early_warnings", early_warnings))
	low_health_vignette = bool(cfg.get_value("hud", "low_health_vignette", low_health_vignette))
	rust_glow_city = bool(cfg.get_value("display", "rust_glow_city", rust_glow_city))
	show_fps = bool(cfg.get_value("display", "show_fps", show_fps))
	var aa := AA_KEYS.find(str(cfg.get_value("display", "anti_aliasing", AA_KEYS[aa_mode])))
	aa_mode = aa if aa >= 0 else AA_DEFAULT


func save_settings() -> void:
	if fixed:
		return
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)  # keep the other settings (language, cockpit, view range...)
	cfg.set_value("display", "window_mode", window_mode)
	cfg.set_value("display", "vsync", vsync)
	cfg.set_value("display", "max_fps", max_fps)
	cfg.set_value("display", "render_scale", render_scale)
	cfg.set_value("display", "ui_scale", ui_scale)
	cfg.set_value("hud", "meter_numbers", meter_numbers)
	cfg.set_value("hud", "early_warnings", early_warnings)
	cfg.set_value("hud", "low_health_vignette", low_health_vignette)
	cfg.set_value("display", "rust_glow_city", rust_glow_city)
	cfg.set_value("display", "show_fps", show_fps)
	cfg.set_value("display", "anti_aliasing", AA_KEYS[aa_mode])
	cfg.save(SETTINGS)


## Applies everything to the running window (headless: only the engine values).
func apply() -> void:
	Engine.max_fps = max_fps
	var root := get_tree().root
	root.content_scale_factor = ui_scale
	root.scaling_3d_scale = render_scale
	apply_aa_all()
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	var want: int = [DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN,
		DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN][window_mode]
	if UserPaths.is_background():
		want = DisplayServer.WINDOW_MODE_WINDOWED   # a full-screen window would cover the user's screen
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)


func set_window_mode(m: int) -> void:
	window_mode = clampi(m, WINDOWED, EXCLUSIVE)
	save_settings()
	apply()


func set_vsync(on: bool) -> void:
	vsync = on
	save_settings()
	apply()


func set_max_fps(fps: int) -> void:
	max_fps = maxi(0, fps)
	save_settings()
	apply()


func set_render_scale(s: float) -> void:
	render_scale = clampf(s, RENDER_SCALE_MIN, 1.0)
	save_settings()
	apply()


func set_ui_scale(s: float) -> void:
	ui_scale = clampf(s, UI_SCALE_MIN, UI_SCALE_MAX)
	save_settings()
	apply()


func set_aa_mode(m: int) -> void:
	aa_mode = clampi(m, AA_OFF, AA_FSR2)
	save_settings()
	apply_aa_all()


## The game hosts call this from set_classic_look (GE main, AGE main / room host / interlude) and with false when
## a game scene starts.
func set_classic_look(on: bool) -> void:
	if on == classic_look:
		return
	classic_look = on
	apply_aa_all()


## The effective mode of a view: the setting, Off in the classic look (`classic`).
func aa_effective(classic: bool) -> int:
	return AA_OFF if classic else aa_mode


## Adds `vp` to the AA group with its role and applies the setting now. `classic` = the view draws the original
## look on its own (e.g. an item view in F2), whatever Display.classic_look says (WORLD views follow classic_look).
func register_aa(vp: Viewport, role := AA_ROLE_WORLD, classic := false) -> void:
	vp.set_meta(&"aa_role", role)
	vp.set_meta(&"aa_classic", classic)
	if not vp.is_in_group(AA_GROUP):
		vp.add_to_group(AA_GROUP)
	apply_aa(vp)


## A registered view switches look on its own (item views, the talking head).
func set_viewport_classic(vp: Viewport, classic: bool) -> void:
	vp.set_meta(&"aa_classic", classic)
	apply_aa(vp)


func apply_aa_all() -> void:
	if not is_inside_tree():
		return
	_apply_main_aa(get_tree().root)
	for vp in get_tree().get_nodes_in_group(AA_GROUP):
		if vp is Viewport:
			apply_aa(vp)
	aa_changed.emit()


## The window's 3D view (also scales 3D: FSR 1 below 100 %, FSR 2 = its own temporal AA at any scale).
func _apply_main_aa(root: Viewport) -> void:
	var m := aa_effective(classic_look)
	_set_aa(root, m)
	if m == AA_FSR2:
		root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	else:
		root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if render_scale < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR


static func _set_aa(vp: Viewport, m: int) -> void:
	var msaa := Viewport.MSAA_DISABLED
	match m:
		AA_MSAA2: msaa = Viewport.MSAA_2X
		AA_MSAA4: msaa = Viewport.MSAA_4X
		AA_MSAA8: msaa = Viewport.MSAA_8X
	var ssaa := Viewport.SCREEN_SPACE_AA_DISABLED
	if m == AA_FXAA:
		ssaa = Viewport.SCREEN_SPACE_AA_FXAA
	elif m == AA_SMAA:
		ssaa = Viewport.SCREEN_SPACE_AA_SMAA
	if vp.msaa_3d != msaa:
		vp.msaa_3d = msaa
	if vp.screen_space_aa != ssaa:
		vp.screen_space_aa = ssaa
	var taa := m == AA_TAA   # FSR 2 does its own temporal pass (use_taa off)
	if vp.use_taa != taa:
		vp.use_taa = taa


## A registered SubViewport (see the roles above). Its own scaling stays bilinear (FSR 2 only on the window).
func apply_aa(vp: Viewport) -> void:
	var role: int = vp.get_meta(&"aa_role", AA_ROLE_WORLD)
	var classic: bool = bool(vp.get_meta(&"aa_classic", false))
	if role == AA_ROLE_CLASSIC:
		classic = true
	elif role == AA_ROLE_WORLD:
		classic = classic or classic_look
	var m := aa_effective(classic)
	if role == AA_ROLE_WORLD and m == AA_FSR2:
		m = AA_TAA   # the same temporal pass without the upscaler (warm-ups compile its pipelines)
	if role == AA_ROLE_DETAIL:
		if m in [AA_MSAA2, AA_TAA, AA_FSR2]:
			m = AA_MSAA4
	_set_aa(vp, m)
	if role == AA_ROLE_DETAIL and m in [AA_MSAA4, AA_MSAA8] and vp.get_meta(&"aa_fxaa", false):
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA   # the remade cockpit set: MSAA + FXAA, as before


func set_meter_numbers(on: bool) -> void:
	meter_numbers = on
	save_settings()


func set_early_warnings(on: bool) -> void:
	early_warnings = on
	save_settings()


func set_low_health_vignette(on: bool) -> void:
	low_health_vignette = on
	save_settings()


func set_rust_glow_city(on: bool) -> void:
	rust_glow_city = on
	save_settings()
	rust_glow_city_changed.emit(on)


func set_show_fps(on: bool) -> void:
	show_fps = on
	save_settings()
	if fps_counter:
		fps_counter.set_shown(on)
	show_fps_changed.emit(on)


signal show_fps_changed(on: bool)


## Screen pixels per canvas unit (the stretch factor times the UI scale): SubViewports that are drawn
## into a Control (talking head, remade cockpit) render at this many pixels per unit to stay sharp.
func pixel_scale() -> float:
	var vis := get_tree().root.get_visible_rect().size
	if vis.y <= 0.0:
		return 1.0
	return maxf(1.0, float(get_tree().root.size.y) / vis.y)


## Alt+Enter: windowed <-> borderless fullscreen (exclusive fullscreen also goes back to windowed). F12: the
## frame-rate readout on / off (anywhere: play, menus, rooms, intro).
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == FpsCounter.TOGGLE_KEY 			and not event.alt_pressed and not event.ctrl_pressed and not event.shift_pressed:
		set_show_fps(not show_fps)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.alt_pressed \
			and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		set_window_mode(BORDERLESS if window_mode == WINDOWED else WINDOWED)
		get_viewport().set_input_as_handled()
