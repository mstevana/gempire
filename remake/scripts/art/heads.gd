extends RefCounted
## The eight talking-head characters (one per FIGUR library), built by heads_build.gd with heads_kit.gd.
##
## Colours follow the original head models read through the planet-1 palette the dialogue screen used
## (FIGUR faces are painted in its two warm ramps: 9-11 tan = lit skin, 12-14 khaki = shaded skin / cloth,
## 15 white, 0-4 blue ramp, 5 green, 6 red, 7 blue = the eyes, 8 black = pupils, brows, mouth).
## Silhouettes follow each library's extra geometry (helmet flaps, tall crowns, wide wings...).
##
##   FIGUR   citizen / merchant   quilted khaki pilot hood, white trim, comm pods
##   FIGURB  customs / police     beige peaked service cap, blue comm headset with red/green LEDs, moustache
##   FIGURC  merchant (planet 2)  tall wrapped sand headdress, gold brow band + jewel, blue / green lappets
##   FIGURD  soldier (Scarlet)    blue-steel combat helmet, red side plates, green crest, raised visor, cheek guards
##   FIGURJ  customs / Green sold. khaki dome helmet with wide swept blue fins, pale-yellow ear discs
##   FIGURK  merchant / citizen   old merchant, stiff khaki hood with white-lined flared wings, white beard
##   FIGURL  merchant             pointed khaki cowl with side flares, braid, goatee
##   FIGURM  merchant             shaven head, tan topknot, gold earrings, one-ear headset, drooping moustache
##
## `HELMET` gives each library's dominant headgear colour (sRGB) for other art (e.g. the pod pilot's helmet).

const FaceKit := preload("res://scripts/art/heads_kit.gd")
const MeshKit := preload("res://scripts/art/mesh_kit.gd")
const Parts := preload("res://scripts/art/parts.gd")

const LIBS := ["FIGUR", "FIGURB", "FIGURC", "FIGURD", "FIGURJ", "FIGURK", "FIGURL", "FIGURM"]

## Planet-1 palette (EMPIRE.EXE DS:045E), sRGB.
const P1 := [
	Color8(0x0c, 0x14, 0x40), Color8(0x24, 0x2c, 0x6c), Color8(0x44, 0x4c, 0x9c), Color8(0x70, 0x74, 0xcc),
	Color8(0xa8, 0xa8, 0xfc), Color8(0x00, 0xc8, 0x00), Color8(0xfc, 0x00, 0x00), Color8(0x00, 0x00, 0xd4),
	Color8(0x00, 0x00, 0x00), Color8(0xd0, 0xa8, 0x70), Color8(0xe8, 0xcc, 0x80), Color8(0xfc, 0xf0, 0x94),
	Color8(0x70, 0x68, 0x58), Color8(0x98, 0x90, 0x78), Color8(0xc4, 0xb8, 0x9c), Color8(0xe0, 0xe0, 0xfc),
]

const HELMET := {
	"FIGUR": Color(0.6, 0.57, 0.47), "FIGURB": Color(0.3, 0.34, 0.58), "FIGURC": Color(0.78, 0.72, 0.57),
	"FIGURD": Color(0.42, 0.45, 0.64), "FIGURJ": Color(0.62, 0.58, 0.47), "FIGURK": Color(0.66, 0.62, 0.5),
	"FIGURL": Color(0.55, 0.51, 0.42), "FIGURM": Color(0.74, 0.6, 0.4),
}


## A palette colour made physical: pulled towards `nat` so it reads as paint / cloth, not flat EGA.
static func pal(i: int, nat := Color(-1, 0, 0), amt := 0.3) -> Color:
	var c: Color = P1[i]
	if nat.r < 0.0:
		nat = Color(c.get_luminance(), c.get_luminance(), c.get_luminance())
	return c.lerp(nat, amt)


## Species. Every head keeps its library's headgear, silhouette and colour zones; the faces are pushed away
## from human: non-human skin tones with scales / spots / stripes (skin_fx -> head_skin), eyes without
## whites (eye_fx -> head_eye: dark sclera, big iris, slit pupils), flat noses with slits, fleshy brow
## plates instead of hair brows, bony ridges, tendrils (barbels) where the originals had moustaches and
## beards (their role cue). `barbel_pairs`: mirrored tendrils [theta, y above the mouth line, length,
## root radius, dir x, dir y, dir z, droop, curl]; `barbels_mid`: single ones on the midline (same fields).
##
##   FIGUR   grey-green, fine scales, big amber slit eyes, forehead crest
##   FIGURB  ochre reptile, spotted scales, orange goat-slit eyes, knobbed brows, drooping barbels
##   FIGURC  dusky mauve, freckle clusters, glowing green eyes, cheek ridges, barbels + chin tendrils
##   FIGURD  slate armour-scaled, small deep red slit eyes, heavy brow / cheek / jaw ridges, fangs, eye mask
##   FIGURJ  pale teal amphibian, huge black eyes, no nose, tiny mouth, dappled
##   FIGURK  old: pale lavender, white brow plates, milky eyes, forehead folds, white tendril beard
##   FIGURL  olive, striped, beak nose, yellow slit eyes slanted up, angular ridges, chin tendril
##   FIGURM  sandy, striped scalp with ridges, fin ears, violet eyes, heavy drooping barbels
const ALIEN := {
	"brow_hair": false, "lashes": false, "folds": 0.25, "stubble": 0.0, "moustache": 0.0, "beard": 0.0,
	"goatee": 0.0, "alae": 0.0, "nose": 0.18, "slits": 1.0, "lip_up": 0.45, "lip_lo": 0.55, "brow_plate": 1.0,
	"brow_ridge": 0.6, "age": 0.1, "pattern_mask_face": 0.75, "chin_len": 0.92, "mouth_y": -0.073,
}

