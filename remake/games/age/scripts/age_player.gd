class_name AgePlayer
extends CharacterBody3D
## The player's FORMEC in AGE (reveng age/docs/player_travel_story.md §1; user decision: a FORMEC like GE's,
## its world model VEHIC01 = the level's id-1 object, hidden in first person). The original routine
## (07B9:04CB, one tick = 70 ms):
##   * the camera is the id-1 object's origin, 15 units above the ground (fixed hover height; M2_00 starts on
##     the TOUR tower at 88): movement keeps y, only lifts / MOVE / riding change it;
##   * maximum speed 12 units per tick (keypad +/-), strafe 4 units per tick (Ctrl + arrows), turn 6 degrees per
##     tick (arrows); mouse X steers, mouse Y is the throttle;
##   * collision per axis against the scrolling grid (AgeCollision.walkable for the roads; solid objects).
## Remake controls (the GE remake's conventions carried over, README "Controls"): WASD / left stick move at the
## original's full speed (12 forward / back, 4 sideways: one speed per direction, no throttle), mouse / right
## stick / arrows look (yaw free, pitch clamped), no gravity (hover at the level's height). The capsule slides
## along walls instead of the original's stop (as GE).
## Constants come from GameDefinition.rules (eye_units, max_speed_units, strafe_units, turn_deg).

signal menu_requested

var camera: Camera3D
var collision: AgeCollision   # the road grid (AgeCollision), may be null
var controls_enabled := true
## The missile camera flies (AgeMissile): the FORMEC stays where it is and the look / move keys steer nothing
## here (07B9:04F3 runs the missile instead of the player); the Esc menu still opens.
var locked := false
var noclip := false
## 0600:0720 result 2: (x, z) in original units -> a living Being blocks that step (AgeCombat.being_blocks);
## set by AgeGameplay. `being_bump` is the original's [0x202] = 2 with [0x1AF] (the player still moved on the
## other axis): AgeGameplay's tick consumes it (07B9:0C0C / 0D48, 0A2D:0791).
var being_blocked: Callable
var being_bump := false
var eye := 15.0 / 16.0        # metres above the body origin (= the ground under the hover)
var speed := 12.0 / 16.0 / 0.07
var strafe := 4.0 / 16.0 / 0.07
var turn_rate := deg_to_rad(6.0) / 0.07
## Outside view (the original's F3; key B as in the GE remake): the camera behind and above the pod.
var external := false
const EXTERNAL_OFFSET := Vector3(0, 0.9, 4.0)


static func create() -> AgePlayer:
	var p := AgePlayer.new()
	p.name = "Player"
	var r: Dictionary = Game.def.rules
	var u := Model3D.unit_scale
	var tick := float(r.get("tick_s", 0.07))
	p.eye = float(r.get("eye_units", 15)) * u
	p.speed = float(r.get("max_speed_units", 12)) * u / tick
	p.strafe = float(r.get("strafe_units", 4)) * u / tick
	p.turn_rate = deg_to_rad(float(r.get("turn_deg", 6))) / tick
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = maxf(p.eye + 0.3 - 0.15, 0.8)  # from just above the ground to above the eye
	col.shape = cap
	col.position.y = 0.15 + cap.height * 0.5
	p.add_child(col)
	p.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING  # hover: no floor / gravity logic
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.position.y = p.eye
	cam.fov = 75
	cam.far = 4000
	cam.near = 0.05
	p.add_child(cam)
	p.camera = cam
	return p


func _ready() -> void:
	camera.fov = Controls.fov
	if not UserPaths.is_background():
		Display.mouse(Input.MOUSE_MODE_CAPTURED)


## Original-space position of the eye (the id-1 object's origin).
func orig_eye() -> Vector3:
	return WorldLoader.to_original(global_position + Vector3(0, eye, 0))


## The bump jolt (0A2D:07A6..07BB: 29D7:000F with 1, 1, 0, GE's 32E0:0004): after a vertical retrace the CRTC
## display start moves down a random 0..7 rows (x 2 in mode 13h) for two frames, then back; here the camera is
## nudged vertically for two ticks, as the GE remake does. `jolts` counts them (tests).
var jolts := 0
func jolt() -> void:
	jolts += 1
	for k in 2:
		camera.v_offset = randi() % 8 * 0.008
		await get_tree().create_timer(0.07).timeout
		if not is_inside_tree():
			return
	camera.v_offset = 0.0


func set_external(on: bool) -> void:
	external = on
	camera.position = Vector3(0, eye, 0) + (EXTERNAL_OFFSET if on else Vector3.ZERO)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_mouse"):
		menu_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if not controls_enabled or locked or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		_look(Vector2(event.screen_relative.x, event.screen_relative.y) * Controls.mouse_sensitivity)
	elif event.is_action_pressed("external_view"):
		set_external(not external)


func _look(d: Vector2) -> void:
	rotate_y(-d.x)
	camera.rotate_x(d.y if Controls.invert_y else -d.y)
	camera.rotation.x = clampf(camera.rotation.x, -1.4, 1.4)


func _physics_process(delta: float) -> void:
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if controls_enabled and not locked and stick != Vector2.ZERO:
		# arrows: the original's 6 degrees per tick; the pad stick keeps the shared sensitivity
		var k := turn_rate if Input.is_action_pressed("look_left") or Input.is_action_pressed("look_right") \
			else Controls.stick_sensitivity
		_look(stick * k * delta)
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if not controls_enabled or locked:
		input = Vector2.ZERO
	step(input, delta)


## One movement step: input x = strafe (-1 left .. 1 right), y = forward (-1) / back (1).
func step(input: Vector2, delta: float) -> void:
	var local := Vector3(input.x * strafe, 0, input.y * speed)
	var v := transform.basis * local
	v.y = 0.0
	if collision and not noclip:
		# per-axis grid test (0600:0720): an axis whose step would leave the roads is dropped
		var here := WorldLoader.to_original(global_position)
		var nx := WorldLoader.to_original(global_position + Vector3(v.x * delta, 0, 0))
		var nz := WorldLoader.to_original(global_position + Vector3(0, 0, v.z * delta))
		var by_being := false
		if v.x != 0.0 and not collision.walkable(nx.x, here.z):
			v.x = 0.0
		elif v.x != 0.0 and being_blocked.is_valid() and being_blocked.call(nx.x, here.z):
			v.x = 0.0
			by_being = true
		if v.z != 0.0 and not collision.walkable(here.x, nz.z):
			v.z = 0.0
			by_being = false   # [0x202] keeps the last axis' result
		elif v.z != 0.0 and being_blocked.is_valid() and being_blocked.call(here.x, nz.z):
			v.z = 0.0
			by_being = true
		if by_being and (v.x != 0.0 or v.z != 0.0):
			being_bump = true
	velocity = v
	if noclip:
		global_position += v * delta
	else:
		var y := global_position.y
		move_and_slide()
		global_position.y = y  # fixed hover height
