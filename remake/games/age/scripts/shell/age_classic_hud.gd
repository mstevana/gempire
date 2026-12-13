class_name AgeClassicHud
extends AgeScreen
## AGE's original cockpit / HUD (F2 "classic", the original look): EMPIRE.EXE's 320x200 screen with the
## 1OMPTEUR strips of 2OMPTEUR (the top strip, sheet rows 0..30, at row 0; the panel, sheet rows 32..111, at
## row 120) around the 320x90 3D view (rows 31..119, a see-through window here), drawn in the level's LIVE
## palette: the HUD art is painted mostly in entries 0x70..0x7F, the day / night ramp (1DEE:0BDD), so the
## dashboard turns from warm by day to violet at night as in the original. Readouts, in the original's places
## (gameplay_ge_age.md §3.1, §7.3, §7.4, §7.5; HELP.RXY): compass "%2s %03d %2s", thermometer (red / blue
## split with a cursor), oxygen (colour 3), survival (green), combat dose (colour 1) bars, their counters
## blinking below the thresholds, the message strip (EMPIRE8.LET 6x8, centred), the message counters lit while
## lines wait, the heading-up radar dots, the screen-protection double gauge (blue screen / red weapon power),
## the selector screen and the preselected objects with their 3D object views (AgeItemView), the info line; the
## original pointer in pointer mode.
## No remake overlay is drawn (user decision: F2 = the original look).

## The shared HUD state (AgeShell reads it from the host every frame).
var hud_state := AgeHudState.new()
## Pointer mode (the cursor freed on the dashboard, as GE's cockpit): screen pixel, -1 = hidden.
var pointer_at := Vector2i(-1, -1)
var pointer_frame := 0
var pointer_down := false
## Pointer mode: the hovered dashboard region's label (AgeShell), shown in the info line (remake addition).
var hover_label := ""
var _base_px := PackedByteArray()
var _base_mask := PackedByteArray()
var _sig := []
var _t := 0.0
var _redraw_left := 0.0
var _layout_d := {}
## Colour indices (2OMPTEUR / JOUR CLT entries shared by every level palette: 0x10..0xCF and 0..3, 15).
const C_RED := 1
const C_GREEN := 2
const C_BLUE := 3
const C_WHITE := 15
## The font's colour: EMPIRE8.LET is loaded once as font 0 with foreground colour 1 (10C3:05FF..0611 ->
## 281C:0002(0, name, 1, 0, 0)) and every text (message strip, compass, info, 2D message box) is drawn with it
## (281C:015D): red in every palette (DOSBox 2026-10-04).
const C_FONT := 1
const C_DARK := 0x7F
## The radar buffer's filled box: columns 1..RADAR_W, rows 0..RADAR_H (1DEE:00F0..0113: 1..52 x 0..50).
const RADAR_W := 52
const RADAR_H := 50
## The info line (1DEE:0B2F..0BD1): the cleared box and the name's centre x.
const INFO_L := 224
const INFO_R := 314
const INFO_T := 188
const INFO_B := 195
const INFO_CX := 269
const BLINK_S := 0.5
## The stat counters' alarm blink: 0A2D:0515..05A7 flips each counter's flag (1 - |flag|) on every call of the
## per-tick HUD routine (14D0:0285), so they blink on / off every 70 ms tick (fidelity pass 2026-10-08; was
## BLINK_S). The message counters keep BLINK_S (not re-read).
const STAT_BLINK_S := 0.07
## The selector screen's fill rect and the three 3D views (1DEE:0AA4 -> 1DEE:083A): the fill rect, the view's clip
## rect (DS:094C / 0954 / 095C) and the distance factor (the model at z = R x factor / 2).
const SEL_FILL := [232, 302, 135, 181]
const ITEM_VIEWS := [[234, 302, 135, 181], [125, 139, 131, 146], [169, 183, 131, 146]]
const ITEM_SCALES := [16, 32, 32]

