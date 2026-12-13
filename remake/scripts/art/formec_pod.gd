extends MeshInstance3D
## Runtime side of res://art/formec01.tscn (the FORMEC01 hover-pod, the Warhound, built by
## scripts/art/models_formec.gd).
##
##   FORMEC01 (this, MeshInstance3D, layers = 0)   original blockout = collision hull (never drawn)
##     Detail (MeshInstance3D)       role mesh (shared by every NPC of the role), bobs and sways
##       Jets                        additive emitter cones
##       Turret                      weapon turret on the roof ring (mesh by weapon family), aims
##       Armour / Cargo              optional kit meshes added by configure()
##     HoverGlow                     additive ground glow (stays on the ground)
##
## `configure(npc)` picks the role variant, livery and turret from the NPC dictionary (GameState.npcs[obj_index]).
## If the pod is spawned by WorldLoader (its parent body carries meta "obj_index") it configures itself in
## _ready, so no engine call is strictly needed; calling configure() again is harmless. The player's own pod
## (player.gd set_external: outside view, death orbit) calls `follow_player()`: citizen livery, and the turret
## follows the selected weapon (GameState.hand.weapon), live.
## Colours are per-instance shader parameters: every pod shares the same meshes and materials
## (livery_a role paint, livery_b the NPC's EGA colour, livery_c the role's / faction's accent).
## FX tints: main.gd apply_fx calls `set_fx_tint(colour, on)` (through FxTint.apply); the livery / signal
## shaders take the per-instance `fx_tint` on Detail and the kit children (the canopy glass stays glass),
## and the additive glows are hidden while a tint is active.

const Parts := preload("res://scripts/art/parts.gd")
const _OUTLINE := preload("res://shaders/fx_outline.gdshader")

const ROLE_MESH := {
	"citizen": "res://art/meshes/formec01_citizen.res",
	"soldier": "res://art/meshes/formec01_soldier.res",
	"customs": "res://art/meshes/formec01_customs.res",
	"police": "res://art/meshes/formec01_police.res",
	"merchant": "res://art/meshes/formec01_merchant.res",
}
const ARMOUR := "res://art/meshes/formec01_armour.res"
const CARGO := ["res://art/meshes/formec01_cargo0.res", "res://art/meshes/formec01_cargo1.res",
	"res://art/meshes/formec01_cargo2.res"]

## Turret families (mesh res://art/meshes/formec01_turret_<key>.res) and the weapon damage types
## (reveng ge/docs/game_rules.md §5.1; NPC weapon_type, the player's weapon item kind) that select them.
const TURRETS := ["sensor", "cryo", "needle", "gas", "web", "fusion", "flamer", "grenade", "stunner", "sonic",
	"missile", "laser", "heavy_laser", "gauss"]
const TURRET_BY_DTYPE := {0: "sensor", 1: "cryo", 2: "needle", 3: "gas", 4: "web", 5: "fusion", 6: "flamer",
	7: "grenade", 8: "grenade", 9: "stunner", 10: "sonic", 11: "missile", 12: "laser", 13: "heavy_laser", 14: "gauss"}
## Turret pivot (on the roof ring, models_formec.gd builds every turret around it) and aim limits (radians):
## yaw + = left; pitch + = up (the barrels clear the light bars at the low limit).
const TURRET_PIVOT := Vector3(0, 1.04, 0.08)
const AIM_YAW := Vector2(-2.3, 2.3)
const AIM_PITCH := Vector2(-0.08, 0.35)
const AIM_RATE := 2.2
## Muzzle of each turret (model space at zero aim): the NPC shot's visual starts here (CombatSystem.fire).
const TURRET_MUZZLE := {
	"sensor": Vector3(0, 1.03, 0.005),
	"laser": Vector3(0, 1.045, -0.47),
	"heavy_laser": Vector3(0, 1.055, -0.56),
	"needle": Vector3(0, 1.045, -0.5),
	"gas": Vector3(0, 1.04, -0.3),
	"grenade": Vector3(0, 1.04, -0.31),
	"web": Vector3(0, 1.045, -0.3),
	"fusion": Vector3(0, 1.045, -0.36),
	"gauss": Vector3(0, 1.05, -0.56),
	"flamer": Vector3(0, 1.035, -0.42),
	"missile": Vector3(0, 1.09, -0.2),
	"stunner": Vector3(0, 1.045, -0.34),
	"sonic": Vector3(0, 1.05, -0.24),
	"cryo": Vector3(0, 1.035, -0.38),
}

