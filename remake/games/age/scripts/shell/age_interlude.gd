class_name AgeInterlude
extends Control
## The M2_09 fortress interlude (EMPIRE.EXE 0357:000D; games/age/scenes/age_interlude.tscn, the definition's
## `systems.interlude`): played by level travel when gvar100 is set (M5_00's drop at Massadeh's fortress), then
## the target level (M2_00). The timeline is AgeInterludePlay's (games/age/scripts/logic/); this scene draws it:
##   * classic look (F2 "classic", the original): the 320 x 200 screen in palette 2BIT01.CLT: the 1BIT01 backdrop
##     (the canopy, the red clouds, the fortress and its pyramids, pre-drawn) in a 320 x 150 view at row 25, the
##     M2_09 world's models drawn over it in the flat palette (ship VAISSEAU, the FLYMEC01 hauler that brings the
##     player's FORMEC, the hovering PYRAM02s), the original projection (focal w3C, the pitch word's centre row);
##     then the 1OMPTEUR strips sliding in (top strip down, panel up, 35 Hz), the 90-row view at row 31 with the
##     dashboard's compass and meters (AgeClassicHud.dash_only), and the final tilt (backdrop rows and pitch);
##   * remake look (modern / remade): the same world and timeline in the full window with the remade art,
##     AgeEnvArt's M2_09 ground, horizon and sky (its colours taken from the backdrop's red clouds and grey ground),
##     lit models; cinema bars at the band's 320:150 shape open while the original's cockpit slides in (remake
##     choice: the full view stands for the FORMEC's own, the remake HUDs come with the level).
## Skipping (remake convention, as the intro: any key, click or pad button; Esc too): the original reads no key
## in its loop (DOSBox 2026-10-04: Esc during the interlude changed nothing), the remake lets it be skipped.
## F2 cycles the cockpit setting (modern -> classic -> remade, saved) as everywhere in AGE.
## Command line (tools): --level=M2_00 (the level after it; default M2_00), --hud=classic|modern|remade.

signal finished(target: String)

const DEFAULT_TARGET := "M2_00"
const VIEW_W := 320
## The remake look's virtual view: the band's 150 rows over the window height (the same focal as the original).
const REMAKE_ROWS := 150.0

## The level the next interlude scene leads to (set by play()).
static var pending_target := ""

var target := DEFAULT_TARGET
var play: AgeInterludePlay
var state: Object
var classic := true
## When false, finishing only emits `finished` (tests); else the target level is entered.
var auto_enter := true
var palette: AgePalette
var sky_palette: AgePalette
var back: AgeScreen
var backdrop_clip: Control
var backdrop: TextureRect
var band: SubViewportContainer
var viewport: SubViewport
var world: WorldLoader
var camera: Camera3D
var strips_clip: Control
var strip_top: TextureRect
var strip_panel: TextureRect
## During the slide the screen is black from row SLIDE_BLACK_ROW down to the panel (DOSBox 2026-10-04: from the
## slide's first step the band shows only rows 25..158; cause not traced, presumably the off-screen panel blits).
var slide_black: ColorRect
const SLIDE_BLACK_ROW := 159
var hud: AgeClassicHud
var bars: Array[ColorRect] = []
var env_host: EnvHost
var env_art: AgeEnvArt
var _done := false
var _mode := "classic"


## The 3D host AgeEnvArt expects (AgeMain's fields it reads): the interlude's world, palette and environments.
class EnvHost extends Node3D:
	var level := AgeInterludePlay.WORLD
	var loader: WorldLoader
	var state: Object
	var palette: AgePalette
	var classic_look := false
	var environment: Environment
	var _world_env: WorldEnvironment
	var _sun: DirectionalLight3D


## True when the next level change must play the interlude first (gvar100 set and the scene exists).
static func wanted(p_state: Object) -> bool:
	if p_state == null or not p_state.has_method("get_var") or int(p_state.get_var(100)) == 0:
		return false
	var def := Game.get_def("age")
	var path := String(def.systems.get("interlude", "")) if def else ""
	return path != "" and ResourceLoader.exists(path)