## The selector / preselected views (index 0 selector, 1 and 2 the preselected objects).
var item_views: Array[AgeItemView] = []
## The inventory screen (F5, 1A7E:0293) while open (AgeInventory sets it): {"cells": 23 item indexes (20 grid
## cells, then selector, preselected 1, 2), "focus": cell or -1, "held": cell or -1}; {} = closed.
var inventory := {}
## The grid's 20 rotating 3D views (made on first use).
var inventory_views: Array[AgeItemView] = []
## The grid (1A7E:0633..0715, screen pixels l, r, t, b): two rows of ten 27 x 36 cells, x = 10 + 30 i, rows 7..42
## and 47..82, in a frame 5..314 x 3..86 bevelled with colours 7, 6, 5, 4 (1A7E:05A3..0630); cells filled with
## colour 4 (1A7E:0F58..0FAC), then the item's model drawn in it (2B22:0091, pitch [0xD30] = 0).
const INV_FRAME := [[5, 314, 3, 86, 7], [6, 313, 4, 85, 6], [7, 312, 5, 84, 5], [8, 311, 6, 83, 4]]
const INV_CELL_FILL := 4
## Distance factor of a grid view (remake estimate: the cells are 27 px wide, the selector's 69 px at 16).
const INV_SCALE := 28


static func inventory_cell(i: int) -> Array:
	if i < 20:
		var x := 10 + 30 * (i % 10)
		var t := 7 if i < 10 else 47
		return [x, x + 26, t, t + 35]
	return [SEL_FILL, ITEM_VIEWS[1], ITEM_VIEWS[2]][i - 20]


## Only what 0A2D:077E draws (the M2_09 interlude's dashboard, 0357:036F): the compass and the meters (stat
## bars, screen / power gauges) over the 1OMPTEUR strips; no radar, selector, info line, counters, message or
## pointer (DOSBox 2026-10-04: the radar grid and the screens stay as the 2OMPTEUR picture has them).
var dash_only := false


func _ready() -> void:
	super._ready()
	draw.connect(_draw_bars)
	resized.connect(queue_redraw)
	_layout_d = AgeShellData.section("hud")
	_build_base()
	for k in 3:
		var iv := AgeItemView.new()
		iv.name = "ItemView%d" % k
		iv.setup_classic(ITEM_VIEWS[k], ITEM_SCALES[k])
		add_child(iv)
		move_child(iv, 0)   # under the HUD's pixels: shown through a window, the pointer stays on top
		item_views.append(iv)


## The fixed picture: both strips and the transparent 3D window.
func _build_base() -> void:
	clear(0, true)
	var src := AgeShellData.sheet("2OMPTEUR")
	var strips: Array = _layout_d.get("strip_rects_lrtb", [[0, 319, 0, 30], [0, 319, 32, 111]])
	var at: Array = _layout_d.get("strip_at", [0, 120])
	if not src.is_empty():
		for k in 2:
			var r: Array = strips[k]
			blit(src, r, int(r[0]), int(at[k]), false)
	var v: Array = _layout_d.get("view_lrtb", [0, 319, 31, 119])
	window(int(v[0]), int(v[1]), int(v[2]), int(v[3]))
	_base_px = pixels.duplicate()
	_base_mask = mask.duplicate()


## Black outside the 320x200 screen (the original's monitor border), over the 3D view rendering behind.
func _draw_bars() -> void:
	var a := get_viewport_rect().size
	var f := frame_rect
	if f.size.x <= 0:
		return
	draw_rect(Rect2(0, 0, f.position.x, a.y), Color.BLACK)
	draw_rect(Rect2(f.end.x, 0, a.x - f.end.x, a.y), Color.BLACK)
	draw_rect(Rect2(0, 0, a.x, f.position.y), Color.BLACK)
	draw_rect(Rect2(0, f.end.y, a.x, a.y - f.end.y), Color.BLACK)


func layout() -> void:
	super.layout()
	for k in item_views.size():
		var r := rect_of(ITEM_VIEWS[k])
		item_views[k].position = r.position
		item_views[k].size = r.size
	for k in inventory_views.size():
		var r := rect_of(inventory_cell(k))
		inventory_views[k].position = r.position
		inventory_views[k].size = r.size
	queue_redraw()


## The level's classic flat palette material (AgeShell, from the host's AgePalette): the 3D views draw with it.
func set_item_material(m: ShaderMaterial) -> void:
	for iv in item_views + inventory_views:
		iv.set_flat_material(m)


## The 3D view's rect in window coordinates (the camera's off-axis frustum is centred on it).
func view_rect() -> Rect2:
	var v: Array = _layout_d.get("view_lrtb", [0, 319, 31, 119])
	return rect_of(v)