const SPECS := {
	"FIGUR": {"skin": Color(0.55, 0.63, 0.5), "flush": Color(0.62, 0.6, 0.4), "lip": Color(0.34, 0.38, 0.3),
		"mouth_dark": Color(0.2, 0.12, 0.1), "width": 0.97, "jaw_w": 0.86, "chin_len": 0.93, "chin": 0.8,
		"cheek_fat": 0.25, "eye_s": 1.35, "eye_a": 0.43, "eye_tilt": 10.0, "lid_open": 6.0, "crest": 0.9, "cheek_ridge": 0.5,
		"brow_plate": 0.8, "brow_plate_color": Color(0.42, 0.48, 0.36),
		"iris": Color(0.9, 0.66, 0.14), "iris2": Color(0.55, 0.3, 0.05),
		"eye_fx": {"sclera": Color(0.14, 0.11, 0.05), "iris_size": 0.86, "slit": 0.85, "glow": 0.1},
		"skin_fx": {"scales": 0.6, "scale_size": 320.0, "scale_color": Color(0.62, 0.66, 0.55),
			"scatter_color": Color(0.45, 0.62, 0.2)},
		"suit": Color(0.36, 0.37, 0.36)},
	"FIGURB": {"skin": Color(0.71, 0.6, 0.36), "flush": Color(0.75, 0.46, 0.24), "lip": Color(0.4, 0.29, 0.18),
		"mouth_dark": Color(0.25, 0.1, 0.06), "jaw_w": 1.12, "chin": 1.25, "chin_len": 0.93, "brow_ridge": 1.0,
		"nose": 0.3, "slits": 0.8, "eye_s": 1.12, "eye_a": 0.4, "eye_tilt": 2.0, "jaw_ridge": 0.7,
		"brow_plate": 1.1, "brow_knobs": 3.0, "brow_thick": 1.2, "brow_plate_color": Color(0.42, 0.3, 0.16),
		"iris": Color(0.95, 0.52, 0.1), "iris2": Color(0.62, 0.2, 0.04),
		"eye_fx": {"sclera": Color(0.26, 0.17, 0.07), "iris_size": 0.8, "slit": 1.0, "slit_h": 1.0},
		"skin_fx": {"scales": 0.6, "scale_size": 150.0, "scale_color": Color(0.55, 0.5, 0.4), "spots": 0.55,
			"spot_size": 85.0, "spot_color": Color(0.36, 0.26, 0.12), "scatter_color": Color(0.7, 0.4, 0.1)},
		# whisker style: rooted on the muzzle beside the nose (not at the mouth corners, where a hanging
		# pair read as fangs from the front), sweeping out sideways, slender, tapering, drooping at the ends
		"barbel_color": Color(0.5, 0.36, 0.2), "barbel_tip": Color(0.3, 0.2, 0.1), "barbel_style": "whisker",
		"barbel_pairs": [[0.2, 0.021, 0.066, 0.0029, 1.0, 0.1, 0.28, 0.42, 0.0],
			[0.27, 0.011, 0.052, 0.0023, 1.0, -0.22, 0.22, 0.6, 0.0]],
		"mouth_w": 0.38, "suit": Color(0.16, 0.18, 0.3)},
	"FIGURC": {"skin": Color(0.6, 0.46, 0.55), "flush": Color(0.7, 0.38, 0.5), "lip": Color(0.33, 0.2, 0.3),
		"mouth_dark": Color(0.2, 0.06, 0.12), "width": 1.06, "cheek_fat": 0.6, "jaw_w": 1.0, "nose": 0.2,
		"nose_w": 1.15, "slits": 0.6, "eye_s": 1.25, "eye_a": 0.41, "eye_tilt": 6.0, "lid_open": 5.0, "cheek_ridge": 1.0,
		"forehead_ridges": 0.7, "brow_plate": 0.7, "brow_plate_color": Color(0.36, 0.24, 0.34),
		"iris": Color(0.35, 0.9, 0.45), "iris2": Color(0.08, 0.35, 0.2),
		"eye_fx": {"sclera": Color(0.04, 0.12, 0.07), "iris_size": 0.88, "glow": 0.35},
		"skin_fx": {"spots": 0.7, "spot_size": 170.0, "spot_density": 0.3, "spot_color": Color(0.36, 0.2, 0.36),
			"scatter_color": Color(0.7, 0.2, 0.45)},
		"marks": [{"kind": "dots", "color": Color(0.25, 0.12, 0.25), "amt": 0.8}],
		"barbel_color": Color(0.32, 0.2, 0.28), "barbel_tip": Color(0.18, 0.1, 0.16),
		"barbel_pairs": [[0.22, 0.009, 0.036, 0.0042, 0.35, -0.35, 0.8, 1.3, 0.0],
			[0.1, -0.03, 0.021, 0.0034, 0.2, -0.35, 0.8, 1.3, 0.0]],
		"barbels_mid": [[0.0, -0.029, 0.027, 0.0039, 0.0, -0.35, 0.8, 1.3, 0.0]],
		"suit": Color(0.42, 0.3, 0.2)},
	"FIGURD": {"skin": Color(0.45, 0.51, 0.6), "flush": Color(0.4, 0.44, 0.62), "lip": Color(0.26, 0.28, 0.34),
		"mouth_dark": Color(0.14, 0.04, 0.05), "jaw_w": 1.16, "chin_len": 0.95, "brow_ridge": 1.6, "cheekbone": 1.3,
		"cheek_fat": 0.2, "socket": 1.35, "eye_s": 0.95, "eye_a": 0.38, "eye_tilt": 12.0, "cheek_ridge": 1.3,
		"jaw_ridge": 1.1, "brow_plate": 1.4, "brow_knobs": 4.0, "brow_thick": 1.2,
		"brow_plate_color": Color(0.3, 0.33, 0.42), "teeth_points": 1.0, "nose": 0.25,
		"iris": Color(1.0, 0.18, 0.08), "iris2": Color(1.0, 0.62, 0.12),
		"eye_fx": {"sclera": Color(0.1, 0.02, 0.02), "iris_size": 0.9, "slit": 0.9, "glow": 0.7},
		"skin_fx": {"scales": 1.0, "scale_size": 170.0, "scale_color": Color(0.42, 0.42, 0.5), "scale_bump": 0.9,
			"scatter_color": Color(0.3, 0.35, 0.7)},
		"marks": [{"kind": "mask", "color": Color(0.16, 0.18, 0.25), "amt": 0.55}],
		"suit": Color(0.3, 0.32, 0.38)},
	"FIGURJ": {"skin": Color(0.55, 0.72, 0.68), "flush": Color(0.45, 0.68, 0.74), "lip": Color(0.36, 0.5, 0.5),
		"mouth_dark": Color(0.12, 0.14, 0.16), "width": 0.95, "jaw_w": 0.78, "chin": 0.6, "chin_len": 0.87,
		"cheek_fat": 0.4, "nose": 0.0, "slits": 0.7, "slit_y": -0.047, "mouth_w": 0.3, "lip_up": 0.3, "lip_lo": 0.35,
		"eye_s": 1.6, "eye_a": 0.48, "eye_tilt": 8.0, "lid_open": 14.0, "brow_plate": 0.45, "brow_ridge": 0.3,
		"iris": Color(0.1, 0.16, 0.32), "iris2": Color(0.02, 0.03, 0.06),
		"eye_fx": {"sclera": Color(0.02, 0.03, 0.05), "iris_size": 0.96},
		"skin_fx": {"spots": 0.55, "spot_size": 110.0, "spot_density": 0.4, "spot_color": Color(0.32, 0.48, 0.52),
			"scatter_color": Color(0.2, 0.6, 0.5)},
		"marks": [{"kind": "chin", "color": Color(0.82, 0.88, 0.78), "amt": 0.6}],
		"suit": Color(0.2, 0.26, 0.42)},
	"FIGURK": {"skin": Color(0.7, 0.66, 0.73), "flush": Color(0.72, 0.56, 0.66), "lip": Color(0.42, 0.36, 0.44),
		"mouth_dark": Color(0.2, 0.1, 0.15), "age": 0.45, "folds": 0.15, "nose": 0.1, "nose_hook": 0.3,
		"alae": 0.0, "slits": 0.9, "socket": 1.35, "eye_s": 1.25, "eye_a": 0.45, "eye_tilt": -6.0, "lid_open": 3.0, "crest": 0.9,
		"forehead_ridges": 1.3, "temple_pits": 1.4, "cheek_ridge": 1.1, "brow_plate": 0.9, "brow_thick": 1.2, "brow_arch": 0.6,
		"brow_shelf": 1.8, "forehead_bulge": 1.0, "face_taper": 1.0, "cheekbone": 1.4, "width": 1.04, "jaw_w": 0.8,
		"brow_plate_color": Color(0.9, 0.88, 0.85), "cheek_fat": 0.05, "chin_len": 0.9,
		"iris": Color(0.72, 0.84, 0.92), "iris2": Color(0.92, 0.94, 0.96),
		"eye_fx": {"sclera": Color(0.12, 0.12, 0.2), "iris_size": 0.9, "slit": 0.5},
		"skin_fx": {"scales": 0.35, "scale_size": 360.0, "scale_color": Color(0.75, 0.72, 0.78), "spots": 0.4,
			"spot_size": 120.0, "spot_density": 0.25, "spot_color": Color(0.5, 0.44, 0.52),
			"scatter_color": Color(0.6, 0.35, 0.55)},
		"barbel_color": Color(0.9, 0.88, 0.84), "barbel_tip": Color(0.97, 0.96, 0.93),
		"barbel_pairs": [[0.2, 0.01, 0.026, 0.0026, 0.5, -0.35, 0.8, 1.3, 0.0],
			[0.06, -0.03, 0.06, 0.0024, 0.1, -0.35, 0.8, 1.3, 0.0],
			[0.17, -0.029, 0.058, 0.0024, 0.2, -0.35, 0.8, 1.3, 0.0],
			[0.3, -0.027, 0.055, 0.0023, 0.3, -0.35, 0.8, 1.3, 0.0],
			[0.45, -0.024, 0.05, 0.0022, 0.35, -0.35, 0.8, 1.3, 0.0],
			[0.62, -0.02, 0.045, 0.0022, 0.4, -0.35, 0.8, 1.3, 0.0],
			[0.82, -0.014, 0.04, 0.002, 0.4, -0.35, 0.8, 1.3, 0.0],
			[1.02, -0.008, 0.034, 0.002, 0.4, -0.35, 0.8, 1.3, 0.0]],
		"barbels_mid": [[0.0, -0.031, 0.066, 0.003, 0.0, -0.35, 0.8, 1.3, 0.0]],
		"suit": Color(0.46, 0.42, 0.34)},
	"FIGURL": {"skin": Color(0.6, 0.57, 0.36), "flush": Color(0.66, 0.5, 0.3), "lip": Color(0.34, 0.3, 0.2),
		"mouth_dark": Color(0.18, 0.1, 0.05), "width": 0.92, "jaw_w": 0.8, "chin": 1.0, "chin_len": 0.95,
		"cheek_fat": 0.05, "cheekbone": 1.5, "cheek_ridge": 1.0, "cheek_ridge_y": -0.028, "nose": 1.35,
		"nose_len": 1.3, "nose_hook": 1.5, "nose_w": 0.72, "slits": 0.0, "alae": 0.15, "eye_s": 1.15,
		"eye_a": 0.42, "eye_tilt": 16.0, "brow_plate": 1.0, "brow_arch": 1.7, "brow_plate_color": Color(0.3, 0.28, 0.14),
		"iris": Color(0.98, 0.86, 0.2), "iris2": Color(0.75, 0.42, 0.05),
		"eye_fx": {"sclera": Color(0.2, 0.17, 0.05), "iris_size": 0.86, "slit": 1.0},
		"skin_fx": {"stripes": 0.65, "stripe_freq": 9.0, "stripe_front": 0.3, "stripe_color": Color(0.3, 0.27, 0.13),
			"scales": 0.35, "scale_size": 280.0, "scale_color": Color(0.6, 0.58, 0.45),
			"scatter_color": Color(0.6, 0.5, 0.15)},
		"marks": [{"kind": "tear", "color": Color(0.2, 0.18, 0.08), "amt": 0.8}],
		"barbel_color": Color(0.26, 0.22, 0.12), "barbel_tip": Color(0.14, 0.12, 0.06),
		"barbels_mid": [[0.0, -0.031, 0.045, 0.005, 0.0, -0.35, 0.8, 1.3, 0.0]],
		"barbel_pairs": [[0.18, 0.009, 0.018, 0.0031, 0.5, -0.35, 0.8, 1.3, 0.0]],
		"suit": Color(0.3, 0.26, 0.22)},
	"FIGURM": {"skin": Color(0.8, 0.58, 0.38), "scalp": Color(0.78, 0.56, 0.36), "flush": Color(0.85, 0.48, 0.28),
		"lip": Color(0.4, 0.24, 0.16), "mouth_dark": Color(0.22, 0.08, 0.05), "width": 1.08, "cheek_fat": 0.8,
		"nose": 0.2, "nose_w": 1.3, "slits": 0.9, "ears": true, "ear_style": "fin", "scalp_ridges": 1.0,
		"crest": 0.5, "eye_s": 1.3, "eye_a": 0.44, "eye_tilt": 9.0, "lid_open": 4.0, "cheek_ridge": 0.8, "brow_plate": 1.2, "brow_knobs": 3.0,
		"brow_thick": 1.3, "brow_plate_color": Color(0.62, 0.42, 0.26), "jaw_ridge": 0.5,
		"iris": Color(0.78, 0.3, 0.85), "iris2": Color(0.95, 0.72, 0.3),
		"eye_fx": {"sclera": Color(0.16, 0.06, 0.16), "iris_size": 0.82, "glow": 0.2},
		"skin_fx": {"stripes": 0.8, "stripe_freq": 17.0, "stripe_front": 0.6, "stripe_color": Color(0.32, 0.18, 0.1),
			"scatter_color": Color(0.8, 0.35, 0.1)},
		"barbel_color": Color(0.32, 0.2, 0.12), "barbel_tip": Color(0.2, 0.12, 0.07),
		"barbel_pairs": [[0.2, 0.01, 0.033, 0.0059, 0.6, -0.35, 0.8, 1.3, 0.0],
			[0.3, 0.004, 0.024, 0.0042, 0.9, -0.35, 0.8, 1.3, 0.0]],
		"suit": Color(0.35, 0.24, 0.16)},
}


