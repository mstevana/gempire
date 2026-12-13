class_name FxTint
extends RefCounted
## FX colour tint of the art replacements (main.gd apply_fx: FX bits 3/8 colour cycling, 6/7/9 flat EGA
## colour). Instead of swapping in a flat material (which froze animated art and made glass opaque), the
## tint is a per-instance shader parameter `fx_tint` (shaders/fx_tint.gdshaderinc, included by surface,
## foliage, window, glow, screen, creature and the FORMEC01 shaders): the model keeps its shape, shading,
## texture detail and vertex animation, and plain StandardMaterial3D glass stays glass.
##
## `apply(visual, colour, on)`: if the art root has `set_fx_tint(colour, on)` (FORMEC01 pod, door rigs,
## animals) that decides; otherwise the Detail child and every GeometryInstance3D under it is tinted.

## Tint strength (0..1): how far the albedo moves towards the EGA colour.
const STRENGTH := 0.72


static func apply(visual: Node, colour: Color, on: bool) -> void:
	if visual == null:
		return
	if visual.has_method("set_fx_tint"):
		visual.call("set_fx_tint", colour, on)
		return
	var d := visual.get_node_or_null("Detail")
	set_tree(d if d != null else visual, colour, on)


## Sets the tint on `node` (if it is a GeometryInstance3D) and on every GeometryInstance3D below it.
static func set_tree(node: Node, colour: Color, on: bool) -> void:
	if node == null:
		return
	var v := value(colour, on)
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).set_instance_shader_parameter("fx_tint", v)
	for gi in node.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).set_instance_shader_parameter("fx_tint", v)


## The shader value: linear colour, alpha = strength (0 = off). `colour` is an sRGB palette colour.
static func value(colour: Color, on: bool) -> Vector4:
	if not on:
		return Vector4.ZERO
	var c := colour.srgb_to_linear()
	return Vector4(c.r, c.g, c.b, STRENGTH)


## Shader of the FX outline overlay (bits 1/12) for `visual`: art whose vertex shader moves the geometry
## (the animal rig) provides a matching shell through `fx_outline_shader()`; everything else gets `fallback`
## (the plain inflated shell, shaders/fx_outline.gdshader).
static func outline_shader(visual: Node, fallback: Shader) -> Shader:
	if visual != null and visual.has_method("fx_outline_shader"):
		var s: Shader = visual.call("fx_outline_shader")
		if s != null:
			return s
	return fallback


# ------------------------------------------------------------------ FX outline (bits 1/12)

const _FOLIAGE := preload("res://shaders/foliage.gdshader")
const _FOLIAGE_OUTLINE := preload("res://shaders/foliage_outline.gdshader")
## (source material instance id, colour) -> its duplicate with the outline as next pass (few entries: the
## outline only uses EGA 15 and 12)
static var _outlined := {}


## FX outline overlay (bits 1/12, main.gd apply_fx) on `visual` (`target` = the node the FX looks go on:
## the Detail child of an art replacement, else the visual itself), `fallback` = the plain inflated shell
## (shaders/fx_outline.gdshader). `on` = false removes it.
## - animals (`fx_outline_shader()` on the root): one overlay on `target` with the rig-posed shell;
## - art replacements: every GeometryInstance3D of the Detail subtree (door / morph-rig moving parts are
##   children of Detail) gets its own shell (`outline_node`), foliage surfaces one that sways with the wind;
## - anything else: the plain overlay on `target`.
static func set_outline(visual: Node, target: GeometryInstance3D, colour: Color, on: bool, fallback: Shader) -> void:
	if visual == null or target == null:
		return
	if not on and not visual.has_meta("fx_outline"):
		target.material_overlay = null
		return
	if on and visual.has_meta("fx_outline") and visual.get_meta("fx_outline") == colour:
		return  # already outlined in this colour (apply_fx runs again whenever the FX param decays)
	if on:
		visual.set_meta("fx_outline", colour)
	else:
		visual.remove_meta("fx_outline")
	var own: Shader = null
	var classic := ClassicModels.shown(visual)  # original model drawn: the plain shell on its blockout root
	if visual.has_method("fx_outline_shader") and not classic:
		own = visual.call("fx_outline_shader")
	if own != null or classic or not visual.has_meta("art_replacement"):
		target.material_overlay = _outline_material(own if own != null else fallback, colour) if on else null
		return
	var nodes: Array[Node] = [target]
	nodes.append_array(target.find_children("*", "GeometryInstance3D", true, false))
	for n in nodes:
		var gi := n as GeometryInstance3D
		if gi != target and (gi.has_meta("glow") or _additive(gi)):
			gi.material_overlay = null  # light cones / glow cards (pod jets, rig glow parts) get no shell
			continue
		outline_node(gi, colour, on, fallback)


## Outline shell on one GeometryInstance3D. A MeshInstance3D with foliage surfaces can't use one overlay
## (the overlay shell is the same for every surface and wouldn't sway), so each of its surfaces gets a
## duplicate of its material with the matching shell as the next pass (foliage_outline.gdshader with the
## surface's sway settings, else `fallback`); every other node gets the plain overlay.
static func outline_node(gi: GeometryInstance3D, colour: Color, on: bool, fallback: Shader) -> void:
	if gi == null:
		return
	var mi := gi as MeshInstance3D
	if mi == null or mi.mesh == null or not _has_foliage(mi.mesh):
		gi.material_overlay = _outline_material(fallback, colour) if on else null
		return
	gi.material_overlay = null
	for s in mi.mesh.get_surface_count():
		if not on:
			mi.set_surface_override_material(s, null)
			continue
		var src := mi.mesh.surface_get_material(s)
		if src == null:
			continue
		var key := "%d/%s" % [src.get_instance_id(), colour.to_html()]
		var dup: Material = _outlined.get(key)
		if dup == null:
			dup = src.duplicate()
			var shell: ShaderMaterial
			if src is ShaderMaterial and (src as ShaderMaterial).shader == _FOLIAGE:
				shell = _outline_material(_FOLIAGE_OUTLINE, colour)
				for p in ["sway", "sway_speed"]:
					var v: Variant = (src as ShaderMaterial).get_shader_parameter(p)
					if v != null:
						shell.set_shader_parameter(p, v)
			else:
				shell = _outline_material(fallback, colour)
			var last := dup
			while last.next_pass != null:
				last.next_pass = last.next_pass.duplicate()
				last = last.next_pass
			last.next_pass = shell
			_outlined[key] = dup
		mi.set_surface_override_material(s, dup)


## True if every surface of `gi` is an additive glow (hover_glow.gdshader, or an ADD-blended BaseMaterial3D).
static func _additive(gi: GeometryInstance3D) -> bool:
	var mi := gi as MeshInstance3D
	if mi == null or mi.mesh == null or mi.mesh.get_surface_count() == 0:
		return mi != null
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s)
		if m is ShaderMaterial and (m as ShaderMaterial).shader != null 				and (m as ShaderMaterial).shader.resource_path.ends_with("hover_glow.gdshader"):
			continue
		if m is BaseMaterial3D and (m as BaseMaterial3D).blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
			continue
		return false
	return true


static func _has_foliage(mesh: Mesh) -> bool:
	for s in mesh.get_surface_count():
		var m := mesh.surface_get_material(s)
		if m is ShaderMaterial and (m as ShaderMaterial).shader == _FOLIAGE:
			return true
	return false


static func _outline_material(shader: Shader, colour: Color) -> ShaderMaterial:
	var om := ShaderMaterial.new()
	om.shader = shader
	om.set_shader_parameter("color", colour)
	return om