## HELP.RXY rects (34) in window coordinates: the dashboard's hover / click regions.
func hotspots() -> Array:
	var out := []
	for r in _layout_d.get("help_rects_lrtb", []):
		out.append(rect_of(r))
	return out


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	var blink := fmod(_t, BLINK_S * 2.0) < BLINK_S
	var s := hud_state
	var alarm: bool = s.heat < AgeHudState.HEAT_LOW or s.heat > AgeHudState.HEAT_HIGH or s.oxygen < AgeHudState.OXYGEN_LOW 		or s.combat < AgeHudState.COMBAT_LOW or s.survival < AgeHudState.SURVIVAL_LOW
	var stat_blink := fmod(_t, STAT_BLINK_S * 2.0) < STAT_BLINK_S or not alarm   # redraws only while one holds
	var sig := [s.heat, s.oxygen, s.survival, s.combat, s.screen, s.selector, s.pre1, s.pre2, s.active, hover_label,
		s.message, s.messages_waiting, int(s.heading), blink, stat_blink, pointer_at, pointer_frame, pointer_down, s.radar,
		s.radar_on, inventory]
	_redraw_left -= delta
	if sig == _sig and _redraw_left > 0.0:
		return
	_sig = sig
	_redraw_left = 0.25
	redraw(blink, stat_blink)


## Draws the whole HUD for the current state (tests call it directly). `stat_blink` (default = blink): the
## phase of the stat counters' alarm blink.
func redraw(blink := true, stat_blink = null) -> void:
	var sb: bool = blink if stat_blink == null else bool(stat_blink)
	if _base_px.is_empty():
		_layout_d = AgeShellData.section("hud")
		_build_base()
	pixels = _base_px.duplicate()
	mask = _base_mask.duplicate()
	var s := hud_state
	var bars: Dictionary = _layout_d.get("bars", {})
	# compass window (2..62 x 1..13): the original clears 6..60 x 4..11 and prints at (5, 4), left-aligned
	# (0A2D:09B9..09EC)
	text(5, 4, AgeHudState.compass_text_original(s.heading), C_FONT)
	# thermometer: red share = heat (0..20 over 40 px), blue the rest, a white cursor at the split
	var h: Array = bars.get("heat", [84, 123, 3, 7])
	var split := int(h[0]) + s.heat * (int(h[1]) - int(h[0]) + 1) / AgeHudState.HEAT_MAX
	fill(int(h[0]), split - 1, int(h[2]), int(h[3]), C_RED)
	fill(split, int(h[1]), int(h[2]), int(h[3]), C_BLUE)
	fill(clampi(split, int(h[0]), int(h[1])), clampi(split, int(h[0]), int(h[1])), int(h[2]) - 1, int(h[3]) + 1, C_WHITE)
	_bar(bars.get("oxygen", [168, 207, 4, 5]), s.oxygen, AgeHudState.OXYGEN_MAX, C_BLUE)
	_bar(bars.get("survival", [96, 311, 12, 14]), s.survival, AgeHudState.SURVIVAL_MAX, C_GREEN)
	_bar(bars.get("combat", [232, 311, 4, 5]), s.combat, AgeHudState.COMBAT_MAX, C_RED)
	# screen protection (blue, 0..19 from the bottom) and weapon power (red, 19 - screen)
	var sc: Array = bars.get("screen", [196, 203, 171, 190])
	fill(int(sc[0]), int(sc[1]), int(sc[3]) - s.screen, int(sc[3]), C_BLUE)
	var pw: Array = bars.get("power", [208, 213, 172, 190])
	fill(int(pw[0]), int(pw[1]), int(pw[3]) - s.power() + 1, int(pw[3]), C_RED)
	if dash_only:
		for iv in item_views:
			iv.visible = false
		commit()
		return
	# counters (HELP.RXY 1, 3, 4, 6, 8): their lamp / icon blinks off while the alarm holds
	var hr: Array = _layout_d.get("help_rects_lrtb", [])
	if hr.size() > 10 and not sb:
		if s.heat < AgeHudState.HEAT_LOW:
			_blank(hr[1])
		if s.heat > AgeHudState.HEAT_HIGH:
			_blank(hr[3])
		if s.oxygen < AgeHudState.OXYGEN_LOW:
			_blank(hr[4])
		if s.combat < AgeHudState.COMBAT_LOW:
			_blank(hr[6])
		if s.survival < AgeHudState.SURVIVAL_LOW:
			_blank(hr[8])
	# message counters (HELP.RXY 10 / 11): lit while further lines wait
	if hr.size() > 11 and (s.messages_waiting <= 0 or not blink):
		_blank(hr[10])
		_blank(hr[11])
	# the message strip
	var mw: Array = _layout_d.get("message_lrtb", [16, 303, 21, 29])
	if s.message != "":
		var clip := Rect2i(int(mw[0]), int(mw[2]), int(mw[1]) - int(mw[0]) + 1, int(mw[3]) - int(mw[2]) + 1)
		text_centred((int(mw[0]) + int(mw[1]) + 1) / 2, int(mw[2]), s.message, C_FONT, -1, clip)
	_draw_radar()
	# selector screen, preselected objects, info line (1DEE:0AA4)
	var name := AgeHudState.item_name(s.selector)
	_draw_item_views()
	_draw_info(name)
	_draw_inventory()
	if pointer_at.x >= 0:
		pointer(pointer_at, 8 if pointer_down else pointer_frame)
	commit()


