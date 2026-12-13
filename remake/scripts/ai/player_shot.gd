class_name PlayerShot
extends Node3D
## The look of a player shot (102F:1220). Player shots are hit-scan in the original: 07A4:1DD8 fires at
## the object under the cursor ([0x9B4]), 102F:1220 draws the shot on screen with the world frozen, then
## applies the damage to that object (102F:1C66..1EF2); no projectile is created and there is no range
## limit. The remake applies the damage at the click (the world doesn't freeze) and plays this animation.
##
## - Beams (types 9, 10, 12, 13; 102F:1498..16FB): lines from both guns, at the bottom corners of the 3D
##   view ((25,120) and (294,120) of the 320x200 screen), to the cursor, drawn for one frame: 9 white
##   (colour 15), 10 grey (7), 12 red (6), 13 a heavy red beam of five lines per gun (x offsets -2..+2).
## - Models (the other types; jump table 102F:1438): the shot's model is rendered into a 32x32 sprite at a
##   distance that just fits it (102F:18EF..1995), then 5 units farther every frame; the sprite flies from
##   the lower left of the view (x 18..50, bottom y 121) to the cursor in n = max(4, d/10) frames, d being
##   |dx|+|dy|+|dz| from the player to the target (100 without one) (102F:1229..138D), one frame per
##   vertical retrace (35DC:0218, 70 Hz). x moves linearly and y as 1 - (1 - t)^3 (102F:1A69..1AE2).
##   Types 1..6 and 11 fly FROID, AIGUIL, GAZ, ARACH, FUSIONP, FLAMME and MISSIL; the grenade (7), the mine
##   (8, never fired) and the Gauss rifle (14) fly the weapon's own model (102F:16FD..1726). The flame (6)
##   isn't erased between frames, so it leaves a trail (102F:1A13 [bp-0x37]).
## The remake draws the shot's 3D model (lit, turned toward the point hit) close in front of the camera, so
## it shows the same screen path and shrinking size as the original's sprite and, like it, is not hidden
## by the scenery it flies over.

const FRAME := 1.0 / 70.0
const MODELS := {1: "FROID.3D", 2: "AIGUIL.3D", 3: "GAZ.3D", 4: "ARACH.3D", 5: "FUSIONP.3D", 6: "FLAMME.3D",
	11: "MISSIL.3D"}
## type -> [colour, lines per gun]
const BEAMS := {9: [Color(1, 1, 1), 1], 10: [Color(0.67, 0.67, 0.67), 1], 12: [Color(1, 0.12, 0.08), 1],
	13: [Color(1, 0.12, 0.08), 5]}
const BEAM_TIME := 0.07             # one frame of the original game loop (a 70 ms tick)
## Positions as fractions of the 3D view (HELP.RXY region 21: x 0..320, y 31..121 of the 320x200 screen).
const GUN_LEFT := Vector2(25.0 / 320.0, (120.0 - 31.0) / 90.0)
const GUN_RIGHT := Vector2(294.0 / 320.0, (120.0 - 31.0) / 90.0)
const SPRITE_START := Vector2(34.0 / 320.0, (105.0 - 31.0) / 90.0)  # centre of the first 32x32 sprite
const SPRITE_SIZE := 32.0 / 320.0  # of the view width, on the first frame
const MISS_DISTANCE := 100.0       # units, without a target
const DEPTH := 0.5                 # metres in front of the camera: in front of the scenery, as an overlay
## The fitting distance d0 in model sizes: 32 pixels at the original view's focal length (~208 pixels
## for its 320-pixel width), an estimate.
const FIT := 208.0 / 32.0

var n := 4
var model_name := ""
var trail := false
var _cam: Camera3D
var _view := Rect2()
var _aim := Vector2()
var _target := Vector3()
var _t := 0.0
var _model: Node3D
var _frame := -1
var _span := 1.0
## Remake look (ShotFX): the shot's family ("" in the classic look), the surface hit and its normal. The model
## gets its trail / glow while it flies and the impact shows at the point hit when it arrives; the flame's
## trail of left-behind images (the original's unerased sprite) becomes a flame jet there.
var fx_family := ""
var fx_normal := Vector3.ZERO
var fx_surface := "air"
var _fx_host: Node
var _arrived := false


## Number of animation frames for a target `d` units away (|dx|+|dy|+|dz|), at least 4.
static func frames_for(d: float) -> int:
	return maxi(4, int(d / 10.0))


## Model flown by weapon type `kind`; `own` is the weapon's own model (grenade, mine, Gauss rifle).
static func model_for(kind: int, own: String) -> String:
	return MODELS.get(kind, own)


## Plays the shot of weapon type `kind`. `dist` = |dx|+|dy|+|dz| to the target in original units (or -1
## without one), `hit` = the point hit in Godot space (or null: MISS_DISTANCE ahead).
static func play(host: Node, kind: int, own_model: String, dist: float, hit) -> void:
	var hud = host.get("hud")
	var player = host.get("player")
	if hud == null or player == null or player.camera == null or hud.get("cockpit") == null:
		return
	var view: Rect2 = hud.cockpit.view_rect()
	var aim: Vector2 = hud.cockpit.aim_point()
	var cam: Camera3D = player.camera
	var target: Vector3 = hit if hit is Vector3 else cam.global_position + hud.cockpit.aim_dir(cam) * MISS_DISTANCE * Model3D.unit_scale
	# remake look (ShotFX): the surface hit, for the impact (sparks, scorch or splat; none on a creature)
	var fx := not bool(host.get("classic_look")) and host is Node3D
	var normal := Vector3.ZERO
	var surface := "air"
	if fx and hit is Vector3:
		surface = "wall"
		var ray = player.get("interact_ray")
		if ray is RayCast3D and (ray as RayCast3D).is_colliding():
			normal = (ray as RayCast3D).get_collision_normal()
			var col = (ray as RayCast3D).get_collider()
			if col is CollisionObject3D and ((col as CollisionObject3D).collision_layer & WorldLoader.CREATURE_LAYER) != 0:
				surface = "creature"
			elif normal.y > 0.7:
				surface = "ground"
	if BEAMS.has(kind):
		if fx:
			ShotFX.of(host).beam(kind, cam, view, aim, target, hit is Vector3, normal, surface)
		else:
			_beams(hud, kind, view, aim)
		return
	var s := PlayerShot.new()
	s.n = frames_for(dist if dist >= 0.0 else MISS_DISTANCE)
	s.model_name = model_for(kind, own_model)
	s.trail = kind == 6
	s._cam = cam
	s._view = view
	s._aim = aim
	s._target = target
	if fx:
		s.fx_family = ShotFX.player_family(kind)
		s.fx_normal = normal
		s.fx_surface = surface
		s._fx_host = host
	host.add_child(s)


