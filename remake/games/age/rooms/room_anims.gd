class_name AgeRoomAnims
extends RefCounted
## The 2D room animation sequencer of EMPIRE.EXE (0357:06D4), one record per ANI layer (the table at [0xF6],
## 16 bytes each, built at room load 0357:0A65..0B65):
##   +0 frame, +2 frame count, +4 state (0 stopped, 1 running), +5 flags, +6 link, +8 last step time,
##   +0xC period = 1000 / fps ms (layer word +0x1A).
## Every frame of the room loop, in layer order: a running layer is drawn at its frame, then, once more than
## `period` ms have passed since its last step, steps: frame + 1; at the end it wraps to 0 when flag 1 (loop) is
## set, else stops on its last frame; then flag 2 starts layer `link` from frame 0 and flag 8 CALLs label `link`
## (1631:2CFC) — both at every end, looped or not. A stopped layer is drawn only with flag 4.
## The script drives it: ANIM_START seq flags link (0x33: frame 0, running), ANIM_SET (0x34: flags and link
## only), ANIM_STOP (0x35), ANIM_RESUME (0x36: running, timer restarted).
## Timing: the original steps at the first room-loop pass after the period and restarts the timer there, so its
## real rate depends on the PC's frame rate; the remake steps exactly every period (catch-up capped).

const LOOP := 1
const CHAIN := 2
const DRAW_STOPPED := 4
const CALL_AT_END := 8
const MAX_CATCH_UP := 4

## label -> emitted when a layer with flag 8 reaches its end (the VM should CALL label `link`).
signal call_label(link: int)

var frame := PackedInt32Array()
var count := PackedInt32Array()
var running := PackedByteArray()
var flags := PackedByteArray()
var link := PackedInt32Array()
var period_ms := PackedInt32Array()
var elapsed_ms := PackedFloat32Array()


func setup(layers: Array) -> void:
	var n := layers.size()
	frame.resize(n)
	count.resize(n)
	running.resize(n)
	flags.resize(n)
	link.resize(n)
	period_ms.resize(n)
	elapsed_ms.resize(n)
	for i in n:
		frame[i] = 0
		count[i] = (layers[i].frames as Array).size()
		running[i] = 0
		flags[i] = 0
		link[i] = 0
		var fps := int(layers[i].fps)
		period_ms[i] = 1000 / fps if fps > 0 else 100   # 0357:0B22 long division 1000 / fps
		elapsed_ms[i] = 0.0


func size() -> int:
	return frame.size()


func start(seq: int, p_flags: int, p_link: int) -> void:
	if seq < 0 or seq >= size():
		return
	flags[seq] = p_flags
	link[seq] = p_link
	frame[seq] = 0
	elapsed_ms[seq] = 0.0
	running[seq] = 1


func set_flags(seq: int, p_flags: int, p_link: int) -> void:
	if seq < 0 or seq >= size():
		return
	flags[seq] = p_flags
	link[seq] = p_link


func stop(seq: int) -> void:
	if seq >= 0 and seq < size():
		running[seq] = 0


func resume(seq: int) -> void:
	if seq >= 0 and seq < size():
		running[seq] = 1
		elapsed_ms[seq] = 0.0


## Layers to draw this pass, in order, as [layer, frame] pairs (before stepping, as the original draws then steps).
func visible() -> Array:
	var out: Array = []
	for i in size():
		if running[i] or (flags[i] & DRAW_STOPPED):
			out.append([i, clampi(frame[i], 0, maxi(count[i] - 1, 0))])
	return out


## Advances the running layers by `ms`. Returns true when any frame changed.
func advance(ms: float) -> bool:
	var changed := false
	var was := running.duplicate()   # a layer started by a chain this pass begins its first period now
	for i in size():
		if not running[i] or not was[i]:
			continue
		elapsed_ms[i] = minf(elapsed_ms[i] + ms, float(period_ms[i] * (MAX_CATCH_UP + 1)))
		while running[i] and elapsed_ms[i] >= period_ms[i]:
			elapsed_ms[i] -= period_ms[i]
			changed = true
			_step(i)
	return changed


func _step(i: int) -> void:
	frame[i] += 1
	if frame[i] < count[i]:
		return
	if flags[i] & LOOP:
		frame[i] = 0
	else:
		running[i] = 0
		frame[i] -= 1
	if flags[i] & CHAIN:
		var l := link[i]
		if l >= 0 and l < size():
			frame[l] = 0
			running[l] = 1
			elapsed_ms[l] = 0.0
	if flags[i] & CALL_AT_END:
		call_label.emit(link[i])