## NPC type-name message index (entities[].name_str) -> role. Same indices on every planet.
const NAME_STR_ROLE := {33: "soldier", 31: "customs", 65: "police", 32: "merchant", 37: "citizen"}

## Role paint (livery A, sRGB): soldiers the Warhound's gunmetal (their faction shows in livery C).
const ROLE_PAINT := {
	"citizen": Color(0.8, 0.82, 0.84),    # the pale silver-white of the box cover's hover car
	"soldier": Color(0.25, 0.27, 0.27),
	"customs": Color(0.06, 0.24, 0.26),
	"police": Color(0.07, 0.07, 0.08),
	"merchant": Color(0.6, 0.4, 0.15),
}
## Soldiers: faction accent (shoulder stripe, glacis chevron, turret band) and scanner colour.
const FACTION_ACCENT := {"scarlet": Color(0.5, 0.05, 0.03), "green": Color(0.24, 0.52, 0.14)}
const FACTION_BEACON := {"scarlet": Color(1.0, 0.04, 0.02), "green": Color(0.25, 1.0, 0.2)}
## Accent (livery C, sRGB): the cover's red on a citizen.
const ROLE_ACCENT := {
	"citizen": Color(0.72, 0.07, 0.05),
	"customs": Color(0.95, 0.72, 0.12),
	"police": Color(0.9, 0.9, 0.88),
	"merchant": Color(0.32, 0.14, 0.06),
}

var role := "citizen"
var faction := ""
## Current turret family (TURRETS) and the weapon damage type that chose it.
var turret := "sensor"
var weapon_dtype := 0

var _detail: MeshInstance3D
var _glow: GeometryInstance3D
var _jets: GeometryInstance3D
var _kit: Array[MeshInstance3D] = []
var _tint := Vector4.ZERO
var _npc: Dictionary = {}      # GameState.npcs[obj_index] (live: ai_state drives the turret aim)
var _turret: MeshInstance3D
var _aim := Vector2.ZERO       # current turret yaw, pitch (radians, pod space)
var _phase := 0.0
var _configured := false
var _player := false           # the player's own pod: the turret follows GameState.hand.weapon
var _prev_yaw := 0.0
var _prev_pos := Vector3.ZERO
var _roll := 0.0
var _pitch := 0.0

static var _mesh_cache := {}


func _ready() -> void:
	_nodes()
	_phase = randf() * TAU
	_prev_pos = global_position
	_prev_yaw = global_basis.get_euler().y
	if not _configured:
		var npc := _npc_from_parent()
		if not npc.is_empty():
			configure(npc)
		else:
			_apply_livery("citizen", "", -1, 0)
			set_turret(0)


func _nodes() -> void:
	if _detail == null:
		_detail = get_node_or_null("Detail")
		_jets = get_node_or_null("Detail/Jets")
		_glow = get_node_or_null("HoverGlow")


## Pick the role variant, kit, turret and livery for one NPC. `npc` = GameState.npcs[obj_index] (keys used:
## obj_index, title, npc_type, weapon_type, armour_class; optional name_str and colour, otherwise they are
## read from GameState.world_data.entities by obj_index).
func configure(npc: Dictionary) -> void:
	_configured = true
	_npc = npc
	_nodes()
	if _detail == null:
		return
	var idx := int(npc.get("obj_index", -1))
	var ent := _entity(idx)
	var name_str := int(npc.get("name_str", ent.get("name_str", -1)))
	var colour := int(npc.get("colour", ent.get("colour", -1)))
	var npc_type := int(npc.get("npc_type", ent.get("dialogue_char", 0)))
	role = NAME_STR_ROLE.get(name_str, role_from_title(String(npc.get("title", ""))))
	faction = ("green" if npc_type == 4 else "scarlet") if role == "soldier" else ""

	_detail.mesh = _mesh(ROLE_MESH[role])
	for m in _kit:
		m.queue_free()
	_kit.clear()
	_turret = null
	var seed_ := idx if idx >= 0 else randi()
	if role == "soldier" and int(npc.get("armour_class", 0)) >= 5:
		_add_kit("Armour", ARMOUR)
	elif role == "merchant":
		_add_kit("Cargo", CARGO[posmod(hash(seed_), CARGO.size())])
	set_turret(int(npc.get("weapon_type", 0)))
	_apply_livery(role, faction, colour, seed_)