## The full spec of a library: ALIEN defaults, then the library's own values; tendril tables expanded.
static func spec(lib: String) -> Dictionary:
	var d: Dictionary = ALIEN.duplicate()
	var s: Dictionary = SPECS.get(lib, SPECS.FIGUR)
	for k in s:
		d[k] = s[k]
	var ym: float = d.get("mouth_y", -0.076)
	var bars := []
	var tip: Color = d.get("barbel_tip", Color(-1, 0, 0))
	var whisker: bool = d.get("barbel_style", "") == "whisker"
	for e in d.get("barbel_pairs", []):
		for sg in [-1.0, 1.0]:
			bars.append(_whisker(e, sg, ym, tip) if whisker else _barbel(e, sg, ym, tip))
	for e in d.get("barbels_mid", []):
		bars.append(_whisker(e, 1.0, ym, tip) if whisker else _barbel(e, 1.0, ym, tip))
	d.barbels = bars
	return d


static func _barbel(e: Array, sg: float, ym: float, tip: Color) -> Dictionary:
	# short thick forward-pointing tendrils read as tusks / horns from the side: the short ones are
	# lengthened, all are thinned, and they leave the skin more downwards than forwards (whisker-like)
	var ln := float(e[2])
	if ln < 0.045:
		ln *= 1.45
	var b := {"th": sg * float(e[0]), "y": ym + float(e[1]), "len": ln, "r": float(e[3]) * 0.72,
		"dir": Vector3(sg * float(e[4]), float(e[5]) - 0.35, float(e[6]) * 0.55), "droop": e[7], "curl": e[8]}
	if tip.r >= 0.0:
		b.tip = tip
	return b


## "whisker" barbels (`barbel_style`, FIGURB): the table values are used as given (no lengthening, no
## downward bias), thinner, tapering to a fine tip with a slight wave, so from the front they splay out
## like catfish barbels instead of hanging beside the mouth like fangs.
static func _whisker(e: Array, sg: float, ym: float, tip: Color) -> Dictionary:
	var b := {"th": sg * float(e[0]), "y": ym + float(e[1]), "len": float(e[2]), "r": float(e[3]),
		"dir": Vector3(sg * float(e[4]), float(e[5]), float(e[6])), "droop": e[7], "curl": e[8],
		"taper": 0.72, "wave": 0.07}
	if tip.r >= 0.0:
		b.tip = tip
	return b


## Face mesh + extras on the kit: brows, facial hair, mouth, ears.
static func build_face(fk: FaceKit) -> void:
	fk.build_skin()
	fk.build_brows()
	fk.build_moustache(float(fk.spec.get("moustache", 0.0)))
	if float(fk.spec.get("beard", 0.0)) > 0.0:
		fk.build_beard(float(fk.spec.beard), true)
	elif float(fk.spec.get("goatee", 0.0)) > 0.0:
		fk.build_beard(float(fk.spec.goatee), false)
	fk.build_barbels()
	fk.build_mouth()
	fk.build_ears()


static func build_gear(lib: String, k: MeshKit, fk: FaceKit) -> void:
	var sp: Dictionary = fk.spec
	_collar(k, sp.get("suit", Color(0.33, 0.35, 0.34)))
	match lib:
		"FIGUR": _gear_citizen(k, fk)
		"FIGURB": _gear_officer(k, fk)
		"FIGURC": _gear_wrap(k, fk)
		"FIGURD": _gear_soldier(k, fk)
		"FIGURJ": _gear_finned(k, fk)
		"FIGURK": _gear_winged_hood(k, fk)
		"FIGURL": _gear_cowl(k, fk)
		"FIGURM": _gear_topknot(k, fk)


# ============================================================================ shared parts