## Plays the interlude, then enters `next_level` (AgeMain.enter_level). gvar100 is consumed here, as the
## loader does (0357:15A3).
static func play_then(next_level: String) -> void:
	var st: Object = Game.state()
	if st and st.has_method("set_var"):
		st.set_var(100, 0)
	pending_target = next_level
	var tree := Engine.get_main_loop() as SceneTree
	tree.change_scene_to_file(String(Game.get_def("age").systems.get("interlude")))


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hud_arg := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level=") or a.begins_with("--target="):
			target = a.substr(a.find("=") + 1).to_upper()
		elif a.begins_with("--hud="):
			hud_arg = a.substr(6)
	if pending_target != "":
		target = pending_target
		pending_target = ""
	state = Game.state()
	if state and state.has_method("get_var") and int(state.get_var(100)) != 0:
		state.set_var(100, 0)
	_mode = hud_arg if hud_arg in AgeShell.MODES else _load_mode()
	build()
	set_classic_look(_mode == "classic")
	play.running = true
	Screenshot.maybe_capture(self, 60)


func _load_mode() -> String:
	var cfg := ConfigFile.new()
	cfg.load(Game.settings_path())
	var n := str(cfg.get_value("display", "cockpit", "modern"))
	return n if n in AgeShell.MODES else "modern"


## Builds the screen, the world and the timeline (separate from _ready for tests).
func build() -> void:
	if state == null:
		state = Game.state()
	var bg := ColorRect.new()   # the monitor border around the 320 x 200 screen
	bg.name = "Black"
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	palette = AgePalette.from_clt(AgeInterludePlay.PALETTE + ".CLT")
	Model3D.vga_palette = palette.colors
	Model3D.vga_material = palette.material(false)
	var pal6 := AgeShellData.palette6(AgeInterludePlay.PALETTE)
	var src := AgeShellData.sheet(AgeInterludePlay.BACKDROP)
	# black screen (the frame the original draws into) and the backdrop under the 3D view
	back = AgeScreen.new()
	back.name = "Screen"
	add_child(back)
	back.set_palette(AgeShellData.palette_texture(AgeInterludePlay.PALETTE))
	back.clear(0, true)
	back.commit()
	backdrop_clip = _clip("BackdropClip")
	backdrop = TextureRect.new()
	backdrop.texture = ImageTexture.create_from_image(indexed_image(src, 0, 149, pal6))
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop_clip.add_child(backdrop)
	# the 3D view
	band = SubViewportContainer.new()
	band.name = "Band3D"
	band.stretch = true
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	Display.register_aa(viewport)   # the main view's anti-aliasing; none in the classic look
	band.add_child(viewport)
	env_host = EnvHost.new()
	env_host.name = "InterludeWorld"
	env_host.state = state
	viewport.add_child(env_host)
	world = WorldLoader.new()
	env_host.add_child(world)
	world.load_world(AgeMain.world_path(AgeInterludePlay.WORLD))
	env_host.loader = world
	SpriteBillboard.focal = float(world.data.header.get("w3C", 200))
	env_host.environment = Environment.new()
	env_host.environment.background_mode = Environment.BG_CLEAR_COLOR
	env_host.environment.background_color = Color(0, 0, 0, 0)
	env_host.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env_host._world_env = WorldEnvironment.new()
	env_host._world_env.environment = env_host.environment
	env_host.add_child(env_host._world_env)
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.projection = Camera3D.PROJECTION_FRUSTUM
	camera.near = 0.05
	camera.far = 4000.0
	env_host.add_child(camera)
	camera.make_current()
	# the remake look's sky: the backdrop's clouds and ground as the palette ramps AgeEnvArt reads
	sky_palette = AgePalette.from_clt(AgeInterludePlay.PALETTE + ".CLT")
	var ramps := backdrop_ramps(src, pal6)
	for i in 16:
		sky_palette.overrides[0xE0 + i] = ramps[0][i]
		sky_palette.overrides[0xF0 + i] = ramps[1][i]
	sky_palette.set_weight(0)
	env_host.palette = sky_palette
	env_art = AgeEnvArt.attach(env_host)
	# the timeline on the loaded world
	play = AgeInterludePlay.new()
	play.name = "Play"
	add_child(play)
	play.setup(world)
	play.stage_changed.connect(_on_stage)
	play.finished.connect(_finish)
	# the cockpit: the sliding strips, then the dashboard
	var sheet := AgeShellData.sheet("2OMPTEUR")
	var sr: Array = AgeShellData.section("hud").get("strip_rects_lrtb", [[0, 319, 0, 30], [0, 319, 32, 111]])
	strips_clip = _clip("StripsClip")
	slide_black = ColorRect.new()
	slide_black.color = Color.BLACK
	slide_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strips_clip.add_child(slide_black)
	strip_top = _strip(sheet, sr[0], pal6)
	strip_panel = _strip(sheet, sr[1], pal6)
	strips_clip.visible = false
	hud = AgeClassicHud.new()
	hud.name = "Dashboard"
	hud.dash_only = true
	add_child(hud)
	hud.set_palette(AgeShellData.palette_texture(AgeInterludePlay.PALETTE))
	hud.hud_state.read(self)
	hud.hud_state.heading = 0.0   # 0A2D:082C: the compass shows 0 while [0x966]
	hud.visible = false
	for i in 2:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(b)
		bars.append(b)