## The selector screen and the preselected objects (1DEE:0AA4 -> 1DEE:083A, three calls): each rect is filled
## (the selector's 232..302 x 135..181 with colour 1 while its item is switched on, [0x813] != 0: a tool on or a
## weapon armed, DOSBox 2026-10-04 the Laser E after F1; else 0; the preselected 125..139 / 169..183 x
## 131..146 with 0), then, when the slot holds an item, its model is drawn in the view (AgeItemView: the original
## model, unrotated, in the live palette). Empty slot ([0x80D..0x811] = -1): the fill only. The views show through
## a window in the HUD's pixels (their own fill under the model), so the pointer drawn later stays on top.
func _draw_item_views() -> void:
	var s := hud_state
	var items := [s.selector, s.pre1, s.pre2]
	if not inventory.is_empty():
		items = inventory.cells.slice(20, 23)
	for k in 3:
		var v: Array = ITEM_VIEWS[k]
		var fl: Array = SEL_FILL if k == 0 else v
		var c := (C_FONT if s.active != 0 else 0) if k == 0 else 0
		fill(int(fl[0]), int(fl[1]), int(fl[2]), int(fl[3]), c)
		if k >= item_views.size():
			continue
		var iv := item_views[k]
		iv.fill_index = c
		var shown := iv.show_model(AgeHudState.item_model(int(items[k])))
		iv.visible = shown
		if shown:
			window(int(v[0]), int(v[1]), int(v[2]), int(v[3]))


## The inventory screen over the top of the screen (1A7E:0577..10E4): the bevelled frame, the 20 cells (colour 4)
## with their turning models. Remake additions for the keyboard / pad: the focused cell framed in colour 15, the
## picked-up item's cell filled with colour 1 until it is put down (the original drags it under the mouse).
func _draw_inventory() -> void:
	if inventory.is_empty():
		for iv in inventory_views:
			iv.visible = false
		return
	while inventory_views.size() < 20:
		var iv := AgeItemView.new()
		iv.name = "InventoryView%d" % inventory_views.size()
		iv.spin = true
		iv.setup_classic(inventory_cell(inventory_views.size()), INV_SCALE)
		if item_views.size() > 0 and item_views[0]._flat_src:
			iv.set_flat_material(item_views[0]._flat_src)
		add_child(iv)
		move_child(iv, 0)
		inventory_views.append(iv)
		layout()
	for k in INV_FRAME.size():   # nested fills: the outer three only show as one-pixel rings
		var f: Array = INV_FRAME[k]
		if k == INV_FRAME.size() - 1:
			fill(int(f[0]), int(f[1]), int(f[2]), int(f[3]), int(f[4]))
		else:
			_ring(int(f[0]), int(f[1]), int(f[2]), int(f[3]), int(f[4]))
	var cells: Array = inventory.cells
	for k in 23:
		var c: Array = inventory_cell(k)
		if k < 20:
			var held: bool = int(inventory.get("held", -1)) == k
			fill(int(c[0]), int(c[1]), int(c[2]), int(c[3]), C_FONT if held else INV_CELL_FILL)
			var iv := inventory_views[k]
			iv.fill_index = C_FONT if held else INV_CELL_FILL
			var shown := iv.show_model(AgeHudState.item_model(int(cells[k])))
			iv.visible = shown
			if shown:
				window(int(c[0]), int(c[1]), int(c[2]), int(c[3]))
		elif int(inventory.get("held", -1)) == k:
			fill(int(c[0]), int(c[1]), int(c[2]), int(c[3]), C_FONT)
			item_views[k - 20].fill_index = C_FONT
			if item_views[k - 20].visible:
				window(int(c[0]), int(c[1]), int(c[2]), int(c[3]))
		if int(inventory.get("focus", -1)) == k:
			_ring(int(c[0]) - 1, int(c[1]) + 1, int(c[2]) - 1, int(c[3]) + 1, C_WHITE)


