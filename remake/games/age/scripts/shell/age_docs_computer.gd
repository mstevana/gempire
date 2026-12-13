class_name AgeDocsComputer
extends CanvasLayer
## AGE's in-game documentation computer (EMPIRE.EXE 0C52, DOCS.STK; F4 or the dashboard's documentation button;
## the game waits meanwhile, as the original swaps the level out to disk). Pages: the export's
## docs_computer/pages_<L>.json in the five languages (A en, B fr, C it, D es, E de, by the game language);
## pictures and animations: the DEC / ANI scenes of DOCS.STK (AgeShellData "docs").
## Original look (classic): EMPIRE's screen in 2OMPTEUR.CLT (0C52:3118) — the dashboard strips stay, the
## ECRANDOC frame (320x90) covers the 3D view from row 31 (0C52:3179..31F4), the mouse confined to rows
## 31..119; the menu button (132..153 x 105..117) pops up the current menu at x 160 centred on row 110 (a box
## of colour 4 with a 7 / 6 bevel, lines 8 px, text colour 15; 0C52:0004, 0353), the red arrow (156..180 x
## 105..117) quits. Section texts: the title at (24, 51) in colour 15, the lines below in colour 1
## (0C52:07EC..0863); welcome and planet texts centred on row 40 (0C52:33B7, 18CD). Pictures: FORMEC (the suit,
## a module's animation), ARMES (the weapon and its firing loop), 2CARTES (the continents, a city's
## animation), 2SYSTEME (the system, a planet's animation); ANI layers step at their own rate (word +0x1A
## frames per second). Initiation / Controls: the dashboard help (TABLEAU): hovering a dashboard region shows
## its title and lines in the frame.
## Remake look: the same pictures upscaled (Scale4x on the indices, room_remake.gdshader) beside a modern text
## column and menu buttons (keyboard / pad focus as every remake menu).
## Not traced: the exact typewriter timing of the welcome lines (here: one line every 1.5 s), the pop-up's
## opening zoom (1DCB:0060), which DEC planes the original adds per module.

signal closed

const DOCS_DIR := "res://games/age/data/docs_computer/"
const FRAME_ROW := 31
const WEAPON_SCENES := [["LASER", "LASER FEU"], ["", "ETOURDISSEUR"], ["LANCEGAZ", "LANCEGAZ FEU"],
	["FUSION", "FUSION FEU"], ["SPHEROGEL", "SPHERO FEU"], ["", "GRENADE1"], ["", "MINES"]]
const WEAPON_KEYS := ["LASER", "ETOUR", "GAZ", "FUSION", "SPHEROGEL", "GRENADE", "MINE"]
const FORMEC_KEYS := ["ANTIGRAV", "PROTECT", "MAINTIEN", "MOTEUR"]
const C_TEXT := 15
const C_BODY := 1

static var _pages := {}

var shell: AgeShell
var classic := true
## "welcome", "formec", "weapons", "maps", "systems", "initiation"
var section := "welcome"
var item := -1
var menu_open := false
var menu_hover := -1
var help_hover := -1
var screen: AgeScreen
var pointer_at := Vector2i(160, 110)
var _t := 0.0
var _anim_t := 0.0
var _anim_frame := 0
var _was_paused := false
var _remake: Control
var _remake_pic: TextureRect
var _remake_tex: ImageTexture
var _remake_text: RichTextLabel
var _remake_buttons: VBoxContainer
var _remake_title: Label


## Pages of language `letter` ({} if missing).
static func pages(letter: String) -> Dictionary:
	if not _pages.has(letter):
		var p := DOCS_DIR + "pages_%s.json" % letter
		var d = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
		_pages[letter] = d if d is Dictionary else {}
	return _pages[letter]


func page() -> Dictionary:
	return pages(AgeState._letter())


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	screen = AgeScreen.new()
	screen.set_palette(AgeShellData.palette_texture("2OMPTEUR"))
	add_child(screen)
	_build_remake()


func is_open() -> bool:
	return visible


func open(p_classic: bool) -> void:
	classic = p_classic
	if not visible:
		_was_paused = get_tree().paused
	get_tree().paused = true
	visible = true
	section = "welcome"
	item = -1
	menu_open = false
	_t = 0.0
	screen.visible = classic
	_remake.visible = not classic
	Display.mouse(Input.MOUSE_MODE_HIDDEN if classic else Input.MOUSE_MODE_VISIBLE)
	_refresh_remake()
	redraw()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = _was_paused
	Display.mouse(Input.MOUSE_MODE_CAPTURED)
	closed.emit()