func _clip(n: String) -> Control:
	var c := Control.new()
	c.name = n
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _strip(sheet: PackedByteArray, r: Array, pal6: Array) -> TextureRect:
	var t := TextureRect.new()
	t.texture = ImageTexture.create_from_image(indexed_image(sheet, int(r[2]), int(r[3]), pal6))
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_meta("rows", int(r[3]) - int(r[2]) + 1)
	strips_clip.add_child(t)
	return t


## Rows t..b of a 320-wide colour-index picture as an RGB image in a 6-bit palette.
static func indexed_image(src: PackedByteArray, t: int, b: int, pal6: Array) -> Image:
	var h := b - t + 1
	var data := PackedByteArray()
	data.resize(VIEW_W * h * 3)
	var lut := PackedByteArray()
	lut.resize(768)
	for i in 256:
		var c: Array = pal6[i] if i < pal6.size() else [0, 0, 0]
		for k in 3:
			lut[i * 3 + k] = (int(c[k]) << 2) | (int(c[k]) >> 4)
	for y in h:
		for x in VIEW_W:
			var p := (t + y) * VIEW_W + x
			var ci := src[p] if p < src.size() else 0
			var o := (y * VIEW_W + x) * 3
			data[o] = lut[ci * 3]
			data[o + 1] = lut[ci * 3 + 1]
			data[o + 2] = lut[ci * 3 + 2]
	return Image.create_from_data(VIEW_W, h, false, Image.FORMAT_RGB8, data)


## The remake sky's ramps from the backdrop: 16 sky colours (rows 0..87, top -> horizon) and 16 ground colours
## (rows 90..149, horizon -> bottom), each the mean of a row band's brighter half (the lit clouds, the lit ground;
## columns 64..319, right of the canopy).
static func backdrop_ramps(src: PackedByteArray, pal6: Array) -> Array:
	var out := [PackedColorArray(), PackedColorArray()]
	var spans := [[0, 88], [90, 150]]
	for k in 2:
		var a: int = spans[k][0]
		var n: int = spans[k][1] - a
		for i in 16:
			var r0 := a + n * i / 16
			var r1 := maxi(a + n * (i + 1) / 16, r0 + 1)
			var cols: Array = []
			var sum := 0.0
			for y in range(r0, r1):
				for x in range(64, VIEW_W, 2):
					var c := AgeShellData.colour6(pal6, src[y * VIEW_W + x] if y * VIEW_W + x < src.size() else 0)
					cols.append(c)
					sum += c.get_luminance()
			var mean := sum / maxf(cols.size(), 1)
			var acc := Color(0, 0, 0)
			var m := 0
			for c in cols:
				if c.get_luminance() >= mean:
					acc += c
					m += 1
			out[k].append(Color(acc.r / maxf(m, 1), acc.g / maxf(m, 1), acc.b / maxf(m, 1)))
	return out


