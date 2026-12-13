extends RefCounted
## The logic behind the group-3 AGE art roots (age_g3_art.gd on polygon roots, age_g3_sprite.gd on sprite roots,
## a SpriteBillboard): look switch, door-art morphs, Beings / creatures animation. See age_g3_art.gd.

var root: Node3D


func _init(r: Node3D) -> void:
	root = r


const STATES := ["idle", "move", "attack", "hit", "death"]

var classic := false
var state := "idle"
var _detail: Node3D
var _classic_node: Node3D
var _remake_extras: Array = []
var _focal := -1.0
# morph rig
var _morph_parts: Array = []      # [node, base Transform3D, spec]
var _morph_t := -1.0
# being rig
var _kind := ""
var _parts: Array = []            # [node, base Transform3D, role, phase, side]
var _host = null
var _obj_index := -1
var _last_hp := -1
var _hit_t := 9.0
var _death_t := -1.0
var _fire_t := 9.0
var _last_delay := 0
var _last_pos := Vector3.INF
var _speed := 0.0
var _walk := 0.0
var _time := 0.0
var _forced := ""
var _forced_t := 0.0
var _seed := 0.0
var _looked := 0


func ready() -> void:
	root.add_to_group("age_art")
	_detail = root.get_node_or_null("Detail")
	for c in root.get_children():
		if c != _detail and c.get_meta("remake_only", false):
			_remake_extras.append(c)
	if root.get_meta("morph_pair", []).size() == 2 and _detail:
		_collect(_detail, true)
		_pose_morph(float(root.get_meta("morph_rest", 0)))
	_kind = String(root.get_meta("being", ""))
	if _kind != "" and _detail:
		_collect(_detail, false)
		_seed = float(hash(root.get_instance_id()) % 1000) * 0.0137
	set_classic_look(SpriteBillboard.classic)
	# one frame to read the level's focal (sprite art), the item check (MERDOS); every frame for Beings
	root.set_process(true)


## F2: the original model (classic) or the remake art.
func set_classic_look(on: bool) -> void:
	classic = on
	if root.is_class("VisualInstance3D"):
		root.set("layers", 1 if on else 0)
		if on and root.get("material_override") == null and Model3D.vga_material != null:
			root.set("material_override", Model3D.vga_material)  # a node the host did not dress (spawned copies)
	if on and _classic_node == null and not (root is SpriteBillboard) and root.get_meta("sprite", false) and not root.get_meta("hidden_marker", false):
		var m := Model3D.load_model(String(root.get_meta("model", root.name)) + ".3D")
		if m and m.is_sprite():
			_classic_node = SpriteBillboard.create(m)
			_classic_node.name = "Classic"
			root.add_child(_classic_node)
	if _detail:
		# "art_suppressed": the remake draws something else in its place (AgeStreetLamps: the road plants as lamps)
		_detail.visible = not on and not root.get_meta("_item_hidden", false) and not root.get_meta("art_suppressed", false)
	if _classic_node:
		_classic_node.visible = on
		_classic_node.set_process(on)
	for c in _remake_extras:
		c.visible = not on


func process(delta: float) -> void:
	if _focal != SpriteBillboard.focal and root.get_meta("sprite", false) and _detail:
		_focal = SpriteBillboard.focal
		var s := 200.0 / maxf(_focal, 1.0)
		_detail.scale = Vector3.ONE * s
	if root.get_meta("item_only", false) and _looked == 0:
		_looked = 1
		var body := root.get_parent()
		var id := -1
		if body and body.has_meta("obj_index"):
			var wl := body.get_parent()
			if wl and "objects" in wl:
				var i := int(body.get_meta("obj_index"))
				if i >= 0 and i < wl.objects.size():
					id = (wl.objects[i] as WorldObj).id
		root.set_meta("_item_hidden", id >= 0 and id < 800)   # a placed marker, not the item: draws nothing, as the original
		set_classic_look(classic)
	if _kind == "":
		if not (root is SpriteBillboard):
			root.set_process(false)
		return
	_animate(delta)


# ------------------------------------------------------------------ door-art mode

func _collect(n: Node, morph: bool) -> void:
	for c in n.get_children():
		if c is Node3D:
			if morph and (c.has_meta("morph") or String(c.get_meta("role", "")) == "morph_glow"):
				_morph_parts.append([c, c.transform, c.get_meta("morph", {}), String(c.get_meta("role", ""))])
			elif not morph and c.has_meta("role"):
				_parts.append([c, c.transform, String(c.get_meta("role")), float(c.get_meta("phase", 0.0)),
					float(c.get_meta("side", 0.0))])
		_collect(c, morph)


