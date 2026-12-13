class_name FieldFx
extends Control
## Screen effect of an armed tool of subtype 6 (2243:1A7E..1BD3; no such item in the shipped data): while
## the field flag [0xE28] is set, 12 boxes (4 columns x 3 rows) over the 320x90 3D view grow out of their
## centres. [0xE47] starts at 76 on the first frame and drops by 4 per frame; g = 76 - [0xE47] is the box
## width and min(g / 2, 26) its height; box (col, row) is centred on (col * 80 + 38, row * 30 + 13).
## Each box goes through 2243:0F70 with colour 8, which in VGA (24B4:000C) remaps the pixels under it into
## another palette band (a tinted-glass filter, as the arrival bands with colour 5); drawn here as a
## translucent tint in the arrival bands' colour. The growth restarts whenever the field goes off ([0xE46]).

const FRAME := ArrivalFx.FRAME  # one step per rendered frame; the arrival effect's frame length
const VIEW := Vector2(320, 90)  # the 3D view buffer (1B7D:19DA: 363D:00F3(mode, 0x140, 0x5A))
const TINT := Color(0.55, 0.9, 1.0, 0.28)

var hud: Hud
## Host callable -> bool: the field is on (main.field_active).
var active: Callable
var _shrink := -1  # [0xE47]; -1 = off ([0xE46] = 0)
var _acc := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	visible = false


func _process(delta: float) -> void:
	var on: bool = active.is_valid() and active.call()
	if not on:
		if _shrink >= 0:
			_shrink = -1
			visible = false
		return
	if _shrink < 0:
		_shrink = 76  # first frame of the field: [0xE46] = 1, [0xE47] = 0x4C (2243:1A9D)
		_acc = 0.0
	else:
		_acc += delta
		while _acc >= FRAME and _shrink > 0:
			_acc -= FRAME
			_shrink = maxi(_shrink - 4, 0)
	visible = true
	var view: Rect2 = hud.cockpit.view_rect()
	position = view.position
	size = view.size
	queue_redraw()


## The 12 boxes in original view pixels (x1, y1, x2, y2 as 2243:1AC7..1BC0 passes them).
static func boxes(shrink: int) -> Array[Rect2]:
	var g := 76 - shrink
	var h := mini(g >> 1, 26)
	var out: Array[Rect2] = []
	for col in 4:
		for cy in [13, 43, 73]:
			var cx: int = col * 80 + 38
			out.append(Rect2(cx - (g >> 1), cy - (h >> 1), g, h))
	return out


func _draw() -> void:
	if _shrink < 0:
		return
	var k := size / VIEW
	for r in boxes(_shrink):
		draw_rect(Rect2(r.position * k, r.size * k), TINT)
