class_name ExplosionPool
extends Node3D
## The pool of ExplosionFX instances under main.gd (child "ExplosionPool"), built during the shader warm-up
## (ShaderWarmup) so a blast only moves and restarts an existing instance; plus a ring of scorch decals and
## the explosions' camera shake. Hides everything when the classic look comes on.

const SIZE := 4            # instances built up front (more are added only if all are busy)
const DECALS := 6          # scorch marks kept on the ground; the oldest is reused
const DECAL_LIFE := 30.0   # seconds a scorch mark stays (fading over its last 18 s)
const SHAKE_RANGE := 8.0   # shake reaches this many blast sizes from the blast
const HIDE_OBJ := 1.6      # seconds the blown-up object's model stays hidden (its FX look ends hidden)

## Built instances (busy or not).
var fx: Array[ExplosionFX] = []
var decals: Array[Decal] = []
## Explosions played so far (tests).
var played := 0
var _next_decal := 0
var _shake := 0.0
var _shake_t := 0.0
var _host: Node

static var _scorch: Array[Texture2D] = []


## The pool of `host` (main.gd), created on first use.
static func of(host: Node) -> ExplosionPool:
	var p := host.get_node_or_null("ExplosionPool") as ExplosionPool
	if p == null:
		p = ExplosionPool.new()
		p.name = "ExplosionPool"
		p._host = host
		p.top_level = true
		host.add_child(p)
	return p


func _init() -> void:
	for i in SIZE:
		_add()
	var tex := scorch_textures()
	for i in DECALS:
		var d := Decal.new()
		d.texture_albedo = tex[0]
		d.texture_emission = tex[1]
		d.visible = false
		d.upper_fade = 0.3
		d.lower_fade = 0.3
		d.normal_fade = 0.6  # the ground only: no streaks down posts and walls
		add_child(d)
		decals.append(d)


func _add() -> ExplosionFX:
	var e := ExplosionFX.new()
	add_child(e)
	fx.append(e)
	return e


## Plays a blast of reach `size` at `at` (Godot space): a free instance, a scorch mark, the shake. `obj` (the
## mine) has its model hidden for HIDE_OBJ s: its FX script's look (colour cycling, shrink; FX bit 11 hides the
## object when it ends, after 16 ticks) would glow inside the fireball and smoke.
func play(at: Vector3, size: float, obj: WorldObj = null) -> ExplosionFX:
	var e: ExplosionFX = null
	for f in fx:
		if not f.active:
			e = f
			break
	if e == null:
		e = _add()
	e.play(at, size, 0.0)
	played += 1
	if obj and is_instance_valid(obj.visual) and obj.visual.visible:
		var v: Node3D = obj.visual
		v.visible = false
		get_tree().create_timer(HIDE_OBJ, false).timeout.connect(func() -> void:
			if is_instance_valid(v):
				v.visible = true)
	_scorch_at(at, size)
	var player = _host.get("player") if _host else null
	if player is Node3D:
		var d := (player as Node3D).global_position.distance_to(at)
		var k := clampf(1.0 - d / (SHAKE_RANGE * size), 0.0, 1.0)
		shake(k * k * clampf(size / ExplosionFX.MINE_SIZE, 0.3, 1.0))
	return e


## Scorch mark on the ground under a blast: dark burn with glowing embers for a few seconds, fading out.
func _scorch_at(at: Vector3, size: float) -> void:
	var d := decals[_next_decal]
	_next_decal = (_next_decal + 1) % decals.size()
	if d.has_meta("tween"):
		(d.get_meta("tween") as Tween).kill()
	d.global_position = Vector3(at.x, 0.0, at.z)
	d.rotation.y = randf() * TAU
	var w := 2.3 * size
	d.size = Vector3(w, 6.0, w)  # tall enough for the ground relief (GroundDetail); normal_fade keeps it off walls
	d.visible = true
	d.modulate = Color(1, 1, 1, 0.95)
	d.emission_energy = 4.0
	var tw := d.create_tween()
	tw.tween_property(d, "emission_energy", 0.0, 4.0).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(d, "modulate:a", 0.0, DECAL_LIFE - 12.0).set_delay(12.0)
	tw.tween_callback(func() -> void: d.visible = false)
	d.set_meta("tween", tw)


## Adds a camera shake of strength 0..1 (the strongest one wins; it decays in about half a second).
func shake(strength: float) -> void:
	if strength <= 0.01:
		return
	if strength > _shake * exp(-_shake_t * 5.0):
		_shake = strength
		_shake_t = 0.0


func _process(delta: float) -> void:
	if _host and _host.get("classic_look") == true:
		for f in fx:
			if f.active:
				f.stop()
		for d in decals:
			d.visible = false
	if _shake <= 0.0:
		return
	var player = _host.get("player") if _host else null
	var cam: Camera3D = player.camera if player and player.get("camera") else null
	_shake_t += delta
	var k := _shake * exp(-_shake_t * 5.0)
	if k < 0.01 or cam == null:
		_shake = 0.0
		if cam:
			cam.h_offset = 0.0
			cam.rotation.z = 0.0
		return
	# horizontal sway and roll only: the vertical shift is the original's hit freeze / bump jolt (v_offset)
	var t := _shake_t
	cam.h_offset = (sin(t * 53.0) * 0.6 + sin(t * 31.0 + 1.3) * 0.4) * k * 0.07
	cam.rotation.z = (sin(t * 41.0 + 0.7) * 0.7 + sin(t * 23.0) * 0.3) * k * 0.014


## [albedo, emission] of the scorch mark: a dark burn with ragged, streaky edges, and ember speckles.
static func scorch_textures() -> Array[Texture2D]:
	if _scorch.is_empty():
		var n := 128
		var a := Image.create(n, n, true, Image.FORMAT_RGBA8)
		var e := Image.create(n, n, true, Image.FORMAT_RGBA8)
		var fn := FastNoiseLite.new()
		fn.seed = 7
		fn.frequency = 0.05
		fn.fractal_octaves = 4
		var half := n * 0.5
		for y in n:
			for x in n:
				var p := Vector2(x - half + 0.5, y - half + 0.5) / half
				var r := p.length()
				var nz := fn.get_noise_2d(x, y)
				var ang := atan2(p.y, p.x)
				var streak := fn.get_noise_2d(cos(ang) * 60.0 + 300.0, sin(ang) * 60.0)
				var reach := 0.74 + 0.2 * streak + 0.08 * nz
				var al := 1.0 - smoothstep(reach * 0.55, reach, r)  # the burn
				al = maxf(al, 0.4 * (1.0 - smoothstep(reach * 0.8, 0.98, r)))  # a fainter soot fringe
				al = clampf(al * (0.85 + 0.3 * nz), 0.0, 1.0)
				var dark := 0.018 + 0.04 * maxf(nz, 0.0) + 0.05 * smoothstep(0.2, 0.9, r)
				a.set_pixel(x, y, Color(dark * 1.1, dark, dark * 0.9, al))
				var ember := clampf((nz - 0.15) * 3.0, 0.0, 1.0) * (1.0 - smoothstep(0.1, 0.5, r))
				e.set_pixel(x, y, Color(1.0 * ember, 0.32 * ember, 0.05 * ember, 1.0))
		a.generate_mipmaps()
		e.generate_mipmaps()
		_scorch.append(ImageTexture.create_from_image(a))
		_scorch.append(ImageTexture.create_from_image(e))
	return _scorch