func set_morph(t: float, src: String, _dst: String) -> void:
	var pair: Array = root.get_meta("morph_pair", [])
	if pair.size() == 2 and src.get_basename().to_upper() == String(pair[1]):
		t = 1.0 - t
	_pose_morph(t)


func _pose_morph(t: float) -> void:
	if is_equal_approx(t, _morph_t):
		return
	_morph_t = t
	for p in _morph_parts:
		var node: Node3D = p[0]
		var base: Transform3D = p[1]
		var spec: Dictionary = p[2]
		if p[3] == "morph_glow":
			node.visible = t > 0.02
			node.scale = Vector3.ONE * clampf(t, 0.02, 1.0)
			continue
		var span: Vector2 = spec.get("span", Vector2(0, 1))
		var u := clampf((t - span.x) / maxf(span.y - span.x, 0.0001), 0.0, 1.0)
		u = ease(u, float(spec.get("ease", -1.6)))
		var r: Vector3 = spec.get("rot", Vector3.ZERO) * u
		var s: Vector3 = Vector3.ONE.lerp(spec.get("scale", Vector3.ONE), u)
		var mv: Vector3 = spec.get("move", Vector3.ZERO) * u
		node.transform = Transform3D(base.basis * Basis.from_euler(r).scaled(s), base.origin + mv)


# ------------------------------------------------------------------ Beings / creatures

## Previews / screenshots: pose `s` (idle, move, attack, hit, death) at phase t (attack 0..1 wind-up, 1..2 shot).
func set_anim_state(s: String, t := 0.5) -> void:
	_forced = s
	_forced_t = t
	_apply(s, t, 1.3)


func _find_host() -> void:
	var body := root.get_parent()
	if body == null or not body.has_meta("obj_index"):
		return
	_obj_index = int(body.get_meta("obj_index"))
	var n := body.get_parent()
	while n and not ("gameplay" in n):
		n = n.get_parent()
	_host = n


func _record() -> Dictionary:
	if _host == null:
		if _looked > 30:
			return {}
		_looked += 1
		_find_host()
	if _host == null or _host.gameplay == null or _host.gameplay.combat == null:
		return {}
	var c: AgeCombat = _host.gameplay.combat
	var r := c.npc_of(_obj_index)
	if r.is_empty():
		r = c.creature_of(_obj_index)
	return r


func _animate(delta: float) -> void:
	if classic or not root.is_visible_in_tree():
		return
	_time += delta
	if _forced != "":
		_apply(_forced, _forced_t, _time)
		return
	var cam := root.get_viewport().get_camera_3d()
	var p := root.global_position
	var far := cam != null and cam.global_position.distance_squared_to(p) > 90.0 * 90.0
	if _last_pos != Vector3.INF:
		var v := Vector2(p.x - _last_pos.x, p.z - _last_pos.z).length() / maxf(delta, 0.001)
		if v < 40.0:
			_speed = lerpf(_speed, minf(v, 8.0), clampf(delta * 6.0, 0.0, 1.0))
	_last_pos = p
	var rec := _record()
	var s := "idle"
	var t := 0.0
	if not rec.is_empty():
		var hp := int(rec.get("hp", 1))
		if hp <= 0:
			if _death_t < 0.0:
				_death_t = 0.0 if _last_hp > 0 else 5.0   # killed now: play it; dead before: lying
			_death_t += delta
			_last_hp = hp
			if not far or _death_t < 3.0:
				_apply("death", clampf(_death_t / 1.6, 0.0, 1.0), _time)
			return
		if _last_hp > 0 and hp < _last_hp:
			_hit_t = 0.0
		_last_hp = hp
		var delay := int(rec.get("rt_fire_delay", 0))
		if _last_delay != 0 and delay == 0:
			_fire_t = 0.0
		_last_delay = delay
		if delay != 0:
			s = "attack"
			t = clampf(1.0 - float(delay) / float(AgeCombat.WINDUP), 0.0, 1.0)
		if int(rec.get("rt_freeze", 0)) != 0:
			_hit_t = minf(_hit_t, 0.25)
	_hit_t += delta
	_fire_t += delta
	if _hit_t < 0.5:
		s = "hit"
		t = _hit_t / 0.5
	elif _fire_t < 0.3:
		s = "attack"
		t = 1.0 + _fire_t / 0.3
	elif s == "idle" and _speed > 0.2:
		s = "move"
		t = clampf(_speed / 2.0, 0.25, 1.0)
	if far and Engine.get_process_frames() % 3 != 0:
		return   # far away: a third of the updates
	_apply(s, t, _time)