func _ring(l: int, r: int, t: int, b: int, c: int) -> void:
	fill(l, r, t, t, c)
	fill(l, r, b, b, c)
	fill(l, l, t, b, c)
	fill(r, r, t, b, c)


## The info line under the selector screen (1DEE:0B2F..0BD1): 224..314 x 188..195 cleared to colour 0, then the
## SELECTOR item's name (ALL.DAT message [item +2]) in EMPIRE8.LET, the font's colour 1 (red), at
## x = 269 - 3 x length (centred on 269, 6-px glyphs), y = 188; nothing while the selector is empty. The aimed /
## clicked object's name is not shown here: 0FA4:0CC0 puts that in the top message strip. In pointer mode the
## remake shows the hovered dashboard region's label here instead (`hover_label`, a remake addition).
func _draw_info(selector_name: String) -> void:
	fill(INFO_L, INFO_R, INFO_T, INFO_B, 0)
	var t := hover_label if hover_label != "" else selector_name
	if t == "":
		return
	var clip := Rect2i(INFO_L, INFO_T, INFO_R - INFO_L + 1, INFO_B - INFO_T + 1)
	text(INFO_CX - 3 * t.length(), INFO_T, t, C_FONT, -1, clip)


func _bar(r: Array, v: int, full: int, c: int) -> void:
	var w := int(r[1]) - int(r[0]) + 1
	var n := clampi(v * w / maxi(full, 1), 0, w)
	if n > 0:
		fill(int(r[0]), int(r[0]) + n - 1, int(r[2]), int(r[3]), c)


## Hides a counter's lamp / icon: every pixel not painted in the dashboard ramp (0x70..0x7F) goes dark.
func _blank(r: Array) -> void:
	for y in range(int(r[2]), int(r[3]) + 1):
		for x in range(int(r[0]), int(r[1]) + 1):
			var c := pixels[y * SW + x]
			if c < 0x70 or c > 0x7F:
				pixels[y * SW + x] = C_DARK


## Radar (1DEE:0000, reveng age/docs/gameplay_ge_age.md §7.5): the 54 x 51 buffer at (16, 137); switched on,
## its columns 1..52 (screen 17..68 x 137..187) are filled with ALL.DAT radar word 0 (colour 0, black: the
## 2OMPTEUR grid under it never shows), each dot is one pixel at (27 + (x >> 6), 25 - (z >> 6)) kept only for
## 1..51 x 0..50, in its class colour, and the player is a colour-1 (red) pixel at the centre (27, 25), drawn
## last; switched off, the same box is just black (1DEE:002A..0065). Dots: AgeShell.radar_dots (heading-up,
## original units; in missile mode AgeMissile.radar_dots, scaled to the same box).
func _draw_radar() -> void:
	var at: Array = _layout_d.get("radar_at", [16, 137])
	var c: Array = _layout_d.get("radar_centre", [27, 25])
	var o := Vector2i(int(at[0]), int(at[1]))
	fill(o.x + 1, o.x + RADAR_W, o.y, o.y + RADAR_H, int(hud_state.radar_fill))
	if not hud_state.radar_on:
		return
	for d in hud_state.radar:
		# already heading-up: x to the player's right, z ahead (original units); floor = the original's sar
		var px := int(c[0]) + floori(float(d.get("x", 0)) / AgeShell.RADAR_UNITS_PER_PX)
		var py := int(c[1]) - floori(float(d.get("z", 0)) / AgeShell.RADAR_UNITS_PER_PX)
		if px > 0 and py >= 0 and px <= RADAR_W - 1 and py <= RADAR_H:
			fill(o.x + px, o.x + px, o.y + py, o.y + py, int(d.get("colour", C_BLUE)))
	fill(o.x + int(c[0]), o.x + int(c[0]), o.y + int(c[1]), o.y + int(c[1]), C_RED)
