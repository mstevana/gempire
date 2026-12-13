class_name AgeInventory
extends CanvasLayer
## AGE's inventory screen (F5 / the dashboard's INVENT. button, EMPIRE.EXE 1A7E:0293, called from 07B9:156C;
## reveng age/docs/gameplay_ge_age.md §7.2): 20 grid cells of turning 3D object views plus the three dashboard
## slots (selector 232..302 x 135..181, preselected 125..139 / 169..183 x 131..146); the player drags items between
## them. Opened by the `inventory` action (I / pad Y; the remake's F5 is quick save, GE's convention) or the
## INVENT. button (HELP.RXY 21) in pointer mode; closed by the same, Esc / pad B, the right button, or a click on
## the INVENT. button (the original: F5 or that button, 1A7E:11D3..1201).
##
## As the original (1A7E:113A..1538): the world stops while it is open (its loop only calls the environment tick
## 14D0:0109, every 21st pass: heat / oxygen / screen; the remake runs it on the normal 70 ms tick); on closing
## (1A7E:20B2..21CD) the grid order is kept (the item's +6 byte, AgeSelector.grid), the slots take what was put
## in them, and the selector item is switched off (A(item, 0x55)) whenever it was on, changed or not.
## Not ported: the drop of a dragged item on the F10 throw button (1A7E:11E2..1201 region 204..217 x 147..159).
##
## Looks: classic (F2) draws through AgeClassicHud.inventory (the original's frame, cells and pointer); the remade
## and modern looks get a remake panel (rotating remade art, names, the three slots labelled).
## Mouse: press on an item and release on another cell (drag), or click it then click the target; dropping on an
## occupied cell swaps the two. Keyboard / pad (remake addition): arrows / D-pad move the focus, Enter / Space /
## pad A pick up and put down.

signal closed

const CELLS := 23            # 20 grid cells, then the selector and the two preselected objects
const SLOT0 := AgeSelector.GRID_CELLS
const TICK := 0.07
const INVENT_REGION := 21    # HELP.RXY region of the INVENT. button (147..163 x 163..177)

var shell: Node
var selector: AgeSelector
var cells: Array = []
var focus := 0
var held := -1
var env_ticks := 0
var _drag_from := -1
var _pointer_before := false
var _tick_t := 0.0
var _ui: Control
var _views: Array[AgeItemView] = []
var _font: Font


## Opens the screen on shell `p_shell` (AgeShell.open_inventory). Returns the node.
static func open_on(p_shell: Node, p_selector: AgeSelector) -> AgeInventory:
	var inv := AgeInventory.new()
	inv.shell = p_shell
	inv.selector = p_selector
	p_shell.add_child(inv)
	return inv


func _ready() -> void:
	name = "Inventory"
	layer = 3   # over the HUDs (2), under the menus
	process_mode = Node.PROCESS_MODE_ALWAYS
	cells = selector.sync_grid().duplicate()
	cells.append_array([selector.selector, selector.pre1, selector.pre2])
	focus = maxi(0, cells.find(selector.selector)) if selector.selector >= 0 else 0
	_pointer_before = bool(shell.get("pointer"))
	get_tree().paused = true
	Display.mouse(Input.MOUSE_MODE_HIDDEN if _classic() else Input.MOUSE_MODE_VISIBLE)
	_font = ThemeDB.fallback_font
	_ui = Control.new()
	_ui.name = "Panel"
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.draw.connect(_draw_ui)
	add_child(_ui)
	for k in CELLS:
		var iv := AgeItemView.new()
		iv.name = "Cell%d" % k
		_ui.add_child(iv)
		_views.append(iv)
	_publish()


func _classic() -> bool:
	return shell != null and String(shell.get("mode")) == "classic" and shell.get("classic_hud") != null


func close() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var res := selector.apply_inventory(cells)
	var hud = shell.get("classic_hud") if shell else null
	if hud:
		hud.inventory = {}
	get_tree().paused = false
	if shell.has_method("set_pointer"):
		shell.set_pointer(_pointer_before)   # the original restores its pointer mode [0x809] (1A7E:22C2)
	var host = shell.get("host") if shell else null
	var g = host.get("gameplay") if host else null
	if g and res.size() == 2 and int(res[0]) >= 0:
		g.combat.item_switch_event(int(res[1]), int(res[0]))
	closed.emit()
	queue_free()