## The player's own pod (outside view, death orbit): citizen livery, no aiming, the turret follows the
## selected weapon (checked every frame, see _process).
func follow_player() -> void:
	_configured = true
	_player = true
	_npc = {}
	_nodes()
	if _detail == null:
		return
	role = "citizen"
	faction = ""
	_detail.mesh = _mesh(ROLE_MESH[role])
	for m in _kit:
		m.queue_free()
	_kit.clear()
	_turret = null
	set_turret(player_weapon_dtype())
	_apply_livery(role, "", -1, 0)


## Damage type of the player's selected weapon (0 = none).
static func player_weapon_dtype() -> int:
	var i := int(GameState.hand.get("weapon", -1))
	if i < 0:
		return 0
	return int(GameState.item(i).get("kind", 0))


static func turret_for(dtype: int) -> String:
	return TURRET_BY_DTYPE.get(dtype, "laser" if dtype > 0 else "sensor")


static func turret_path(key: String) -> String:
	return "res://art/meshes/formec01_turret_%s.res" % key


## Swap the turret for a weapon damage type (shared meshes; keeps the current livery, FX tint and outline).
func set_turret(dtype: int) -> void:
	_nodes()
	if _detail == null:
		return
	weapon_dtype = dtype
	var key := turret_for(dtype)
	if _turret and key == turret:
		return
	turret = key
	if _turret == null:
		_add_kit("Turret", turret_path(key))
		_turret = _kit[-1]
		_turret.set_instance_shader_parameter("fx_tint", _tint)
		if has_meta("fx_outline"):
			FxTint.outline_node(_turret, get_meta("fx_outline"), true, _OUTLINE)
		_copy_livery(_turret)
	else:
		_turret.mesh = _mesh(turret_path(key))
	_aim_set(_aim)


## Muzzle of the turret in world space (CombatSystem.fire starts an NPC shot's visual here).
func muzzle_point() -> Vector3:
	if _turret == null:
		return global_position + Vector3(0, TURRET_PIVOT.y, 0)
	return _turret.global_transform * TURRET_MUZZLE.get(turret, TURRET_PIVOT)


static func role_from_title(title: String) -> String:
	var t := title.to_lower()
	if "soldat" in t or "soldier" in t:
		return "soldier"
	if "douane" in t or "custom" in t:
		return "customs"
	if "police" in t:
		return "police"
	if "marchand" in t or "merchant" in t or "trader" in t:
		return "merchant"
	return "citizen"