## Suit collar + the steel neck ring (as on the pod pilot).
static func _collar(k: MeshKit, suit: Color) -> void:
	k.push(Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.006)))
	k.push_tint(suit)
	k.push(Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.9)), Vector3.ZERO))
	k.lathe("cloth", [Vector2(0.15, -0.3), Vector2(0.118, -0.255), Vector2(0.092, -0.222), Vector2(0.079, -0.2),
		Vector2(0.075, -0.188)], 36, true)
	k.pop()
	k.pop_tint()
	k.push_tint(Color(0.3, 0.31, 0.33))
	k.lathe("steel", [Vector2(0.079, -0.198), Vector2(0.083, -0.19), Vector2(0.082, -0.178), Vector2(0.075, -0.172),
		Vector2(0.068, -0.174)], 36, true)
	k.pop_tint()
	# collar clasp + a status LED
	k.push_tint(Color(0.2, 0.2, 0.21))
	k.box("steel", Vector3(0, -0.186, 0.08), Vector3(0.022, 0.012, 0.008), 0.002)
	k.pop_tint()
	k.push_tint(Color(0.3, 1.0, 0.5))
	k.box("glow_soft", Vector3(0.006, -0.185, 0.0845), Vector3(0.004, 0.003, 0.002))
	k.pop_tint()
	k.pop()


## Map for a head-hugging shell: t rows top -> bottom (crown dense), s around (-PI..PI), bottom rim yb(theta).
static func _cap_map(yb: Callable) -> Callable:
	return func(t: float, s: float) -> Vector2:
		var th := lerpf(-PI, PI, s)
		var y0 := FaceKit.Y_TOP - 0.0012
		var y1: float = yb.call(th)
		return Vector2(th, lerpf(y0, y1, t * t))


## Generic shell on a (t, s) map. off(th, y) -> metres. Emits smooth normals, an inner skin and rims.
static func _shell(k: MeshKit, fk: FaceKit, key: String, nt: int, ns: int, map: Callable, off: Callable,
		thick := 0.004, closed := false, rim_top := false) -> Array:
	var outer := []
	var inner := []
	for i in nt + 1:
		var ro := []
		var ri := []
		for j in ns + 1:
			var ty: Vector2 = map.call(float(i) / nt, float(j) / ns)
			var o: float = off.call(ty.x, ty.y)
			var p := fk.skin(ty.x, ty.y, 0, 1)
			var n := fk.skin_normal(ty.x, ty.y, 0, 1)
			ro.append(p + n * o)
			ri.append(p + n * (o - thick))
		outer.append(ro)
		inner.append(ri)
	var nrm := func(g: Array, i: int, j: int) -> Vector3:
		var jl := j - 1
		var jr := j + 1
		if closed:
			if jl < 0:
				jl = ns - 1
			if jr > ns:
				jr = 1
		jl = clampi(jl, 0, ns)
		jr = clampi(jr, 0, ns)
		var il := clampi(i - 1, 0, nt)
		var ir := clampi(i + 1, 0, nt)
		var n: Vector3 = (g[i][jr] - g[i][jl]).cross(g[il][j] - g[ir][j])
		if n.length_squared() < 1e-18:
			n = (g[i][j] - Vector3(0, -0.03, 0))
		return n.normalized()
	for i in nt:
		for j in ns:
			var A: Vector3 = outer[i][j]
			var B: Vector3 = outer[i][j + 1]
			var C: Vector3 = outer[i + 1][j + 1]
			var D: Vector3 = outer[i + 1][j]
			var nA: Vector3 = nrm.call(outer, i, j)
			var nB: Vector3 = nrm.call(outer, i, j + 1)
			var nC: Vector3 = nrm.call(outer, i + 1, j + 1)
			var nD: Vector3 = nrm.call(outer, i + 1, j)
			k.tri_n(key, A, D, C, nA, nD, nC)
			k.tri_n(key, A, C, B, nA, nC, nB)
			if thick > 0.0:
				var a2: Vector3 = inner[i][j]
				var b2: Vector3 = inner[i][j + 1]
				var c2: Vector3 = inner[i + 1][j + 1]
				var d2: Vector3 = inner[i + 1][j]
				k.tri_n(key, a2, c2, d2, -nA, -nC, -nD)
				k.tri_n(key, a2, b2, c2, -nA, -nB, -nC)
	if thick > 0.0:
		var ea := k.color.a
		k.color.a = 1.0
		for j in ns:
			k.quad(key, outer[nt][j], inner[nt][j], inner[nt][j + 1], outer[nt][j + 1], -1.0, false)
			if rim_top:
				k.quad(key, outer[0][j], outer[0][j + 1], inner[0][j + 1], inner[0][j], -1.0, false)
		if not closed:
			for i in nt:
				k.quad(key, outer[i][0], outer[i + 1][0], inner[i + 1][0], inner[i][0], -1.0, false)
				k.quad(key, outer[i][ns], inner[i][ns], inner[i + 1][ns], outer[i + 1][ns], -1.0, false)
		k.color.a = ea
	return outer


## Hood around the face: covers the crown and sides, open over the face. a_open(y) = half-angle of the
## opening per height (0 above the brow line). Returns the edge loop (for trims).
static func _hood(k: MeshKit, fk: FaceKit, key: String, top_open: float, side_a: float, y_bot: float,
		off: Callable, nt := 34, ns := 72) -> Array:
	var aopen := func(y: float) -> float:
		return side_a * sqrt(clampf((top_open - y) / 0.028, 0.0, 1.0))
	var map := func(t: float, s: float) -> Vector2:
		var y: float
		var tt := t * 1.0
		if tt < 0.45:
			y = lerpf(FaceKit.Y_TOP - 0.0012, top_open, pow(tt / 0.45, 2.0))
		else:
			y = lerpf(top_open, y_bot, (tt - 0.45) / 0.55)
		var ao: float = aopen.call(y)
		return Vector2(lerpf(ao, TAU - ao, s), y)
	_shell(k, fk, key, nt, ns, map, off, 0.005, false)
	# the face-opening edge
	var loop := []
	for i in range(24, -1, -1):
		var y := lerpf(top_open, y_bot, float(i) / 24.0)
		var ao: float = aopen.call(y)
		loop.append([ao, y])
	for i in range(1, 25):
		var y := lerpf(top_open, y_bot, float(i) / 24.0)
		loop.append([-aopen.call(y), y])
	return loop


static func _trim(k: MeshKit, fk: FaceKit, key: String, loop: Array, off: Callable, r: float) -> void:
	var pts := []
	var rad := []
	for q in loop:
		pts.append(fk.hug(q[0], q[1], off.call(q[0], q[1])))
		rad.append(r)
	k.tube(key, pts, rad, 8, true)


## Comm pod over the ear (the pod pilots' helmet language): disc, rim, grille, optional LED.
static func _ear_pod(k: MeshKit, fk: FaceKit, sg: float, y: float, off: float, r: float, col: Color, led := Color(-1, 0, 0)) -> Vector3:
	var c := fk.hug(sg * 1.62, y, off)
	var n := fk.skin_normal(sg * 1.62, y, 0, 1)
	var b := Basis(Quaternion(Vector3.UP, n))
	k.push(Transform3D(b, c))
	k.push_tint(col)
	k.cyl("plastic", Vector3.ZERO, r, r * 0.9, 0.011, 20)
	k.pop_tint()
	k.push_tint(col.darkened(0.35))
	k.cyl("plastic", Vector3(0, 0.011, 0), r * 0.8, r * 0.62, 0.004, 20)
	k.pop_tint()
	k.push_tint(Parts.DARK_STEEL)
	for i in 4:
		k.box("steel", Vector3(0, 0.0152, (i - 1.5) * r * 0.26), Vector3(r * 1.0, 0.0012, r * 0.1), 0.0004)
	k.pop_tint()
	if led.r >= 0.0:
		k.push_tint(led)
		k.sphere("glow", Vector3(r * 0.78, 0.008, r * 0.45), Vector3.ONE * 0.0018, 3, 6)
		k.pop_tint()
	k.pop()
	return c


static func _q(v: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, v.normalized()))


# ============================================================================ FIGUR: citizen

