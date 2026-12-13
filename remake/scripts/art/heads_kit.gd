extends RefCounted
## FaceKit: procedural talking heads with expression blend shapes (see heads.gd for the 8 characters).
##
## Head space: metres, +Y up, the face looks down +Z, eye line at y = 0, the vertical axis x = z = 0 runs
## through the middle of the skull (ears at |theta| = 90 deg).
##
## The skin is ONE parametric surface S(theta, y): every horizontal slice is a superellipse (front depth F,
## half-width W, back depth B, splined over y; a dome above the forehead) plus "bone" features (brow ridge,
## nose, sockets, cheekbones, chin) and "soft" features (lips, folds, cheeks). An expression is a
## displacement field in (theta, y, R) + a jaw rotation; bone features are sampled at the displaced
## coordinates (skin slides over bone), soft features at the rest coordinates (they travel with the skin).
## Evaluating the same topology with several expressions gives the blend shapes:
##   base = calm, "fear", "anger", "fear_anger" (the original FIGUR?1..4 extremes, blended bilinearly
##   by TalkingHead as relative weights), "jaw" (mouth open) and "pucker" (rounded lips) for speech.
## The mouth is a real opening: the lip rows are duplicated at the mouth line and roll inward; quads
## between the upper and lower inner rows exist only outside the mouth. Anything glued to the skin
## (brows, beards, moustaches) samples S too and so follows every expression. Teeth / tongue / mouth
## cavity follow the jaw rigidly. Eyes and eyelids are separate rigid meshes (heads_rig.gd rotates them).

const MeshKit := preload("res://scripts/art/mesh_kit.gd")

const SHAPES := ["calm", "fear", "anger", "fear_anger", "jaw", "pucker"]
const NS := 6

const Y_TOP := 0.118        # crown
const Y_DOME := 0.06        # dome starts here
const EYE_R := 0.0115
const HINGE := Vector3(0.0, -0.015, 0.008)
const JAW_DEG := 11.0

const DEFAULT := {
	"skin": Color(0.79, 0.6, 0.47), "flush": Color(0.86, 0.45, 0.4), "lip": Color(0.7, 0.4, 0.38),
	"stubble": 0.0, "stubble_color": Color(0.26, 0.23, 0.22),
	"brow_color": Color(0.22, 0.16, 0.11), "brow_thick": 1.0, "brow_arch": 1.0, "brow_len": 1.0,
	"hair_color": Color(0.22, 0.16, 0.11),
	"iris": Color(0.25, 0.42, 0.68), "iris2": Color(0.5, 0.42, 0.26),
	"width": 1.0, "depth": 1.0, "jaw_w": 1.0, "chin": 1.0, "chin_len": 1.0,
	"nose_len": 1.0, "nose_w": 1.0, "nose_hook": 0.0, "nose_up": 0.0,
	"brow_ridge": 1.0, "cheekbone": 1.0, "cheek_fat": 0.5, "lip_up": 1.0, "lip_lo": 1.0,
	"mouth_w": 0.4, "mouth_y": -0.076, "age": 0.3, "socket": 1.0, "ears": false,
	"teeth": Color(0.95, 0.92, 0.82), "moustache": 0.0, "beard": 0.0, "goatee": 0.0,
	"scalp": Color(-1, 0, 0), "neck_w": 1.0,
	# --- alien anatomy (0 / defaults = the plain human-ish face) ---
	"eye_s": 1.0,            # eyeball scale (the eye node is scaled; sockets follow)
	"eye_a": 0.37,           # eye angle from the midline (rad): wider-set eyes
	"eye_tilt": 4.0,         # slant of the eye (deg, outer corner up)
	"eye_out": 0.0,          # push the balls out of the sockets (m)
	"lid_open": 0.0,         # opens the lids wider (deg added to the upper lid, 40 % to the lower)
	"nose": 1.0,             # overall nose (bridge + tip) height; 0 = flat face
	"alae": 1.0,             # nose wings
	"slits": 0.0,            # nostril slits carved into the flat nose area (depth factor)
	"slit_y": -0.044,        # height of the nostril slits
	"folds": 1.0,            # human soft-tissue cues: nasolabial folds, philtrum, labiomental groove
	"brow_hair": true,       # hair brows (else only the fleshy brow plates carry the brow expressions)
	"lashes": true,
	"brow_plate": 0.0,       # fleshy / horny ridge along the brow line (soft: moves with the expressions)
	"brow_knobs": 0.0,       # >0: the plate breaks into this many knobs per side
	"brow_plate_color": Color(-1, 0, 0),
	"cheek_ridge": 0.0,      # bony ridge from under the eye back towards the ear
	"cheek_ridge_y": -0.022,
	"jaw_ridge": 0.0,        # ridge along the jaw line
	"forehead_ridges": 0.0,  # stacked chevron ridges on the forehead
	"crest": 0.0,            # midline ridge from the nose bridge up over the forehead
	"scalp_ridges": 0.0,     # paired ridges over the scalp (bare heads only)
	"temple_pits": 0.0,      # sunken temples / holes (sensory pits)
	"brow_shelf": 0.0,       # one continuous bony shelf over both eyes, across the midline (no human brow gap)
	"forehead_bulge": 0.0,   # tall bulbous frontal dome above the shelf
	"face_taper": 0.0,       # lower face narrows to a pointed chin (inverted-triangle face)
	"ear_style": "human",    # human | fin
	"barbels": [],           # fleshy tendrils: {th, y, len, r, dir: Vector3, droop, curl, tip, taper, wave}
	"barbel_color": Color(-1, 0, 0),
	"marks": [],             # painted pigment: {kind: tear|mask|temple|crown|chin, color, amt}
	"pattern_mask_face": 1.0,
	"teeth_points": 0.0,     # longer pointed canines / fangs
	"mouth_dark": Color(0.38, 0.12, 0.11),
}

## Mood extremes (the original's FIGUR?1..4) as expression parameters.
const EXPR := {
	"calm": {},
	"fear": {"brow_in_up": 1.0, "brow_out_up": 0.5, "corner_down": 0.9, "stretch": 0.7, "lips_part": 0.5,
		"jaw": 0.1, "nostril": 0.25},
	"anger": {"brow_down": 1.0, "snarl": 0.8, "lips_part": 0.6, "nostril": 1.0, "cheek": 0.8, "corner_up": 0.15},
	"fear_anger": {"brow_down": 0.7, "brow_in_up": 0.6, "corner_down": 0.75, "stretch": 0.9, "snarl": 0.6,
		"lips_part": 0.85, "nostril": 0.7, "cheek": 0.45, "jaw": 0.06},
}
## Eyelid edge elevation (deg) and pupil size per mood [calm, fear, anger, fear_anger].
const LID_UP := [17.0, 38.0, 6.0, 27.0]
const LID_LO := [-23.0, -29.0, -11.0, -15.0]
const PUPIL := [0.36, 0.5, 0.29, 0.45]


class MS:
	var auto := true
	var pos := []        # per shape PackedVector3Array
	var nrm := []        # per shape PackedVector3Array
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()

	func _init(auto_normals := true) -> void:
		auto = auto_normals
		for s in NS:
			pos.append(PackedVector3Array())
			nrm.append(PackedVector3Array())

	func add(ps: Array, c: Color, rest: Vector3, ns: Array = []) -> int:
		for s in NS:
			pos[s].append(ps[s])
			if not auto:
				nrm[s].append(ns[s])
		col.append(c)
		uv.append(Vector2(rest.x, rest.y))
		uv2.append(Vector2(rest.z, 0.0))
		return col.size() - 1

	## counter-clockwise seen from outside
	func tri(a: int, b: int, c: int) -> void:
		idx.append(a)
		idx.append(c)
		idx.append(b)

	func finalize() -> void:
		if not auto:
			return
		for s in NS:
			var p: PackedVector3Array = pos[s]
			var n := PackedVector3Array()
			n.resize(p.size())
			for i in range(0, idx.size(), 3):
				var a := idx[i]
				var c := idx[i + 1]
				var b := idx[i + 2]
				var fn := (p[b] - p[a]).cross(p[c] - p[a])
				n[a] += fn
				n[b] += fn
				n[c] += fn
			for i in n.size():
				n[i] = n[i].normalized() if n[i].length_squared() > 1e-20 else Vector3.UP
			nrm[s] = n


var spec := {}
var exprs: Array = []      # per shape
var surf := {}             # key -> MS
var _F: Array = []
var _W: Array = []
var _B: Array = []
var _nose: Array = []
var ym := -0.076
var mw := 0.4


