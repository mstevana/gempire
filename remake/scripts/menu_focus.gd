class_name MenuFocus
extends Node
## Keyboard and gamepad focus for every menu panel (child of the Controls autoload).
##
## A "panel" is any visible CanvasLayer that runs while the game is paused (the Esc menu and its slot picker /
## debug list, Options, Keys, the death menu, dialogue...) or that is in the group "pad_menu" (for a panel that
## doesn't pause the game), and has something to focus. The HUD is not a panel unless it joins "pad_menu".
## Nothing needs to be called by a new panel: when the topmost panel changes, or its focused control is
## hidden, disabled or gone, the focus goes to the control it had last time, else to its first enabled
## button / slider / field (tree order). D-pad / left stick / arrows then move between controls, A / Enter /
## Space presses, and B goes back like Esc (sent as the toggle_mouse action, which every panel already
## handles). Focus that stays on a hidden control after a menu closes is dropped, so play keys can't press it.

## CanvasLayers in the tree (registered as they are added; cheap to filter).
var _layers: Array[CanvasLayer] = []
var _panel: CanvasLayer
var _had_panel := false  # a panel was open last frame (a freed _panel compares equal to null)
var _last := {}  # panel instance id -> the controls it had focused, latest first


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	_scan(get_tree().root)
	get_viewport().gui_focus_changed.connect(_remember)


## Every focus change (pad, keys, mouse click, code) is remembered by the panel holding the control.
func _remember(c: Control) -> void:
	var n: Node = c.get_parent()
	while n and not n is CanvasLayer:
		n = n.get_parent()
	if n == null:
		return
	var id := n.get_instance_id()
	var hist: Array = _last.get(id, [])
	hist.erase(c)
	hist.push_front(c)
	hist.resize(mini(hist.size(), 8))
	_last[id] = hist


func _scan(n: Node) -> void:
	_on_node_added(n)
	for c in n.get_children():
		_scan(c)


func _on_node_added(n: Node) -> void:
	if n is CanvasLayer:
		_layers.append(n)


## The topmost panel (highest layer; the one added last on a tie), or null.
func top_panel() -> CanvasLayer:
	var paused := get_tree().paused
	if not paused and not get_tree().has_group("pad_menu"):
		return null
	var best: CanvasLayer = null
	var alive: Array[CanvasLayer] = []
	for l in _layers:
		if not is_instance_valid(l):
			continue
		alive.append(l)
		if not l.is_inside_tree() or not _layer_visible(l):
			continue
		if l.is_in_group("pad_menu"):
			pass
		elif not paused or l is Hud or not l.can_process():
			continue
		if first_focusable(l) == null:
			continue
		if best == null or l.layer > best.layer or (l.layer == best.layer and l.is_greater_than(best)):
			best = l
	_layers = alive
	return best


static func _layer_visible(l: CanvasLayer) -> bool:
	var n: Node = l
	while n:
		if n is CanvasLayer and not n.visible:
			return false
		if n is CanvasItem and not n.is_visible_in_tree():
			return false
		n = n.get_parent()
	return true


## A control a pad or the keyboard can use: visible, focusable (FOCUS_ALL, or FOCUS_CLICK when a panel gave it
## the focus itself, e.g. a scrolling text) and enabled.
static func can_focus(c: Control) -> bool:
	if c == null or not is_instance_valid(c) or not c.is_inside_tree() or not c.is_visible_in_tree():
		return false
	if not (c.focus_mode == Control.FOCUS_ALL or c.focus_mode == Control.FOCUS_CLICK) or c is ScrollBar:
		return false
	if c is BaseButton:
		return not c.disabled
	if c is LineEdit:
		return c.editable
	return true


## The first usable control under `root` in tree order (null if none). Sub-viewports (3D heads) are skipped.
static func first_focusable(root: Node) -> Control:
	for c in root.get_children():
		if c is Viewport:
			continue
		if c is Control and c.focus_mode == Control.FOCUS_ALL and can_focus(c):
			return c
		if c is CanvasItem and not c.visible:
			continue
		var f := first_focusable(c)
		if f:
			return f
	return null


## Focuses the first usable control of a panel (returns it, or null).
static func focus_first(root: Node) -> Control:
	var f := first_focusable(root)
	if f:
		f.grab_focus()
	return f


func _process(_delta: float) -> void:
	var vp := get_viewport()
	var owner := vp.gui_get_focus_owner()
	var top := top_panel()
	if top == null:
		_panel = null
		_had_panel = false
		if owner and not owner.is_visible_in_tree():
			owner.release_focus()  # a closed menu's button: Space / Enter in play must not press it
		return
	if not vp.get_embedded_subwindows().is_empty():
		return  # an open drop-down list has the focus
	var ok := owner != null and can_focus(owner) and top.is_ancestor_of(owner)
	var id := top.get_instance_id()
	if top != _panel or not ok:
		var want: Control = null
		# back from a sub-panel (Options, Keys, the slot list...): the control used there last; a menu
		# opened afresh starts at its first control
		if _had_panel:
			for prev in _last.get(id, []):
				if is_instance_valid(prev) and can_focus(prev) and top.is_ancestor_of(prev):
					want = prev
					break
		else:
			_last.erase(id)
		if want == null:
			want = first_focusable(top)
		if want:
			want.grab_focus()
			owner = want
		_panel = top
		_had_panel = true


## Pad B (ui_cancel) in a panel = Esc: every panel closes / goes back on toggle_mouse.
func _input(event: InputEvent) -> void:
	if not (event is InputEventJoypadButton) or not event.pressed or event.is_action("toggle_mouse"):
		return
	if not event.is_action_pressed("ui_cancel"):
		return
	if not get_viewport().get_embedded_subwindows().is_empty() or top_panel() == null:
		return
	get_viewport().set_input_as_handled()
	_send_back.call_deferred()


static func _send_back() -> void:
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "toggle_mouse"
		ev.pressed = pressed
		Input.parse_input_event(ev)