## Poses the parts for state s at phase t (attack: 0..1 wind-up, 1..2 shot; hit / death 0..1; move: amount).
func _apply(s: String, t: float, time: float) -> void:
	state = s
	var tt := time + _seed
	var dead := s == "death"
	var amt := t if s == "move" else 0.0
	if s == "move":
		_walk += root.get_process_delta_time() * (4.0 + 3.0 * t) if _forced == "" else 0.0
	var walk := _walk if _forced == "" else tt * 6.0
	var wind := clampf(t, 0.0, 1.0) if s == "attack" and t <= 1.0 else 0.0
	var shot := (1.0 - (t - 1.0)) if s == "attack" and t > 1.0 else 0.0
	var hit := sin(clampf(t, 0.0, 1.0) * PI) * (1.0 - t * 0.4) if s == "hit" else 0.0
	var die := ease(clampf(t, 0.0, 1.0), 2.2) if dead else 0.0
	for p in _parts:
		var node: Node3D = p[0]
		var x: Transform3D = p[1]
		var role: String = p[2]
		var ph: float = p[3]
		var side: float = p[4]
		match role:
			"rig":
				x = _rig_pose(x, tt, amt, walk, wind, shot, hit, die, ph)
			"torso":
				x = x.rotated_local(Vector3.RIGHT, -0.04 * sin(tt * 1.6) * (1.0 - die) - 0.12 * amt + 0.18 * wind - 0.2 * shot + 0.25 * hit + 0.35 * die)
				x = x.rotated_local(Vector3.FORWARD, sin(walk * 0.5) * 0.06 * amt + sin(tt * 23.0) * 0.03 * hit)
				if _kind == "caged":
					x = x.rotated_local(Vector3.FORWARD, sin(tt * 0.7) * 0.05 + sin(tt * 9.0) * 0.04 * wind)
			"head":
				var look := sin(tt * 0.55 + ph) * 0.4 * (1.0 - amt * 0.6) * (1.0 - die)
				x = x.rotated_local(Vector3.UP, look)
				x = x.rotated_local(Vector3.RIGHT, -0.15 * wind + 0.3 * hit + 0.55 * die + 0.05 * sin(tt * 1.3))
			"arm":
				var a := sin(walk + (PI if side > 0.0 else 0.0)) * 0.5 * amt
				if _kind == "caged":
					a = -0.3 - 0.35 * wind - 0.2 * sin(tt * 0.9 + ph)
				if _kind == "biker":
					a = 0.0
				a += sin(tt * 1.2 + ph) * 0.05 + 1.3 * wind + 1.7 * shot - 0.4 * hit * (0.5 + 0.5 * sin(tt * 30.0)) - 0.5 * die
				x = x.rotated_local(Vector3.RIGHT, a)
				x = x.rotated_local(Vector3.FORWARD, side * (0.12 * wind + 0.5 * hit + 0.9 * die))
			"fore":
				x = x.rotated_local(Vector3.RIGHT, 0.25 + 0.25 * amt * (0.5 + 0.5 * sin(walk + ph)) + 0.7 * wind - 0.3 * shot + 0.4 * hit - 0.2 * die)
			"leg":
				x = x.rotated_local(Vector3.RIGHT, sin(walk + (PI if side > 0.0 else 0.0)) * 0.55 * amt - 0.7 * die * (1.0 if side < 0 else 0.4))
			"shin":
				x = x.rotated_local(Vector3.RIGHT, -0.75 * amt * maxf(0.0, -cos(walk + (PI if side > 0.0 else 0.0))) - 0.9 * die)
			"gun":
				x = x.rotated_local(Vector3.RIGHT, -0.2 * wind + 0.5 * die)
				x.origin += x.basis.z * 0.07 * shot
				x = x.rotated_local(Vector3.UP, sin(tt * 0.5 + ph) * 0.2 * (1.0 - wind) * (1.0 - die))
			"glow":
				var g := 1.0 + 0.08 * sin(tt * 3.0 + ph) + 0.9 * wind + 0.5 * shot + 0.5 * hit * sin(tt * 40.0)
				node.visible = die < 0.4
				x = Transform3D(x.basis.scaled(Vector3.ONE * maxf(g, 0.05)), x.origin)
			"hover":
				var hv := 1.0 + 0.12 * sin(tt * 11.0 + ph) + amt * 0.35 + 0.3 * wind
				hv *= 1.0 - die
				node.visible = hv > 0.03
				x = Transform3D(x.basis.scaled(Vector3(1.0, maxf(hv, 0.03), 1.0)), x.origin)
			"spin":
				var rate := (3.0 + amt * 8.0 + 6.0 * wind) * (1.0 - die)
				node.set_meta("_spin", float(node.get_meta("_spin", 0.0)) + rate * root.get_process_delta_time())
				x = x.rotated_local(Vector3.UP, float(node.get_meta("_spin", 0.0)) + ph)
			"bell":
				var pulse := sin(tt * (2.2 + amt * 2.0) + ph)
				var k := 1.0 + 0.07 * pulse * (1.0 - die) + 0.12 * wind
				x = Transform3D(x.basis.scaled(Vector3(k, 1.0 / sqrt(k), k)), x.origin)
			"tent":
				var w := sin(tt * (2.2 + amt * 2.0) - ph * 1.7)
				var sw := 0.16 * w * (1.0 - die * 0.7) + 0.3 * amt * sin(walk * 0.5 + ph) * 0.4
				x = x.rotated_local(Vector3.RIGHT, sw * cos(ph) - 0.35 * wind + 0.5 * hit)
				x = x.rotated_local(Vector3.FORWARD, sw * sin(ph) + 0.4 * die * (1.0 if side >= 0 else -1.0))
			"sleg":
				# spider legs: alternate tetrapod gait (phase per leg), lift on swing, splay at death
				var g := walk * 1.6 + ph
				x = x.rotated_local(Vector3.UP, sin(g) * 0.38 * amt * side + sin(tt * 0.8 + ph) * 0.03)
				x = x.rotated_local(Vector3.FORWARD, side * (-maxf(0.0, cos(g)) * 0.35 * amt - 0.25 * wind + 0.3 * hit * sin(tt * 25.0 + ph) - 0.5 * die))
			"knee":
				x = x.rotated_local(Vector3.FORWARD, side * (0.25 * amt * maxf(0.0, cos(walk * 1.6 + ph)) + 0.9 * die))
			"jaw":
				x = x.rotated_local(Vector3.RIGHT, 0.05 + 0.04 * sin(tt * 1.4 + ph) + 0.5 * wind + 0.3 * shot + 0.35 * hit + 0.3 * die)
			"chain":
				x = x.rotated_local(Vector3.FORWARD, sin(tt * 1.1 + ph) * 0.06 + sin(tt * 8.0 + ph) * 0.08 * wind)
		node.transform = x


