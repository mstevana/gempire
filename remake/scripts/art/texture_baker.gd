extends RefCounted
## Bakes the tileable noise textures shared by every procedural material (res://textures/).
## Saved as ImageTexture .res (with mipmaps) so they load without the import pipeline.

const SIZE := 512
const NOISE_PATH := "res://textures/noise_rgba.res"
const NORMAL_PATH := "res://textures/normal_packed.res"
const LEAF_PATH := "res://textures/leaf_rgba.res"


static func bake_all(force := false) -> void:
	if force or not ResourceLoader.exists(NOISE_PATH) or not ResourceLoader.exists(NORMAL_PATH):
		_bake_noise()
	if force or not ResourceLoader.exists(LEAF_PATH):
		_bake_leaf()


static func _noise(type: int, freq: float, octaves: int, seed_: int, fractal := FastNoiseLite.FRACTAL_FBM) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = type
	n.frequency = freq
	n.fractal_type = fractal
	n.fractal_octaves = octaves
	n.seed = seed_
	return n


static func _img(n: FastNoiseLite, w := SIZE, h := SIZE) -> Image:
	var im := n.get_seamless_image(w, h, false, false, 0.1, true)
	im.convert(Image.FORMAT_L8)
	return im


static func _bake_noise() -> void:
	# R: fbm blotches (~4 features per tile)
	var r := _img(_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.012, 5, 11))
	# G: fine grain
	var g := _img(_noise(FastNoiseLite.TYPE_VALUE_CUBIC, 0.18, 3, 23))
	# B: cellular spots
	var cn := _noise(FastNoiseLite.TYPE_CELLULAR, 0.03, 2, 37)
	cn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	var b := _img(cn)
	# A: vertical streaks (a short seamless strip stretched vertically)
	var a := _img(_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.05, 4, 41), SIZE, SIZE / 16)
	a.resize(SIZE, SIZE, Image.INTERPOLATE_CUBIC)
	# coarse height for the rock/organic normal
	var rn := _noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.02, 6, 53, FastNoiseLite.FRACTAL_RIDGED)
	var coarse := _img(rn)

	var out := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var nrm := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var hf := PackedFloat32Array()
	var hc := PackedFloat32Array()
	hf.resize(SIZE * SIZE)
	hc.resize(SIZE * SIZE)
	for y in SIZE:
		for x in SIZE:
			var cr := r.get_pixel(x, y).r
			var cg := g.get_pixel(x, y).r
			var cb := b.get_pixel(x, y).r
			var ca := a.get_pixel(x, y).r
			out.set_pixel(x, y, Color(cr, cg, cb, ca))
			hf[y * SIZE + x] = cg * 0.7 + cr * 0.3
			hc[y * SIZE + x] = coarse.get_pixel(x, y).r * 0.7 + cb * 0.3
	for y in SIZE:
		for x in SIZE:
			var f := _slope(hf, x, y, 3.0)
			var c := _slope(hc, x, y, 6.0)
			nrm.set_pixel(x, y, Color(f.x * 0.5 + 0.5, f.y * 0.5 + 0.5, c.x * 0.5 + 0.5, c.y * 0.5 + 0.5))
	_save(out, NOISE_PATH)
	_save(nrm, NORMAL_PATH)


static func _slope(h: PackedFloat32Array, x: int, y: int, strength: float) -> Vector2:
	var s := SIZE
	var l := h[y * s + (x - 1 + s) % s]
	var rr := h[y * s + (x + 1) % s]
	var u := h[((y - 1 + s) % s) * s + x]
	var d := h[((y + 1) % s) * s + x]
	var v := Vector3((l - rr) * strength, (u - d) * strength, 1.0).normalized()
	return Vector2(v.x, v.y)


## Leaf/frond texture: R = vein mask, G = edge falloff, B = speckle, A = coverage (alpha-scissor mask).
static func _bake_leaf() -> void:
	var s := 256
	var im := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var sp := _img(_noise(FastNoiseLite.TYPE_CELLULAR, 0.08, 1, 7), s, s)
	for y in s:
		for x in s:
			var u := float(x) / (s - 1) * 2.0 - 1.0   # across
			var v := float(y) / (s - 1)                # along (0 base, 1 tip)
			var width := sin(PI * pow(v, 0.8)) * 0.95
			var inside := 1.0 if absf(u) < width else 0.0
			var mid := 1.0 - smoothstep(0.0, 0.05, absf(u))
			var side := 0.0
			var t := fposmod(v * 9.0 - absf(u) * 3.5, 1.0)
			side = (1.0 - smoothstep(0.0, 0.08, absf(t - 0.5))) * 0.6
			var vein := clampf(maxf(mid, side), 0.0, 1.0)
			var edge := clampf(absf(u) / maxf(width, 0.001), 0.0, 1.0)
			im.set_pixel(x, y, Color(vein, edge, sp.get_pixel(x, y).r, inside))
	_save(im, LEAF_PATH)


static func smoothstep(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _save(im: Image, path: String) -> void:
	im.generate_mipmaps()
	var tex := ImageTexture.create_from_image(im)
	var err := ResourceSaver.save(tex, path)
	if err != OK:
		push_error("texture_baker: cannot save %s (%d)" % [path, err])
