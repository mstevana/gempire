class_name TalkingHead
extends Node3D
## The talking head of the dialogue screen.
##
## Original behaviour (kept): four FIGUR morph targets blended bilinearly by fear (x = P/10) and aggression
## (y = A/10), eased toward the target mood; face-anim codes nod/shake/tilt the head 3 deg per step; the eye
## blinks every rand(50)+20 frames and the mouth opens while the NPC speaks (OEI.3D / BOUCHE.3D).
##
## Art heads: `res://art/heads/<library>.scn` (built by scripts/art/heads_build.gd, rig = heads_rig.gd).
## The same bilinear weights drive the art head's blend shapes (fear / anger / fear_anger), plus eyelids,
## jaw and eye darts. If an art head is missing, the original blockout morph is shown instead.

const EASE_PER_SEC := 3.0
const ART_DIR := "res://art/heads/"
## Art heads are modelled in metres; this matches them to the blockout framing of the dialogue camera.
const ART_SCALE := 66.0
## The original ran the dialogue screen at roughly this frame rate (used to convert blink frame counts).
const ORIGINAL_FPS := 18.0
const BLINK_TIME := 0.16

## Tools/tests: show the original blockout even if art exists; freeze random blinks / eye darts / idle sway.
static var force_blockout := false
static var freeze := false

var _targets: Array[Model3D] = []
var _mesh_instance := MeshInstance3D.new()
var _pivot := Node3D.new()  # original heads face +X; turn them toward the camera (+Z)
var _art: Node3D = null      # HeadRig instance (scripts/art/heads_rig.gd)
var _mood := Vector2.ZERO        # x = P/10, y = A/10 (displayed)
var _target_mood := Vector2.ZERO
var _anim: Array = []            # queue of {axis, deg}
var _anim_timer := 0.0

# procedural animation state
var _blink_timer := 1.0
var _blink_t := -1.0             # >= 0 while a blink runs
var _speak_left := 0.0           # seconds of mouth flapping left
var _jaw := 0.0
var _jaw_target := 0.0
var _pucker := 0.0
var _pucker_target := 0.0
var _syllable := 0.0
var _look := Vector2.ZERO
var _look_target := Vector2.ZERO
var _look_timer := 0.8
var _time := 0.0
var _pose_override := {}         # tools: {"blink": f, "jaw": f, "pucker": f}
var _head := {}                  # the last set_head() argument (the classic look switches the head live)
var _classic := false            # this head was set while ClassicModels.active (the original morph head)
## The head viewport's environment (DialogueUI.setup_head_viewport): the classic look swaps its backdrop and
## tone mapping so the original colours come out exact.
var environment: Environment
var _remake_env := []            # [background_color, tonemap_mode] of the remake look


func _ready() -> void:
	# heads face +X in model space; the dialogue renderer's vertical axis is opposite to the world's,
	# so after the world's Y flip they also need a 180 deg roll about the view axis to stand upright
	_pivot.rotation = Vector3(0, -PI / 2, PI)
	add_child(_pivot)
	_pivot.add_child(_mesh_instance)
	_mesh_instance.material_override = Palette.blockout_material
	_blink_timer = _next_blink()


func set_head(head: Dictionary) -> void:
	_head = head
	_classic = ClassicModels.active
	_apply_look()
	_targets.clear()
	if _art:
		_art.queue_free()
		_art = null
	var lib: String = head.get("library", "FIGUR.STL").get_basename()
	rotation = Vector3.ZERO
	var art_path := ART_DIR + lib.to_lower() + ".scn"
	# the classic cockpit's original look shows the original morph head (ClassicModels)
	if not force_blockout and not _classic and ResourceLoader.exists(art_path):
		var scene := load(art_path) as PackedScene
		if scene:
			_art = scene.instantiate()
			_art.scale = Vector3.ONE * ART_SCALE
			add_child(_art)
			_mesh_instance.visible = false
			_rebuild()
			return
	_mesh_instance.visible = true
	for key in ["A_low_P_low", "A_low_P_high", "A_high_P_low", "A_high_P_high"]:
		var file: String = head.get("morph_targets", {}).get(key, "")
		_targets.append(Model3D.load_model("%s_%s" % [lib, file]))
	_rebuild()


## Classic look (ClassicModels.active when the head was set): the original morph head in the conversation
## palette, flat and unlit (ClassicModels.dialogue_material), on the head window's black backdrop (colour 8,
## 17E4:261F), with linear tone mapping so each face shows its palette colour exactly. Otherwise the remake's
## lit EGA blockout / art head on the dark blue portrait backdrop.
func _apply_look() -> void:
	_mesh_instance.material_override = ClassicModels.dialogue_material() if _classic else Palette.blockout_material
	if environment == null:
		return
	if _remake_env.is_empty():
		_remake_env = [environment.background_color, environment.tonemap_mode]
	if _classic:
		environment.background_color = ClassicModels.dialogue_colour(ClassicModels.DIALOGUE_BACKDROP)
		environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	else:
		environment.background_color = _remake_env[0]
		environment.tonemap_mode = _remake_env[1]


## True while the head shows the original look (the morph head in the conversation palette).
func is_classic() -> bool:
	return _classic