static func _beams(hud: Node, kind: int, view: Rect2, aim: Vector2) -> void:
	var def: Array = BEAMS[kind]
	var px := view.size.x / 320.0  # one original pixel
	var lines := Node2D.new()
	for gun in [GUN_LEFT, GUN_RIGHT]:
		var from: Vector2 = view.position + view.size * gun
		for k in int(def[1]):
			var dx := (k - int(def[1]) / 2) * px  # the heavy laser: offsets -2..+2 at both ends
			var line := Line2D.new()
			line.points = PackedVector2Array([from + Vector2(dx, 0), aim + Vector2(dx, 0)])
			line.width = maxf(px, 1.0)
			line.default_color = def[0]
			lines.add_child(line)
	hud.add_child(lines)
	hud.get_tree().create_timer(BEAM_TIME).timeout.connect(lines.queue_free)


func _ready() -> void:
	_model = _instance()
	var aabb := _bounds(_model)
	_span = maxf(maxf(aabb.size.x, aabb.size.y), maxf(aabb.size.z, 0.001))
	_process(0.0)
	if fx_family != "" and is_instance_valid(_fx_host):
		ShotFX.of(_fx_host).track(_model, fx_family, true)


func _instance() -> Node3D:
	var node := Model3D.instantiate(model_name)
	for gi in node.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


static func _bounds(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var list: Array = node.find_children("*", "VisualInstance3D", true, false)
	if node is VisualInstance3D:
		list.append(node)
	for vi in list:
		var b: AABB = (vi as VisualInstance3D).get_aabb()
		b = (node.global_transform.affine_inverse() * (vi as Node3D).global_transform) * b if vi != node else b
		out = b if first else out.merge(b)
		first = false
	return out


## Where the shot is at time fraction t (0..1): the original's screen path.
func _point(t: float) -> Vector3:
	var start := _view.position + _view.size * SPRITE_START
	var s := Vector2(lerpf(start.x, _aim.x, t), _aim.y + (start.y - _aim.y) * pow(1.0 - t, 3.0))
	return _unproject(s, DEPTH)


## The world point at `depth` metres in front of the camera under screen point `s`. Done by hand with the
## camera's projection: project_position() misplaces points under the cockpits' off-axis frustum.
func _unproject(s: Vector2, depth: float) -> Vector3:
	var vp := _cam.get_viewport().get_visible_rect().size
	var ndc := Vector2(s.x / vp.x * 2.0 - 1.0, 1.0 - s.y / vp.y * 2.0)
	var q: Vector4 = _cam.get_camera_projection().inverse() * Vector4(ndc.x, ndc.y, -1.0, 1.0)
	var v := Vector3(q.x, q.y, q.z) / q.w
	return _cam.global_transform * (v * (depth / -v.z))


## The model's scale for time fraction t: the original's sprite is 32 pixels wide at the distance d0 that
## fits it and moves 5 units away per frame, so it spans 32 * d0 / (d0 + 5 i) pixels on frame i.
func _scale_at(t: float) -> float:
	var d0 := FIT * _span / Model3D.unit_scale
	var px := SPRITE_SIZE * _view.size.x * d0 / (d0 + 5.0 * t * (n - 1))
	var vp_h := maxf(_cam.get_viewport().get_visible_rect().size.y, 1.0)
	var per_px := 2.0 * DEPTH * tan(deg_to_rad(_cam.fov) * 0.5) / vp_h  # metres per pixel there
	return px * per_px / _span


func _process(delta: float) -> void:
	if not is_instance_valid(_cam):
		queue_free()
		return
	_t += delta
	var span := (n - 1) * FRAME
	if _t >= span and not _arrived:
		_arrived = true
		# remake look: the impact at the point hit (grenades burst through ExplosionFX, main._on_fire)
		if fx_family != "" and fx_family != "grenade" and fx_surface != "air" and is_instance_valid(_fx_host) \
				and not bool(_fx_host.get("classic_look")):
			ShotFX.of(_fx_host).impact(fx_family, _target, fx_normal, fx_surface)
	if _t > span + FRAME:
		queue_free()
		return
	var t := clampf(_t / span, 0.0, 1.0)
	var p := _point(t)
	_model.global_position = p
	_model.scale = Vector3.ONE * _scale_at(t)
	if _target.distance_to(p) > 0.001 and absf((_target - p).normalized().dot(Vector3.UP)) < 0.999:
		_model.look_at(_target, Vector3.UP)
	var f := int(_t / FRAME)
	if trail and fx_family == "" and f != _frame and f < n:
		# the flame isn't erased: each frame's image stays until the end
		var ghost := _instance()
		ghost.scale = _model.scale
		ghost.global_transform = _model.global_transform
	_frame = f