# ------------------------------------------------------------------ looks

## F2's look: classic = the original screen; else the remake look.
func set_classic_look(on: bool) -> void:
	classic = on
	Display.set_classic_look(on)   # F2: no anti-aliasing (README "Anti-aliasing")
	env_host.classic_look = on
	var mat := palette.material(not on)
	Model3D.vga_material = mat
	for wo in world.objects:
		if wo.visual and wo.model and wo.model.version >= 5:
			wo.visual.material_override = mat
	SpriteBillboard.classic = on
	var g := world.get_node_or_null("Ground")
	if g:
		g.visible = not on   # the backdrop holds the original's ground
	if is_inside_tree():
		get_tree().call_group("age_art", "set_classic_look", on)
	if env_art:
		env_art.set_classic(on)
	else:
		env_host._world_env.environment = env_host.environment
	viewport.transparent_bg = on
	_apply_inside_flymec()
	_layout()


func cycle_mode() -> void:
	_mode = AgeShell.MODES[(AgeShell.MODES.find(_mode) + 1) % AgeShell.MODES.size()]
	var cfg := ConfigFile.new()
	cfg.load(Game.settings_path())
	cfg.set_value("display", "cockpit", _mode)
	cfg.save(Game.settings_path())
	set_classic_look(_mode == "classic")


# ------------------------------------------------------------------ per frame

func _on_stage(s: int) -> void:
	if s == AgeInterludePlay.Stage.SLIDE:
		_inside_flymec = true
		_apply_inside_flymec()
	_layout()


## The FLYMEC has driven onto the camera (view depth ~6, the camera inside its body) when the slide starts. The
## original draws none of it then (DOSBox 2026-10-04): its outer faces (flag 1) face away and its inner ones
## (flag 0 / 2) are behind the camera or clipped (AGE step 8: the classic look now tests the face flags, so it is
## left to the shader there). The remake look's art is drawn on both sides, so its node is hidden there from the
## slide's start (the logic hides the object itself after the slide, 0357:03A5).
var _inside_flymec := false


func _apply_inside_flymec() -> void:
	if not _inside_flymec or world == null:
		return
	var o: WorldObj = world.objects[AgeInterludePlay.HIDE_AFTER_SLIDE] if world.objects.size() > AgeInterludePlay.HIDE_AFTER_SLIDE else null
	if o and o.root:
		var vis := classic and not o.hidden and not o.in_store and not o.lod_culled
		if o.root.visible != vis:
			o.root.visible = vis


func _process(_delta: float) -> void:
	_apply_inside_flymec()   # WorldObj.sync() shows the root again when the object moves
	_layout()


