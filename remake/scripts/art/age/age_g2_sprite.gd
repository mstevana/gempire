extends SpriteBillboard
## Root script of an AGE sprite-model art replacement (group 2 of the AGE art pass: the Beings CHEFSOLD, DOUANIER,
## DOUANE2, FOURBE, FOURBE2, the creatures CRABE, CRABE2, CLOPORT, CRAPAUD, ESCARGO, FISH, FISH2, the plants /
## crystals CHARDON, CRISTAU, the countdown digit COMREB and the flak burst DCA1; saved by age_g2_save.gd).
## The original has no geometry for these, only pre-drawn distance frames.
##
##   <NAME> (Node3D, this script = a SpriteBillboard)   no mesh: no collision (as the original sprite)
##     Detail (Node3D)                                    the 3D remake: part MeshInstance3Ds named by role
##     Frame (Sprite3D, made at load, not saved)          the original frames (SpriteBillboard)
##
## Classic look (F2, `SpriteBillboard.classic`): exactly the SpriteBillboard (frames by view depth, the render
## hook's animation frame `frame0`, hidden during the missile flight); the 3D model is hidden. Remake look: the 3D
## model (also hidden while `hidden_all`), the billboard hidden.
##
## rig "creature" (default): animation from the gameplay (AgeCombat, found on the host ancestor; its record of
## this object):
##   idle    breathing, looking around, part sway (always; frozen while dead, a tremble while stunned)
##   move    measured from the node's own motion (the host draws Beings / creatures between ticks)
##   windup  AgeCombat.anim_state(o) is the record's attack state while its fire delay runs (the 10-tick wind-up
##           before the hit-scan shot): claws / arms raised, jaw open, charge glow
##   attack  the strike right after the wind-up (~0.3 s)
##   hit     the record's hp dropping: a recoil of ~0.45 s
##   death   hp 0: a collapse, legs curled, kept for good
## Roles (node name prefix or meta "role"): Body, Head, Jaw, ArmL, ArmR, LegL, LegR (bipeds), Leg (many legs:
## metas "phase" 0..1, "side" -1 / 1), Claw (pincer: opens about local Y), Stalk (eye stalks, antennae), Tent
## (fins, frills), Tail, Hover (bob), Spin, Charge (wind-up glow), Glow (off at death).
## rig "digit" (COMREB): seven segment parts Seg0..Seg6 lit for the digit the level script shows (the actor's
## sprite frame, op 0x2B: frames 59..68 = 0..9). rig "flak" (DCA1): the burst grows with the script's frames 5..10.
## rig "static": plants / crystals (sway only). The Detail turns smoothly towards the object's heading (the
## gameplay turns it up to 12 degrees a tick). Built facing -Z (the original's forward axis).

const SEG := [0b1111110, 0b0110000, 0b1101101, 0b1111001, 0b0110011, 0b1011011, 0b1011111, 0b1110000, 0b1111111, 0b1111011]

@export var art_model := "":
	set(v):
		art_model = v
		_fill()
@export var rig := "creature"
@export var idle_style := 0
## Walkers keep their feet on the ground (y = 0 of the level) while the object hovers (the gameplay lifts Beings
## and creatures 5 units, and up to the eye near the player).
@export var ground_lock := false
## Size of the remake relative to the frames: built for focal 200, scaled by 200 / focal (M1_01: 250).
@export var build_focal := 200.0

var detail: Node3D
var _rest := {}
var _parts := {}
var _t := 0.0
var _seed := 0.0
var _last_pos := Vector3.INF
var _speed := 0.0
var _move := 0.0
var _wind := 0.0
var _strike := 0.0
var _hit := 0.0
var _dead := 0.0
var _dead_on := false
var _stun := 0.0
var _hp := -1
var _was_wind := false
var _combat: Object = null
var _obj: Object = null
var _actors: Object = null
var _looked := 0
var _focal_used := -1.0
var _yaw := INF
var _frame := -1
## Preview override: {"move", "wind", "strike", "hit", "dead", "stun": 0..1, "t": s, "frame": n}.
var pose_override := {}