static func _gear_citizen(k: MeshKit, fk: FaceKit) -> void:
	var cloth := Color(0.62, 0.58, 0.48)
	var off := func(th: float, y: float) -> float:
		var quilt := 0.0016 * pow(absf(sin(th * 8.0)), 0.6)
		var top := 0.004 * FaceKit.sstep(0.06, 0.11, y)
		var back := 0.004 * FaceKit.sstep(0.0, -1.0, cos(th))
		return 0.009 + quilt + top + back + 0.005 * FaceKit.sstep(-0.1, -0.16, y)
	k.push_tint(cloth)
	var loop := _hood(k, fk, "cloth", 0.047, 1.2, -0.19, off)
	k.pop_tint()
	k.push_tint(pal(15, Color(0.85, 0.84, 0.8), 0.4))
	_trim(k, fk, "cloth", loop, func(th: float, y: float) -> float: return 0.009, 0.0048)
	k.pop_tint()
	# seam band over the crown (front to back)
	var pts := []
	var rad := []
	for i in 13:
		var t := float(i) / 12.0
		var th := 0.0 if t < 0.5 else PI
		var y := lerpf(0.047, FaceKit.Y_TOP, t * 2.0) if t < 0.5 else lerpf(FaceKit.Y_TOP, -0.02, (t - 0.5) * 2.0)
		pts.append(fk.hug(th, y, off.call(th, y) + 0.001))
		rad.append(0.0028)
	k.push_tint(cloth.darkened(0.25))
	k.tube("cloth", pts, rad, 6, true)
	k.pop_tint()
	for sg in [-1.0, 1.0]:
		_ear_pod(k, fk, sg, -0.012, 0.016, 0.024, pal(13, Color(0.5, 0.48, 0.42), 0.4), Color(0.3, 1.0, 0.5) if sg > 0 else Color(-1, 0, 0))
	# throat mic tab
	k.push_tint(Color(0.12, 0.12, 0.13))
	k.box("rubber", fk.hug(0.0, -0.17, 0.02), Vector3(0.018, 0.01, 0.008), 0.003)
	k.pop_tint()


# ============================================================================ FIGURB: customs / police officer

static func _gear_officer(k: MeshKit, fk: FaceKit) -> void:
	var beige := pal(9, Color(0.72, 0.66, 0.54), 0.35)
	var band := pal(1, Color(0.15, 0.16, 0.22), 0.25)
	# cap crown: flares out above the band, raised at the front
	var off := func(th: float, y: float) -> float:
		var flare := 0.024 * FaceKit.g(y, 0.098, 0.018)
		var front := 0.012 * maxf(cos(th), 0.0) * FaceKit.g(y, 0.105, 0.02)
		return 0.009 + flare + front + 0.004 * FaceKit.sstep(0.105, 0.118, y)
	var map := _cap_map(func(_th: float) -> float: return 0.052)
	k.push_tint(beige)
	_shell(k, fk, "cloth", 22, 64, map, off, 0.004, true)
	k.pop_tint()
	# band
	var bmap := func(t: float, s: float) -> Vector2:
		return Vector2(lerpf(-PI, PI, s), lerpf(0.058, 0.036, t))
	k.push_tint(band)
	_shell(k, fk, "cloth", 4, 64, bmap, func(_th: float, _y: float) -> float: return 0.0105, 0.004, true, true)
	k.pop_tint()
	# peak (visor): a curved gloss-black plate in front of the band
	var inner := []
	var outer := []
	for i in 17:
		var th := lerpf(-1.05, 1.05, float(i) / 16.0)
		var p := fk.hug(th, 0.038, 0.011)
		var n := fk.skin_normal(th, 0.038, 0, 1)
		n.y = 0.0
		n = n.normalized()
		var reach := 0.052 * pow(cos(th * 0.95), 0.8)
		inner.append(p)
		outer.append(p + n * reach + Vector3(0, -0.018 * pow(cos(th), 2.0), 0))
	k.push_tint(Color(0.03, 0.03, 0.035))
	for i in 16:
		for dy in [0.0, -0.0025]:
			var a: Vector3 = inner[i] + Vector3(0, dy, 0)
			var b: Vector3 = inner[i + 1] + Vector3(0, dy, 0)
			var c: Vector3 = outer[i + 1] + Vector3(0, dy, 0)
			var d: Vector3 = outer[i] + Vector3(0, dy, 0)
			if dy == 0.0:
				k.quad("plastic", a, b, c, d, -1.0, false)
			else:
				k.quad("plastic", a, d, c, b, -1.0, false)
		k.quad("plastic", outer[i], outer[i + 1], outer[i + 1] + Vector3(0, -0.0025, 0), outer[i] + Vector3(0, -0.0025, 0), 1.0, false)
	k.pop_tint()
	# gold badge + chin cord
	var bp := fk.hug(0.0, 0.05, 0.016)
	k.push(Transform3D(_q(fk.skin_normal(0.0, 0.05, 0, 1)) * Basis(Vector3.RIGHT, PI / 2), bp))
	k.push_tint(pal(10, Color(0.75, 0.6, 0.3), 0.3))
	k.prism("steel", [Vector2(0, -0.011), Vector2(0.009, -0.004), Vector2(0.006, 0.009), Vector2(-0.006, 0.009), Vector2(-0.009, -0.004)], -0.0015, 0.0015, true, false)
	k.pop_tint()
	k.push_tint(pal(6, Color(0.6, 0.15, 0.1), 0.2))
	k.sphere("plastic", Vector3(0, 0.0, 0.002), Vector3(0.003, 0.003, 0.0022), 4, 8)
	k.pop_tint()
	k.pop()
	var cord := []
	var cr := []
	for i in 13:
		var th := lerpf(-1.0, 1.0, float(i) / 12.0)
		cord.append(fk.hug(th, 0.0385, 0.0135))
		cr.append(0.0012)
	k.push_tint(pal(10, Color(0.7, 0.58, 0.3), 0.35))
	k.tube("steel", cord, cr, 5, true)
	k.pop_tint()
	# comm headset: blue ear cups (left 2/3, right 6/5 LEDs), head strap under the cap
	var blue := pal(2, Color(0.25, 0.28, 0.4), 0.3)
	for sg in [-1.0, 1.0]:
		var c := _ear_pod(k, fk, sg, -0.014, 0.01, 0.031, blue, pal(5) if sg > 0 else Color(-1, 0, 0))
		if sg > 0:
			var n := fk.skin_normal(1.62, -0.014, 0, 1)
			k.push_tint(Color(1.0, 0.15, 0.1))
			k.sphere("glow", c + n * 0.016 + Vector3(0, 0.012, 0.012), Vector3.ONE * 0.0018, 3, 6)
			k.pop_tint()
			# boom mic to the mouth corner
			var m0 := c + Vector3(0.0, -0.012, 0.022)
			var mouth := fk.skin(0.55, fk.ym + 0.004, 0) + Vector3(0.006, 0.0, 0.016)
			var mid := m0.lerp(mouth, 0.5) + Vector3(0.018, -0.012, 0.0)
			k.push_tint(Color(0.1, 0.1, 0.11))
			k.tube("rubber", [m0, mid, mouth], [0.0022, 0.002, 0.0018], 6, false)
			k.sphere("rubber", mouth + Vector3(-0.003, 0, 0.002), Vector3(0.0055, 0.0045, 0.0045), 4, 8)
			k.pop_tint()
		else:
			k.push_tint(pal(3))
			k.sphere("glow_soft", c + Vector3(-0.017, 0.012, 0.01), Vector3.ONE * 0.0016, 3, 6)
			k.pop_tint()
	# strap from pod to pod behind the head
	var strap := []
	var sr := []
	for i in 15:
		var th := lerpf(1.62, TAU - 1.62, float(i) / 14.0)
		strap.append(fk.hug(th, 0.02 - 0.03 * sin(PI * float(i) / 14.0), 0.006))
		sr.append(0.0032)
	k.push_tint(blue.darkened(0.3))
	k.tube("rubber", strap, sr, 6, true)
	k.pop_tint()


# ============================================================================ FIGURC: merchant (planet 2)

