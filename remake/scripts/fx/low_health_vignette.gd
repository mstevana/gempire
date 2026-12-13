class_name LowHealthVignette
extends CanvasLayer
## Remake addition (QoL, user request 2026-10-04; README "Quality-of-life additions"): while the player's health
## is below 30 % of its maximum, the 3D view's borders fade to red (shaders/low_health_vignette.gdshader), faint
## just under 30 %, strong near 0, with a slow pulse that quickens as health falls. Shared by both games: GE's
## main.gd (life) and AGE's AgeShell (survival) attach one and give it a `probe`; the vignette pulls the state
## every frame (it runs while the tree is paused so it can hide under the menus).
##
## The probe returns a Dictionary:
##   health  fraction 0..1 of the health stat's maximum; < 0 = health doesn't apply now (cut-scene, arrival heal,
##           ending): the vignette fades out
##   rect    the 3D view in canvas coordinates (Rect2(); the whole visible rect when empty)
##   classic true in F2's original look: hidden at once, never drawn (no remake overlays in F2)
##   covered true while a screen covers the view (menu, dialogue, story text, missile camera...): hidden, its
##           strength kept for when the view comes back
##   dead    true on death: off at once (reset)
## Display.low_health_vignette (Options, on by default) off = hidden at once.

const THRESHOLD := 0.3        # below 30 % of the maximum
const MIN_STRENGTH := 0.15    # just under the threshold: faint
const RISE := 1.2             # strength per second while fading in
const FALL := 1.6             # ... and out
const PULSE_HZ := Vector2(0.45, 1.3)   # pulse rate at the threshold .. at 0
const PULSE_AMP := Vector2(0.15, 0.35) # how far a pulse dims it, at the threshold .. at 0
const SHADER := preload("res://shaders/low_health_vignette.gdshader")

var probe: Callable
var rect: ColorRect
## Current (smoothed) strength 0..1, its target, and the pulse factor (1 = no dimming).
var strength := 0.0
var target := 0.0
var beat := 1.0
var _phase := 0.0
var _mat: ShaderMaterial
var _warm := 0


static func attach(parent: Node, p_probe: Callable, p_layer: int) -> LowHealthVignette:
	var v := LowHealthVignette.new()
	v.name = "LowHealthVignette"
	v.layer = p_layer
	v.probe = p_probe
	parent.add_child(v)
	return v


## Strength for a health fraction: 0 at 30 % and above, MIN_STRENGTH just under it, 1 at 0.
static func strength_for(health: float) -> float:
	if health < 0.0 or health >= THRESHOLD:
		return 0.0
	return lerpf(MIN_STRENGTH, 1.0, 1.0 - health / THRESHOLD)


static func enabled() -> bool:
	return Display.low_health_vignette


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rect = ColorRect.new()
	rect.name = "Vignette"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("intensity", 0.0)
	rect.material = _mat
	rect.visible = false
	add_child(rect)
	var vr := get_viewport().get_visible_rect()
	rect.position = vr.position
	rect.size = vr.size
	if DisplayServer.get_name() != "headless":
		_warm = 3  # draw it (fully transparent) for a few frames so the canvas shader compiles before it's needed


## Off at once (death, load).
func reset() -> void:
	strength = 0.0
	target = 0.0
	beat = 1.0
	_phase = 0.0
	_apply(false)


func _process(delta: float) -> void:
	if probe.is_valid():
		step(delta, probe.call())


func step(delta: float, d: Dictionary) -> void:
	if bool(d.get("dead", false)):
		reset()
		return
	if bool(d.get("classic", false)) or not enabled():
		strength = 0.0
		target = 0.0
		_apply(false)
		return
	var covered: bool = bool(d.get("covered", false)) or (is_inside_tree() and get_tree().paused)
	if covered:
		_apply(false)  # the strength stays as it was: back without a jump when the view returns
		return
	var r: Rect2 = d.get("rect", Rect2())
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		r = get_viewport().get_visible_rect() if is_inside_tree() else Rect2(0, 0, 1600, 900)
	if rect.position != r.position or rect.size != r.size:
		rect.position = r.position
		rect.size = r.size
	target = strength_for(float(d.get("health", -1.0)))
	strength = move_toward(strength, target, delta * (RISE if target > strength else FALL))
	# the pulse: slow near the threshold, quicker and deeper near 0 (follows the target, not the fade)
	var k := clampf((target - MIN_STRENGTH) / (1.0 - MIN_STRENGTH), 0.0, 1.0) if target > 0.0 else 0.0
	_phase = fmod(_phase + delta * TAU * lerpf(PULSE_HZ.x, PULSE_HZ.y, k), TAU)
	beat = 1.0 - lerpf(PULSE_AMP.x, PULSE_AMP.y, k) * (0.5 - 0.5 * cos(_phase))
	_mat.set_shader_parameter("aspect", r.size.x / r.size.y)
	_apply(strength > 0.001)


## What the shader draws now (0 = nothing).
func intensity() -> float:
	return strength * beat if rect.visible else 0.0


func _apply(on: bool) -> void:
	if _warm > 0 and not on:
		_warm -= 1
		_mat.set_shader_parameter("intensity", 0.0)
		rect.visible = true
		return
	rect.visible = on
	_mat.set_shader_parameter("intensity", strength * beat if on else 0.0)
