class_name ClassicModels
extends RefCounted
## "Original look" of the classic cockpit (user request 2026-10-02): while the HUD type is the classic cockpit,
## the world is drawn with the original models instead of the realistic replacements.
##
## Every art replacement already carries the original blockout as its root mesh (the collision hull, normally on
## render layer 0 = never drawn; art_builder.gd, animal_art.gd, morph_art.gd), so switching costs no mesh build:
## `apply(root, true)` puts the root on layer 1 with the classic material (`material()`, below) and hides its children (Detail, extras such as lights and hover glows); `apply(root, false)` restores what it
## changed. Morph rigs re-assert their own state through `classic_changed(on)` (morph_art.gd). main.gd switches
## every art root of the planet on `Cockpit.mode_changed` and catches roots created later (spawned animals,
## dropped items, eggs, steaks, thrown items, shot models, the own pod) through SceneTree.node_added.
## FX looks (main.gd apply_fx) treat a classic root like a plain blockout: flat colour, plain outline shell.
##
## Colours as EMPIRE.EXE (VGA) drew them: a face colour byte indexes DAC entries 0..15 = the planet's 16-colour
## palette (cockpit/palettes.json, the same table as the cockpit frame), unlit, back faces at half brightness
## (entries 0x80..0x8F, renderer 2701:00D5): `material()` (shaders/classic_model.gdshader) replaces
## Palette.blockout_material (standard EGA, lit) on every blockout while the look is on.

const _SHADER := preload("res://shaders/classic_model.gdshader")

## True while the classic cockpit is the HUD type (set by main.gd).
static var active := false
## Planet whose palette the classic materials use (main.gd sets it with the look).
static var planet := 1
static var _palettes := {}
static var _materials := {}
static var _flat := {}
## The row grid of the far-object interlace (classic_model.gdshader classic_rows / classic_row0; 0 = none).
static var _rows := Vector2.ZERO


## The planet's 16-colour palette (sRGB), `half` = entries 0x80..0x8F (each 6-bit channel halved, 1B7D:14A9).
static func palette(p: int, half := false) -> Array[Color]:
	if _palettes.is_empty():
		var pals = JSON.parse_string(FileAccess.get_file_as_string("res://cockpit/palettes.json"))
		for k in pals:
			var list: Array[Color] = []
			for h in pals[k]:
				list.append(Color.html(h))
			_palettes[int(k)] = list
	var src: Array[Color] = _palettes.get(p, _palettes[1])
	if not half:
		return src
	var out: Array[Color] = []
	for c in src:
		out.append(Color8(dac8(c.r8 >> 2 >> 1), dac8(c.g8 >> 2 >> 1), dac8(c.b8 >> 2 >> 1)))
	return out


## A 6-bit VGA DAC value as 8 bits.
static func dac8(v: int) -> int:
	return (v << 2) | (v >> 4)


## Colour index `i` (a face colour or an FX colour) as the original showed it on the current planet.
static func colour(i: int) -> Color:
	return palette(planet)[i & 15]


## The classic blockout material of the current planet (unlit planet palette, half-bright back faces).
static func material() -> ShaderMaterial:
	var m: ShaderMaterial = _materials.get(planet)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = _SHADER
		var ega := PackedVector3Array()
		var front := PackedVector3Array()
		var back := PackedVector3Array()
		var half := palette(planet, true)
		for i in 16:
			var e: Color = Palette.EGA[i]
			ega.append(Vector3(e.r, e.g, e.b))
			var b := half[i].srgb_to_linear()
			back.append(Vector3(b.r, b.g, b.b))
		m.set_shader_parameter("ega", ega)
		m.set_shader_parameter("front", _front(planet))
		m.set_shader_parameter("back", back)
		m.set_shader_parameter("classic_rows", _rows.x)
		m.set_shader_parameter("classic_row0", _rows.y)
		_materials[planet] = m
	return m


## The original view rows of the classic windscreen in the viewport (main.gd, every classic frame): `rows` =
## original rows spanning the viewport's height, `row0` = the original view row at its top (view row 0 = screen
## row 31). The far-object interlace keeps the odd view rows (2DAF:07CC). (0, 0) = no grid. The talking head's
## material keeps none.
static func set_rows(rows: float, row0: float) -> void:
	var v := Vector2(rows, row0)
	if v == _rows:
		return
	_rows = v
	for p in _materials:
		(_materials[p] as ShaderMaterial).set_shader_parameter("classic_rows", rows)
		(_materials[p] as ShaderMaterial).set_shader_parameter("classic_row0", row0)


## Entries 0..15 of planet `p` as the DAC holds them now (the conversation's palette fade, ClassicFade.fade6), linear.
static func _front(p: int) -> PackedVector3Array:
	var front := PackedVector3Array()
	for c in palette(p):
		var f := ClassicFade.fade6(c).srgb_to_linear()
		front.append(Vector3(f.r, f.g, f.b))
	return front


## ClassicFade.push: the faded entries 0..15 into the classic materials (face colours, FX flat colours). The back
## faces (entries 0x80..0x8F) are not faded: the original's fade only steps entries 0..15 (30AF:0246..02BA).
static func set_fade() -> void:
	for p in _materials:
		(_materials[p] as ShaderMaterial).set_shader_parameter("front", _front(p))
	for key in _flat:
		(_flat[key] as StandardMaterial3D).albedo_color = ClassicFade.fade6(palette(key / 16)[key % 16])