# ------------------------------------------------------------------ menus

## The pop-up's lines for the current section (main menu at the welcome screen).
func menu_items() -> Array:
	var p := page()
	match section:
		"formec": return p.get("formec_menu", [])
		"weapons": return p.get("weapons_menu", [])
		"maps": return p.get("cities_menu", [])
		"systems": return p.get("planets_menu", [])
	return p.get("menu", [])


## Picks line i of the current pop-up.
func choose(i: int) -> void:
	if section == "welcome" or section == "initiation":
		section = ["formec", "weapons", "maps", "systems", "initiation"][clampi(i, 0, 4)]
		item = -1
	elif section == "formec" and i == 4:
		section = "initiation"
		item = -1
	elif section == "formec" and i == 5:
		section = "weapons"
		item = -1
	else:
		item = i
	_anim_frame = 0
	_anim_t = 0.0
	menu_open = false
	if shell:
		shell.sound.engine("click")
	_refresh_remake()
	redraw()


## Back one level: a section's item -> the section -> the welcome screen -> closed.
func back() -> void:
	if menu_open:
		menu_open = false
	elif item >= 0:
		item = -1
	elif section != "welcome":
		section = "welcome"
	else:
		close()
		return
	_refresh_remake()
	redraw()


## Title and lines of the current page.
func text_lines() -> Array:
	var p := page()
	match section:
		"formec":
			if item >= 0 and item < FORMEC_KEYS.size():
				return p.get("formec", {}).get(FORMEC_KEYS[item], [])
		"weapons":
			if item >= 0 and item < WEAPON_KEYS.size():
				return p.get("weapons", {}).get(WEAPON_KEYS[item], [])
		"systems":
			if item >= 0:
				return p.get("planets", {}).get("PLANET%d" % item, [])
		"maps":
			if item >= 0:
				return [String(p.get("cities_menu", [])[item]) if item < p.get("cities_menu", []).size() else ""]
		"initiation":
			if help_hover >= 0:
				for e in p.get("dashboard_help", []):
					if int(e.get("help_rect", -1)) == help_hover:
						return [String(e.get("title", ""))] + Array(e.get("lines", []))
			return p.get("formec", {}).get("TABLEAU", [])
		"welcome":
			return p.get("welcome", [])
	return []


# ------------------------------------------------------------------ the scene (DEC + ANI)

func _scene_name() -> String:
	match section:
		"formec", "initiation": return "FORMEC"
		"weapons": return "ARMES"
		"maps": return "2CARTES"
		"systems": return "2SYSTEME"
	return ""


## [dec layer names, ani layer name] for the current page.
func _scene_layers() -> Array:
	match section:
		"formec":
			return [["FORMEC"], ["ANTIGRAV", "PROTECTION", "MAINTIENVIE", "BLOC MOTEUR"][item] if item >= 0 and item < 4 else ""]
		"weapons":
			if item >= 0 and item < WEAPON_SCENES.size():
				var w: Array = WEAPON_SCENES[item]
				return [[w[0]] if w[0] != "" else [], w[1]]
			return [["LASER", "FUSION", "SPHEROGEL", "LANCEGAZ"], ""]
		"maps":
			return [["CONTINENT1", "CONTINENT2", "CONTINENT3", "CONTINENT4"], "VILLE%d" % (item + 1) if item >= 0 else "VOLCAN1"]
		"systems":
			return [["SOLEIL", "PLANETE1", "PLANETE2", "PLANETE3", "PLANETE4", "PLANETE5", "PLANETE6"],
				("SOLEIL" if item == 0 else "PLANETE%d" % item) if item >= 0 else "NUAGE"]
	return [[], ""]


func _ani_layer(scene: Dictionary, name: String) -> Dictionary:
	for l in scene.get("ani", []):
		if String(l.name) == name:
			return l
	return {}