func _fill() -> void:
	if art_model == "" or not slots.is_empty():
		return
	var m := Model3D.load_model(art_model + ".3D")
	if m == null:
		return
	model_name = art_model.to_upper()
	draw_limit = int(m.sprite.get("draw_limit", -1))
	var info: Dictionary = SpriteBillboard._sprites().get(m.name.to_upper(), {})
	for f in info.get("frames", []):
		if not f is Dictionary or int(f.get("frame", -1)) < 0 or String(f.get("png", "")) == "":
			continue
		var sz: Array = f.get("size", [1, 1])
		slots.append({"dist": int(f.get("max_depth", 0)), "png": Game.data("sprites/" + String(f.png)),
			"size": Vector2(sz[0], sz[1]), "slot": int(f.get("slot", 0)), "frame": int(f.get("frame", -1))})
	if sprite == null:
		sprite = Sprite3D.new()
		sprite.name = "Frame"
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.shaded = false
		sprite.double_sided = true
		add_child(sprite)
	if not slots.is_empty():
		_set_slot(0)


func _ready() -> void:
	if sprite == null:
		_fill()
	if slots.is_empty():
		world_px = Model3D.unit_scale
	else:
		super._ready()
	detail = get_node_or_null("Detail") as Node3D
	_seed = fmod(absf(global_position.x * 0.731 + global_position.z * 0.377), 100.0) if is_inside_tree() else 0.0
	if detail:
		_collect(detail)
	_apply_look()


func _collect(n: Node) -> void:
	for c in n.get_children():
		if c is Node3D:
			_rest[c] = (c as Node3D).transform
			var role := String(c.get_meta("role", _role_of(String(c.name))))
			if role != "":
				if not _parts.has(role):
					_parts[role] = []
				_parts[role].append(c)
			_collect(c)


static func _role_of(n: String) -> String:
	for r in ["Body", "Head", "Jaw", "ArmL", "ArmR", "LegL", "LegR", "Leg", "Claw", "Stalk", "Tent", "Tail", "Spin",
			"Charge", "Glow", "Hover", "Seg", "Burst"]:
		if n.begins_with(r):
			return r
	return ""


var _forced := false


## Measurement / comparison: the remake-look billboard of the original frames instead of the 3D remake.
func force_original(on: bool) -> void:
	_forced = on
	_apply_look()


func _apply_look() -> void:
	if sprite == null:
		return
	if not slots.is_empty():
		super._apply_look()
	if not classic and not _forced:
		sprite.visible = false
	if detail:
		detail.visible = not classic and not hidden_all and not _forced


func _process(delta: float) -> void:
	if not slots.is_empty():
		super._process(delta)
	if classic or detail == null or _forced:
		return
	detail.visible = not hidden_all
	if hidden_all:
		return
	if SpriteBillboard.focal != _focal_used:
		_focal_used = SpriteBillboard.focal
		detail.scale = Vector3.ONE * clampf(build_focal / maxf(_focal_used, 1.0), 0.5, 2.0)
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(global_position) > 120.0 * 120.0 and pose_override.is_empty():
		return
	_t += delta
	match rig:
		"digit":
			_digit()
		"flak":
			_flak()
		"static":
			_sway()
		_:
			_track(delta)
			_turn(delta)
			_animate()


## Shot tools: show the digit / burst of sprite frame n.
func set_frame(n: int) -> void:
	pose_override["frame"] = n


# ------------------------------------------------------------------ gameplay state

func _find() -> void:
	_looked += 1
	if _looked > 600 and _looked % 60 != 0:
		return
	var n := get_parent()
	var idx := -1
	while n:
		if idx < 0 and n.has_meta("obj_index"):
			idx = int(n.get_meta("obj_index"))
		if _actors == null and "actors" in n:
			var a = n.get("actors")
			if a != null and "sprite_frames" in a:
				_actors = a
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