func set_mood(a: int, p: int, instant := false) -> void:
	_target_mood = Vector2(p / 10.0, a / 10.0)
	if instant:
		_mood = _target_mood
		_rebuild()


func play(face_anim: Array) -> void:
	for f in face_anim:
		for i in int(f.steps):
			_anim.append({"axis": f.axis, "deg": float(f.deg_per_step)})


## Mouth flap for `seconds` (the NPC is speaking a line). 0 stops it.
func speak(seconds: float) -> void:
	_speak_left = maxf(seconds, 0.0)
	_syllable = 0.0


func is_art() -> bool:
	return _art != null


## Tools: pin the procedural channels (keys "blink", "jaw", "pucker"; empty = animate normally).
func set_pose_override(pose: Dictionary) -> void:
	_pose_override = pose
	_apply_art()


func _process(delta: float) -> void:
	_time += delta
	if ClassicModels.active != _classic and not _head.is_empty():
		var r := rotation
		set_head(_head)  # F2 during a talk: swap between the art head and the original morph head
		rotation = r
		_rebuild()
	if _mood != _target_mood:
		_mood = _mood.move_toward(_target_mood, EASE_PER_SEC * delta * 0.1 * 10)
		_rebuild()
	_anim_timer -= delta
	if _anim.size() > 0 and _anim_timer <= 0.0:
		var s: Dictionary = _anim.pop_front()
		var r := deg_to_rad(s.deg)
		match s.axis:
			"x": rotation.x += r
			"y": rotation.y += r
			"z": rotation.z += r
		_anim_timer = 0.035
	if _art:
		_animate(delta)
		_apply_art()


func _next_blink() -> float:
	return float(randi() % 50 + 20) / ORIGINAL_FPS


func _animate(delta: float) -> void:
	if freeze:
		return
	# blinking (original: every rand(50)+20 frames)
	if _blink_t >= 0.0:
		_blink_t += delta
		if _blink_t > BLINK_TIME:
			_blink_t = -1.0
	else:
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			_blink_t = 0.0
			_blink_timer = _next_blink()
	# mouth: syllables at ~7 Hz with random openness while speaking, eased
	if _speak_left > 0.0:
		_speak_left -= delta
		_syllable -= delta
		if _syllable <= 0.0:
			_syllable = randf_range(0.09, 0.17)
			var open := randf() < 0.82
			_jaw_target = randf_range(0.35, 1.0) if open else 0.05
			_pucker_target = randf_range(0.0, 0.8) if randf() < 0.3 else 0.0
	else:
		_jaw_target = 0.0
		_pucker_target = 0.0
	_jaw = move_toward(_jaw, _jaw_target, delta * 9.0)
	_pucker = move_toward(_pucker, _pucker_target, delta * 5.0)
	# eye darts (small saccades around the camera), wider when afraid
	_look_timer -= delta
	if _look_timer <= 0.0:
		_look_timer = randf_range(0.6, 2.2) * (1.0 - 0.5 * _mood.x)
		var r := 0.05 + 0.1 * _mood.x
		_look_target = Vector2(randf_range(-r, r), randf_range(-r, r) * 0.6) if randf() < 0.7 else Vector2.ZERO
	_look = _look.move_toward(_look_target, delta * 2.5)


func _blink_amount() -> float:
	if _blink_t < 0.0:
		return 0.0
	var t := _blink_t / BLINK_TIME
	# fast close, slower open
	return clampf(t / 0.35, 0.0, 1.0) if t < 0.35 else clampf(1.0 - (t - 0.35) / 0.65, 0.0, 1.0)


func _apply_art() -> void:
	if _art == null:
		return
	var blink: float = _pose_override.get("blink", _blink_amount())
	var jaw: float = _pose_override.get("jaw", _jaw)
	var pucker: float = _pose_override.get("pucker", _pucker)
	# idle: tiny breathing sway on top of the scripted nod/shake/tilt (which rotate this node)
	var sway := Vector3.ZERO if freeze else Vector3(sin(_time * 0.9) * 0.012, sin(_time * 0.53) * 0.018, sin(_time * 0.71) * 0.008)
	_art.rotation = sway
	_art.call("apply", _mood, blink, jaw, pucker, _look)


func _rebuild() -> void:
	if _art:
		_apply_art()
		return
	if _targets.size() != 4 or _targets.has(null):
		return
	var x := _mood.x
	var y := _mood.y
	var w := [(1 - x) * (1 - y), x * (1 - y), (1 - x) * y, x * y]
	var base: Model3D = _targets[0]
	var blended := Model3D.new()
	blended.faces = base.faces
	# the original draws the 4th target's faces with morphed vertices (17E4:1C5A: [0x2E34] = FIGUR4.3D, filled
	# from [0x2E08] at 17E4:114C); FIGUR4 differs from FIGUR1 in one colour (face 32: 14, not 15)
	blended.face_colors = (_targets[3] as Model3D).face_colors if _classic else base.face_colors
	for i in base.vertices.size():
		var v := Vector3.ZERO
		for k in 4:
			var t: Model3D = _targets[k]
			v += (t.vertices[i] if i < t.vertices.size() else base.vertices[i]) * w[k]
		blended.vertices.append(v)
	_mesh_instance.mesh = blended.build_mesh()
	# centre the head in view
	var box := blended.aabb()
	_mesh_instance.position = -box.get_center()