static func _gear_wrap(k: MeshKit, fk: FaceKit) -> void:
	var sand := pal(14, Color(0.78, 0.72, 0.58), 0.3)
	var off := func(th: float, y: float) -> float:
		var tall := 0.042 * FaceKit.sstep(0.05, 0.118, y)
		var wrap_folds := 0.0022 * sin(y * 420.0 + th * 2.2) + 0.0012 * sin(y * 900.0 - th * 5.0)
		return 0.011 + tall + wrap_folds * FaceKit.sstep(0.05, 0.06, y)
	var map := _cap_map(func(th: float) -> float: return lerpf(0.056, -0.012, FaceKit.sstep(0.6, 2.2, absf(th))))
	k.push_tint(sand)
	_shell(k, fk, "cloth", 30, 72, map, off, 0.005, true)
	k.pop_tint()
	# gold brow band + medallion with a red jewel
	var bmap := func(t: float, s: float) -> Vector2:
		return Vector2(lerpf(-PI, PI, s), lerpf(0.066, 0.05, t))
	k.push_tint(pal(10, Color(0.8, 0.62, 0.28), 0.3))
	_shell(k, fk, "steel", 3, 72, bmap, func(_th: float, _y: float) -> float: return 0.013, 0.004, true, true)
	var mp := fk.hug(0.0, 0.057, 0.017)
	k.push(Transform3D(_q(fk.skin_normal(0.0, 0.057, 0, 1)), mp))
	k.cyl("steel", Vector3.ZERO, 0.0115, 0.0105, 0.004, 18)
	k.pop_tint()
	k.push_tint(pal(6, Color(0.55, 0.1, 0.1), 0.15))
	k.sphere("glass", Vector3(0, 0.004, 0), Vector3(0.0065, 0.004, 0.0065), 5, 10)
	k.pop_tint()
	k.pop()
	# lappets: cloth panels from the band down over the ears to the shoulders (left blue, right green,
	# red border: the original's 2 / 5 / 6 side faces)
	for sg in [-1.0, 1.0]:
		var col := pal(2, Color(0.25, 0.3, 0.45), 0.3) if sg < 0 else pal(5, Color(0.25, 0.4, 0.25), 0.45)
		var lmap := func(t: float, s: float) -> Vector2:
			return Vector2(sg * lerpf(1.2, 2.25, s), lerpf(0.05, -0.19, t))
		var loff := func(th: float, y: float) -> float:
			return 0.016 + 0.012 * FaceKit.sstep(-0.1, -0.19, y) + 0.0015 * sin(absf(th) * 22.0)
		k.push_tint(col)
		_shell(k, fk, "cloth", 18, 10, lmap, loff, 0.003, false)
		k.pop_tint()
		k.push_tint(pal(6, Color(0.5, 0.15, 0.1), 0.3))
		var edge := []
		var er := []
		for i in 12:
			var y := lerpf(0.05, -0.19, float(i) / 11.0)
			edge.append(fk.hug(sg * 1.2, y, loff.call(1.2, y) + 0.001))
			er.append(0.0022)
		k.tube("cloth", edge, er, 6, true)
		k.pop_tint()
		# tassel
		k.push_tint(pal(10, Color(0.75, 0.6, 0.3), 0.3))
		k.sphere("cloth", fk.hug(sg * 1.5, -0.195, 0.03), Vector3(0.006, 0.01, 0.006), 4, 8)
		k.pop_tint()


# ============================================================================ curved sheets (fins, wings)

## Catmull-Rom point at t (0..1) along a polyline.
static func _crs(pts: Array, t: float) -> Vector3:
	var n := pts.size()
	var f := clampf(t, 0.0, 1.0) * (n - 1)
	var i := mini(int(f), n - 2)
	var u := f - i
	var p0: Vector3 = pts[maxi(i - 1, 0)]
	var p1: Vector3 = pts[i]
	var p2: Vector3 = pts[i + 1]
	var p3: Vector3 = pts[mini(i + 2, n - 1)]
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u * u + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u * u * u)


static func _tri_dir(k: MeshKit, key: String, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, want: Vector3, col: Color) -> void:
	if (b - a).cross(c - a).dot(want) < 0.0:
		k.tri_n(key, a, c, b, na, nc, nb, col, col, col)
	else:
		k.tri_n(key, a, b, c, na, nb, nc, col, col, col)


