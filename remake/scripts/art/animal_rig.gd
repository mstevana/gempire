extends MeshInstance3D
## Runtime driver of an animal built by animal_art.gd. The root keeps the (invisible) merged blockout;
## the `Detail` child is animated by shaders/creature.gdshader through per-instance uniforms set here.
##
## By default the rig measures its own world motion every frame (ai/animals.gd moves the whole creature):
## horizontal speed -> stride phase, vertical motion -> hop tuck / wing beat. Optional controls:
##   set_motion(speed_m_s, flying)   override the measured speed (e.g. previews); call set_motion(-1) to go back to auto
##   attack()                        head lunge (the original TETE second key) with open jaw
##   set_frozen(true)                stop every motion (dead / paralysed); false resumes

var detail: MeshInstance3D
var kind := "walk"          # walk (PATTES) | hop (PIEDS) | wings (AILES)
var dip_amount := 0.6       # head dip of the original second key (radians, + = nose down)
var gait := 0                # behaviour_mode (0 wander, 1 zig-zag, 2 hop, 3 straight, 4 still)
var combo := ""

var speed := 0.0            # smoothed horizontal speed, m/s (read-only)
var vspeed := 0.0           # smoothed vertical speed, m/s (read-only)
var flying := false

var _override := -1.0
var _frozen := false
var _last := Vector3.ZERO
var _has_last := false
var _phase := 0.0
var _flap := 0.0
var _flap_amt := 0.0
var _tuck := 0.0
var _ground := INF
var _lunge := 0.0
var _graze := 0.0
var _graze_wait := 4.0
var _idle := 1.0
var _seed := 0.0
var _dip := 0.0
var _jaw := 0.0


func setup(p_detail: MeshInstance3D, p_kind: String, p_dip: float, p_gait: int, p_combo: String) -> void:
	detail = p_detail
	kind = p_kind
	dip_amount = p_dip
	gait = p_gait
	combo = p_combo
	flying = kind == "wings"
	_seed = randf()
	_graze_wait = randf_range(3.0, 9.0)
	_flap = randf()
	_phase = randf()
	_apply()


func set_motion(p_speed: float, p_flying := false) -> void:
	_override = p_speed
	if kind == "wings" or p_flying:
		flying = true


func attack() -> void:
	_lunge = 0.0001


func set_frozen(f: bool) -> void:
	_frozen = f


## FX colour tint (main.gd apply_fx via FxTint.apply): creature.gdshader mixes the colour in, so the pose
## keeps animating while tinted.
func set_fx_tint(colour: Color, on: bool) -> void:
	FxTint.set_tree(detail if detail else get_node_or_null("Detail"), colour, on)


## FX outline (bits 1/12, main.gd apply_fx via FxTint.outline_shader): a shell posed by the same rig
## (shaders/creature_outline.gdshader), so the outline follows the pose.
func fx_outline_shader() -> Shader:
	return preload("res://shaders/creature_outline.gdshader")


## Preview helper: pins the animation state (keys: phase, gait, tuck, flap, flap_amount, dip, jaw);
## the rig stops updating itself. Idle motion (breathing, looking) keeps running unless `still` is set.
func pose(p: Dictionary) -> void:
	_posed = true
	_phase = p.get("phase", _phase)
	_gait_amt = p.get("gait", _gait_amt)
	_tuck = p.get("tuck", _tuck)
	_flap = p.get("flap", _flap)
	_flap_amt = p.get("flap_amount", _flap_amt)
	_dip = p.get("dip", _dip)
	_jaw = p.get("jaw", _jaw)
	_idle = 0.0 if p.get("still", false) else 1.0
	_apply()


var _posed := false


func _process(delta: float) -> void:
	if detail == null or _posed or not is_visible_in_tree():
		return
	delta = minf(delta, 0.1)
	var pos := global_position
	var hs := 0.0
	var vy := 0.0
	if _has_last and delta > 0.0:
		var v := (pos - _last) / delta
		if v.length() < 40.0:   # ignore teleports (spawn, respawn)
			hs = Vector2(v.x, v.z).length()
			vy = v.y
	_last = pos
	_has_last = true
	if _override >= 0.0:
		hs = _override
	var k := 1.0 - exp(-delta * 6.0)
	speed = lerpf(speed, hs, k)
	vspeed = lerpf(vspeed, vy, k)
	if _frozen:
		_idle = move_toward(_idle, 0.0, delta * 2.0)
		_flap_amt = move_toward(_flap_amt, 0.0, delta * 2.0)
		_apply()
		return
	_idle = move_toward(_idle, 1.0, delta)

	var gait_amt := clampf(speed / 1.4, 0.0, 1.0)
	# stride: ~1.3 m per cycle, capped at 3.5 cycles/s (zig-zag bursts reach 20 m/s)
	_phase = fposmod(_phase + minf(speed / 1.3, 3.5) * delta, 1.0)

	if kind == "hop":
		# ground = lowest height seen recently; airborne -> legs tucked, take-off -> pushed
		_ground = minf(_ground + delta * 0.3, pos.y)
		var h := pos.y - _ground
		var target := smoothstep(0.08, 0.6, h)
		if vspeed > 0.4 and h < 0.35:
			target = -0.45
		_tuck = lerpf(_tuck, target, 1.0 - exp(-delta * 10.0))
		gait_amt *= 0.25
	if flying:
		var rate := 2.2 + minf(speed, 8.0) * 0.18 + clampf(vspeed, -1.0, 1.5) * 0.8
		_flap = fposmod(_flap + rate * delta, 1.0)
		var want := 1.0 if vspeed > -0.6 else 0.35   # glide when dropping
		_flap_amt = move_toward(_flap_amt, want, delta * 1.5)
		gait_amt = 0.0

	# head: attack lunge, else occasional grazing when idle
	var dip := 0.0
	var jaw := 0.0
	if _lunge > 0.0:
		_lunge += delta
		var f := _lunge / 0.55
		if f >= 1.0:
			_lunge = 0.0
		else:
			dip = dip_amount * sin(f * PI)
			jaw = sin(f * PI)
	elif speed < 0.25 and gait != 4:
		_graze_wait -= delta
		if _graze_wait <= 0.0:
			_graze += delta
			var f := _graze / 1.8
			if f >= 1.0:
				_graze = 0.0
				_graze_wait = randf_range(4.0, 11.0)
			else:
				dip = dip_amount * 0.8 * sin(f * PI) * (0.85 + 0.15 * sin(f * 30.0))
				jaw = 0.5 * maxf(0.0, sin(f * 30.0))
	_dip = lerpf(_dip, dip, 1.0 - exp(-delta * 14.0))
	_jaw = lerpf(_jaw, jaw, 1.0 - exp(-delta * 14.0))
	_gait_amt = lerpf(_gait_amt, gait_amt, 1.0 - exp(-delta * 8.0))
	_apply()


var _gait_amt := 0.0


func _apply() -> void:
	if detail == null:
		return
	detail.set_instance_shader_parameter("gait_phase", _phase)
	detail.set_instance_shader_parameter("gait_amount", _gait_amt)
	detail.set_instance_shader_parameter("tuck", _tuck)
	detail.set_instance_shader_parameter("flap_phase", _flap)
	detail.set_instance_shader_parameter("flap_amount", _flap_amt)
	detail.set_instance_shader_parameter("head_dip", _dip)
	detail.set_instance_shader_parameter("jaw_open", _jaw)
	detail.set_instance_shader_parameter("idle_amount", _idle)
	detail.set_instance_shader_parameter("seed", _seed)