func _init(spec_in: Dictionary) -> void:
	spec = DEFAULT.duplicate()
	for k in spec_in:
		spec[k] = spec_in[k]
	ym = spec.mouth_y
	mw = spec.mouth_w
	var ov: Dictionary = spec.get("expr", {})
	for s in SHAPES:
		var e: Dictionary
		match s:
			"jaw":
				e = (EXPR.calm as Dictionary).duplicate()
				e.jaw = 1.0
			"pucker":
				e = (EXPR.calm as Dictionary).duplicate()
				e.pucker = 1.0
			_:
				e = (EXPR[s] as Dictionary).duplicate()
				for k in ov.get(s, {}):
					e[k] = ov[s][k]
		exprs.append(e)
	var wd: float = spec.width
	var dp: float = spec.depth
	var jw: float = spec.jaw_w
	var nw: float = spec.neck_w
	var cl: float = spec.chin_len
	# (y, value) samples, top -> bottom. F = front depth without the nose/lips/chin features.
	_F = [[0.07, 0.075 * dp], [0.06, 0.083 * dp], [0.045, 0.09 * dp], [0.018, 0.092 * dp], [0.0, 0.086 * dp],
		[-0.025, 0.086 * dp], [-0.05, 0.088 * dp], [-0.075, 0.089 * dp], [-0.095 * cl, 0.087 * dp],
		[-0.108 * cl, 0.08 * dp], [-0.117 * cl, 0.063 * dp], [-0.123 * cl, 0.05], [-0.135 * cl, 0.049 * nw],
		[-0.16, 0.052 * nw], [-0.21, 0.06 * nw], [-0.25, 0.064 * nw]]
	_W = [[0.07, 0.068 * wd], [0.06, 0.07 * wd], [0.04, 0.072 * wd], [0.015, 0.073 * wd], [-0.01, 0.074 * wd],
		[-0.035, 0.072 * wd], [-0.06, 0.066 * lerpf(wd, jw, 0.6)], [-0.08, 0.059 * jw], [-0.1, 0.05 * jw],
		[-0.12, 0.05 * nw], [-0.15, 0.055 * nw], [-0.21, 0.064 * nw], [-0.25, 0.07 * nw]]
	_B = [[0.07, 0.085 * dp], [0.06, 0.092 * dp], [0.035, 0.1 * dp], [0.0, 0.102 * dp], [-0.03, 0.094 * dp],
		[-0.06, 0.075 * dp], [-0.085, 0.064], [-0.11, 0.062 * nw], [-0.15, 0.063 * nw], [-0.21, 0.068 * nw],
		[-0.25, 0.072 * nw]]
	var nl: float = spec.nose_len
	var nh: float = spec.nose_hook
	_nose = [[0.014, 0.0], [0.005, 0.0025], [-0.008, 0.009 + 0.003 * nh], [-0.02, 0.0155 + 0.004 * nh],
		[-0.032, 0.0225 * nl], [-0.04, 0.0262 * nl], [-0.0455, 0.024 * nl - 0.002 * nh],
		[-0.05, 0.017 * nl], [-0.0535, 0.0085], [-0.057, 0.002], [-0.062, 0.0]]


# ======================================================================== maths

static func g(x: float, c: float, s: float) -> float:
	var t := (x - c) / s
	return exp(-t * t)