func _draw_scene() -> void:
	var name := _scene_name()
	if name == "":
		return
	var scene: Dictionary = AgeShellData.section("docs").get("scenes", {}).get(name, {})
	var sheets: Dictionary = scene.get("sheets", {})
	var sl := _scene_layers()
	var clip_rows := Rect2i(0, FRAME_ROW, 320, 90)
	for order in 10:
		for L in scene.get("dec", []):
			if not String(L.name) in sl[0]:
				continue
			for pl in L.planes:
				if int(pl[2]) == order:
					_piece(sheets, int(pl[0]), int(pl[1]), int(pl[3]), int(pl[4]), int(pl[5]) != 0, clip_rows)
	var ani := _ani_layer(scene, String(sl[1]))
	if not ani.is_empty() and not ani.frames.is_empty():
		var fr: Array = ani.frames[_anim_frame % ani.frames.size()]
		for pc in fr:
			_piece(sheets, int(pc[0]), int(pc[1]), int(pc[2]), int(pc[3]), int(ani.transparent) != 0, clip_rows)


func _piece(sheets: Dictionary, pict: int, rect: int, x: int, y: int, transparent: bool, clip: Rect2i) -> void:
	var sh := String(sheets.get(str(pict), ""))
	if sh == "":
		return
	var rects := AgeShellData.rects(sh)
	if rect < 0 or rect >= rects.size():
		return
	var r: Array = rects[rect]
	if int(r[0]) < 0:
		return
	# clipped to the frame's rows (the pictures stay inside it in the original)
	var t := maxi(int(r[2]), int(r[2]) + clip.position.y - y)
	var b := mini(int(r[3]), int(r[2]) + clip.end.y - 1 - y)
	if b < t:
		return
	screen.blit(AgeShellData.sheet(sh), [r[0], r[1], t, b], x, y + t - int(r[2]), transparent)


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	var scene: Dictionary = AgeShellData.section("docs").get("scenes", {}).get(_scene_name(), {})
	var ani := _ani_layer(scene, String(_scene_layers()[1])) if _scene_name() != "" else {}
	var fps := maxf(1.0, float(ani.get("fps", 10)))
	_anim_t += delta
	var changed := false
	while _anim_t >= 1.0 / fps:
		_anim_t -= 1.0 / fps
		_anim_frame += 1
		changed = true
	if section == "welcome" and fmod(_t, 1.5) < delta:
		changed = true
	if changed or classic:
		redraw()


# ------------------------------------------------------------------ drawing

## Composes the whole classic screen (also the source of the remake picture).
func redraw() -> void:
	screen.clear(0, true)
	var hud := AgeShellData.sheet("2OMPTEUR")
	if not hud.is_empty():
		screen.blit(hud, [0, 319, 0, 30], 0, 0, false)
		screen.blit(hud, [0, 319, 32, 111], 0, 120, false)
	var fr := AgeShellData.sheet("2CRANDOC")
	if not fr.is_empty():
		screen.blit(fr, [0, 319, 0, 89], 0, FRAME_ROW, false)
	_draw_scene()
	if classic:  # the remake look shows the text and the menu as modern widgets beside the picture
		_draw_text()
		if menu_open:
			_draw_menu()
	if classic:
		screen.pointer(pointer_at, int(_t * 10.0) % 12)
	screen.commit()
	if not classic:
		_update_remake_pic()


func _draw_text() -> void:
	var lines := text_lines()
	var clip := Rect2i(8, FRAME_ROW + 4, 304, 82)
	if section == "welcome":
		var shown := lines.filter(func(l): return String(l).strip_edges() != "" and String(l) != ".")
		if not shown.is_empty():
			var i := int(_t / 1.5) % shown.size()
			screen.text_centred(160, 40 + FRAME_ROW - 31 + 9, String(shown[i]), C_TEXT, -1, clip)
		return
	if section == "systems" or section == "initiation":
		for i in lines.size():
			screen.text_centred(160, 40 + i * 9, String(lines[i]), C_TEXT if i == 0 else C_BODY, -1, clip)
		return
	for i in lines.size():
		var y := FRAME_ROW + 20 if i == 0 else FRAME_ROW + 32 + (i - 1) * 9
		screen.text(24, y, String(lines[i]), C_TEXT if i == 0 else C_BODY, -1, Rect2i(8, FRAME_ROW + 4, 150, 82))