# ------------------------------------------------------------------ logic

## Picks up the item of cell c, or puts the held one there (a swap when c holds one). Returns true on a change.
func press_cell(c: int) -> bool:
	if c < 0 or c >= CELLS:
		return false
	focus = c
	if held < 0:
		if int(cells[c]) >= 0:
			held = c
			_publish()
			return true
		return false
	var ok := put_down(c)
	return ok


func put_down(c: int) -> bool:
	if held < 0:
		return false
	var from := held
	held = -1
	if c != from:
		var t = cells[c]
		cells[c] = cells[from]
		cells[from] = t
	_publish()
	return c != from


func move_focus(d: Vector2i) -> void:
	if focus >= SLOT0:
		if d.y < 0:
			focus = 10 + [8, 3, 6][focus - SLOT0]
		elif d.x != 0:
			focus = SLOT0 + posmod(focus - SLOT0 + d.x, 3)
	else:
		var row := focus / 10
		var col := focus % 10
		if d.x != 0:
			col = posmod(col + d.x, 10)
		if d.y > 0 and row == 1:
			focus = SLOT0 + (0 if col >= 7 else (1 if col < 5 else 2))
			_publish()
			return
		if d.y != 0:
			row = clampi(row + d.y, 0, 1)
		focus = row * 10 + col
	_publish()


## Cell under window point p (-1 none).
func cell_at(p: Vector2) -> int:
	for k in CELLS:
		if cell_rect(k).has_point(p):
			return k
	return -1


func cell_rect(k: int) -> Rect2:
	if _classic():
		return shell.classic_hud.rect_of(AgeClassicHud.inventory_cell(k))
	var vp := get_viewport().get_visible_rect().size
	var u := minf(vp.x / 1280.0, vp.y / 720.0)
	var w := 96.0 * u
	var h := 112.0 * u
	var gap := 10.0 * u
	var x0 := (vp.x - (10.0 * w + 9.0 * gap)) / 2.0
	var y0 := 90.0 * u
	if k < SLOT0:
		return Rect2(x0 + (k % 10) * (w + gap), y0 + (k / 10) * (h + gap + 22.0 * u), w, h)
	var sw := 150.0 * u
	var sx := (vp.x - (3.0 * sw + 2.0 * 40.0 * u)) / 2.0
	return Rect2(sx + (k - SLOT0) * (sw + 40.0 * u), y0 + 2.0 * (h + gap + 22.0 * u) + 40.0 * u, sw, h * 1.15)


func _publish() -> void:
	var hud = shell.get("classic_hud") if shell else null
	if hud:
		hud.inventory = {"cells": cells.duplicate(), "focus": focus, "held": held} if _classic() else {}
	if _ui:
		_ui.queue_redraw()


# ------------------------------------------------------------------ input

func _input(event: InputEvent) -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var used := true
	if event is InputEventMouseMotion:
		var c := cell_at(event.position)
		if c >= 0 and c != focus:
			focus = c
			_publish()
		used = false
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			close()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var c := cell_at(event.position)
			if event.pressed:
				if _classic() and _on_invent_button(event.position):
					close()
				elif c >= 0:
					var had := held
					press_cell(c)
					_drag_from = c if had < 0 and held == c else -1
			else:
				if held >= 0 and _drag_from >= 0 and c >= 0 and c != _drag_from:
					put_down(c)   # a drag
				_drag_from = -1
		else:
			used = false
	elif event.is_action_pressed("inventory") or event.is_action_pressed("toggle_mouse"):
		close()
	elif event.is_action_pressed("ui_cancel"):
		if held >= 0:
			held = -1
			_publish()
		else:
			close()
	elif event.is_action_pressed("ui_left", true):
		move_focus(Vector2i(-1, 0))
	elif event.is_action_pressed("ui_right", true):
		move_focus(Vector2i(1, 0))
	elif event.is_action_pressed("ui_up", true):
		move_focus(Vector2i(0, -1))
	elif event.is_action_pressed("ui_down", true):
		move_focus(Vector2i(0, 1))
	elif event.is_action_pressed("ui_accept"):
		press_cell(focus)
	else:
		used = event is InputEventKey or event is InputEventJoypadButton   # the screen takes every key
	if used:
		get_viewport().set_input_as_handled()