func _add_kit(n: String, path: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = _mesh(path)
	mi.visibility_range_end = _detail.visibility_range_end
	mi.visibility_range_end_margin = _detail.visibility_range_end_margin
	mi.visibility_range_fade_mode = _detail.visibility_range_fade_mode
	_detail.add_child(mi)
	_kit.append(mi)
	mi.set_instance_shader_parameter("fx_tint", _tint)
	if has_meta("fx_outline"):  # the current FX outline (FxTint.set_outline skips a repeat of the same colour)
		FxTint.outline_node(mi, get_meta("fx_outline"), true, _OUTLINE)


static func _mesh(path: String) -> Mesh:
	if not _mesh_cache.has(path):
		_mesh_cache[path] = load(path)
	return _mesh_cache[path]


const _LIVERY_KEYS := ["livery_a", "livery_b", "livery_c", "signal_a", "signal_b", "flash"]


func _apply_livery(r: String, fac: String, colour: int, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_ * 7919 + 13)
	var a: Color = ROLE_PAINT[r]
	# small per-NPC variation of the role paint (fading, touch-ups) so a squad is not identical
	a = Color.from_hsv(wrapf(a.h + rng.randf_range(-0.015, 0.015), 0.0, 1.0), clampf(a.s * rng.randf_range(0.85, 1.1), 0.0, 1.0),
		clampf(a.v * rng.randf_range(0.88, 1.1), 0.0, 1.0))
	# livery B = the colour the original painted this NPC with (muted EGA), lifted so dark ones still read
	var b := Color(0.35, 0.36, 0.38) if colour < 0 else Parts.ega(colour)
	if b.get_luminance() < 0.2:
		b = b.lerp(Color(0.6, 0.6, 0.6), 0.25)
	var c: Color = FACTION_ACCENT[fac] if r == "soldier" else ROLE_ACCENT[r]
	var sig_a := Color(1.0, 0.06, 0.03)   # citizen: a steady red scanner
	var sig_b := Color(1.0, 0.6, 0.1)
	var flash := 0.0
	match r:
		"merchant":
			sig_a = Color(1.0, 0.7, 0.15)
			flash = 3.0
		"soldier":
			sig_a = FACTION_BEACON[fac]
			flash = 2.0                  # the Warhound's sweeping scanner
		"customs":
			sig_a = Color(1.0, 0.6, 0.1)
			flash = 2.0
		"police":
			sig_a = Color(1.0, 0.08, 0.05)
			sig_b = Color(0.1, 0.3, 1.0)
			flash = 1.0
	var vals := [a, b, c, sig_a, sig_b, flash]
	for gi in _geoms():
		for i in _LIVERY_KEYS.size():
			gi.set_instance_shader_parameter(_LIVERY_KEYS[i], vals[i])


func _copy_livery(gi: GeometryInstance3D) -> void:
	if _detail == null:
		return
	for key in _LIVERY_KEYS:
		var v: Variant = _detail.get_instance_shader_parameter(key)
		if v != null:
			gi.set_instance_shader_parameter(key, v)


func _geoms() -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = [_detail]
	for m in _kit:
		out.append(m)
	return out


func _npc_from_parent() -> Dictionary:
	var p := get_parent()
	if p == null or not p.has_meta("obj_index"):
		return {}
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return {}
	var idx := int(p.get_meta("obj_index"))
	var npcs: Dictionary = gs.get("npcs")
	return npcs.get(idx, {})


func _entity(idx: int) -> Dictionary:
	if idx < 0 or not is_inside_tree():
		return {}
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return {}
	var wd = gs.get("world_data")
	if not (wd is Dictionary):
		return {}
	for e in wd.get("entities", []):
		if int(e.get("obj_index", -1)) == idx:
			return e
	return {}


## FX colour tint (main.gd apply_fx via FxTint.apply): the model keeps its shading and glass; glows go dark.
func set_fx_tint(colour: Color, on: bool) -> void:
	_tint = FxTint.value(colour, on)
	_nodes()
	if _detail:
		FxTint.set_tree(_detail, colour, on)
	if _glow:
		_glow.visible = not on
	if _jets:
		_jets.visible = not on


func _process(delta: float) -> void:
	if _detail == null:
		return
	if _player:
		var dt_ := player_weapon_dtype()
		if dt_ != weapon_dtype:
			set_turret(dt_)
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(global_position) > 4900.0:
		return   # > 70 m: too small to see the bob
	var dt := maxf(delta, 0.001)
	var t := Time.get_ticks_msec() * 0.001 + _phase
	var yaw := global_basis.get_euler().y
	var dyaw := wrapf(yaw - _prev_yaw, -PI, PI) / dt
	var vel := (global_position - _prev_pos) / dt
	_prev_yaw = yaw
	_prev_pos = global_position
	if vel.length_squared() > 400.0:
		vel = Vector3.ZERO   # teleport / respawn
	var fwd := vel.dot(-global_basis.z)
	# bank into turns, nose down when moving forward, plus a slow idle sway and bob
	_roll = lerpf(_roll, clampf(dyaw * 0.05, -0.12, 0.12), minf(1.0, dt * 3.0))
	_pitch = lerpf(_pitch, clampf(-fwd * 0.025, -0.08, 0.08), minf(1.0, dt * 2.0))
	_detail.position.y = 0.035 * sin(t * 1.7) + 0.01 * sin(t * 4.3)
	_detail.rotation = Vector3(_pitch + 0.02 * sin(t * 1.3), 0.0, _roll + 0.025 * sin(t * 1.05 + 0.7))
	if _turret and not _player:
		_aim_turret(cam, dt)


## Turret: tracks the player (the camera) while the NPC hunts (ai_state 1..10, see npc_ai.gd), else swings
## back to the front.
func _aim_turret(cam: Camera3D, dt: float) -> void:
	var want := Vector2.ZERO
	var s := int(_npc.get("ai_state", 0))
	if cam and s >= 1 and s <= 10 and int(_npc.get("hp", 1)) > 0:
		var local := _detail.global_transform.affine_inverse() * cam.global_position - TURRET_PIVOT
		var yaw := atan2(-local.x, -local.z)
		var pitch := atan2(local.y, Vector2(local.x, local.z).length())
		want = Vector2(clampf(yaw, AIM_YAW.x, AIM_YAW.y), clampf(pitch, AIM_PITCH.x, AIM_PITCH.y))
	if want.is_equal_approx(_aim):
		return
	_aim_set(_aim.move_toward(want, AIM_RATE * dt))


func _aim_set(aim: Vector2) -> void:
	_aim = aim
	if _turret == null:
		return
	var b := Basis(Vector3.UP, _aim.x) * Basis(Vector3.RIGHT, _aim.y)
	_turret.transform = Transform3D(b, TURRET_PIVOT - b * TURRET_PIVOT)