## Places everything for the current frame: the view rect, the backdrop rows, the strips, the dashboard, the
## camera's off-axis frustum.
func _layout() -> void:
	if play == null or back == null:
		return
	var f: Dictionary = play.frame
	var v: Array = f.get("view", AgeInterludePlay.BAND_VIEW)
	var row := int(v[0])
	var rows := int(v[1])
	var pitch := int(f.get("pitch", AgeInterludePlay.PITCH_BAND))
	var sliding := play.stage == AgeInterludePlay.Stage.SLIDE
	var cockpit := play.stage in [AgeInterludePlay.Stage.COCKPIT, AgeInterludePlay.Stage.PAN, AgeInterludePlay.Stage.DONE]
	var win := get_viewport_rect().size
	if classic:
		back.visible = true
		var r := back.rect_of([0, VIEW_W - 1, row, row + rows - 1])
		backdrop_clip.visible = true
		backdrop_clip.position = r.position
		backdrop_clip.size = r.size
		var first := int(v[2]) + int(f.get("back_row", 0))
		backdrop.position = Vector2(0, -first * back.px)
		backdrop.size = Vector2(VIEW_W, 150) * back.px
		band.position = r.position
		band.size = r.size
		strips_clip.visible = sliding
		var fr := back.frame_rect
		strips_clip.position = fr.position
		strips_clip.size = fr.size
		if sliding:
			strip_top.position = Vector2(0, play.slide_top * back.px)
			strip_top.size = Vector2(VIEW_W, int(strip_top.get_meta("rows"))) * back.px
			strip_panel.position = Vector2(0, play.slide_panel * back.px)
			strip_panel.size = Vector2(VIEW_W, int(strip_panel.get_meta("rows"))) * back.px
			slide_black.position = Vector2(0, SLIDE_BLACK_ROW * back.px)
			slide_black.size = Vector2(VIEW_W, maxi(0, mini(play.slide_panel, 200) - SLIDE_BLACK_ROW)) * back.px
		hud.visible = cockpit
		for b in bars:
			b.visible = false
		_frustum(rows, AgeRoomHost.centre_row(pitch, rows), r.size.y)
		_row_bands(float(rows))
	else:
		back.visible = false
		backdrop_clip.visible = false
		strips_clip.visible = false
		hud.visible = false
		band.position = Vector2.ZERO
		band.size = win
		# the virtual 150-row view: the axis where the original's lands on the band's rows
		var axis := float(row - AgeInterludePlay.BAND_VIEW[0]) + AgeRoomHost.centre_row(pitch, rows)
		_frustum(int(REMAKE_ROWS), axis, win.y)
		_row_bands(0.0)
		# cinema bars at the band's shape, opening while the cockpit slides in
		var open := 1.0 if cockpit else (float(play.slide_steps) / 180.0 if sliding else 0.0)
		var want_h := win.x * REMAKE_ROWS / VIEW_W
		var bar_h := maxf((win.y - want_h) / 2.0, 0.0) * (1.0 - clampf(open, 0.0, 1.0))
		for i in 2:
			bars[i].visible = bar_h > 0.5
			bars[i].position = Vector2(0, 0 if i == 0 else win.y - bar_h)
			bars[i].size = Vector2(win.x, bar_h)
	var c := play.camera
	if c:
		camera.transform = Transform3D((WorldObj.C * c.m * WorldObj.C).orthonormalized(),
			Vector3(c.pos.x, -c.pos.y, -c.pos.z) * Model3D.unit_scale)


## Off-axis frustum: focal w3C pixels over `rows` original rows spanning `px_h` window pixels, the axis on row
## `axis` (0 = the view's top).
func _frustum(rows: int, axis: float, _px_h: float) -> void:
	var f := SpriteBillboard.focal
	var h := float(rows)
	camera.size = camera.near * h / f
	camera.frustum_offset = Vector2(0.0, camera.near * (axis - h * 0.5) / f)


## The classic flat material's row grid (gradient faces band per original screen row, as the M3_00 band).
func _row_bands(rows: float) -> void:
	var m := palette.material(false)
	var cur = m.get_shader_parameter("classic_rows")
	if cur == null or float(cur) != rows:
		m.set_shader_parameter("classic_rows", rows)
		m.set_shader_parameter("classic_row0", 0.0)


# ------------------------------------------------------------------ input and the end

func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if event.keycode == AgeShell.TOGGLE_KEY:
			cycle_mode()
		elif not event.keycode in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]:
			skip()
	elif (event is InputEventMouseButton or event is InputEventJoypadButton) and event.pressed:
		get_viewport().set_input_as_handled()
		skip()


## Skips the rest (remake convention for cut-scenes; the original cannot be skipped).
func skip() -> void:
	_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	if play:
		play.running = false
	finished.emit(target)
	if auto_enter:
		AgeMain.enter_level.call_deferred(target)
