class_name AgeGroundPolys
extends RefCounted
## The .3DW ground polygons drawn flat on the ground in the classic look (F2): DOSBox 2026-10-04 shows Shade's
## roads in M3_00's arrival and M1_00 as flat polygons in palette colour 10, the colour of their tag (the level's
## polygons are tag 10 "road / corridor outlines", reveng age/docs/format_3d.md; M3_00 index 10 = (97, 53, 105)
## exactly as captured, M1_00 (109, 61, 117) = the same index after the level's PALETTE colours), under the models
## and over the ground ramp. Inferred from that: every polygon is filled with its tag as the colour index (the
## renderer routine itself was not traced). The remake look draws its own roads (AgeEnvArt).

const LIFT := 0.004   # metres above the ground: under every model base, never z-fighting the ground plane


## A MeshInstance3D of the world's polygons (`world_data.polylines`: {tag, points [[x, z]...]} in original units),
## colour index = tag in UV.x (age_palette.gdshaderinc), or null when the world has none.
static func build(world_data: Dictionary, material: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for pl in world_data.get("polylines", []):
		var pts: Array = pl.get("points", [])
		if pts.size() < 3:
			continue
		var poly := PackedVector2Array()
		for p in pts:
			poly.append(Vector2(float(p[0]), float(p[1])))
		var tri := Geometry2D.triangulate_polygon(poly)
		if tri.is_empty():
			continue
		var uv := Vector2(float(int(pl.get("tag", 10))), 0.0)
		for i in tri:
			var g := WorldLoader.to_godot([poly[i].x, 0, poly[i].y])
			st.set_uv(uv)
			st.set_uv2(Vector2.ZERO)
			st.add_vertex(Vector3(g.x, LIFT, g.z))
		n += 1
	if n == 0:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "GroundPolys"
	mi.mesh = st.commit()
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