## The conversation palette (6-bit VGA RGB, EMPIRE.EXE DS:08A8; egaMap DS:0888, masks DS:0864): the talk start
## points the palette descriptor [0x3E54] at it and applies it (17E4:292B..2951, 36C9:0144) before EMPSPK.CMP is
## drawn, on every planet. 0..6 an olive ramp (the EMPSPK frame), 7 white, 8 black, 9 purple, 10 cyan, 11..15 a
## skin ramp. HEAD.CMP's painted portraits / shoulders and the FIGUR heads' face colours (11..15 skin, 7 eye
## whites, 8 pupils, brows and mouth) index it.
const DIALOGUE_PALETTE := [
	[11, 12, 0], [7, 7, 0], [16, 17, 2], [21, 22, 6], [27, 29, 11], [33, 36, 18], [48, 51, 38], [63, 63, 63],
	[0, 0, 0], [32, 20, 30], [0, 38, 38], [51, 27, 7], [54, 33, 15], [57, 39, 24], [60, 46, 33], [63, 53, 44]]
## Colour index of the head window's backdrop: the head buffer is filled with colour 8 (17E4:261F..2637) before
## the shoulders sprite (HEAD.RXY 5..8) and the head are drawn into it.
const DIALOGUE_BACKDROP := 8
static var _dialogue_material: ShaderMaterial


## Conversation palette entry `i` (sRGB).
static func dialogue_colour(i: int) -> Color:
	var c: Array = DIALOGUE_PALETTE[i & 15]
	return Color8(dac8(c[0]), dac8(c[1]), dac8(c[2]))


## The original talking head's material: face colour = conversation palette entry, flat and unlit, both sides
## alike. The head has its own small renderer (1B4D:000F / 0139: project, then fill each polygon of the four
## sorted groups with its colour byte, 2EB6:01B5): no lighting, no back-face cull and no 0x80 back-face colours.
static func dialogue_material() -> ShaderMaterial:
	if _dialogue_material == null:
		var m := ShaderMaterial.new()
		m.shader = _SHADER
		var ega := PackedVector3Array()
		var cols := PackedVector3Array()
		for i in 16:
			var e: Color = Palette.EGA[i]
			ega.append(Vector3(e.r, e.g, e.b))
			var f := dialogue_colour(i).srgb_to_linear()
			cols.append(Vector3(f.r, f.g, f.b))
		m.set_shader_parameter("ega", ega)
		m.set_shader_parameter("front", cols)
		m.set_shader_parameter("back", cols)
		_dialogue_material = m
	return _dialogue_material


## The material a plain blockout wears in the current look (main.gd apply_fx, FX off).
static func blockout_material() -> Material:
	return material() if active else Palette.blockout_material


## FX bits 6/7/9 and 3/8 (flat colour `i`): unlit planet colour in the classic look (cached per colour).
static func flat_material(i: int) -> StandardMaterial3D:
	var key := planet * 16 + (i & 15)
	var m: StandardMaterial3D = _flat.get(key)
	if m == null:
		m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = ClassicFade.fade6(colour(i))
		_flat[key] = m
	return m


## A plain (non-art) blockout swapped between the EGA and the classic material. Other materials (FX colours)
## are left to main.gd apply_fx.
static func apply_blockout(gi: GeometryInstance3D, on: bool) -> void:
	if on and gi.material_override == Palette.blockout_material:
		gi.material_override = material()
	elif not on and gi.material_override is ShaderMaterial and (gi.material_override as ShaderMaterial).shader == _SHADER:
		gi.material_override = Palette.blockout_material


## Root of an art replacement (the node that carries the blockout hull)?
static func is_art(node: Node) -> bool:
	return node is GeometryInstance3D and node.has_meta("art_replacement")


## Is `visual` currently drawn as its original model?
static func shown(visual: Node) -> bool:
	return visual != null and bool(visual.get_meta("classic", false))


## Switches one art root between its replacement (off) and its original model (on). No-op on other nodes.
static func apply(root: Node, on: bool) -> void:
	if not is_art(root) or shown(root) == on:
		return
	var gi := root as GeometryInstance3D
	if on:
		var detail := root.get_node_or_null("Detail") as GeometryInstance3D
		root.set_meta("classic_prev", [gi.layers, gi.cast_shadow, gi.material_override])
		root.set_meta("classic", true)
		gi.layers = 1
		# the art root itself never casts (art_builder): cast like the Detail did (a shot model keeps none)
		gi.cast_shadow = detail.cast_shadow if detail else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		gi.material_override = material()
		for c in root.get_children():
			if c is Node3D and (c as Node3D).visible:
				(c as Node3D).visible = false
				c.set_meta("classic_hid", true)
	else:
		var prev: Array = root.get_meta("classic_prev", [0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, null])
		root.remove_meta("classic")
		root.remove_meta("classic_prev")
		gi.layers = prev[0]
		gi.cast_shadow = prev[1]
		gi.material_override = prev[2]
		for c in root.get_children():
			if c.has_meta("classic_hid"):
				c.remove_meta("classic_hid")
				(c as Node3D).visible = true
	if root.has_method("classic_changed"):
		root.call("classic_changed", on)


## Every art root under `node` (itself included).
static func roots_under(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	if is_art(node):
		out.append(node)
	for n in node.find_children("*", "GeometryInstance3D", true, false):
		if is_art(n):
			out.append(n)
	return out