## The whole body: idle bob, walk bounce, lunge during the wind-up, recoil, fall at death (per kind).
func _rig_pose(x: Transform3D, tt: float, amt: float, walk: float, wind: float, shot: float, hit: float, die: float, ph: float) -> Transform3D:
	match _kind:
		"humanoid", "caged":
			x.origin.y += sin(tt * 1.6 + ph) * 0.008 + absf(sin(walk)) * 0.04 * amt - 0.05 * wind
			x = x.rotated_local(Vector3.RIGHT, -0.06 * amt + 0.1 * wind - 0.12 * shot + 0.2 * hit)
			x.origin.z += 0.12 * hit
			if die > 0.0:
				x = x.rotated_local(Vector3.RIGHT, 1.45 * die)
				x.origin.y -= 0.1 * die
				x.origin.z += 0.25 * die
		"biker":
			x.origin.y += sin(tt * 2.1 + ph) * 0.04 * (1.0 - die) - 0.32 * die
			x = x.rotated_local(Vector3.RIGHT, -0.12 * amt + 0.06 * wind - 0.08 * shot + 0.2 * hit + 0.25 * die)
			x = x.rotated_local(Vector3.FORWARD, sin(tt * 0.8 + ph) * 0.05 + sin(tt * 27.0) * 0.06 * hit + 0.5 * die)
		"jelly":
			x.origin.y += sin(tt * 1.1 + ph) * 0.12 * (1.0 - die) - 0.6 * die + 0.08 * wind
			x = x.rotated_local(Vector3.FORWARD, sin(tt * 0.7 + ph) * 0.08 + 0.25 * hit + 1.2 * die)
			x = x.rotated_local(Vector3.RIGHT, -0.25 * amt + 0.15 * wind)
		"spider":
			x.origin.y += sin(tt * 1.9 + ph) * 0.01 + absf(sin(walk * 1.6)) * 0.03 * amt - 0.08 * wind - 0.12 * die
			x = x.rotated_local(Vector3.RIGHT, 0.18 * wind - 0.12 * shot + 0.15 * hit)
			x = x.rotated_local(Vector3.FORWARD, sin(tt * 30.0) * 0.05 * hit + 2.9 * die)   # rolls onto its back
			x.origin.y += 0.2 * sin(die * PI)
	return x