## The pop-up menu box (0C52:0004 / 0353): width = longest line * 6 + 2 rounded up to 8, + 8; height =
## lines * 8 + 4; at x 160, centred on row 110.
func menu_rect() -> Rect2i:
	var items := menu_items()
	var longest := 0
	for s in items:
		longest = maxi(longest, String(s).length())
	var w := ((longest * 6 + 2 + 7) / 8) * 8 + 8
	var h := items.size() * 8 + 4
	return Rect2i(160, 110 - h / 2, w, h)


func _draw_menu() -> void:
	var r := menu_rect()
	var l := r.position.x
	var t := r.position.y
	var rr := r.end.x - 1
	var b := r.end.y - 1
	screen.fill(l, rr, t, b, 4)
	screen.fill(l, rr, t, t, 7)
	screen.fill(l, l, t, b, 7)
	screen.fill(l, rr, b, b, 6)
	screen.fill(rr, rr, t, b, 6)
	var items := menu_items()
	for i in items.size():
		var y := t + 2 + i * 8
		if i == menu_hover:
			screen.fill(l + 2, rr - 2, y, y + 7, 6)
		screen.text(l + 3, y, String(items[i]), C_TEXT)


# ------------------------------------------------------------------ input (classic)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("toggle_mouse") or (event is InputEventKey and event.pressed and event.physical_keycode == KEY_F4):
		if event.is_action_pressed("toggle_mouse"):
			back()
		else:
			close()
		get_viewport().set_input_as_handled()
		return
	if not classic:
		return
	if event is InputEventMouseMotion:
		var p := screen.to_px(event.position)
		var lim := Rect2i(0, 0, 320, 200) if section == "initiation" else Rect2i(0, FRAME_ROW, 320, 89)
		pointer_at = p.clamp(lim.position, lim.end - Vector2i.ONE)
		_hover()
	elif event is InputEventMouseButton and event.pressed:
		pointer_at = screen.to_px(event.position).clamp(Vector2i.ZERO, Vector2i(319, 199))
		if event.button_index == MOUSE_BUTTON_RIGHT:
			back()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			click(pointer_at)
	elif event is InputEventKey and event.pressed:
		match event.physical_keycode:
			KEY_TAB, KEY_SPACE:
				menu_open = not menu_open
				menu_hover = 0
			KEY_UP:
				menu_hover = maxi(0, menu_hover - 1)
			KEY_DOWN:
				menu_hover = mini(menu_items().size() - 1, menu_hover + 1)
			KEY_ENTER, KEY_KP_ENTER:
				if menu_open and menu_hover >= 0:
					choose(menu_hover)
				else:
					menu_open = true
					menu_hover = 0
			_:
				return
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_DPAD_UP: menu_hover = maxi(0, menu_hover - 1)
			JOY_BUTTON_DPAD_DOWN: menu_hover = mini(menu_items().size() - 1, menu_hover + 1)
			JOY_BUTTON_A:
				if menu_open and menu_hover >= 0:
					choose(menu_hover)
				else:
					menu_open = true
					menu_hover = 0
			JOY_BUTTON_B: back()
			_: return
	else:
		return
	get_viewport().set_input_as_handled()
	redraw()


func _hover() -> void:
	if menu_open:
		var r := menu_rect()
		menu_hover = (pointer_at.y - r.position.y - 2) / 8 if r.has_point(pointer_at) else -1
		if menu_hover >= menu_items().size():
			menu_hover = -1
	if section == "initiation":
		help_hover = -1
		var hr: Array = AgeShellData.section("hud").get("help_rects_lrtb", [])
		for i in hr.size():
			var r: Array = hr[i]
			if i != 13 and pointer_at.x >= int(r[0]) and pointer_at.x <= int(r[1]) and pointer_at.y >= int(r[2]) and pointer_at.y <= int(r[3]):
				help_hover = i
				break


func click(p: Vector2i) -> void:
	var d: Dictionary = AgeShellData.section("docs")
	var mb: Array = d.get("menu_button_lrtb", [132, 153, 105, 117])
	var ex: Array = d.get("exit_button_lrtb", [156, 180, 105, 117])
	if menu_open:
		var r := menu_rect()
		if r.has_point(p):
			var i := (p.y - r.position.y - 2) / 8
			if i >= 0 and i < menu_items().size():
				choose(i)
				return
		menu_open = false
	elif _in(p, mb):
		menu_open = true
		menu_hover = -1
		if shell:
			shell.sound.engine("click")
	elif _in(p, ex):
		close()
		return
	redraw()


