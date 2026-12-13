extends MeshInstance3D
## Runtime side of res://art/oeuf.tscn (the egg two animals lay, built by scripts/art/models_animals.gd).
##
##   OEUF (this, MeshInstance3D, layers = 0)   original blockout = collision hull
##     Detail                                  shell + nest, rocks on its base
##       Crack1..3                             glowing cracks, shown one after the other as hatching nears
##
## ai/animals.gd `_egg_step` calls `set_hatch(remaining_calls, total_calls)` each time the egg ticks
## (the original's egg counter, 03A5:0D49); the egg then rocks harder and more often, and cracks open.

const CRACK_AT := [0.25, 0.55, 0.8]   # hatch progress at which each crack stage appears

var progress := 0.0     # 0 = just laid .. 1 = about to hatch
var _shown := 0.0       # eased progress (the calls come every few seconds)
var _detail: Node3D
var _cracks: Array[Node3D] = []
var _phase := 0.0
var _dir := 0.0


func _ready() -> void:
	_detail = get_node_or_null("Detail")
	for i in 3:
		var c := get_node_or_null("Detail/Crack%d" % (i + 1))
		if c:
			_cracks.append(c)
	_phase = randf() * 10.0
	_dir = randf() * TAU
	_update_cracks()


## remaining = calls left before hatching, total = calls from laying to hatching. `instant` skips the easing
## (previews, save restore).
func set_hatch(remaining: int, total: int, instant := false) -> void:
	progress = clampf(1.0 - float(remaining) / maxf(total, 1), 0.0, 1.0)
	if instant:
		_shown = progress
		_update_cracks()


func _process(delta: float) -> void:
	if _detail == null:
		return
	_shown = move_toward(_shown, progress, delta * 0.25)
	_update_cracks()
	var t := Time.get_ticks_msec() * 0.001 + _phase
	var p := _shown
	# something shifts inside: jolts that come more often and get stronger, a faint pulse in between
	var jolt_rate := lerpf(0.35, 1.4, p)
	var env := pow(maxf(0.0, sin(t * jolt_rate * PI)), lerpf(12.0, 4.0, p))
	var shake := sin(t * lerpf(9.0, 17.0, p)) * env * lerpf(0.02, 0.13, p * p)
	var idle := sin(t * 0.9) * 0.006 * (0.3 + p)
	var a := shake + idle
	if env < 0.02:
		_dir = wrapf(_dir + delta * 0.7, 0.0, TAU)   # the next jolt tips another way
	_detail.rotation = Vector3(a * cos(_dir), 0.0, a * sin(_dir))
	var s := 1.0 + 0.012 * p * sin(t * 4.3)
	_detail.scale = Vector3(1.0 / sqrt(s), s, 1.0 / sqrt(s))


func _update_cracks() -> void:
	for i in _cracks.size():
		_cracks[i].visible = _shown >= CRACK_AT[i]
