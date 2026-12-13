class_name Player
extends CharacterBody3D
## Modern first-person controller (the original steered with the mouse or keypad, 4 units per 70 ms tick
## ≈ 3.6 m/s at 1/16 m per unit). Emits intents; main.gd decides what they do.

signal interact_pressed(target: Node)   # E: talk / pick up / use with empty hand
signal use_pressed(target: Node)        # F: use the selected tool on the target (or on yourself)
signal fire_pressed(target: Node)       # left mouse: fire the selected weapon
signal menu_requested                   # Esc

@export var walk_speed := 3.6
@export var gravity := 18.0

@onready var camera: Camera3D = $Camera3D
@onready var interact_ray: RayCast3D = $Camera3D/InteractRay
var stats: SurvivalStats
var controls_enabled := true


const EYE_HEIGHT := 10.0 / 16.0


static func create() -> Player:
	var p := Player.new()
	p.name = "Player"
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	# the player is a FORMEC01 pod (object id 99) whose origin, 10 units above the ground (y = -10),
	# is the camera: eye height 10/16 m, level with the middle of other pods (1B7D:1202)
	cap.radius = 0.35
	cap.height = 1.25
	col.shape = cap
	col.position.y = 0.625
	p.add_child(col)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.position.y = EYE_HEIGHT
	cam.fov = 75
	cam.far = 2000
	p.add_child(cam)
	var ray := RayCast3D.new()
	ray.name = "InteractRay"
	ray.target_position = Vector3(0, 0, -60)  # long: reach/talk ranges are checked in original units
	ray.collision_mask |= WorldLoader.PICK_LAYER  # present but non-solid objects are pick-only
	cam.add_child(ray)
	p.stats = SurvivalStats.new()
	p.stats.name = "Stats"
	p.add_child(p.stats)
	return p


func _ready() -> void:
	Display.mouse(Input.MOUSE_MODE_CAPTURED)
	camera.fov = Controls.fov
	interact_ray.add_exception(self)  # the outside view puts the ray behind the player's own capsule


## Outside view (B, [0x18C]): the camera sits behind and above the player's own FORMEC pod.
var external := false
var _pod: Node3D
## Camera offset from the eye point. The pod sits on the ground like the NPC pods (user request 2026-10-01), so
## the camera is 1.4 m above the pod's base and 4.2 m behind it: the same framing as when the pod floated at eye
## height.
const EXTERNAL_OFFSET := Vector3(0, 1.4 - EYE_HEIGHT, 4.2)


func set_external(on: bool) -> void:
	external = on
	if on and _pod == null:
		_pod = Model3D.instantiate("FORMEC01.3D")
		if _pod:
			_pod.name = "OwnPod"
			add_child(_pod)
			_pod.position = Vector3.ZERO  # on the ground, at the same level as the NPC pods
			if _pod.has_method("follow_player"):  # art pod: its turret shows the selected weapon (live)
				_pod.follow_player()
			# nose forward: the FORMEC01 art faces -Z like the player (a half turn showed its front to the
			# outside-view camera behind it)
	if _pod:
		_pod.visible = on
	camera.position = Vector3(0, EYE_HEIGHT, 0) + (EXTERNAL_OFFSET if on else Vector3.ZERO)


## Death (1B7D:035B..054A): the outside camera orbits the body, +4° of [0xA36] per loop of the death
## handler (one environment tick each, so 4° per 70 ms here), looking down at it; the pod keeps its heading.
var orbiting := false
const ORBIT_DEG_PER_TICK := 4.0


func start_death_orbit() -> void:
	set_external(true)
	orbiting = true
	camera.rotation.x = -atan2(EXTERNAL_OFFSET.y + EYE_HEIGHT, EXTERNAL_OFFSET.z)  # down at the pod on the ground


func _orbit(delta: float) -> void:
	var a := deg_to_rad(ORBIT_DEG_PER_TICK) * delta / SurvivalStats.TICK
	rotate_y(a)
	if _pod:
		_pod.rotate_y(-a)


## Bump jolt (20C2:1585..159F): the original calls 32E0:0004 with 1, 1, 0, which shifts the picture by a
## random 0..7 rows twice (display start offset) and then puts it back; here the camera is nudged
## vertically for two ticks.
func jolt() -> void:
	for k in 2:
		camera.v_offset = randi() % 8 * 0.008
		await get_tree().create_timer(SurvivalStats.TICK).timeout
		if not is_inside_tree():
			return
	camera.v_offset = 0.0


## The collider under the crosshair (world object, animal or steak body), or null.
func target() -> Node:
	return interact_ray.get_collider() as Node if interact_ray.is_colliding() else null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_mouse"):
		menu_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if not controls_enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		# screen pixels: the canvas stretch / UI scale (Display) must not change the mouse sensitivity
		_look(Vector2(event.screen_relative.x, event.screen_relative.y) * Controls.mouse_sensitivity)
	elif event.is_action_pressed("interact"):
		interact_pressed.emit(target())
	elif event.is_action_pressed("fire"):
		fire_pressed.emit(target())
	elif event.is_action_pressed("use_item"):
		use_pressed.emit(target())


## Look by (yaw, pitch) radians; Controls.invert_y flips pitch.
func _look(d: Vector2) -> void:
	rotate_y(-d.x)
	camera.rotate_x(d.y if Controls.invert_y else -d.y)
	camera.rotation.x = clampf(camera.rotation.x, -1.4, 1.4)


func _physics_process(delta: float) -> void:
	if orbiting:
		_orbit(delta)
	# gamepad right stick / arrow keys look
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if controls_enabled and stick != Vector2.ZERO:
		_look(stick * Controls.stick_sensitivity * delta)
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if not controls_enabled or stats.stun_ticks > 0:
		input = Vector2.ZERO
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	# one speed: the original has no sprint (user decision, 2026-09-30: removed)
	velocity.x = dir.x * walk_speed
	velocity.z = dir.z * walk_speed
	if not is_on_floor():
		velocity.y -= gravity * delta
	move_and_slide()
	stats.moving = dir != Vector3.ZERO
	# walking into a wall or creature costs life: the stats pay 1 every other tick of contact (the original's
	# bounce rate, 07A4:03B9..03ED; the remake slides instead of bouncing)
	if stats.moving:
		for i in get_slide_collision_count():
			var c := get_slide_collision(i)
			if c.get_normal().y < 0.5 and c.get_normal().dot(dir) < -0.3:
				stats.bumped = true
				# [0xD8E] 1 = wall, 2 = creature: picks the bump sound's rate (20C2:1559)
				var body := c.get_collider() as CollisionObject3D
				stats.bump_creature = body != null and (body.collision_layer & WorldLoader.CREATURE_LAYER) != 0
				break
	if not Input.is_action_pressed("rest"):
		stats.rest_interrupted = false
	stats.resting = controls_enabled and Input.is_action_pressed("rest") and dir == Vector3.ZERO 		and not stats.rest_interrupted