static func _in(p: Vector2i, r: Array) -> bool:
	return p.x >= int(r[0]) and p.x <= int(r[1]) and p.y >= int(r[2]) and p.y <= int(r[3])


# ------------------------------------------------------------------ remake look

func _build_remake() -> void:
	_remake = Control.new()
	_remake.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_remake)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.025, 0.02, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_remake.add_child(bg)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 40
	row.offset_right = -40
	row.offset_top = 40
	row.offset_bottom = -40
	row.add_theme_constant_override("separation", 28)
	_remake.add_child(row)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 420
	left.add_theme_constant_override("separation", 12)
	row.add_child(left)
	_remake_title = Label.new()
	_remake_title.add_theme_font_size_override("font_size", 30)
	_remake_title.add_theme_color_override("font_color", Color(1.0, 0.75, 0.4))
	left.add_child(_remake_title)
	_remake_text = RichTextLabel.new()
	_remake_text.bbcode_enabled = true
	_remake_text.fit_content = true
	_remake_text.custom_minimum_size = Vector2(420, 200)
	_remake_text.add_theme_font_size_override("normal_font_size", 20)
	left.add_child(_remake_text)
	_remake_buttons = VBoxContainer.new()
	_remake_buttons.add_theme_constant_override("separation", 6)
	left.add_child(_remake_buttons)
	_remake_pic = TextureRect.new()
	_remake_pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_remake_pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_remake_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_remake_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_remake_pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new()
	m.shader = load("res://games/age/rooms/room_remake.gdshader")
	m.set_shader_parameter("palette", AgeShellData.palette_texture("2OMPTEUR"))
	m.set_shader_parameter("vignette", 0.1)
	_remake_pic.material = m
	row.add_child(_remake_pic)
	var blank := PackedByteArray()
	blank.resize(320 * 90)
	_remake_tex = ImageTexture.create_from_image(Image.create_from_data(320, 90, false, Image.FORMAT_R8, blank))
	_remake_pic.texture = _remake_tex
	m.set_shader_parameter("src", _remake_tex)
	var mask := PackedByteArray()
	mask.resize(320 * 90)
	m.set_shader_parameter("mask", ImageTexture.create_from_image(Image.create_from_data(320, 90, false, Image.FORMAT_R8, mask)))


## The frame region of the composed screen (rows 31..120) as the remake picture's source.
func _update_remake_pic() -> void:
	var px := screen.pixels.slice(FRAME_ROW * 320, (FRAME_ROW + 90) * 320)
	_remake_tex.update(Image.create_from_data(320, 90, false, Image.FORMAT_R8, px))


func _refresh_remake() -> void:
	if _remake_buttons == null:
		return
	for c in _remake_buttons.get_children():
		c.queue_free()
	var lines := text_lines()
	var p := page()
	var titles := {"welcome": "", "formec": String(p.get("menu", ["Formec"])[0]), "weapons": String(p.get("menu", ["", "Weapons"])[1]),
		"maps": String(p.get("menu", ["", "", "Maps"])[2]), "systems": String(p.get("menu", ["", "", "", "Systems"])[3]),
		"initiation": String(p.get("menu", ["", "", "", "", "Initiation"])[4])}
	_remake_title.text = String(titles.get(section, "")).to_upper() if section != "welcome" else "DOCUMENTATION"
	var body := ""
	for i in lines.size():
		var l := String(lines[i]).replace("#", "°")
		if l == ".":
			continue
		body += ("[b]%s[/b]\n" % l) if i == 0 and section != "welcome" else l + "\n"
	_remake_text.text = body
	var items := menu_items()
	var first: Button = null
	for i in items.size():
		var b := Button.new()
		if first == null:
			first = b
		b.text = String(items[i])
		b.custom_minimum_size = Vector2(380, 36)
		b.pressed.connect(choose.bind(i))
		_remake_buttons.add_child(b)
	var back_btn := Button.new()
	back_btn.text = I18n.ui("menu_back")
	back_btn.custom_minimum_size = Vector2(380, 36)
	back_btn.pressed.connect(back)
	_remake_buttons.add_child(back_btn)
	if first == null:
		first = back_btn
	if visible and not classic:
		first.grab_focus.call_deferred()
