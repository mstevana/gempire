extends MeshInstance3D
## Door-art mode: runtime rig of an art replacement whose original morphs (op 28 morph_setup, doors,
## gates, shutters, moving walls, the bridge, pumps, antennas, the flytrap...).
##
##   <NAME> (MeshInstance3D, layers 0, this script)   blockout = collision hull; WorldObj.set_morph_frame
##                                                   rewrites it per frame, so collision stays the original's
##     Detail                                        static part of the model (frame, posts, housing)
##       <part> (MeshInstance3D, meta "morph")       moving parts, posed from t = frame / 32 (31 -> 1)
##
## WorldObj.set_morph_frame calls `set_morph(t, src_model, dst_model)` when the visual has this method.
## Root metas: `morph_pair` = [SRC, DST] (model basenames this rig animates), `morph_rest` = pose when no
## morph has run yet (0 for the source model, 1 for the destination model's scene).
## A reversed pair (DST -> SRC) plays backwards; any other pair shows the original morphing blockout.
##
## Part spec (meta "morph", all keys optional):
##   span  Vector2   sub-range of t the part moves in (remapped to 0..1), default (0, 1)
##   ease  float     Godot ease() curve applied after the remap (1 = linear)
##   pivot Vector3   pivot for rotate / scale (model space, metres)
##   move  Vector3   translation at s = 1
##   axis  Vector3 + angle float    rotation about pivot at s = 1
##   frame Basis + scale Vector3    scale about pivot in that frame at s = 1 (accordion leaves, shutters)
##   seg   Array [a0, a1, b0, b1]   (Vector3) the part spans a -> b, both ends lerp'd: the part is built
##                                  along +X from its anchor, anchored at a (or at b with anchor = 1)
##   strut Array [a, b0, b1]        (Vector3) a part built (at s = 0) along a -> b0: a stays put, the far end
##                                  runs straight from b0 to b1 (the original's linear vertex blend) and the
##                                  part turns and stretches along its own length only (pleated hoods keep
##                                  their fold depth; MEDIBL's sloped ceiling bellows)
##   show  Vector2   the part is visible only while the raw t is inside this range
## FX tints: main.gd apply_fx calls `set_fx_tint(colour, on)` (FxTint.apply): per-instance `fx_tint` on Detail
## and every part (shapes and motion kept); parts with meta "glow" hide while tinted.

var _parts: Array[Node3D] = []
var _detail: GeometryInstance3D
var _tinted := false
var _t := 0.0
var _blockout := false
var _seeded := false


func _ready() -> void:
	_detail = get_node_or_null("Detail")
	for n in find_children("*", "Node3D", true, false):
		if n.has_meta("morph"):
			_parts.append(n)
	_apply(float(get_meta("morph_rest", 0.0)))


## t = 0 (source model) .. 1 (destination model), as WorldObj.set_morph_frame computes it.
func set_morph(t: float, src := "", dst := "") -> void:
	var pair: Array = get_meta("morph_pair", [])
	var s := src.get_basename().to_upper()
	var d := dst.get_basename().to_upper()
	if pair.size() == 2 and s != "":
		if s == pair[1] and d == pair[0]:
			t = 1.0 - t
		elif s != pair[0] or d != pair[1]:
			_show_blockout(true)
			return
	_show_blockout(false)
	_apply(t)


func morph_t() -> float:
	return _t


func _show_blockout(on: bool) -> void:
	if on == _blockout:
		return
	_blockout = on
	if ClassicModels.shown(self):
		return  # the classic look already shows the blockout; classic_changed(false) restores this state
	layers = 1 if on else 0
	material_override = Palette.blockout_material if on else null
	if _detail:
		_detail.visible = not on


func _apply(t: float) -> void:
	_t = clampf(t, 0.0, 1.0)
	for p in _parts:
		var spec: Dictionary = p.get_meta("morph")
		var vis := not (p.has_meta("glow") and _tinted)
		if spec.has("show"):
			var r: Vector2 = spec.show
			vis = vis and _t >= r.x and _t <= r.y
		p.visible = vis
		var span: Vector2 = spec.get("span", Vector2(0, 1))
		var s := clampf((_t - span.x) / maxf(span.y - span.x, 0.0001), 0.0, 1.0)
		var e := float(spec.get("ease", 1.0))
		if e != 1.0:
			s = ease(s, e)
		p.transform = pose(spec, s)


## Part transform at progress s (0..1) for a spec (see the header).
static func pose(spec: Dictionary, s: float) -> Transform3D:
	if spec.has("seg"):
		var g: Array = spec.seg
		var a: Vector3 = (g[0] as Vector3).lerp(g[1], s)
		var b: Vector3 = (g[2] as Vector3).lerp(g[3], s)
		var from := b if int(spec.get("anchor", 0)) == 1 else a
		var to := a if int(spec.get("anchor", 0)) == 1 else b
		var dir := Vector3(to.x - from.x, 0, to.z - from.z)
		var yaw := atan2(-dir.z, dir.x)
		return Transform3D(Basis(Vector3.UP, yaw), from)
	if spec.has("strut"):
		var g: Array = spec.strut
		var a: Vector3 = g[0]
		var d0: Vector3 = (g[1] as Vector3) - a
		var d1: Vector3 = (g[1] as Vector3).lerp(g[2], s) - a
		var u := d0.normalized()
		var v := u.cross(Vector3.UP if absf(u.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).normalized()
		var f := Basis(u, v, u.cross(v))
		var bas := f * Basis.from_scale(Vector3(d1.length() / maxf(d0.length(), 1e-6), 1, 1)) * f.transposed()
		var ax := d0.cross(d1)
		if ax.length() > 1e-9:
			bas = Basis(ax.normalized(), d0.angle_to(d1)) * bas
		return Transform3D(bas, a - bas * a)
	var pivot: Vector3 = spec.get("pivot", Vector3.ZERO)
	var bas := Basis.IDENTITY
	if spec.has("angle"):
		bas = Basis((spec.get("axis", Vector3.UP) as Vector3).normalized(), float(spec.angle) * s)
	if spec.has("scale"):
		var f: Basis = spec.get("frame", Basis.IDENTITY)
		var sc := Vector3.ONE.lerp(spec.scale, s)
		bas = bas * f * Basis.from_scale(sc) * f.transposed()
	var mv: Vector3 = spec.get("move", Vector3.ZERO) * s
	# x' = pivot + mv + B (x - pivot)
	return Transform3D(bas, pivot + mv - bas * pivot)


func _process(_delta: float) -> void:
	if not _seeded and is_inside_tree():
		# the surface shader hashes the node origin into a texture offset; moving parts would re-hash
		# (texture pops), so every part uses the root's origin instead
		_seeded = true
		var o := global_position
		var v := Vector4(o.x, o.y, o.z, 1.0)
		if _detail:
			_detail.set_instance_shader_parameter("seed_origin", v)
		for p in _parts:
			if p is GeometryInstance3D:
				(p as GeometryInstance3D).set_instance_shader_parameter("seed_origin", v)


## Classic look switched (ClassicModels.apply): back from it, re-assert the art / unmatched-pair blockout state
## (the pair may have changed while the classic look was on).
func classic_changed(on: bool) -> void:
	if on:
		return
	layers = 1 if _blockout else 0
	material_override = Palette.blockout_material if _blockout else null
	if _detail:
		_detail.visible = not _blockout


## FX colour tint (main.gd apply_fx via FxTint.apply).
func set_fx_tint(colour: Color, on: bool) -> void:
	_tinted = on
	FxTint.set_tree(get_node_or_null("Detail"), colour, on)
	_apply(_t)