func _track(delta: float) -> void:
	var p := global_position
	if _last_pos != Vector3.INF and delta > 0.0:
		var v := Vector2(p.x - _last_pos.x, p.z - _last_pos.z).length() / delta
		_speed = lerpf(_speed, minf(v, 6.0), clampf(delta * 6.0, 0.0, 1.0))
	_last_pos = p
	var k := clampf(delta * 8.0, 0.0, 1.0)
	if not pose_override.is_empty():
		_move = float(pose_override.get("move", 0.0))
		_wind = float(pose_override.get("wind", 0.0))
		_strike = float(pose_override.get("strike", 0.0))
		_hit = float(pose_override.get("hit", 0.0))
		_dead = float(pose_override.get("dead", 0.0))
		_stun = float(pose_override.get("stun", 0.0))
		_t = float(pose_override.get("t", _t))
		return
	if _combat == null:
		_find()
	var wind_on := false
	if _combat and _obj:
		var rec: Dictionary = _combat.npc_of(_obj.index)
		if rec.is_empty():
			rec = _combat.creature_of(_obj.index)
		if not rec.is_empty():
			var hp := int(rec.get("hp", 1))
			if _hp >= 0 and hp < _hp:
				_hit = 1.0
			_hp = hp
			if hp == 0:
				_dead_on = true
			var st: int = _combat.anim_state(_obj)
			wind_on = st != 0 and int(rec.get("rt_fire_delay", 0)) != 0
			_stun = lerpf(_stun, 1.0 if int(rec.get("rt_freeze", 0)) > 0 else 0.0, k)
	if _was_wind and not wind_on and not _dead_on:
		_strike = 1.0
	_was_wind = wind_on
	_move = lerpf(_move, clampf(_speed / 1.2, 0.0, 1.0), clampf(delta * 5.0, 0.0, 1.0))
	_wind = lerpf(_wind, 1.0 if wind_on else 0.0, k)
	_strike = maxf(0.0, _strike - delta / 0.3)
	_hit = maxf(0.0, _hit - delta / 0.45)
	if _dead_on:
		_dead = minf(1.0, _dead + delta / 1.1)


## The gameplay turns the object in 12-degree steps a tick: the Detail eases towards the object's heading.
func _turn(delta: float) -> void:
	var gy := global_transform.basis.get_euler().y
	if _yaw == INF:
		_yaw = gy
	_yaw = lerp_angle(_yaw, gy, clampf(delta * 7.0, 0.0, 1.0))
	if _dead > 0.0:
		return
	detail.rotation.y = wrapf(_yaw - gy, -PI, PI)


# ------------------------------------------------------------------ pose

func _r(n: Node3D) -> Transform3D:
	return _rest.get(n, n.transform)


func _set_rot(n: Node3D, euler: Vector3, offset := Vector3.ZERO, scl := Vector3.ONE) -> void:
	var r := _r(n)
	n.transform = Transform3D(r.basis * Basis.from_euler(euler).scaled(scl), r.origin + offset)


