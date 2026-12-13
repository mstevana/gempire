extends MeshInstance3D
## "Ground" child of an architecture replacement's Detail (scripts/art/arch_kit.gd `ground()`): the sand / dust
## drifts piled against walls, posts and plinths. The same models stand on three planets, so the drifts take the
## current planet's soil colour (materials sand_p1 / sand_p2 / sand_p4: the hue is the material's base_tint, the
## vertex tint is near white). Outside the game (previews) the mesh keeps its default "sand" material.

const _MATS := "res://art/materials/sand_p%d.tres"

static var _cache := {}


func _ready() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var p := int(gs.get("planet"))
	if not _cache.has(p):
		var path := _MATS % p
		_cache[p] = load(path) if ResourceLoader.exists(path) else null
	if _cache[p] != null:
		material_override = _cache[p]