func _on_invent_button(p: Vector2) -> bool:
	var rs: Array = shell.hotspots() if shell.has_method("hotspots") else []
	return rs.size() > INVENT_REGION and (rs[INVENT_REGION] as Rect2).has_point(p)


# ------------------------------------------------------------------ world while open

func _process(delta: float) -> void:
	var host = shell.get("host") if shell else null
	var g = host.get("gameplay") if host else null
	if g == null or bool(g.combat.dead) or bool(shell.get("dead")):
		close()
		return
	_tick_t += delta
	while _tick_t >= TICK:
		_tick_t -= TICK
		env_tick(g)
	if _classic():
		var hud: AgeClassicHud = shell.classic_hud
		hud.pointer_at = hud.to_px(get_viewport().get_mouse_position()).clamp(Vector2i(0, 0), Vector2i(319, 199))
		hud.pointer_frame = int(Time.get_ticks_msec() / 100) % 12
		if hud.inventory.is_empty():
			_publish()   # switched to the classic look while open
	elif shell.get("classic_hud") and not shell.classic_hud.inventory.is_empty():
		shell.classic_hud.inventory = {}
	_ui.visible = not _classic()


## The only world step while the screen is open (1A7E:11A5: 14D0:0109, heat / oxygen / screen).
func env_tick(g: Object) -> void:
	if g.combat.missile_mode:
		return
	var p: Array = g.state.level_data.get("params", [])
	g.stats.env_tick(int(p[8]) if p.size() > 8 else 350, int(p[11]) if p.size() > 11 else 80, false)
	env_ticks += 1


# ------------------------------------------------------------------ remake panel

func _draw_ui() -> void:
	if _classic():
		for iv in _views:
			iv.visible = false
		return
	var vp := get_viewport().get_visible_rect().size
	var u := minf(vp.x / 1280.0, vp.y / 720.0)
	var ps: float = Display.pixel_scale() if Display.has_method("pixel_scale") else 1.0
	_ui.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.02, 0.03, 0.82))
	var accent := Color(1.0, 0.75, 0.4)
	var fs := int(maxf(12.0, 15.0 * u))
	_ui.draw_string(_font, Vector2(0, 52.0 * u), AgeText.t("inv_title"), HORIZONTAL_ALIGNMENT_CENTER, vp.x, int(30 * u), accent)
	for k in CELLS:
		var r := cell_rect(k)
		var it := int(cells[k])
		var col := Color(0.09, 0.08, 0.07, 0.95) if k < SLOT0 else Color(0.12, 0.09, 0.06, 0.95)
		if k == held:
			col = Color(0.45, 0.12, 0.08, 0.95)
		_ui.draw_rect(r, col)
		_ui.draw_rect(r, Color(accent, 0.9 if k == focus else 0.3), false, (3.0 if k == focus else 1.0) * maxf(u, 0.5))
		var iv := _views[k]
		iv.position = r.position + Vector2(4, 4) * u
		iv.size = r.size - Vector2(8, 8) * u
		var px := Vector2i((iv.size * ps).round())
		if iv.classic or iv.sub.size != Vector2i(maxi(px.x, 8), maxi(px.y, 8)):
			iv.setup_remade(px)
		iv.visible = iv.show_model(AgeHudState.item_model(it)) if it >= 0 else false
		var name := AgeHudState.item_name(it) if it >= 0 else ""
		if k < SLOT0:
			if name != "":
				_ui.draw_string(_font, Vector2(r.position.x - 4.0 * u, r.end.y + 16.0 * u), name, HORIZONTAL_ALIGNMENT_CENTER, r.size.x + 8.0 * u, int(fs * 0.8), Color(0.9, 0.88, 0.82))
		else:
			var cap := AgeText.t(["inv_selector", "inv_pre1", "inv_pre2"][k - SLOT0])
			_ui.draw_string(_font, Vector2(r.position.x, r.position.y - 8.0 * u), cap, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, accent)
			if name != "":
				_ui.draw_string(_font, Vector2(r.position.x, r.end.y + 18.0 * u), name, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(0.9, 0.88, 0.82))
	var foot := AgeText.t("inv_help") + "    %d / %d" % [selector.count(), AgeSelector.CAPACITY]
	_ui.draw_string(_font, Vector2(0, vp.y - 30.0 * u), foot, HORIZONTAL_ALIGNMENT_CENTER, vp.x, fs, Color(0.7, 0.72, 0.76))