func _animate() -> void:
	var t := _t + _seed
	var alive := 1.0 - _dead
	var tremble := _stun * alive * 0.03 * sin(t * 47.0)
	var idle := alive * (1.0 - 0.5 * _move) * (1.0 - 0.8 * _stun)
	var gait := t * (5.0 + 3.0 * _move)
	var hit_k := sin(clampf(_hit, 0.0, 1.0) * PI)
	var strike_k := sin(clampf(_strike, 0.0, 1.0) * PI)
	# whole body: bob, lean into the motion / the strike, recoil, collapse
	var bob := 0.0
	if idle_style == 1:
		bob = alive * (0.05 * sin(t * 1.6) + 0.02 * sin(t * 3.7))
	else:
		bob = alive * _move * 0.03 * absf(sin(gait))
	var lean := alive * (0.06 * _move + 0.1 * _wind + 0.25 * strike_k) - 0.3 * hit_k * alive
	var roll := alive * (_move * 0.04 * sin(gait * 0.5)) + tremble
	var sink := 0.0
	var fall := 0.0
	if _dead > 0.0:
		var d := ease(_dead, 0.6)
		fall = d * (0.35 if idle_style == 0 else 1.2)
		sink = -d * (0.3 if idle_style == 1 else 0.08)
	var sc := detail.scale
	var yr := detail.rotation.y
	detail.transform = Transform3D(Basis(Vector3.UP, yr) * Basis.from_euler(Vector3(-lean, 0.0, roll + fall)),
		Vector3(0, bob + sink - (clampf(global_position.y, 0.0, 1.5) if ground_lock else 0.0), 0.06 * hit_k * alive - 0.08 * strike_k * alive)).scaled_local(sc)
	for n: Node3D in _parts.get("Body", []):
		var br := 1.0 + idle * 0.02 * sin(t * 1.9) + 0.04 * _wind * alive
		_set_rot(n, Vector3(0.04 * _wind, 0, tremble), Vector3.ZERO, Vector3(1.0 + 0.4 * (br - 1.0), br, 1.0 + 0.4 * (br - 1.0)))
	for n: Node3D in _parts.get("Head", []):
		var look := idle * (0.35 * sin(t * 0.37) * sin(t * 0.17 + 1.3)) * (1.0 - _wind)
		var nod := idle * 0.06 * sin(t * 0.8) + alive * (0.12 * _wind - 0.25 * hit_k) + _dead * 0.4
		_set_rot(n, Vector3(-nod, look, 0.0))
	for n: Node3D in _parts.get("Jaw", []):
		var open := alive * (0.05 * (0.5 + 0.5 * sin(t * 0.83)) + 0.4 * _wind + 0.5 * strike_k + 0.3 * hit_k) + 0.25 * _dead
		_set_rot(n, Vector3(open, 0, 0))
	for side in ["ArmL", "ArmR"]:
		var s := -1.0 if side == "ArmL" else 1.0
		for n: Node3D in _parts.get(side, []):
			var swing := alive * (_move * 0.45 * sin(gait + (PI if s > 0 else 0.0)) + idle * 0.05 * sin(t * 1.3 + s))
			var raise_ := alive * (_wind * 1.0 - strike_k * 0.4 + hit_k * 0.5)
			_set_rot(n, Vector3(swing - raise_, 0.0, s * (0.06 * idle * sin(t * 0.9) + 0.3 * _wind * alive + 0.4 * _dead)))
	for side in ["LegL", "LegR"]:
		var s2 := -1.0 if side == "LegL" else 1.0
		for n: Node3D in _parts.get(side, []):
			_set_rot(n, Vector3(alive * _move * 0.5 * sin(gait + (PI if s2 > 0 else 0.0)) - _dead * 0.3, 0, 0))
	for n: Node3D in _parts.get("Leg", []):
		var ph := float(n.get_meta("phase", 0.0)) * TAU
		var sd := float(n.get_meta("side", 1.0))
		var step := sin(gait + ph)
		var swing := alive * (_move * 0.35 * step + idle * 0.03 * sin(t * 1.1 + ph))
		var lift := alive * _move * 0.25 * maxf(0.0, cos(gait + ph)) + _dead * 0.9 - hit_k * 0.15 * alive
		_set_rot(n, Vector3(0.0, swing, sd * lift))
	for n: Node3D in _parts.get("Claw", []):
		var open := alive * (0.1 + 0.08 * sin(t * 1.7 + float(n.get_meta("phase", 0.0)) * 3.0) + 0.5 * _wind - 0.5 * strike_k) + 0.2 * _dead
		_set_rot(n, Vector3(0, float(n.get_meta("side", 1.0)) * maxf(0.0, open), 0))
	var i := 0
	for n: Node3D in _parts.get("Stalk", []):
		var a := float(i) * 1.7
		var sway := (0.2 * idle + 0.06) * alive
		var retract := 0.6 * hit_k + 0.9 * _dead
		_set_rot(n, Vector3(sway * sin(t * 1.4 + a) + retract * 0.6 - _wind * 0.3 * alive, 0.0, sway * cos(t * 1.1 + a * 1.3)),
			Vector3.ZERO, Vector3.ONE * (1.0 - 0.25 * retract))
		i += 1
	i = 0
	for n: Node3D in _parts.get("Tent", []):
		var a2 := float(i) * 2.3
		var w := alive * (0.15 + 0.3 * _move + 0.25 * _wind)
		_set_rot(n, Vector3(w * sin(t * (2.2 + 2.5 * _move) + a2) + 0.5 * _dead, 0.0, 0.5 * w * cos(t * 1.7 + a2)))
		i += 1
	for n: Node3D in _parts.get("Tail", []):
		_set_rot(n, Vector3(0.05 * alive * sin(t * 1.3), alive * (0.25 * sin(t * (1.5 + 3.0 * _move)) + 0.1 * hit_k), 0.0))
	for n: Node3D in _parts.get("Spin", []):
		_set_rot(n, Vector3(0.0, t * 0.8 * alive, 0.0))
	for n: Node3D in _parts.get("Charge", []):
		var c := alive * clampf(maxf(_wind, strike_k), 0.0, 1.0)
		n.visible = c > 0.02
		_set_rot(n, Vector3.ZERO, Vector3.ZERO, Vector3.ONE * maxf(0.05, c * (1.0 + 0.15 * sin(t * 30.0))))
	for n: Node3D in _parts.get("Glow", []):
		n.visible = _dead < 0.6
	for n: Node3D in _parts.get("Hover", []):
		_set_rot(n, Vector3(0.0, 0.0, alive * 0.03 * sin(t * 1.9)), Vector3(0, alive * 0.03 * sin(t * 2.4), 0))


