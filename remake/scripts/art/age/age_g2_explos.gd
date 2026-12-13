extends "res://scripts/art/age/age_g2_art.gd"
## AGE explosion art (group 2): EXPLOS01 is morphed into EXPLOS02 by the level scripts (actor 603: morph 915 ->
## 916, then hidden): eight tiny triangles flying out to a 14 m spray of red shards. The remake follows the morph
## frame (WorldObj.set_morph_frame -> set_morph): the shards (hot torn metal, cooling from white to dark red) sit on
## the blended original faces' centres and tumble, a fireball flashes and fades in the first half, a smoke cloud
## grows and darkens, a short-lived light. EXPLOS02 (the end pose, a store template) shows t = 1 (meta fixed_t).

var _src := PackedVector3Array()
var _dst := PackedVector3Array()
var _faces: Array = []
var _t := 0.0
var _morph := 0.0
var _shards: Array = []
var _core: Node3D
var _smoke: Node3D
var _light: OmniLight3D


func _ready() -> void:
	var a := Model3D.load_model("EXPLOS01.3D")
	var b := Model3D.load_model("EXPLOS02.3D")
	if a and b:
		_src = a.vertices
		_dst = b.vertices
		_faces = a.faces
	var d := get_node_or_null("Detail")
	if d:
		for c in d.get_children():
			if String(c.name).begins_with("Shard"):
				_shards.append(c)
		_core = d.get_node_or_null("Core") as Node3D
		_smoke = d.get_node_or_null("Smoke") as Node3D
	_light = get_node_or_null("Flash") as OmniLight3D
	super._ready()
	_morph = float(get_meta("fixed_t", 0.0))
	_pose()


func _animated() -> bool:
	return true


func set_morph(t: float, _s: String, _d: String) -> void:
	_morph = clampf(t, 0.0, 1.0)
	_pose()


func _animate(delta: float) -> void:
	_t += delta
	_pose()


func _pose() -> void:
	if _faces.is_empty():
		return
	var t := _morph
	for i in mini(_shards.size(), _faces.size()):
		var f: PackedInt32Array = _faces[i]
		var c := Vector3.ZERO
		for vi in f:
			var p := _src[vi].lerp(_dst[vi] if vi < _dst.size() else _src[vi], t)
			c += p
		c = c / float(maxi(f.size(), 1)) * Model3D.unit_scale
		var n: Node3D = _shards[i]
		n.position = c
		var spin := (_t * 3.0 + t * 9.0) * (1.0 + float(i) * 0.37)
		n.basis = Basis(Vector3(0.3, 1, 0.2).normalized(), spin + i) * Basis.from_scale(Vector3.ONE * lerpf(0.4, 1.0, minf(1.0, t * 3.0)))
	if _core:
		var k := clampf(1.0 - t * 1.8, 0.0, 1.0)
		_core.visible = k > 0.02
		_core.scale = Vector3.ONE * maxf(0.05, (0.3 + 2.5 * minf(1.0, t * 4.0)) * k)
	if _smoke:
		_smoke.visible = t > 0.05
		_smoke.scale = Vector3.ONE * maxf(0.05, 0.4 + 3.2 * t)
		_smoke.rotation.y = _t * 0.1
	if _light:
		_light.light_energy = 4.0 * clampf(1.0 - t * 2.0, 0.0, 1.0)
		_light.visible = _classic != 1 and _light.light_energy > 0.05
