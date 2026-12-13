class_name ClassicFade
extends Node
## The palette fade of the cockpit screen around a classic-look conversation (30AF:03C6 on the planet palette):
## every step moves each 6-bit channel of DAC entries 0..15 one unit toward the target (30AF:0148 / 0169), one
## step per vertical retrace (35DC:0218, then a 10 ms RTC delay 33B7:1249: 70 steps a second), until all match.
## OUT fades the cockpit to black before the conversation screen (17E4:2B94); IN brings it back from black
## after the conversation (17E4:3687, after 30AF:06D4 blanked the DAC and EMPFD.CMP was redrawn).
##
## Only entries 0..15 change (mode 13h, [1954] = 0: the loop 30AF:0246..02BA runs si 0..15), so the remake fades
## exactly what takes its colours from them, through the classic palette uniforms (`fade6`, `push`):
## - the original models' face colours (ClassicModels.material `front`) and the FX flat colours;
## - the cockpit screen (EMPFD frame, meters, text, radar, hands, the pointer; cockpit_pixel.gdshader `fade_*`).
## What uses other entries stays lit: the backdrop ramps (sky 0x30..0x3F, ground 0x40..0x4F; 2243:1453 / 144B
## -> filler 3341:064C), the ground dots (0x10..0x2F, 2D3F:02AA / 06BF) and the models' back faces
## (0x80..0x8F, 1B7D:14A9).
## The closing fade-in shows only the bare EMPFD frame: the screen was rolled up to colour 0 and EMPFD.CMP redrawn
## (its 3D window is colour 0), and the blocking fade runs before the game loop draws the view, meters or
## pointer again (ClassicCockpit.bare_frame()).

signal done

enum Dir {OUT, IN}
const HZ := 70.0

## The fade on screen now (null: none), read by the cockpit and the classic materials.
static var current: ClassicFade

var dir := Dir.OUT
var steps := 63
var k := 0
var _acc := 0.0


## The number of steps a fade from / to `pal` takes: its largest 6-bit channel.
static func steps_for(pal: Array) -> int:
	var n := 0
	for c in pal:
		n = maxi(n, maxi(c.r8 >> 2, maxi(c.g8 >> 2, c.b8 >> 2)))
	return n


## A fade over the whole game (process always: it runs while the tree is paused and after the dialogue is gone).
static func start(tree: SceneTree, p_dir: Dir, p_steps: int) -> ClassicFade:
	var f := ClassicFade.new()
	f.dir = p_dir
	f.steps = p_steps
	tree.root.add_child(f)
	return f


## A DAC entry (sRGB, 6-bit channels as dac8) after `k` steps: each channel − k (OUT) or min(channel, k) (IN, from
## black). No fade on: the colour itself.
static func fade6(c: Color, p_k: int = -1, p_in: bool = false) -> Color:
	if p_k < 0:
		if current == null:
			return c
		p_k = current.k
		p_in = current.dir == Dir.IN
	var ch := [c.r8 >> 2, c.g8 >> 2, c.b8 >> 2]
	for i in 3:
		ch[i] = mini(ch[i], p_k) if p_in else maxi(ch[i] - p_k, 0)
	return Color8(ClassicModels.dac8(ch[0]), ClassicModels.dac8(ch[1]), ClassicModels.dac8(ch[2]), c.a8)


## The current fade as [k, in] (none: [0, false], which leaves every colour as it is).
static func level() -> Array:
	return [current.k, current.dir == Dir.IN] if current else [0, false]


## Sends the current level to everything drawn from DAC entries 0..15.
static func push(tree: SceneTree) -> void:
	ClassicModels.set_fade()
	if tree:
		tree.call_group("classic_fade", "classic_fade_changed")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	current = self
	push(get_tree())


func _exit_tree() -> void:
	if current == self:
		current = null
		push(get_tree())


## One retrace: one step. True once the fade is complete.
func step() -> bool:
	if k < steps:
		k += 1
		if current == self:
			push(get_tree())
	if k >= steps:
		finish()
		return true
	return false


func finish() -> void:
	if is_queued_for_deletion():
		return
	k = steps
	done.emit()
	queue_free()


func _process(delta: float) -> void:
	_acc = minf(_acc + delta, 8.0 / HZ)
	while _acc >= 1.0 / HZ and not is_queued_for_deletion():
		_acc -= 1.0 / HZ
		step()
