extends "res://scripts/art/age/age_g2_art.gd"
## Animated AGE polygon-model art (group 2): the root of age_g2_art.gd plus moving parts, a morph, and the
## gameplay's state for polygon Beings (CERBER). Parts are found under the root by meta:
##   "anim": "spin" (about local Y, meta "speed" rad/s), "scan" (yaw sine, "amp" rad, "speed"), "bob" (y sine,
##            "amp" m), "roll" (about local Z), "pump" (y offset sine), "flicker" (visibility, ~3 Hz random)
##   "wind": scaled 0..1 with the Being's wind-up (AgeCombat.anim_state = its attack state while the fire delay
##           runs), hidden when idle; "glow": hidden once dead.
## Morph (WorldObj.set_morph_frame -> set_morph): a child "Big" = the destination model's art: the small art
## grows box-to-box towards it and they swap at half way (FLYMEC01 -> FLYMEC02). Death (the record's hp 0): the
## Detail sags and tilts over ~1 s and stays. Parts animate only within `ANIM_RANGE` of the camera.

const ANIM_RANGE := 90.0

var _parts: Array = []
var _rest := {}
var _t := 0.0
var _seed := 0.0
var _combat: Object = null
var _obj: Object = null
var _looked := 0
var _dead := 0.0
var _wind := 0.0
var _detail: Node3D
var _big: Node3D
var _detail_rest := Transform3D.IDENTITY
var _morph := 0.0
## Preview override: {"wind": 0..1, "dead": 0..1, "t": s}.
var pose_override := {}


func _ready() -> void:
	_detail = get_node_or_null("Detail") as Node3D
	_big = get_node_or_null("Big") as Node3D
	if _detail:
		_detail_rest = _detail.transform
	_collect(self)
	_seed = fmod(absf(global_position.x * 0.37 + global_position.z * 0.61), 50.0) if is_inside_tree() else 0.0
	super._ready()
	if _big:
		_big.visible = false


func _animated() -> bool:
	return true


func _collect(n: Node) -> void:
	for c in n.get_children():
		if c is Node3D and (c.has_meta("anim") or c.has_meta("wind") or c.has_meta("glow")):
			_parts.append(c)
			_rest[c] = (c as Node3D).transform
		_collect(c)


func _look_changed(on: bool) -> void:
	if _big:
		_big.visible = not on and _morph >= 0.5
		if _detail:
			_detail.visible = not on and _morph < 0.5


## WorldObj.set_morph_frame: t 0..1 from this model to `dst` (the classic look draws the blended original).
func set_morph(t: float, _src: String, _dst: String) -> void:
	_morph = clampf(t, 0.0, 1.0)
	if _big == null or _detail == null:
		return
	var a: AABB = _big.get_meta("src_box", AABB())
	var b: AABB = _big.get_meta("dst_box", AABB())
	if a.size == Vector3.ZERO or b.size == Vector3.ZERO:
		return
	var s := Vector3(b.size.x / a.size.x, b.size.y / a.size.y, b.size.z / a.size.z)
	var e := ease(_morph, -1.6)
	if _morph < 0.5:
		var sc := Vector3.ONE.lerp(s, e)
		var c := a.get_center().lerp(b.get_center(), e)
		_detail.transform = Transform3D(Basis.from_scale(sc), c - a.get_center() * sc)
	else:
		var inv := Vector3(1.0 / s.x, 1.0 / s.y, 1.0 / s.z)
		var sc2 := inv.lerp(Vector3.ONE, e)
		var c2 := a.get_center().lerp(b.get_center(), e)
		_big.transform = Transform3D(Basis.from_scale(sc2), c2 - b.get_center() * sc2)
	if _classic != 1:
		_detail.visible = _morph < 0.5
		_big.visible = _morph >= 0.5


func _animate(delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam and cam.global_position.distance_squared_to(global_position) > ANIM_RANGE * ANIM_RANGE:
		return
	_t += delta
	_state(delta)
	var t := _t + _seed
	var alive := 1.0 - _dead
	for p: Node3D in _parts:
		var r: Transform3D = _rest[p]
		var kind := String(p.get_meta("anim", ""))
		var sp := float(p.get_meta("speed", 1.0))
		var amp := float(p.get_meta("amp", 0.3))
		match kind:
			"spin":
				p.transform = Transform3D(r.basis * Basis(Vector3.UP, t * sp * alive), r.origin)
			"scan":
				p.transform = Transform3D(r.basis * Basis(Vector3.UP, amp * sin(t * sp) * alive * (1.0 - _wind)), r.origin)
			"roll":
				p.transform = Transform3D(r.basis * Basis(Vector3.FORWARD, amp * sin(t * sp) * alive), r.origin)
			"bob", "pump":
				p.transform = Transform3D(r.basis, r.origin + Vector3(0, amp * sin(t * sp) * alive, 0))
			"flicker":
				p.visible = alive > 0.5 and fposmod(sin(t * 13.0 + _seed) + sin(t * 7.3), 2.0) > 0.4
		if p.has_meta("wind"):
			var w := _wind * alive
			p.visible = w > 0.02
			p.scale = Vector3.ONE * maxf(0.05, w * (1.0 + 0.12 * sin(t * 31.0)))
		if p.has_meta("glow"):
			p.visible = _dead < 0.5
	if _detail and _dead > 0.0 and _big == null:
		var d := ease(_dead, 0.5)
		_detail.transform = _detail_rest * Transform3D(Basis(Vector3.RIGHT, 0.45 * d) * Basis(Vector3.FORWARD, 0.25 * d), Vector3(0, -0.15 * d, 0))


func _state(delta: float) -> void:
	if not pose_override.is_empty():
		_wind = float(pose_override.get("wind", 0.0))
		_dead = float(pose_override.get("dead", 0.0))
		_t = float(pose_override.get("t", _t))
		return
	if _combat == null:
		_find_combat()
	if _combat == null or _obj == null:
		return
	var rec: Dictionary = _combat.npc_of(_obj.index)
	if rec.is_empty():
		rec = _combat.creature_of(_obj.index)
	if rec.is_empty():
		return
	var st: int = _combat.anim_state(_obj)
	var w_on := st != 0 and int(rec.get("rt_fire_delay", 0)) != 0
	_wind = lerpf(_wind, 1.0 if w_on else 0.0, clampf(delta * 8.0, 0.0, 1.0))
	if int(rec.get("hp", 1)) == 0:
		_dead = minf(1.0, _dead + delta)


func _find_combat() -> void:
	_looked += 1
	if _looked > 300 and _looked % 120 != 0:
		return
	var n := get_parent()
	var idx := -1
	while n:
		if idx < 0 and n.has_meta("obj_index"):
			idx = int(n.get_meta("obj_index"))
		var g = n.get("gameplay") if "gameplay" in n else null
		if g != null and g.get("combat") != null:
			_combat = g.combat
			break
		n = n.get_parent()
	if _combat == null or idx < 0:
		_combat = null
		return
	var w = _combat.get("world")
	if w and idx < w.objects.size():
		_obj = w.objects[idx]
