extends SpriteBillboard
## Root script of a group-3 AGE sprite-model art scene (Beings, creatures, the sprite plants, the transparent NBC
## markers; built by age_g3_build.gd). The root stays a SpriteBillboard (its distance slots filled at instantiation
## from `art_model`, the "Frame" Sprite3D made at load, never saved), so the classic look (F2) draws the original
## frames exactly as before (distance frames, animation frames, hidden during the missile flight) and code / tests
## that treat sprite models as billboards keep working. Remake look: the "Detail" 3D model, the frame hidden.
## Look switch, focal scaling and the Beings' animation: age_g3_driver.gd (shared with age_g3_art.gd).

const Driver := preload("res://scripts/art/age/age_g3_driver.gd")

## The original model's name, e.g. "GORE"; setting it fills the billboard's slots.
@export var art_model := "":
	set(v):
		art_model = v
		_fill()

var drv
## Measurement / "before" screenshots: the original frame in the remake look (the host stays in the remake look).
var _orig_only := false


func _fill() -> void:
	if art_model == "" or not slots.is_empty():
		return
	var m := Model3D.load_model(art_model + ".3D")
	if m == null:
		return
	model_name = art_model.to_upper()
	draw_limit = int(m.sprite.get("draw_limit", -1))
	var info: Dictionary = SpriteBillboard._sprites().get(m.name.to_upper(), {})
	for f in info.get("frames", []):
		if not f is Dictionary or int(f.get("frame", -1)) < 0 or String(f.get("png", "")) == "":
			continue
		var sz: Array = f.get("size", [1, 1])
		slots.append({"dist": int(f.get("max_depth", 0)), "png": Game.data("sprites/" + String(f.png)),
			"size": Vector2(sz[0], sz[1])})
	if sprite == null:
		sprite = Sprite3D.new()
		sprite.name = "Frame"
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.shaded = false
		sprite.double_sided = true
		add_child(sprite)
	if not slots.is_empty():
		_set_slot(0)


func _ready() -> void:
	if sprite == null:
		_fill()
	if slots.is_empty():
		world_px = Model3D.unit_scale
	else:
		super._ready()
	drv = Driver.new(self)
	drv.ready()
	_apply_look()


func _apply_look() -> void:
	set_process(true)
	if sprite:
		super._apply_look()
		if not classic and not _orig_only:
			sprite.visible = false   # remake look: the 3D model instead of the frame
	if drv:
		drv.set_classic_look(classic or _orig_only)


func _process(delta: float) -> void:
	if sprite:
		super._process(delta)
	if drv and not classic and not _orig_only:
		drv.process(delta)
		if drv._kind == "":
			set_process(false)   # a static sprite plant in the remake look: nothing per frame (the host's look switch wakes it)


func set_classic_look(on: bool) -> void:
	_orig_only = on and not SpriteBillboard.classic
	_apply_look()


func set_anim_state(s: String, t := 0.5) -> void:
	if drv:
		drv.set_anim_state(s, t)
