class_name AgeCollision
extends Node3D
## AGE's movement limits besides the solid objects (reveng age/docs/format_3d.md §3-4, 0600:1406..17F4,
## 1DEE:1E43). The original keeps a 256 x 256-bit grid of 8-unit cells that scrolls with the player; the remake
## keeps the same rules over the whole level:
##   * ROADS: when the level's params word +0x2C (`p2C`) is set (M1_00, M1_01, M2_00, M4_01), the grid starts all
##     solid and every ground polygon of the .3DW with >= 3 points CLEARS its bounding box grown by the signed
##     margin params +0x2E (`p2E`, M1_00 -5, M2_00 0, M1_01 1, M4_01 -5): the player can only move inside the
##     union of those rectangles (0600:1423..1798: min / max of the points, -/+ margin, / 8, cleared with an
##     AND mask). It is not a scan conversion of the polygon: the whole rectangle is free, in whole 8-unit cells:
##     min and max are divided by 8 truncating toward zero (0000:27C5) and the cells min / 8 .. max / 8 are
##     cleared inclusive; the player's cell is its position >> 11 of the x256 fixed point, sign kept (0600:0B12..
##     0BCA), the same truncation. So two roads 6 units apart (a PONT00 deck end: tag-10 road to z 3123, the
##     tag-3 road from 3129 after the -5 margin) meet in adjacent cells 390 / 391 with no gap (`cells`; the
##     unit rectangles alone left a 6-unit wall there, fixed 2026-10-04). With p2C = 0 (M4_00,
##     the desert) the grid starts empty. `walkable(x, z)` answers per point; AgePlayer tests x and z separately
##     like the original's per-axis test (0600:0720), so the FORMEC slides along the edges.
##   * Objects (99 < id < 600 at load, mode 2 like GE; SOLID_ON/OFF later) are the WorldLoader's trimesh shapes.
##   * The .3DW `segments` are NOT walls: 1DEE:1E43 (every 10 ticks) places the 20 pooled copies of the
##     level's "segment repeater" objects (plants and posts) along them near the player (AgeMain.build_repeaters,
##     format_level_dat.md §4.3); the original never tests them for collision.
## Coordinates: original units (x, z) as in the .3DW.

var carved := false        # p2C != 0: the grid starts solid and the roads are carved out of it
var margin := 0            # p2E
var rects: Array[Rect2] = []
var cells: Array[Rect2i] = []   # the cleared cells of each rectangle (position = first cell, end = last, inclusive)
var segments: Array = []   # [Vector2 a, Vector2 b] in original units (not collision: see above)
## Debug "No Collision": everything walkable.
var disabled := false


static func build(world_data: Dictionary, params_named: Dictionary) -> AgeCollision:
	var c := AgeCollision.new()
	c.name = "AgeCollision"
	c.carved = int(params_named.get("p2C", 0)) != 0
	c.margin = int(params_named.get("p2E", 0))
	for pl in world_data.get("polylines", []):
		var pts: Array = pl.get("points", [])
		if pts.size() < 3:
			continue
		var r := Rect2(Vector2(pts[0][0], pts[0][1]), Vector2.ZERO)
		for p in pts:
			r = r.expand(Vector2(p[0], p[1]))
		r = r.grow(c.margin)
		if r.size.x >= 0.0 and r.size.y >= 0.0:
			c.rects.append(r)
			var c0 := Vector2i(cell(r.position.x), cell(r.position.y))
			var c1 := Vector2i(cell(r.end.x), cell(r.end.y))
			c.cells.append(Rect2i(c0, c1 - c0))
	for s in world_data.get("segments", []):
		c.segments.append([Vector2(s.x1, s.z1), Vector2(s.x2, s.z2)])
	return c


## The point (original x, z) is free of the road grid: inside a carved rectangle, or no carving at all.
func walkable(x: float, z: float) -> bool:
	if disabled or not carved:
		return true
	var cx := cell(x)
	var cz := cell(z)
	for r in cells:
		if cx >= r.position.x and cx <= r.end.x and cz >= r.position.y and cz <= r.end.y:
			return true
	return false


## The grid cell of an original coordinate: v / 8 truncated toward zero (rectangles 0000:27C5, the player's
## position >> 11 of its x256 fixed point with the sign kept, 0600:0B12..0BCA).
static func cell(v: float) -> int:
	return int(v / 8.0)


func set_disabled(on: bool) -> void:
	disabled = on
