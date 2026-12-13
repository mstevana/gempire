extends Node3D
## Runtime rig of an art talking head (res://art/heads/<lib>.tscn, built by heads_build.gd).
##
##   HeadRig (this)            TalkingHead scales it and calls apply() every frame
##     Head (Node3D)           framing offset
##       Face                  skin + brows + facial hair + teeth/mouth; blend shapes fear / anger /
##                             fear_anger (bilinear mood weights), jaw, pucker (speech)
##       Gear                  helmet / hood / headset (rigid)
##       EyeP, EyeN (Node3D)   eye centres (tilted); Ball rotates to look; LidU / LidL rotate about X
##
## Eyelids: edge elevation (deg) interpolated bilinearly between the 4 mood extremes like the face, then
## closed toward the lower lid by `blink`. Pupils dilate with fear (instance shader parameter).

@export var lid_up := PackedFloat32Array([25.0, 44.0, 11.0, 33.0])
@export var lid_lo := PackedFloat32Array([-25.0, -31.0, -12.0, -16.0])
@export var pupil := PackedFloat32Array([0.36, 0.5, 0.29, 0.45])

var _face: MeshInstance3D
var _bs := {}
var _eyes := []    # [ball, lid_u, lid_l]


func _ready() -> void:
	_face = get_node_or_null("Head/Face")
	if _face and _face.mesh:
		for n in ["fear", "anger", "fear_anger", "jaw", "pucker"]:
			_bs[n] = _face.find_blend_shape_by_name(n)
	for e in ["Head/EyeP", "Head/EyeN"]:
		var eye := get_node_or_null(e)
		if eye:
			_eyes.append([eye.get_node("Ball"), eye.get_node("LidU"), eye.get_node("LidL")])


func _bs_set(n: String, v: float) -> void:
	var i: int = _bs.get(n, -1)
	if i >= 0:
		_face.set_blend_shape_value(i, v)


## mood.x = fear (P/10), mood.y = aggression (A/10); blink/jaw/pucker 0..1; look = (yaw, pitch) radians.
func apply(mood: Vector2, blink: float, jaw: float, pucker: float, look: Vector2) -> void:
	if _face == null:
		return
	var x := clampf(mood.x, 0.0, 1.0)
	var y := clampf(mood.y, 0.0, 1.0)
	var w := [(1.0 - x) * (1.0 - y), x * (1.0 - y), (1.0 - x) * y, x * y]
	_bs_set("fear", w[1])
	_bs_set("anger", w[2])
	_bs_set("fear_anger", w[3])
	_bs_set("jaw", jaw)
	_bs_set("pucker", pucker)
	var up := 0.0
	var lo := 0.0
	var pu := 0.0
	for i in 4:
		up += lid_up[i] * w[i]
		lo += lid_lo[i] * w[i]
		pu += pupil[i] * w[i]
	# lids follow the vertical gaze a little
	var gaze := rad_to_deg(look.y)
	up += gaze * 0.6
	lo += gaze * 0.35
	# blink: the upper lid comes down to (just over) the lower one, which rises slightly
	var lo_b := lo + 4.0 * blink
	var up_b := lerpf(up, lo_b - 1.0, blink)
	for e in _eyes:
		var ball: MeshInstance3D = e[0]
		ball.rotation = Vector3(-look.y, look.x, 0.0)
		ball.set_instance_shader_parameter("pupil", pu)
		(e[1] as Node3D).rotation.x = -deg_to_rad(up_b)
		(e[2] as Node3D).rotation.x = -deg_to_rad(lo_b)