func _sway() -> void:
	var t := _t + _seed
	detail.rotation = Vector3(0.025 * sin(t * 0.7), detail.rotation.y, 0.02 * sin(t * 0.53 + 1.0))
	var i := 0
	for n: Node3D in _parts.get("Stalk", []) + _parts.get("Tent", []):
		var a := float(i) * 1.9
		_set_rot(n, Vector3(0.06 * sin(t * 1.1 + a), 0.0, 0.05 * cos(t * 0.9 + a)))
		i += 1


# ------------------------------------------------------------------ frame-driven (script sprite frames, op 0x2B)

func _script_frame() -> int:
	if pose_override.has("frame"):
		return int(pose_override.frame)
	if _actors == null and _looked < 600:
		_find()
	if _actors:
		return int(_actors.sprite_frames.get(model_name, slots[0].get("frame", -1) if not slots.is_empty() else -1))
	return int(slots[0].get("frame", -1)) if not slots.is_empty() else -1


func _digit() -> void:
	var f := _script_frame()
	if f == _frame:
		return
	_frame = f
	var d := clampi(f - 59, 0, 9) if f >= 59 and f <= 68 else 9
	for n: Node3D in _parts.get("Seg", []):
		var si := int(n.get_meta("seg", 0))
		var on: bool = (SEG[d] >> (6 - si)) & 1 == 1
		n.visible = on if n.has_meta("lit") else not on
	_sway_none()


func _sway_none() -> void:
	pass


## DCA1: the burst grows through the script's frames 5..10 (order 5, 6, 7, 8, 10, 9); the fire core fades as the
## smoke grows; the object itself is shown / hidden by the script.
func _flak() -> void:
	var f := _script_frame()
	var ph := {5: 0.12, 6: 0.3, 7: 0.48, 8: 0.66, 10: 0.84, 9: 1.0}.get(f, 0.5) as float
	var t := _t + _seed
	for n: Node3D in _parts.get("Burst", []):
		var kind := String(n.get_meta("burst", "fire"))
		var s := 0.3 + 1.0 * ph if kind == "smoke" else (0.6 + 0.6 * ph) * (1.0 - 0.6 * ph)
		n.visible = kind == "smoke" or ph < 0.9
		_set_rot(n, Vector3(0.0, t * 0.4, 0.0), Vector3(0, 0.15 * ph if kind == "smoke" else 0.0, 0), Vector3.ONE * maxf(0.05, s * (1.0 + 0.05 * sin(t * 23.0))))