static func sstep(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Catmull-Rom through (y, value) samples sorted by descending y; clamps outside.
static func spl(s: Array, y: float) -> float:
	var n := s.size()
	if y >= s[0][0]:
		return s[0][1]
	if y <= s[n - 1][0]:
		return s[n - 1][1]
	var i := 0
	while i < n - 2 and y < s[i + 1][0]:
		i += 1
	var y0: float = s[i][0]
	var y1: float = s[i + 1][0]
	var t := (y0 - y) / (y0 - y1)
	var p0: float = s[maxi(i - 1, 0)][1]
	var p1: float = s[i][1]
	var p2: float = s[i + 1][1]
	var p3: float = s[mini(i + 2, n - 1)][1]
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


func _slice(a: float, y: float) -> float:
	var yy := minf(y, Y_DOME)
	var f: float = spl(_F, yy)
	var w: float = spl(_W, yy)
	var b: float = spl(_B, yy)
	var c := cos(a)
	var s := absf(sin(a))
	var d := f if c >= 0.0 else b
	c = absf(c)
	var n := 2.4
	var r := 1.0 / pow(pow(c / d, n) + pow(s / w, n), 1.0 / n)
	if y > Y_DOME:
		# ellipsoidal dome, with a linear term that matches the slope of the slices below (no crease)
		var dy := 0.005
		var r2 := _slice(a, Y_DOME - dy)
		var slope := (r - r2) / dy
		var t := clampf((y - Y_DOME) / (Y_TOP - Y_DOME), 0.0, 1.0)
		r = r * sqrt(maxf(1.0 - t * t, 0.0)) + slope * (Y_TOP - Y_DOME) * t * (1.0 - t) * (1.0 - t)
	return maxf(r, 0.0)


## Signed distance (m, > 0 above / outside) and parameter t of (a, y) from the segment (a0, y0)-(a1, y1)
## in "unrolled" face space (theta scaled to ~metres at the face).
static func _seg(a: float, y: float, a0: float, y0: float, a1: float, y1: float) -> Vector2:
	var q := Vector2(a * 0.085, y)
	var p0 := Vector2(a0 * 0.085, y0)
	var p1 := Vector2(a1 * 0.085, y1)
	var sg := p1 - p0
	var t := clampf((q - p0).dot(sg) / sg.length_squared(), 0.0, 1.0)
	var d := q - (p0 + sg * t)
	return Vector2(d.length() * signf(sg.x * d.y - sg.y * d.x + 1e-12), t)


## A ridge along a segment: height h, half-width w, tapered ends.
static func _ridge(a: float, y: float, a0: float, y0: float, a1: float, y1: float, h: float, w: float) -> float:
	var s := _seg(a, y, a0, y0, a1, y1)
	return h * g(s.x, 0.0, w) * sin(PI * clampf(s.y, 0.0, 1.0)) * 1.0


## Eye socket centre height for angle a (sockets follow the eye slant).
func _eye_y(a: float) -> float:
	return 0.0012 + tan(deg_to_rad(float(spec.eye_tilt) - 4.0)) * (a - float(spec.eye_a)) * 0.085


func _bone(a: float, y: float) -> float:
	var r := _slice(a, y)
	var front := sstep(1.6, 0.9, a)
	var ea: float = spec.eye_a
	var es: float = spec.eye_s
	# brow ridge + glabella
	r += float(spec.brow_ridge) * 0.0042 * g(y, 0.019 + 0.006 * (es - 1.0), 0.0075) * g(a, ea - 0.07, 0.32)
	r += 0.0018 * g(a, 0.0, 0.12) * g(y, 0.012, 0.009)
	# nose: bridge / tip profile along the midline, alae (wings) either side
	var nz: float = spl(_nose, y) * float(spec.nose)
	var nw: float = spec.nose_w
	var sig := lerpf(0.065, 0.115, sstep(0.0, -0.04, y)) * nw
	r += nz * g(a, 0.0, sig)
	var al: float = spec.alae
	r += al * 0.0105 * nw * g(a, 0.19 * nw, 0.07) * g(y, -0.047, 0.0058)
	r -= al * 0.002 * g(a, 0.13 * nw, 0.04) * g(y, -0.052, 0.0025)       # nostril hollow under the wing
	# alien nose: a low bump carrying two slanted nostril slits
	var sl: float = spec.slits
	if sl > 0.0:
		var sy: float = spec.slit_y
		r += 0.004 * sl * g(a, 0.0, 0.2) * g(y, sy + 0.002, 0.008)
		r -= 0.0034 * sl * g(_seg(a, y, 0.05, sy - 0.004, 0.09, sy + 0.005).x, 0.0, 0.0016) * g(a, 0.07, 0.06)
	# eye sockets (scaled with the eyes, following their slant)
	var sk: float = spec.socket
	var eyc := _eye_y(a)
	r -= sk * es * 0.0115 * g(a, ea, 0.19 * es) * g(y, eyc, 0.0105 * es)
	r -= sk * 0.004 * g(a, ea - 0.19 * es, 0.06) * g(y, eyc, 0.008)           # inner corner
	# alien bone: cheek ridges, jaw ridges, forehead chevrons, midline crest, scalp ridges, temple pits
	var cr: float = spec.cheek_ridge
	if cr > 0.0:
		var cy: float = spec.cheek_ridge_y
		r += cr * _ridge(a, y, ea - 0.1, cy - 0.004, 1.45, cy + 0.012, 0.0042, 0.0032)
	var jr: float = spec.jaw_ridge
	if jr > 0.0:
		var cl: float = spec.chin_len
		r += jr * _ridge(a, y, 0.15, -0.106 * cl, 1.25, -0.07, 0.0035, 0.003)
	var fr: float = spec.forehead_ridges
	if fr > 0.0:
		for i in 3:
			var y0 := 0.03 + 0.0095 * i
			r += fr * _ridge(a, y, -0.02, y0, 0.6 - 0.07 * i, y0 + 0.012, 0.0022, 0.0019)
	var cs: float = spec.crest
	if cs > 0.0:
		r += cs * 0.0045 * g(a, 0.0, 0.07) * sstep(0.008, 0.03, y) * sstep(Y_TOP + 0.01, 0.06, y)
	var sr: float = spec.scalp_ridges
	if sr > 0.0:
		for s in [0.42, 0.95]:
			r += sr * 0.004 * g(a, s, 0.075) * sstep(0.035, 0.07, y) * sstep(Y_TOP + 0.02, 0.085, y)
	var tp: float = spec.temple_pits
	if tp > 0.0:
		r -= tp * 0.004 * g(a, 1.12, 0.1) * g(y, 0.024, 0.009)
	var bs: float = spec.brow_shelf
	if bs > 0.0:
		# overhanging shelf: follows the eye line out to the temples, dips a little at the midline
		var by := 0.021 + 0.006 * (es - 1.0) + 0.006 * sstep(0.2, 0.9, a)
		r += bs * 0.0068 * g(y, by, 0.0068) * sstep(1.25, 0.75, a) * (1.0 - 0.25 * g(a, 0.0, 0.08))
		r -= bs * 0.0025 * g(y, by + 0.014, 0.006) * sstep(1.1, 0.5, a)       # groove above it
	var fb: float = spec.forehead_bulge
	if fb > 0.0:
		r += fb * 0.009 * g(y, 0.062, 0.022) * g(a, 0.0, 0.42)
	var ft: float = spec.face_taper
	if ft > 0.0:
		r -= ft * 0.011 * sstep(-0.035, -0.105, y) * sstep(0.18, 1.05, a) * sstep(-0.16, -0.125, y)
	# cheekbones, temples
	r += float(spec.cheekbone) * 0.0055 * g(a, 0.85, 0.22) * g(y, -0.026, 0.013)
	r -= 0.0038 * g(a, 1.22, 0.22) * g(y, 0.035, 0.02)
	# maxilla (muzzle) and chin
	r += 0.0045 * g(a, 0.0, 0.5) * g(y, -0.066, 0.017) * front
	r += float(spec.chin) * 0.0105 * g(a, 0.0, 0.32) * g(y, -0.104 * float(spec.chin_len), 0.0095)
	return r


func _soft(a: float, y: float, e: Dictionary) -> float:
	var r := 0.0
	var hf: float = spec.folds
	# upper / lower lip vermilion
	r += float(spec.lip_up) * 0.0034 * g(y, ym + 0.0042, 0.0034) * sstep(mw * 1.12, mw * 0.4, a)
	r += 0.0022 * g(y, ym + 0.011, 0.007) * g(a, 0.0, 0.42)          # upper lip skin
	r -= hf * 0.0012 * g(a, 0.0, 0.035) * g(y, ym + 0.014, 0.0065)        # philtrum
	r += hf * 0.0006 * g(a, 0.07, 0.025) * g(y, ym + 0.013, 0.0065)       # philtrum ridges
	r += float(spec.lip_lo) * 0.0046 * g(y, ym - 0.0056, 0.0042) * sstep(mw * 1.05, mw * 0.35, a)
	r -= hf * 0.0034 * g(y, ym - 0.0165, 0.0045) * g(a, 0.0, 0.3)         # labiomental groove
	r -= 0.0018 * g(a, mw * 1.03, 0.07) * g(y, ym, 0.005)             # corner pits
	# brow plates (soft: they ride the brow expressions like hair brows would)
	var bp: float = spec.brow_plate
	if bp > 0.0:
		r += bp * brow_plate(a, y)
	# nasolabial fold: from the nose wing down to beside the mouth corner
	var ag: float = spec.age * hf
	var q := Vector2(a * 0.09, y)
	var p0 := Vector2(0.26 * 0.09, -0.047)
	var p1 := Vector2((mw + 0.12) * 0.09, ym - 0.008)
	var seg := p1 - p0
	var t := clampf((q - p0).dot(seg) / seg.length_squared(), 0.0, 1.0)
	var foot := p0 + seg * t
	var dvec := q - foot
	var sd := dvec.length() * signf(seg.x * dvec.y - seg.y * dvec.x)   # > 0 = cheek side (above/outside)
	var fold := (0.6 * hf + ag +float(e.get("snarl", 0.0)) * 0.8 + float(e.get("cheek", 0.0)) * 0.4)
	r -= 0.0012 * fold * g(sd, 0.0, 0.0022) * sstep(-0.12, 0.0, -absf(t - 0.5) + 0.38)
	r += 0.0016 * fold * g(sd, 0.0045, 0.0045) * sstep(-0.12, 0.0, -absf(t - 0.5) + 0.38)
	# cheeks, under-eye bags
	r += float(spec.cheek_fat) * 0.005 * g(a, 0.62, 0.26) * g(y, -0.052, 0.02)
	r += (0.3 + ag) * 0.0012 * g(a, 0.43, 0.13) * g(y, -0.0175, 0.0042)
	return r


## Brow line (same path as the hair brows), scaled with the eyes: Vector3(a0, a1, y(t)) helpers.
func brow_y(t: float) -> float:
	var arch: float = spec.brow_arch
	return 0.0165 + 0.006 * (float(spec.eye_s) - 1.0) + 0.004 * arch * sin(PI * clampf(t * 0.95 + 0.08, 0.0, 1.0)) - 0.0035 * t * t


func brow_a(t: float) -> float:
	var k: float = float(spec.eye_a) / 0.37
	return lerpf(0.09 * k, 0.64 * float(spec.brow_len) * k * lerpf(1.0, 1.15, float(spec.eye_s) - 1.0), t)


## Height (m, before `brow_plate`) of the fleshy brow plate at rest (a, y).
func brow_plate(a: float, y: float) -> float:
	var a0 := brow_a(0.0)
	var a1 := brow_a(1.0)
	var t := (a - a0) / (a1 - a0)
	if t < -0.25 or t > 1.25:
		return 0.0
	var tc := clampf(t, 0.0, 1.0)
	var th: float = spec.brow_thick
	var taper := sstep(-0.25, 0.12, t) * sstep(1.25, 0.8, t)
	var h := 0.0045 * g(y, brow_y(tc) + 0.001, 0.0036 * th * (1.0 - 0.35 * tc)) * taper
	var kn: float = spec.brow_knobs
	if kn > 0.0:
		h *= 0.55 + 0.45 * pow(absf(cos(PI * tc * kn)), 1.5)
	return h


## Expression displacement in parameter space: (d|theta|, dy, dR).
func _disp(a: float, y: float, side: int, e: Dictionary) -> Vector3:
	var da := 0.0
	var dy := 0.0
	var dr := 0.0
	var gyb := g(y, 0.022, 0.016)
	var biu: float = e.get("brow_in_up", 0.0)
	var bou: float = e.get("brow_out_up", 0.0)
	var bd: float = e.get("brow_down", 0.0)
	dy += biu * 0.0058 * g(a, 0.16, 0.17) * gyb
	dy += bou * 0.0045 * g(a, 0.62, 0.24) * gyb
	dy += (biu + bou) * 0.0016 * g(y, 0.055, 0.03) * g(a, 0.3, 0.5)
	dy -= bd * 0.0052 * g(a, 0.28, 0.3) * gyb
	da -= bd * 0.055 * g(a, 0.34, 0.26) * gyb
	dr += bd * 0.0024 * g(a, 0.06, 0.08) * g(y, 0.013, 0.008)
	dr += biu * 0.0008 * g(a, 0.1, 0.08) * g(y, 0.03, 0.008)
	# cheek raise (squint)
	var ck: float = e.get("cheek", 0.0)
	dy += ck * 0.003 * g(a, 0.55, 0.25) * g(y, -0.03, 0.02)
	dr += ck * 0.0022 * g(a, 0.62, 0.22) * g(y, -0.036, 0.014)
	# mouth corners
	var cm := g(a, mw, 0.15) * g(y, ym, 0.015)
	dy -= float(e.get("corner_down", 0.0)) * 0.0058 * cm
	dy += float(e.get("corner_up", 0.0)) * 0.004 * cm
	da += float(e.get("corner_up", 0.0)) * 0.05 * cm
	da += float(e.get("stretch", 0.0)) * 0.07 * cm
	dr -= float(e.get("stretch", 0.0)) * 0.0015 * cm
	# lips part without the jaw (elliptical profile)
	var lp := sstep(mw * 1.08, mw * 0.2, a)
	var lpart: float = e.get("lips_part", 0.0)
	if side > 0:
		dy += lpart * 0.0024 * lp * g(y, ym, 0.007)
		# snarl: upper lip raised over the canines, nose wrinkles
		var sn: float = e.get("snarl", 0.0)
		dy += sn * 0.0034 * g(a, 0.17, 0.14) * g(y, ym + 0.003, 0.009)
		dy += sn * 0.0015 * g(a, 0.15, 0.1) * g(y, -0.05, 0.008)
		dr += sn * 0.0012 * g(a, 0.3, 0.12) * g(y, -0.05, 0.012)
	else:
		dy -= lpart * 0.0032 * lp * g(y, ym, 0.01)
	# nostril flare
	var nf: float = e.get("nostril", 0.0)
	da += nf * 0.03 * g(a, 0.2, 0.07) * g(y, -0.047, 0.007)
	dr += nf * 0.0008 * g(a, 0.2, 0.07) * g(y, -0.047, 0.007)
	# pucker: lips forward and narrower
	var pk: float = float(e.get("pucker", 0.0)) * g(y, ym, 0.011) * g(a, 0.0, mw * 1.3)
	dr += 0.0065 * pk
	da -= a * 0.32 * pk
	return Vector3(da, dy, dr)


func _mouth_mask(a: float) -> float:
	return sstep(mw * 1.15, mw * 0.8, a)


func _jaw_w(a: float, y: float, side: int) -> float:
	if side >= 0:
		return 0.0
	var d := ym - y
	var b := sstep(0.0, 0.022, d)
	var lp := pow(sstep(mw * 1.1, mw * 0.12, a), 0.7)
	var w := lerpf(lp, 1.0, b)
	w *= sstep(1.9, 1.2, a)
	w *= sstep(-0.18, -0.128, y)
	return w


static func rot_jaw(p: Vector3, ang: float) -> Vector3:
	if absf(ang) < 1e-7:
		return p
	var q := p - HINGE
	var c := cos(ang)
	var s := sin(ang)
	return HINGE + Vector3(q.x, q.y * c - q.z * s, q.y * s + q.z * c)


func jaw_angle(si: int) -> float:
	return deg_to_rad(JAW_DEG) * float(exprs[si].get("jaw", 0.0))


## The skin point for rest parameters (theta, y). `row` = {dy, inset, side} for the mouth rows.
func skin(th: float, y: float, si: int, side := 0, row_dy := 0.0, inset := 0.0) -> Vector3:
	var e: Dictionary = exprs[si]
	th = wrapf(th, -PI, PI)
	var a := absf(th)
	var sg := -1.0 if th < 0.0 else 1.0
	var mm := _mouth_mask(a) if (row_dy != 0.0 or inset != 0.0) else 0.0
	var y0 := y + row_dy * mm
	if side == 0:
		side = 1 if y0 >= ym else -1
	var d := _disp(a, y0, side, e)
	var a2 := maxf(a + d.x, 0.0)
	var y2 := minf(y0 + d.y, Y_TOP - 0.0005)
	var r := _bone(a2, y2) + _soft(a, y0, e) + d.z - inset * mm
	var p := Vector3(sg * r * sin(a2), y2, r * cos(a2))
	var jw := _jaw_w(a, y0, side)
	if jw > 0.0:
		p = rot_jaw(p, jaw_angle(si) * jw)
		# with the jaw open the upper lip lifts a little too
	elif side > 0 and float(e.get("jaw", 0.0)) > 0.0:
		p.y += float(e.jaw) * 0.0014 * sstep(mw * 1.08, mw * 0.2, a) * g(y0, ym, 0.006)
	return p


func skin_normal(th: float, y: float, si: int, side := 0) -> Vector3:
	var ea := 0.004
	var ey := 0.0008
	var px := skin(th + ea, y, si, side) - skin(th - ea, y, si, side)
	var py := skin(th, y + ey, si, side) - skin(th, y - ey, si, side)
	var n := px.cross(py)
	return n.normalized() if n.length_squared() > 1e-20 else Vector3.FORWARD


# ======================================================================== surfaces

func ms(key: String, auto := true) -> MS:
	if not surf.has(key):
		surf[key] = MS.new(auto)
	return surf[key]


## Column angles: dense at the front, closed ring.
static func columns(n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in n:
		var t := -1.0 + 2.0 * float(i) / n
		out.append(PI * (0.42 * t + 0.58 * t * t * t))
	return out


## Row list: {y, dy, inset, side}. The two mouth rows sequences meet at the split index.
func rows() -> Array:
	var out := []
	for k in range(9, 0, -1):
		var phi := deg_to_rad(float(k) * 9.5)
		out.append({"y": Y_DOME + (Y_TOP - Y_DOME) * sin(phi), "dy": 0.0, "inset": 0.0, "side": 1})
	var y := Y_DOME
	while y > 0.032:
		out.append({"y": y, "dy": 0.0, "inset": 0.0, "side": 1})
		y -= 0.0055
	while y > -0.058:
		out.append({"y": y, "dy": 0.0, "inset": 0.0, "side": 1})
		y -= 0.0018 if (y < -0.033 and y > -0.057) else 0.003
	while y > ym + 0.009:
		out.append({"y": y, "dy": 0.0, "inset": 0.0, "side": 1})
		y -= 0.0025
	for r in [[0.0065, 0.0, 0.0], [0.0042, 0.0, 0.0], [0.0022, 0.0, 0.0005], [0.0008, 0.0, 0.0017]]:
		out.append({"y": ym + r[0], "dy": r[1], "inset": r[2], "side": 1})
	# contact (upper) then the inner roll going back up into the mouth
	out.append({"y": ym, "dy": 0.0, "inset": 0.0034, "side": 1})
	out.append({"y": ym, "dy": 0.0018, "inset": 0.0072, "side": 1})
	out.append({"y": ym, "dy": 0.0042, "inset": 0.0115, "side": 1})
	out.append({"split": true})
	out.append({"y": ym, "dy": -0.0045, "inset": 0.0115, "side": -1})
	out.append({"y": ym, "dy": -0.002, "inset": 0.0072, "side": -1})
	out.append({"y": ym, "dy": 0.0, "inset": 0.0034, "side": -1})
	for r in [[-0.001, 0.0017], [-0.0028, 0.0005], [-0.0052, 0.0], [-0.0078, 0.0]]:
		out.append({"y": ym + r[0], "dy": 0.0, "inset": r[1], "side": -1})
	y = ym - 0.0105
	while y > -0.135:
		out.append({"y": y, "dy": 0.0, "inset": 0.0, "side": -1})
		y -= 0.0028
	while y > -0.235:
		out.append({"y": y, "dy": 0.0, "inset": 0.0, "side": -1})
		y -= 0.008
	return out


func build_skin(ncols := 112) -> void:
	var m := ms("skin")
	var cols := columns(ncols)
	var rl := rows()
	var grid := []       # per row: PackedInt32Array of vertex ids (or empty for the split marker)
	var split_at := -1
	for ri in rl.size():
		var r: Dictionary = rl[ri]
		if r.has("split"):
			split_at = grid.size()
			continue
		var ids := PackedInt32Array()
		for ci in ncols:
			var th: float = cols[ci]
			var ps := []
			for s in NS:
				ps.append(skin(th, r.y, s, r.side, r.dy, r.inset))
			var vi := m.add(ps, paint(th, r.y, r.inset, r.side), ps[0])
			m.uv2[vi].y = pattern_mask(th, r.y, r.inset)
			ids.append(vi)
		grid.append(ids)
	# crown cap
	var cap := []
	for s in NS:
		var avg := Vector3.ZERO
		for ci in ncols:
			avg += m.pos[s][grid[0][ci]]
		avg /= ncols
		cap.append(Vector3(avg.x, Y_TOP - 0.0004, avg.z))
	var pole := m.add(cap, paint(0.0, Y_TOP, 0.0, 1), cap[0])
	m.uv2[pole].y = pattern_mask(0.0, Y_TOP, 0.0)
	for ci in ncols:
		var cn := (ci + 1) % ncols
		m.tri(pole, grid[0][ci], grid[0][cn])
	for ri in grid.size() - 1:
		for ci in ncols:
			var cn := (ci + 1) % ncols
			if ri + 1 == split_at:
				var mid := (cols[ci] + (cols[cn] if cn != 0 else PI)) * 0.5
				if absf(mid) < mw * 1.12:
					continue
			var A: int = grid[ri][ci]
			var B: int = grid[ri][cn]
			var C: int = grid[ri + 1][cn]
			var D: int = grid[ri + 1][ci]
			m.tri(A, D, C)
			m.tri(A, C, B)


## Vertex paint (linear rgb, a = shine).
func paint(th: float, y: float, inset: float, side: int) -> Color:
	var a := absf(th)
	var base: Color = spec.skin
	var c := base
	var fl: Color = spec.flush
	# scalp tone (shaved / covered heads)
	var sc: Color = spec.scalp
	if sc.r >= 0.0:
		c = c.lerp(sc, sstep(0.05, 0.075, y) * 0.8)
	# flush: cheeks, nose, ears, chin
	var red := 0.32 * g(a, 0.62, 0.25) * g(y, -0.035, 0.02)
	red += 0.28 * g(a, 0.0, 0.16) * g(y, -0.04, 0.012)
	red += 0.15 * g(a, 0.0, 0.3) * g(y, -0.105, 0.012)
	red += 0.12 * g(a, 0.35, 0.35) * g(y, 0.045, 0.02)
	c = c.lerp(fl, clampf(red, 0.0, 0.6))
	# stubble / beard shadow
	var stb: float = spec.stubble
	if stb > 0.0:
		var zone := sstep(-0.035, -0.06, y) * sstep(1.55, 1.2, a)
		zone *= 1.0 - g(a, 0.0, 0.5) * g(y, ym, 0.006)                # not on the lips
		zone = maxf(zone, sstep(1.3, 1.0, a) * sstep(0.0, -0.03, y) * sstep(1.75, 1.45, a) * 0.0)
		c = c.lerp(spec.stubble_color, zone * stb * 0.55)
	# eyes: darker sockets / lids, darker under-eye
	var ea: float = spec.eye_a
	var es: float = spec.eye_s
	c = c.lerp(c * Color(0.72, 0.66, 0.7), g(a, ea, 0.2 * es) * g(y, _eye_y(a) + 0.005 * es, 0.007 * es) * 0.8)
	c = c.lerp(c * 0.6, g(a, ea + 0.03, 0.14 * es) * g(y, _eye_y(a) - 0.013 * es, 0.0035 * es) * 0.3)
	# pigment markings
	for mk in spec.marks:
		var mc: Color = mk.get("color", Color(0.2, 0.15, 0.12))
		var amt: float = mk.get("amt", 0.7)
		var w := 0.0
		match String(mk.kind):
			"tear":      # streak from under the eye down the cheek
				w = g(_seg(a, y, ea + 0.05, _eye_y(a) - 0.012 * es, ea + 0.2, -0.07).x, 0.0, 0.0028)
				w *= sstep(_eye_y(a) - 0.006 * es, _eye_y(a) - 0.014 * es, y)
			"mask":      # dark band across the eyes (bandit mask), fading to the temples
				w = sstep(0.028, 0.02, absf(y - _eye_y(a) - 0.002)) * sstep(1.5, 1.1, a) * sstep(0.02, 0.1, a)
			"temple":    # stripes sweeping back from the brow over the temples
				var st := sin((y * 1.0 + a * 0.02) * 520.0 + sin(a * 9.0) * 1.2)
				w = sstep(0.3, 0.75, st) * sstep(0.62, 0.95, a) * sstep(-0.05, -0.02, y) * sstep(0.1, 0.06, y)
			"crown":     # stripes over the scalp, from the midline back
				var sc2 := sin(a * 11.0 + y * 90.0 + sin(y * 160.0) * 0.8)
				w = sstep(0.35, 0.8, sc2) * sstep(0.03, 0.06, y) * (1.0 - g(a, 0.0, 0.18) * sstep(0.1, 0.06, y))
			"chin":      # pale throat / chin patch
				w = sstep(ym - 0.012, ym - 0.03, y) * sstep(0.9, 0.3, a) * sstep(-0.2, -0.14, y)
			"dots":      # dotted line above the brow plates
				var bt := (a - brow_a(0.0)) / (brow_a(1.0) - brow_a(0.0))
				var dotp := absf(fposmod(bt * 4.0 + 0.5, 1.0) - 0.5)
				w = g(y, brow_y(clampf(bt, 0.0, 1.0)) + 0.009, 0.0022) * g(dotp, 0.0, 0.16) * sstep(-0.05, 0.05, bt) * sstep(1.05, 0.9, bt)
		c = c.lerp(mc, clampf(w, 0.0, 1.0) * amt)
	# brow plates: pigmented
	var bpc: Color = spec.brow_plate_color
	if float(spec.brow_plate) > 0.0 and bpc.r >= 0.0:
		c = c.lerp(bpc, sstep(0.0008, 0.0035, brow_plate(a, y)) * 0.85)
	# lips
	var lipm := 0.0
	if y > ym:
		lipm = sstep(ym + 0.0075, ym + 0.0052, y) * sstep(mw * 1.05, mw * 0.72, a)
	else:
		lipm = sstep(ym - 0.0108, ym - 0.0078, y) * sstep(mw * 1.0, mw * 0.65, a)
	c = c.lerp(spec.lip, lipm * 0.85)
	# mouth interior (inner roll rows) and the lip crease
	if inset > 0.003:
		c = c.lerp(spec.mouth_dark, sstep(0.003, 0.011, inset) * _mouth_mask(a))
	c = c.lerp(c * 0.45, g(y, ym, 0.0009) * sstep(mw * 1.3, mw * 0.9, a) * 0.6)
	# nostrils (underside of the nose) or slits
	c = c.lerp(Color(0.3, 0.14, 0.12), g(a, 0.12 * float(spec.nose_w), 0.034) * g(y, -0.0535, 0.0012) * 0.35 * minf(float(spec.alae), 1.0))
	var sl: float = spec.slits
	if sl > 0.0:
		var sy: float = spec.slit_y
		c = c.lerp(Color(0.08, 0.04, 0.04), g(_seg(a, y, 0.05, sy - 0.004, 0.09, sy + 0.005).x, 0.0, 0.0017) * g(a, 0.07, 0.06) * 0.9)
	# folds
	c = c.darkened(0.12 * float(spec.folds) * g(y, ym - 0.0165, 0.004) * g(a, 0.0, 0.3))
	# facial hair underlay (so the shells read as dense hair, not a floating layer)
	var hc: Color = spec.hair_color
	if float(spec.moustache) > 0.0 and y > ym + 0.004:
		c = c.lerp(hc, 0.55 * sstep(-0.054, -0.06, y) * sstep(mw * 1.35, mw * 1.0, a))
	var bd := maxf(float(spec.beard), float(spec.goatee))
	if bd > 0.0 and y < ym - 0.0095:
		var aw := 1.4 if float(spec.beard) > 0.0 else 0.3
		c = c.lerp(hc, 0.6 * sstep(aw, aw * 0.8, a) * sstep(-0.135, -0.12, y))
	if float(spec.beard) > 0.0 and y < -0.03 and y >= ym - 0.0095:
		c = c.lerp(hc, 0.6 * sstep(mw * 0.9, mw * 1.7, a) * sstep(1.45, 1.3, a))
	# neck: shadow under the jaw
	c = c.darkened(0.25 * sstep(-0.115, -0.14, y) * sstep(-0.23, -0.14, y))
	var lin := c.srgb_to_linear()
	var shine := 0.25 + 0.45 * g(a, 0.0, 0.25) * g(y, -0.02, 0.03) + 0.35 * g(a, 0.0, 0.35) * g(y, 0.05, 0.02)
	shine = maxf(shine, lipm * 0.85)
	if inset > 0.003:
		shine = 0.9
	return Color(lin.r, lin.g, lin.b, clampf(shine, 0.0, 1.0))


## Where the skin shader's scales / spots / stripes show (UV2.y): not on the lips, the mouth or the lid rims.
func pattern_mask(th: float, y: float, inset: float) -> float:
	var a := absf(th)
	var m := 1.0
	m *= 1.0 - sstep(0.0005, 0.003, inset)
	m *= 1.0 - 0.9 * g(y, ym, 0.007) * sstep(mw * 1.3, mw * 0.8, a)
	m *= 1.0 - 0.6 * g(a, float(spec.eye_a), 0.13 * float(spec.eye_s)) * g(y, _eye_y(a), 0.008 * float(spec.eye_s))
	var face := g(a, 0.0, 0.75) * sstep(0.05, 0.03, y) * sstep(-0.13, -0.09, y)
	m *= lerpf(1.0, float(spec.pattern_mask_face), face)
	return clampf(m, 0.0, 1.0)


# ======================================================================== skin patches (hair)

## Hair shells on a skin region. uv_fn(t, s) -> Vector2 (x along strands), y_fn(t, s) -> Vector2(theta, y).
func patch(key: String, nt: int, ns: int, map_fn: Callable, uv_fn: Callable, levels: Array, color: Color, side := 0) -> void:
	var m := ms(key, true)
	var lin := color.srgb_to_linear()
	for li in levels.size():
		var off: float = levels[li]
		var lvl := float(li) / maxf(levels.size() - 1, 1)
		var ids := []
		for ti in nt + 1:
			var t := float(ti) / nt
			var row := PackedInt32Array()
			for sj in ns + 1:
				var s := float(sj) / ns
				var ty: Vector2 = map_fn.call(t, s)
				# thinner towards the patch borders so the shells don't end in a wall
				var edge := sstep(0.0, 0.22, t) * sstep(1.0, 0.78, t) * sstep(0.0, 0.3, s) * sstep(1.0, 0.7, s)
				var o: float = float(levels[0]) + (off - float(levels[0])) * lerpf(0.12, 1.0, edge)
				var ps := []
				for si in NS:
					var p := skin(ty.x, ty.y, si, side)
					var n := skin_normal(ty.x, ty.y, si, side)
					ps.append(p + n * o)
				var c := Color(lin.r, lin.g, lin.b, lvl)
				var vi := m.add(ps, c, ps[0])
				m.uv[vi] = uv_fn.call(t, s)
				row.append(vi)
			ids.append(row)
		for ti in nt:
			for sj in ns:
				var A: int = ids[ti][sj]
				var B: int = ids[ti + 1][sj]
				var C: int = ids[ti + 1][sj + 1]
				var D: int = ids[ti][sj + 1]
				m.tri(A, B, C)
				m.tri(A, C, D)


func build_brows() -> void:
	if not spec.brow_hair:
		return
	var th: float = spec.brow_thick
	var levels := [0.0003, 0.0008 * th, 0.0013 * th, 0.0018 * th]
	for sg in [-1.0, 1.0]:
		var map := func(t: float, s: float) -> Vector2:
			var a := brow_a(t)
			var yc := brow_y(t)
			var h := 0.0078 * th * (1.0 - 0.55 * t)
			return Vector2(sg * a, yc + (s - 0.5) * h)
		var uvf := func(t: float, s: float) -> Vector2:
			return Vector2(t * 2.5, s * 0.34 + t * 0.12)
		patch("hair", 14, 3, map, uvf, levels, spec.brow_color)


func build_moustache(amount: float) -> void:
	if amount <= 0.0:
		return
	var levels := []
	for i in 5:
		levels.append(0.0006 + i * 0.0011 * amount)
	var map := func(t: float, s: float) -> Vector2:
		var a := lerpf(-mw * 1.25, mw * 1.25, t)
		var ytop := -0.055 + 0.004 * absf(a)
		var ybot := ym + 0.0035 - 0.009 * sstep(mw * 0.6, mw * 1.25, absf(a)) * amount
		return Vector2(a, lerpf(ytop, ybot, s))
	var uvf := func(t: float, s: float) -> Vector2:
		return Vector2(s * 1.6, t * 2.6)
	patch("hair", 18, 4, map, uvf, levels, spec.hair_color, 1)


## Beard: goatee (chin) or full (jaw line up to the sideburns). amount = thickness.
func build_beard(amount: float, full: bool) -> void:
	if amount <= 0.0:
		return
	var levels := []
	for i in 6:
		levels.append(0.0006 + i * 0.0013 * amount)
	var aw := 1.45 if full else 0.34
	var map := func(t: float, s: float) -> Vector2:
		var a := lerpf(-aw, aw, t)
		var aa := absf(a)
		var ytop := ym - 0.0085
		if full:
			ytop = lerpf(ytop, -0.03, sstep(mw * 0.9, mw * 1.7, aa))
		var ybot := lerpf(-0.13, -0.075, sstep(0.9, 1.45, aa)) if full else -0.121
		return Vector2(a, lerpf(ytop, ybot, s))
	var uvf := func(t: float, s: float) -> Vector2:
		return Vector2(s * 3.0, t * (5.0 if full else 1.5))
	patch("hair", 32 if full else 12, 8, map, uvf, levels, spec.hair_color, -1)


## Fleshy tendrils (the aliens' "moustaches" and "beards"): tubes rooted on the skin surface of every
## blend shape, so they follow the expressions; roots under the mouth also swing with the jaw.
## Each entry: {th, y, len, r, dir: Vector3 (head space), droop, curl, side}.
func build_barbels() -> void:
	var list: Array = spec.barbels
	if list.is_empty():
		return
	var m := ms("skin_barbel", true)
	var bc: Color = spec.barbel_color
	if bc.r < 0.0:
		bc = (spec.skin as Color).darkened(0.15)
	var segs := 9
	for b in list:
		var th: float = b.th
		var y0: float = b.y
		var side: int = b.get("side", 1 if y0 >= ym else -1)
		var ln: float = b.len
		var r0: float = b.r
		var dir: Vector3 = (b.dir as Vector3).normalized()
		var droop: float = b.get("droop", 0.5)
		var curl: float = b.get("curl", 0.0)
		var tip: Color = b.get("tip", bc)
		var taper: float = b.get("taper", 0.3)   # radius lost towards the tip (whiskers: most of it)
		var wave: float = b.get("wave", 0.0)     # a slight vertical S along the length
		var nk := 10
		# rest path (offsets from the root)
		var offs := []
		for k in nk + 1:
			var t := float(k) / nk
			# a soft tendril, not a tusk: it leaves the skin along `dir` but the outward reach saturates
			# while gravity takes over, so the tip hangs (tangent points down) instead of arcing forward
			var o := dir * ln * (t - 0.5 * t * t) * 1.15 + Vector3(0, -droop * ln * (0.3 * t + 0.5 * t * t), 0)
			o += Vector3(signf(th) * curl * ln * t * t * t, 0, curl * 0.5 * ln * t * t * t)
			o.y += wave * ln * sin(t * TAU * 0.75) * t
			offs.append(o)
		# frames on the rest path
		var frames := []
		var ref := Vector3.FORWARD
		for k in nk + 1:
			var tg: Vector3 = (offs[mini(k + 1, nk)] - offs[maxi(k - 1, 0)]).normalized()
			var nx := tg.cross(ref)
			if nx.length_squared() < 1e-6:
				nx = tg.cross(Vector3.UP)
			nx = nx.normalized()
			frames.append([nx, tg.cross(nx).normalized()])
		var aa := absf(th)
		var jw := _jaw_w(aa, y0, side)
		var n0 := skin_normal(th, y0, 0, side)
		var rings := []
		for k in nk + 1:
			var t := float(k) / nk
			# nearly even thickness with a short rounded tip (a steady cone read as a horn)
			var rad := r0 * 0.85 * (1.0 - taper * t) * sqrt(maxf(1.0 - pow(t, 6.0), 0.02)) * (1.0 + 0.3 * g(t, 0.0, 0.12))
			var ring := PackedInt32Array()
			for j in segs:
				var ang := TAU * j / segs
				var fo: Vector3 = (frames[k][0] as Vector3) * cos(ang) * rad + (frames[k][1] as Vector3) * sin(ang) * rad
				var ps := []
				for si in NS:
					var root := skin(th, y0, si, side) - n0 * r0 * 0.4
					var q: Vector3 = offs[k] + fo
					if jw > 0.0:
						q = rot_jaw(q + HINGE, jaw_angle(si) * jw) - HINGE
					ps.append(root + q)
				var col := bc.lerp(tip, t).srgb_to_linear()
				var vi := m.add(ps, Color(col.r, col.g, col.b, 0.2), ps[0])   # a = shine: matte-ish flesh, not glossy horn
				m.uv2[vi].y = 0.6
				ring.append(vi)
			rings.append(ring)
		for k in nk:
			for j in segs:
				var j2 := (j + 1) % segs
				m.tri(rings[k][j], rings[k][j2], rings[k + 1][j2])
				m.tri(rings[k][j], rings[k + 1][j2], rings[k + 1][j])


# ======================================================================== rigid parts

## Imports MeshKit geometry as a rigid part; weight_fn(rest_pos) -> jaw weight (0 = skull, 1 = jaw).
func add_rigid(key: String, kit: MeshKit, mat_key: String, weight_fn: Callable, flip := false) -> void:
	if not kit.has_surface(mat_key):
		return
	var st: SurfaceTool = kit._st[mat_key]
	st.index()
	var arr := st.commit_to_arrays()
	var m := ms(key, false)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var base := m.col.size()
	for i in vs.size():
		var w: float = weight_fn.call(vs[i])
		var ps := []
		var nn := []
		for si in NS:
			var ang := jaw_angle(si) * w
			ps.append(rot_jaw(vs[i], ang))
			var n := ns[i] * (-1.0 if flip else 1.0)
			nn.append(rot_jaw(n + HINGE, ang) - HINGE)
		m.add(ps, cs[i] if cs.size() > i else Color(1, 1, 1, 0), vs[i], nn)
	for i in range(0, ix.size(), 3):
		m.idx.append(base + ix[i])
		if flip:
			m.idx.append(base + ix[i + 2])
			m.idx.append(base + ix[i + 1])
		else:
			m.idx.append(base + ix[i + 1])
			m.idx.append(base + ix[i + 2])
	# remove the committed surface so a later import doesn't duplicate it
	kit._st.erase(mat_key)


func mouth_front() -> float:
	return skin(0.0, ym, 0).z


## Teeth, gums, tongue and the mouth cavity (upper parts on the skull, lower parts on the jaw).
func build_mouth() -> void:
	var zf := mouth_front()
	var zt := zf - 0.0075
	var tc: Color = spec.teeth
	var gum := Color(0.72, 0.36, 0.36)
	# widths along the arch (centre -> back) and heights
	var widths := [0.0082, 0.0066, 0.0075, 0.007, 0.0068, 0.0085]
	var heights := [0.0102, 0.009, 0.0102, 0.0085, 0.0078, 0.0072]
	for lower in [false, true]:
		var k := MeshKit.new()
		var scale := 0.82 if lower else 1.0
		var back := 0.0022 if lower else 0.0
		for sgn in [-1.0, 1.0]:
			var u := 0.0
			for i in widths.size():
				var w: float = widths[i] * scale
				var uc: float = u + w * 0.5
				u += w + 0.0003
				var x: float = sgn * uc * 0.93
				var z: float = zt - back - 52.0 * x * x
				var dzdx: float = -104.0 * x
				var ang := atan(dzdx)
				var h: float = heights[i] * (0.72 if lower else 0.85)
				if i == 2:
					h *= 1.0 + 0.7 * float(spec.teeth_points)
				var yc := (ym - 0.0014 + h * 0.5) if not lower else (ym + 0.0006 - h * 0.5)
				k.push_tint(tc.darkened(0.02 + 0.045 * i))
				k.push(Transform3D(Basis(Vector3.UP, -ang), Vector3(x, yc, z)))
				k.box("teeth", Vector3.ZERO, Vector3(w * 0.96, h, 0.0055 + 0.0008 * i), 0.0018)
				k.pop()
				k.pop_tint()
		# gum band
		var pts := []
		var rad := []
		for i in 15:
			var x := lerpf(-0.026, 0.026, float(i) / 14.0) * scale
			pts.append(Vector3(x, (ym + 0.0098) if not lower else (ym - 0.0088), zt - back - 52.0 * x * x - 0.001))
			rad.append(0.0036)
		k.push_tint(gum)
		k.tube("mouth", pts, rad, 8, true)
		k.pop_tint()
		# the whole part rides on the skull (upper) or the jaw (lower)
		var wgt := 1.0 if lower else 0.0
		add_rigid("teeth", k, "teeth", func(_p: Vector3) -> float: return wgt)
		add_rigid("mouth", k, "mouth", func(_p: Vector3) -> float: return wgt)
	# tongue
	var kt := MeshKit.new()
	kt.push_tint(Color(0.66, 0.3, 0.3))
	kt.sphere("mouth", Vector3(0, ym - 0.0085, zt - 0.02), Vector3(0.019, 0.0062, 0.024), 6, 14)
	kt.pop_tint()
	add_rigid("mouth", kt, "mouth", func(_p: Vector3) -> float: return 1.0)
	# cavity (inside-out ellipsoid): the upper half on the skull, the lower half on the jaw
	var kc := MeshKit.new()
	kc.push_tint(Color(0.16, 0.05, 0.05))
	kc.sphere("mouth", Vector3(0, ym, zt - 0.018), Vector3(0.031, 0.021, 0.028), 10, 20)
	kc.pop_tint()
	add_rigid("mouth", kc, "mouth", func(p: Vector3) -> float: return sstep(ym + 0.004, ym - 0.004, p.y), true)


## Ears (visible on uncovered heads): rigid, on the skull.
func build_ears() -> void:
	if not spec.ears:
		return
	var k := MeshKit.new()
	var sk: Color = spec.skin
	var col := sk.lerp(spec.flush, 0.3)
	if spec.ear_style == "fin":
		_fin_ears(k, col)
		add_rigid("skin_rigid", k, "skin", func(_p: Vector3) -> float: return 0.0)
		return
	for sg in [-1.0, 1.0]:
		var base := skin(sg * 1.66, -0.012, 0)
		var out := Vector3(sg, 0, 0)
		var b := Basis(Vector3.UP, sg * 0.35) * Basis(Vector3.RIGHT, -0.2)
		k.push(Transform3D(b, base + out * 0.004 + Vector3(0, 0, -0.004)))
		k.push_tint(col)
		k.sphere("skin", Vector3(sg * 0.003, 0, 0), Vector3(0.0055, 0.03, 0.017), 8, 14)
		# helix rim
		var pts := []
		var rad := []
		for i in 12:
			var t := lerpf(-0.3, PI + 0.5, float(i) / 11.0)
			pts.append(Vector3(sg * 0.0065, sin(t) * 0.027 + 0.001, -cos(t) * 0.0155 - 0.002))
			rad.append(0.0024 * (1.0 - 0.3 * float(i) / 11.0))
		k.tube("skin", pts, rad, 8, true)
		# lobe
		k.sphere("skin", Vector3(sg * 0.004, -0.025, 0.002), Vector3(0.0045, 0.0065, 0.0065), 5, 8)
		k.pop_tint()
		k.push_tint(col.darkened(0.45))
		k.sphere("skin", Vector3(sg * 0.0075, -0.002, 0.003), Vector3(0.0025, 0.011, 0.0068), 5, 10)
		k.pop_tint()
		k.pop()
	add_rigid("skin_rigid", k, "skin", func(_p: Vector3) -> float: return 0.0)


## Swept-back ear fins: a flattened, ribbed blade from the ear hole up and back, with a small lobe below
## (FIGURM's earrings hang from it).
func _fin_ears(k: MeshKit, col: Color) -> void:
	for sg in [-1.0, 1.0]:
		var base := skin(sg * 1.62, -0.018, 0) + Vector3(sg * 0.002, 0, 0)
		var b := Basis(Vector3.UP, sg * 0.25) * Basis(Vector3.FORWARD, -sg * 0.18)
		k.push(Transform3D(b, base))
		k.push_tint(col)
		# blade: a tube flattened across x
		k.push(Transform3D(Basis.from_scale(Vector3(0.28, 1.0, 1.0)), Vector3.ZERO))
		var pts := [Vector3(0, -0.012, 0.004), Vector3(0, 0.0, -0.004), Vector3(0, 0.016, -0.018),
			Vector3(0, 0.03, -0.034), Vector3(0, 0.042, -0.05), Vector3(0, 0.05, -0.064)]
		k.tube("skin", pts, [0.012, 0.017, 0.016, 0.012, 0.0065, 0.001], 12, true)
		k.pop()
		# ribs along the blade (darker)
		k.push_tint(col.darkened(0.35))
		for i in 3:
			var o := float(i - 1) * 0.0055
			var rp := [Vector3(sg * 0.0035, -0.004 + o, 0.0), Vector3(sg * 0.0038, 0.014 + o, -0.016),
				Vector3(sg * 0.003, 0.032 + o * 0.6, -0.04), Vector3(sg * 0.0015, 0.044 + o * 0.3, -0.056)]
			k.tube("skin", rp, [0.0012, 0.0013, 0.001, 0.0004], 5, true)
		k.pop_tint()
		# ear hole + lobe
		k.push_tint(col.darkened(0.6))
		k.sphere("skin", Vector3(sg * 0.002, -0.004, 0.004), Vector3(0.0025, 0.005, 0.004), 4, 8)
		k.pop_tint()
		k.sphere("skin", Vector3(-sg * 0.001, -0.021, 0.004), Vector3(0.0035, 0.0065, 0.005), 5, 8)
		k.pop_tint()
		k.pop()


# ======================================================================== commit

func commit(materials: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for s in range(1, NS):
		mesh.add_blend_shape(SHAPES[s])
	var keys := surf.keys()
	keys.sort()
	for key in keys:
		var m: MS = surf[key]
		if m.idx.is_empty():
			continue
		m.finalize()
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = m.pos[0]
		arr[Mesh.ARRAY_NORMAL] = m.nrm[0]
		arr[Mesh.ARRAY_COLOR] = m.col
		arr[Mesh.ARRAY_TEX_UV] = m.uv
		arr[Mesh.ARRAY_TEX_UV2] = m.uv2
		arr[Mesh.ARRAY_INDEX] = m.idx
		var blends := []
		# NORMALIZED blend shapes take absolute targets: result = (1 - sum w) * base + sum w * target
		# = base + sum w * (target - base), for any weight sum (mood weights + jaw + pucker). Normals stay
		# unit vectors (Godot octahedral-encodes them, so RELATIVE deltas would be mangled).
		for s in range(1, NS):
			var b := []
			b.resize(Mesh.ARRAY_MAX)
			b[Mesh.ARRAY_VERTEX] = m.pos[s]
			b[Mesh.ARRAY_NORMAL] = m.nrm[s]
			blends.append(b)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, blends)
		var mat_key: String = "skin" if key.begins_with("skin") else key
		mesh.surface_set_material(mesh.get_surface_count() - 1, materials.get(mat_key))
		mesh.surface_set_name(mesh.get_surface_count() - 1, key)
	return mesh


# ======================================================================== eyes

## Where the eye centre sits for the eye on side sg (+1 = +x).
func eye_center(sg: float) -> Vector3:
	var ea: float = spec.eye_a
	var es: float = spec.eye_s
	var ey := _eye_y(ea)
	var base := Vector3(0.0, ey, 0.0)
	# the socket is carved out of the calm surface; place the ball so ~40 % of it clears the socket floor
	var front := _bone(ea, ey) + float(spec.socket) * es * 0.0115 + float(spec.get("eye_out", 0.0))
	base.z = front * cos(ea) - EYE_R * es * 1.22
	base.x = sg * front * sin(ea) * 0.93
	return base


static func eye_mesh(material: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 28
	var segs := 36
	var verts := []
	for i in rings + 1:
		var gam := PI * float(i) / rings            # 0 = front (+Z)
		var row := []
		for j in segs + 1:
			var phi := TAU * float(j) / segs
			var dir := Vector3(sin(gam) * cos(phi), sin(gam) * sin(phi), cos(gam))
			var r := EYE_R
			if gam < 0.62:
				var t := gam / 0.62
				r *= 1.0 + 0.085 * (1.0 - t * t) * (1.0 - t * t)
			row.append([dir * r, dir])
		verts.append(row)
	for i in rings:
		for j in segs:
			var a: Array = verts[i][j]
			var b: Array = verts[i][j + 1]
			var c: Array = verts[i + 1][j + 1]
			var d: Array = verts[i + 1][j]
			for v in [a, b, c, a, c, d]:
				st.set_normal(v[1])
				st.add_vertex(v[0])
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, material)
	return mesh


## Eyelid shell in the eye frame (edge along the eye's horizontal great circle; the rig rotates it about X).
## Surfaces: skin (head_skin) + lashes (head_hair).
func lid_mesh(upper: bool, skin_mat: Material, hair_mat: Material) -> ArrayMesh:
	var kit := MS.new(true)
	var lash := MS.new(true)
	var sgn := 1.0 if upper else -1.0
	var ro := EYE_R * (1.2 if upper else 1.13)
	var ri := EYE_R * 1.035
	var na := 12
	var nb := 22
	var a_max := deg_to_rad(118.0 if upper else 95.0)
	var b_max := deg_to_rad(84.0)
	var sk: Color = spec.skin
	var lid_col := sk.darkened(0.12)
	var margin_col := sk.darkened(0.45)
	var P := func(a: float, b: float, r: float) -> Vector3:
		var e := sgn * a
		return Vector3(r * sin(b), r * cos(b) * sin(e), r * cos(b) * cos(e))
	# rows: inner shell (from the back to the edge), the margin roll, outer shell (edge to the back)
	var prof := []       # [a, radius, colour, shine]
	for i in range(na, -1, -1):
		prof.append([a_max * float(i) / na, ri, margin_col.lerp(Color(0.8, 0.5, 0.5), 0.3), 0.9])
	var th := ro - ri
	for k in [0.3, 0.7]:
		prof.append([-th * 0.35 * sin(PI * k) / EYE_R, ri + th * k, margin_col, 0.7])
	for i in na + 1:
		var t := float(i) / na
		var cc: Color = lid_col.darkened(0.25 * sstep(0.45, 0.9, t))
		prof.append([a_max * t, ro * (1.0 + 0.04 * sin(PI * t)), margin_col.lerp(cc, sstep(0.0, 0.15, t)), 0.35])
	var ids := []
	for pi in prof.size():
		var row := PackedInt32Array()
		var pa: Array = prof[pi]
		for j in nb + 1:
			var b := lerpf(-b_max, b_max, float(j) / nb)
			# thinner towards the corners
			var taper := 1.0 - 0.45 * pow(absf(b) / b_max, 3.0)
			var r: float = ri + (float(pa[1]) - ri) * taper
			var p: Vector3 = P.call(pa[0], b, r)
			var ps := []
			for s in NS:
				ps.append(p)
			var lc: Color = pa[2]
			var lin := lc.srgb_to_linear()
			row.append(kit.add(ps, Color(lin.r, lin.g, lin.b, pa[3]), p))
		ids.append(row)
	for pi in prof.size() - 1:
		for j in nb:
			var A: int = ids[pi][j]
			var B: int = ids[pi][j + 1]
			var C: int = ids[pi + 1][j + 1]
			var D: int = ids[pi + 1][j]
			if upper:
				kit.tri(A, C, B)
				kit.tri(A, D, C)
			else:
				kit.tri(A, B, C)
				kit.tri(A, C, D)
	# lashes: a curled card along the edge
	var len0 := 0.0078 if upper else 0.0036
	var brow: Color = spec.brow_color
	var lcol := brow.darkened(0.4).srgb_to_linear()
	var lrows := []
	for k in 4:
		var t := float(k) / 3.0
		var row := PackedInt32Array()
		for j in nb + 1:
			var b := lerpf(-b_max * 0.92, b_max * 0.92, float(j) / nb)
			var ln := len0 * (0.35 + 0.65 * pow(cos(b * 0.95), 1.5)) * (1.0 + 0.35 * signf(b) * sgn * 0.0)
			var root: Vector3 = P.call(0.0, b, ro * 0.99)
			var outd := Vector3(sin(b) * 0.3, 0.0, cos(b)).normalized()
			var upd := Vector3(0, sgn, 0)
			var p := root + (outd * (0.75 - 0.35 * t) + upd * (0.35 + 0.8 * t)).normalized() * ln * t
			var ps := []
			for s in NS:
				ps.append(p)
			var vi := lash.add(ps, Color(lcol.r, lcol.g, lcol.b, 0.0), p)
			lash.uv[vi] = Vector2(t * 0.26, float(j) / nb * 2.3)
			row.append(vi)
		lrows.append(row)
	for k in 3:
		for j in nb:
			lash.tri(lrows[k][j], lrows[k + 1][j], lrows[k + 1][j + 1])
			lash.tri(lrows[k][j], lrows[k + 1][j + 1], lrows[k][j + 1])
	var mesh := ArrayMesh.new()
	var parts := [[kit, skin_mat]]
	if spec.lashes:
		parts.append([lash, hair_mat])
	for pair in parts:
		var m: MS = pair[0]
		m.finalize()
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = m.pos[0]
		arr[Mesh.ARRAY_NORMAL] = m.nrm[0]
		arr[Mesh.ARRAY_COLOR] = m.col
		arr[Mesh.ARRAY_TEX_UV] = m.uv
		arr[Mesh.ARRAY_TEX_UV2] = m.uv2
		arr[Mesh.ARRAY_INDEX] = m.idx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, pair[1])
	return mesh


# ======================================================================== headgear helpers

## Calm skin point pushed out along its normal (for gear that hugs the head).
func hug(th: float, y: float, off: float) -> Vector3:
	var p := skin(th, y, 0, 1)
	return p + skin_normal(th, y, 0, 1) * off


## A shell conforming to the head. ys = row heights (top -> bottom), arange(y) -> Vector2(theta0, theta1)
## (theta1 > theta0; use theta0 = -PI, theta1 = PI for a closed ring), off(theta, y) -> offset (m).
## thick > 0 adds an inner surface and closes the open borders (rolled rim).
func shell(k: MeshKit, key: String, ys: Array, arange: Callable, off: Callable, segs := 64, thick := 0.0, edge_alpha := 1.0) -> void:
	var grid := []
	var closed := false
	for y in ys:
		var ar: Vector2 = arange.call(y)
		closed = is_equal_approx(ar.y - ar.x, TAU)
		var row := []
		for j in segs + 1:
			var th := lerpf(ar.x, ar.y, float(j) / segs)
			var o: float = off.call(th, y)
			var p := skin(th, y, 0, 1)
			var n := skin_normal(th, y, 0, 1)
			row.append([p + n * o, p + n * (o - thick), n])
		grid.append(row)
	var nr := grid.size()
	# smooth normals from the grid
	var norms := []
	for i in nr:
		var row := []
		for j in segs + 1:
			var jl := maxi(j - 1, 0)
			var jr := mini(j + 1, segs)
			if closed:
				jl = (j - 1 + segs) % segs if j > 0 else segs - 1
				jr = (j + 1) % segs if j < segs else 1
			var il := maxi(i - 1, 0)
			var ir := mini(i + 1, nr - 1)
			var dx: Vector3 = grid[i][jr][0] - grid[i][jl][0]
			var dy: Vector3 = grid[il][j][0] - grid[ir][j][0]
			var n := dx.cross(dy)
			if n.length_squared() < 1e-16:
				n = grid[i][j][2]
			row.append(n.normalized())
		norms.append(row)
	for i in nr - 1:
		for j in segs:
			var A: Vector3 = grid[i][j][0]
			var B: Vector3 = grid[i][j + 1][0]
			var C: Vector3 = grid[i + 1][j + 1][0]
			var D: Vector3 = grid[i + 1][j][0]
			k.tri_n(key, A, D, C, norms[i][j], norms[i + 1][j], norms[i + 1][j + 1])
			k.tri_n(key, A, C, B, norms[i][j], norms[i + 1][j + 1], norms[i][j + 1])
			if thick > 0.0:
				var a2: Vector3 = grid[i][j][1]
				var b2: Vector3 = grid[i][j + 1][1]
				var c2: Vector3 = grid[i + 1][j + 1][1]
				var d2: Vector3 = grid[i + 1][j][1]
				k.tri_n(key, a2, c2, d2, -norms[i][j], -norms[i + 1][j + 1], -norms[i + 1][j])
				k.tri_n(key, a2, b2, c2, -norms[i][j], -norms[i][j + 1], -norms[i + 1][j + 1])
	if thick <= 0.0:
		return
	# rims: bottom row, and the side columns when open
	var ea := k.color.a
	k.color.a = edge_alpha
	var last: Array = grid[nr - 1]
	for j in segs:
		k.quad(key, last[j][0], last[j][1], last[j + 1][1], last[j + 1][0], -1.0, false)
	if not closed:
		for i in nr - 1:
			k.quad(key, grid[i][0][0], grid[i + 1][0][0], grid[i + 1][0][1], grid[i][0][1], -1.0, false)
			k.quad(key, grid[i][segs][0], grid[i][segs][1], grid[i + 1][segs][1], grid[i + 1][segs][0], -1.0, false)
	k.color.a = ea


## Dome + side rows helper: heights from the crown down to y1.
static func crown_rows(y1: float, n := 16) -> Array:
	var out := []
	for k in range(9, 0, -1):
		out.append(Y_DOME + (Y_TOP - Y_DOME) * sin(deg_to_rad(float(k) * 9.8)))
	for i in n + 1:
		out.append(lerpf(Y_DOME, y1, float(i) / n))
	return out