## A smooth, cambered, tapered sheet between a root curve and an outer curve (same point count): fins,
## hood wings. Resampled along the curves (Catmull-Rom), the outer edge pulled towards the root at both
## ends (`taper`), bowed by `camber` (m) along +/- the surface normal, rounded outer edge (tube).
## `up` picks the face that gets colour `top` (the other side gets `under`).
static func _sheet(k: MeshKit, key: String, roots: Array, outer: Array, thick: float, camber: float, up: Vector3,
		top: Color, under: Color, taper := 0.35, nu := 16, nv := 6) -> void:
	var grid := []
	for i in nu + 1:
		var u := float(i) / nu
		var r := _crs(roots, u)
		var o := _crs(outer, u)
		var env := 1.0 - taper * pow(absf(2.0 * u - 1.0), 3.0)
		var row := []
		for j in nv + 1:
			var v := float(j) / nv * env
			row.append(r.lerp(o, v))
		grid.append(row)
	# normals, then camber along them
	var nrm := []
	for i in nu + 1:
		var nr := []
		for j in nv + 1:
			var du: Vector3 = grid[mini(i + 1, nu)][j] - grid[maxi(i - 1, 0)][j]
			var dv: Vector3 = grid[i][mini(j + 1, nv)] - grid[i][maxi(j - 1, 0)]
			var n := du.cross(dv).normalized()
			if n.dot(up) < 0.0:
				n = -n
			nr.append(n)
		nrm.append(nr)
	for i in nu + 1:
		for j in nv + 1:
			var v := float(j) / nv
			grid[i][j] += nrm[i][j] * camber * sin(PI * v * 0.8) * sin(PI * (0.1 + 0.8 * float(i) / nu))
	var h := thick * 0.5
	for i in nu:
		for j in nv:
			var q := [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
			var n := [nrm[i][j], nrm[i + 1][j], nrm[i + 1][j + 1], nrm[i][j + 1]]
			var f: Vector3 = (n[0] + n[1] + n[2] + n[3]).normalized()
			_tri_dir(k, key, q[0] + n[0] * h, q[1] + n[1] * h, q[2] + n[2] * h, n[0], n[1], n[2], f, top)
			_tri_dir(k, key, q[0] + n[0] * h, q[2] + n[2] * h, q[3] + n[3] * h, n[0], n[2], n[3], f, top)
			_tri_dir(k, key, q[0] - n[0] * h, q[1] - n[1] * h, q[2] - n[2] * h, -n[0], -n[1], -n[2], -f, under)
			_tri_dir(k, key, q[0] - n[0] * h, q[2] - n[2] * h, q[3] - n[3] * h, -n[0], -n[2], -n[3], -f, under)
	# rounded free edge (outer curve and both ends)
	var edge := []
	var er := []
	for j in range(0, nv + 1):
		edge.append(grid[0][j])
	for i in range(1, nu + 1):
		edge.append(grid[i][nv])
	for j in range(nv - 1, -1, -1):
		edge.append(grid[nu][j])
	for e in edge:
		er.append(h * 1.1)
	k.push_tint(top.lerp(under, 0.5))
	k.tube(key, edge, er, 6, false)
	k.pop_tint()


# ============================================================================ FIGURD: soldier

static func _gear_soldier(k: MeshKit, fk: FaceKit) -> void:
	var shell_col := pal(3, Color(0.4, 0.42, 0.5), 0.35)
	var red := pal(6, Color(0.55, 0.14, 0.1), 0.25)
	var green := pal(5, Color(0.2, 0.42, 0.2), 0.45)
	var dark := pal(2, Color(0.2, 0.22, 0.3), 0.35)
	var rim := func(th: float) -> float:
		var a := absf(th)
		return lerpf(0.038, -0.018, FaceKit.sstep(0.55, 1.35, a)) + 0.022 * FaceKit.sstep(2.2, 3.0, a) * 0.0 - 0.02 * FaceKit.sstep(2.0, 3.1, a)
	var hoff := func(th: float, y: float) -> float:
		return 0.014 + 0.003 * FaceKit.sstep(0.06, 0.11, y)
	k.push_tint(shell_col)
	_shell(k, fk, "paint", 26, 80, _cap_map(rim), hoff, 0.005, true)
	k.pop_tint()
	# red side plates (Scarlet)
	for sg in [-1.0, 1.0]:
		var pmap := func(t: float, s: float) -> Vector2:
			var th: float = sg * lerpf(1.02, 2.1, s)
			return Vector2(th, lerpf(0.07, rim.call(th) + 0.012, t))
		k.push_tint(red)
		_shell(k, fk, "paint", 8, 12, pmap, func(th: float, y: float) -> float: return hoff.call(th, y) + 0.0035, 0.004, false, true)
		k.pop_tint()
		# cheek guard, hinged at the rim
		var gmap := func(t: float, s: float) -> Vector2:
			var th: float = sg * lerpf(0.98, 1.55, s)
			return Vector2(th, lerpf(rim.call(th) + 0.004, -0.083 + 0.02 * s, t))
		k.push_tint(dark)
		_shell(k, fk, "paint", 9, 8, gmap, func(_th: float, y: float) -> float: return 0.0125 + 0.003 * FaceKit.sstep(-0.02, -0.08, y), 0.004, false, true)
		k.pop_tint()
		# hinge bolt + ear pod
		k.push_tint(Parts.STEEL)
		k.sphere("steel", fk.hug(sg * 1.3, rim.call(sg * 1.3) + 0.002, 0.019), Vector3.ONE * 0.0035, 4, 8)
		k.pop_tint()
		_ear_pod(k, fk, sg, -0.03, 0.017, 0.019, dark.darkened(0.2), Color(1.0, 0.2, 0.1) if sg > 0 else Color(-1, 0, 0))
	# green crest (faceted, front to back)
	var path := []
	for i in 15:
		var t := float(i) / 14.0
		var th := 0.0 if t < 0.5 else PI
		var y := lerpf(0.06, FaceKit.Y_TOP, sin(t * PI)) if true else 0.0
		if t >= 0.5:
			y = lerpf(FaceKit.Y_TOP, -0.005, (t - 0.5) * 2.0)
		else:
			y = lerpf(0.06, FaceKit.Y_TOP, t * 2.0)
		path.append([th, y])
	k.push_tint(green)
	var cpts := []
	var crad := []
	for i in path.size():
		var hgt := 0.003 + 0.004 * sin(PI * float(i) / (path.size() - 1))
		cpts.append(fk.hug(path[i][0], path[i][1], hoff.call(0.0, path[i][1]) + hgt))
		crad.append(0.0058 + 0.002 * sin(PI * float(i) / (path.size() - 1)))
	k.tube("paint", cpts, crad, 4, true)
	k.pop_tint()
	# raised visor: a clear tinted shield flipped up over the helmet front, standing off it, in a blue-steel
	# frame with side hinges (it read as a flat dark band when it was an opaque black strip on the shell)
	var vmap := func(t: float, s: float) -> Vector2:
		return Vector2(lerpf(-1.05, 1.05, s), lerpf(0.098, 0.07, t))
	var voff := func(th: float, y: float) -> float:
		return hoff.call(th, y) + 0.009 + 0.004 * FaceKit.sstep(0.08, 0.07, y)
	k.push_tint(Color(1, 1, 1))
	_shell(k, fk, "glass", 5, 30, vmap, voff, 0.0015, false, false)
	k.pop_tint()
	k.push_tint(pal(1, Color(0.3, 0.33, 0.45), 0.4).lightened(0.15))
	for yy in [0.0705, 0.0975]:
		var fr := []
		var frr := []
		for i in 25:
			var th := lerpf(-1.05, 1.05, i / 24.0)
			fr.append(fk.hug(th, yy, voff.call(th, yy)))
			frr.append(0.0028 if yy < 0.08 else 0.0018)
		k.tube("steel", fr, frr, 6, true)
	for sg in [-1.0, 1.0]:
		var hp := fk.hug(sg * 1.08, 0.084, voff.call(sg * 1.08, 0.084) - 0.004)
		var hn := fk.skin_normal(sg * 1.08, 0.084, 0, 1)
		k.push(Transform3D(_q(hn), hp))
		k.cyl("steel", Vector3.ZERO, 0.009, 0.008, 0.008, 14)
		k.pop()
	k.pop_tint()
	k.push_tint(Color(0.35, 0.85, 1.0))
	k.box("glow_soft", fk.hug(0.35, 0.074, 0.021), Vector3(0.012, 0.0025, 0.002))
	k.pop_tint()
	# antenna on the left pod
	var ab := fk.hug(-1.62, -0.03, 0.03)
	k.push_tint(Color(0.1, 0.1, 0.1))
	k.rod("steel", ab, ab + Vector3(-0.01, 0.1, -0.03), 0.0012, 5)
	k.pop_tint()


# ============================================================================ FIGURJ: finned helmet

static func _gear_finned(k: MeshKit, fk: FaceKit) -> void:
	var khaki := pal(13, Color(0.6, 0.57, 0.47), 0.3)
	var blue := pal(2, Color(0.24, 0.27, 0.42), 0.3)
	var yel := pal(10, Color(0.8, 0.74, 0.5), 0.3)
	var rim := func(th: float) -> float:
		return lerpf(0.042, 0.004, FaceKit.sstep(0.5, 1.4, absf(th))) - 0.03 * FaceKit.sstep(2.0, 3.1, absf(th))
	var hoff := func(_th: float, y: float) -> float:
		return 0.013 + 0.004 * FaceKit.sstep(0.07, 0.115, y)
	k.push_tint(khaki)
	_shell(k, fk, "paint", 24, 80, _cap_map(rim), hoff, 0.005, true)
	k.pop_tint()
	# front brow plate
	var bmap := func(t: float, s: float) -> Vector2:
		return Vector2(lerpf(-0.9, 0.9, s), lerpf(0.06, rim.call(lerpf(-0.9, 0.9, s)) + 0.002, t))
	k.push_tint(khaki.darkened(0.2))
	_shell(k, fk, "paint", 4, 24, bmap, func(th: float, y: float) -> float: return hoff.call(th, y) + 0.003, 0.003, false, true)
	k.pop_tint()
	# swept fins (EGA 2): one smooth cambered blade per side, rooted on the helmet above the temples,
	# sweeping back to a point (resampled curves, rounded lighter-blue edge)
	for sg in [-1.0, 1.0]:
		var roots := [[1.2, 0.097], [1.55, 0.088], [1.95, 0.072], [2.35, 0.052], [2.6, 0.035]]
		var tips := [Vector3(0.078, 0.106, 0.018), Vector3(0.116, 0.104, -0.018), Vector3(0.134, 0.09, -0.06),
			Vector3(0.12, 0.066, -0.1), Vector3(0.088, 0.04, -0.118)]
		var rp := []
		var tp := []
		for i in roots.size():
			rp.append(fk.hug(sg * roots[i][0], roots[i][1], 0.013))
			tp.append(tips[i] * Vector3(sg, 1, 1))
		_sheet(k, "paint", rp, tp, 0.004, 0.006, Vector3(sg * 0.3, 1.0, 0.0), blue, blue.darkened(0.25), 0.45)
		k.push_tint(pal(3))
		var edge := []
		var er := []
		for i in 13:
			edge.append(_crs(tp, lerpf(0.08, 0.95, i / 12.0)))
			er.append(0.0026 * (1.0 - 0.5 * absf(i / 12.0 - 0.4)))
		k.tube("paint", edge, er, 6, true)
		k.pop_tint()
		# pale-yellow ear discs (EGA 10) with concentric rings
		var c := _ear_pod(k, fk, sg, 0.008, 0.015, 0.027, yel, Color(0.3, 1.0, 0.5) if sg > 0 else Color(-1, 0, 0))
		var n := fk.skin_normal(sg * 1.62, 0.008, 0, 1)
		k.push(Transform3D(_q(n), c + n * 0.015))
		k.push_tint(yel.darkened(0.35))
		k.cyl("plastic", Vector3.ZERO, 0.012, 0.01, 0.003, 16)
		k.pop_tint()
		k.pop()
	# chin strap buckles (on the rim, not on the jaw)
	k.push_tint(Color(0.12, 0.1, 0.08))
	for sg in [-1.0, 1.0]:
		k.box("rubber", fk.hug(sg * 1.35, -0.005, 0.017), Vector3(0.006, 0.012, 0.006), 0.0015)
	k.pop_tint()


# ============================================================================ FIGURK: winged hood

static func _gear_winged_hood(k: MeshKit, fk: FaceKit) -> void:
	var khaki := pal(12, Color(0.55, 0.51, 0.42), 0.35)
	var white := pal(15, Color(0.86, 0.85, 0.8), 0.45)
	var off := func(th: float, y: float) -> float:
		var pleat := 0.0012 * sin(th * 14.0)
		return 0.011 + pleat + 0.004 * FaceKit.sstep(0.07, 0.115, y) + 0.004 * FaceKit.sstep(-0.1, -0.17, y)
	k.push_tint(khaki)
	var loop := _hood(k, fk, "cloth", 0.05, 1.15, -0.19, off)
	k.pop_tint()
	k.push_tint(white)
	_trim(k, fk, "cloth", loop, func(_th: float, _y: float) -> float: return 0.011, 0.0055)
	k.pop_tint()
	# stiff wings flaring from the upper sides (white-lined), draping back
	for sg in [-1.0, 1.0]:
		var rows := [[0.105, 1.15], [0.08, 1.35], [0.05, 1.5], [0.02, 1.6], [-0.02, 1.7]]
		var pts_in := []
		var pts_out := []
		for i in rows.size():
			var y: float = rows[i][0]
			var th: float = sg * rows[i][1]
			var p := fk.hug(th, y, 0.014)
			var flare := 0.055 * sin(PI * (0.25 + 0.6 * float(i) / (rows.size() - 1)))
			pts_in.append(p)
			pts_out.append(p + Vector3(sg * flare, 0.012 - 0.004 * i, -0.02 - 0.012 * i))
		# one smooth stiffened sheet: khaki outside, white lining underneath, rounded hem
		_sheet(k, "cloth", pts_in, pts_out, 0.004, 0.008, Vector3(sg, 0.25, 0.0), khaki, white, 0.2)
	# cord band around the hood
	var cord := []
	var cr := []
	for i in 33:
		var th := lerpf(0.9, TAU - 0.9, float(i) / 32.0)
		cord.append(fk.hug(th, 0.062, off.call(th, 0.062) + 0.002))
		cr.append(0.0035)
	k.push_tint(Color(0.12, 0.1, 0.09))
	k.tube("cloth", cord, cr, 6, true)
	k.pop_tint()
	for sg in [-1.0, 1.0]:
		_ear_pod(k, fk, sg, -0.015, 0.018, 0.02, khaki.darkened(0.3))


# ============================================================================ FIGURL: pointed cowl

static func _gear_cowl(k: MeshKit, fk: FaceKit) -> void:
	var khaki := pal(13, Color(0.55, 0.5, 0.4), 0.45).darkened(0.1)
	var white := pal(15, Color(0.84, 0.82, 0.76), 0.45)
	var off := func(th: float, y: float) -> float:
		var peak := 0.05 * pow(FaceKit.sstep(0.07, 0.118, y), 2.0) * (1.0 + 0.4 * FaceKit.sstep(0.0, -1.0, cos(th)))
		var flare := 0.014 * FaceKit.g(absf(th), 1.8, 0.45) * FaceKit.g(y, 0.045, 0.022)
		var folds := 0.0015 * sin(th * 9.0 + y * 60.0)
		return 0.012 + peak + flare + folds + 0.006 * FaceKit.sstep(-0.1, -0.17, y)
	k.push_tint(khaki)
	var loop := _hood(k, fk, "cloth", 0.052, 1.1, -0.19, off)
	k.pop_tint()
	k.push_tint(white)
	_trim(k, fk, "cloth", loop, func(_th: float, _y: float) -> float: return 0.012, 0.005)
	k.pop_tint()
	# braid running from the peak down the back
	var pts := []
	var rad := []
	for i in 14:
		var y := lerpf(FaceKit.Y_TOP - 0.001, -0.15, float(i) / 13.0)
		var th := PI - 0.001
		pts.append(fk.hug(th, y, off.call(th, y) + 0.003))
		rad.append(0.004)
	k.push_tint(pal(12, Color(0.3, 0.26, 0.2), 0.3).darkened(0.3))
	k.tube("cloth", pts, rad, 6, true)
	k.pop_tint()
	# peak tip bead
	var tip := fk.hug(PI, FaceKit.Y_TOP - 0.001, off.call(PI, FaceKit.Y_TOP - 0.001) + 0.002)
	k.push_tint(pal(10, Color(0.75, 0.6, 0.3), 0.3))
	k.sphere("steel", tip, Vector3.ONE * 0.006, 5, 8)
	k.pop_tint()
	for sg in [-1.0, 1.0]:
		_ear_pod(k, fk, sg, -0.02, 0.019, 0.019, khaki.darkened(0.3), Color(1.0, 0.7, 0.2) if sg > 0 else Color(-1, 0, 0))


# ============================================================================ FIGURM: shaven merchant

static func _gear_topknot(k: MeshKit, fk: FaceKit) -> void:
	var tan := pal(9, Color(0.5, 0.36, 0.2), 0.45)
	# topknot at the front of the crown (the original's 9-coloured tuft)
	var base := fk.hug(0.0, 0.098, 0.0)
	var n := fk.skin_normal(0.0, 0.098, 0, 1)
	k.push(Transform3D(_q(n), base))
	k.push_tint(tan.darkened(0.25))
	k.sphere("cloth", Vector3(0, 0.007, -0.002), Vector3(0.018, 0.013, 0.017), 6, 12)
	k.pop_tint()
	k.push_tint(pal(10, Color(0.8, 0.62, 0.3), 0.3))
	k.cyl("steel", Vector3(0, 0.012, 0), 0.008, 0.0075, 0.005, 14)
	k.pop_tint()
	k.push_tint(tan.darkened(0.15))
	k.tube("cloth", [Vector3(0, 0.017, -0.002), Vector3(0, 0.025, -0.012), Vector3(0, 0.021, -0.03), Vector3(0, 0.006, -0.046)],
		[0.0075, 0.0068, 0.0052, 0.0025], 10, true)
	k.pop_tint()
	k.pop()
	# gold earrings
	k.push_tint(pal(10, Color(0.85, 0.66, 0.3), 0.25))
	for sg in [-1.0, 1.0]:
		var lobe := fk.skin(sg * 1.66, -0.04, 0) + Vector3(sg * 0.008, 0, 0.002)
		k.push(Transform3D(Basis(Vector3.UP, PI / 2), lobe + Vector3(0, -0.006, 0)))
		k.lathe("steel", [Vector2(0.0055, -0.0012), Vector2(0.0068, 0.0), Vector2(0.0055, 0.0012)], 16, true)
		k.pop()
	k.pop_tint()
	# one-ear headset: band over the back of the head, pod on the right ear, short mic
	var band := []
	var br := []
	for i in 13:
		var th := lerpf(1.6, 3.6, float(i) / 12.0)
		band.append(fk.hug(th, 0.06 - 0.025 * float(i) / 12.0, 0.004))
		br.append(0.0025)
	k.push_tint(Color(0.12, 0.12, 0.13))
	k.tube("rubber", band, br, 6, true)
	k.pop_tint()
	var c := _ear_pod(k, fk, 1.0, -0.01, 0.017, 0.02, Color(0.18, 0.18, 0.2), Color(0.3, 1.0, 0.5))
	k.push_tint(Color(0.1, 0.1, 0.11))
	var tipm := fk.skin(0.75, fk.ym + 0.01, 0) + Vector3(0.012, 0.0, 0.01)
	k.tube("rubber", [c + Vector3(0.0, -0.01, 0.015), c.lerp(tipm, 0.5) + Vector3(0.015, -0.01, 0.0), tipm], [0.0018, 0.0017, 0.0016], 6, true)
	k.pop_tint()
