// Electric hazard (scripts/art/hazard_fx.gd): lightning crackling on an electrified floor plate.
// Additive, unshaded, no depth write, no shadows. Mesh from HazardFX.electric_mesh:
//   COLOR.a = 1: the horizontal quad over the damage box, UV = metres (x, z) from the plate centre;
//                bolts jump between random points of the plate, a few stray arcs reach the box edge
//                (where the damage starts);
//   COLOR.a = 0: a vertical quad through the centre, UV = (metres along, height); arcs jump up from the plate.
//   COLOR.r = plate half size / 8, COLOR.g = damage box half size / 8, COLOR.b = seed.
// Each bolt re-strikes at its own rate (stepped time: a crackle, not a smooth motion) and is off part of the time.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

uniform vec3 bolt_color : source_color = vec3(0.5, 0.72, 1.0);
uniform float energy = 3.8;
uniform float rate = 11.0;      // strikes per second (per bolt, varied)
uniform float width = 0.022;    // core half width, metres
uniform float view_pull = 0.998;

float h1(float n) { return fract(sin(n * 127.1 + 11.7) * 43758.5453); }

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(h1(i), h1(i + 1.0), f) * 2.0 - 1.0;
}

// jagged: a few octaves of value noise
float jag(float x) {
	return noise1(x) * 0.55 + noise1(x * 2.7 + 3.1) * 0.3 + noise1(x * 7.3 + 9.4) * 0.15;
}

// Core + halo at `dist` from a bolt line drawn `w` wide. When w is widened past `width` (a grazing or far view,
// to stay about a pixel wide) the light is scaled down by the same factor, so a far plate doesn't turn into a
// glowing sheet.
float glint(float dist, float w) {
	float k = width / w;
	float core = 1.0 - smoothstep(w * 0.35, w, dist);
	float r = dist / max(width * 4.0, w * 1.5);
	float halo = exp(-r * r) * 0.35;  // gaussian: no long tail summing into a sheet
	return (core + halo) * k;
}

// Light of one bolt from a to b at point p: a hot core and a soft halo. `amp` = sideways jitter (metres).
float bolt(vec2 p, vec2 a, vec2 b, float seed, float amp, float w) {
	vec2 d = b - a;
	float len = max(length(d), 1e-3);
	vec2 dir = d / len;
	vec2 q = p - a;
	float s = dot(q, dir);
	float t = dot(q, vec2(-dir.y, dir.x));
	float u = clamp(s / len, 0.0, 1.0);
	float disp = jag(s * 2.6 + seed * 31.0) * amp * sin(3.14159 * u);
	float along = max(-s, s - len);
	float dist = length(vec2(t - disp, max(along, 0.0)));
	return glint(dist, w);
}

void vertex() {
	vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vp.xyz *= view_pull;  // a hair toward the camera: no z-fight with the plate
	POSITION = PROJECTION_MATRIX * vp;
}

void fragment() {
	float plate = COLOR.r * 8.0;
	float box = COLOR.g * 8.0;
	float seed = COLOR.b * 97.0;
	vec2 p = UV;
	float fw = length(fwidth(p));
	float w = max(width, fw * 1.2);   // never thinner than about a pixel (grazing views)
	float light = 0.0;
	if (COLOR.a > 0.5) {
		// on the plate
		for (int i = 0; i < 6; i++) {
			float fi = float(i);
			float r = rate * (0.55 + 0.9 * h1(fi + seed));
			float ep = floor(TIME * r + h1(fi * 3.1 + seed) * 7.0);
			float k = ep * 1.37 + fi * 19.3 + seed;
			if (h1(k) < 0.4) continue;   // off this step
			vec2 a = (vec2(h1(k + 1.0), h1(k + 2.0)) * 2.0 - 1.0) * plate * 0.92;
			vec2 b = (vec2(h1(k + 3.0), h1(k + 4.0)) * 2.0 - 1.0) * plate * 0.92;
			light += bolt(p, a, b, k, 0.18 + 0.12 * h1(k + 5.0), w) * (0.7 + 0.5 * h1(k + 6.0));
		}
		// stray arcs from the plate out to the edge of the damage box
		for (int i = 0; i < 3; i++) {
			float fi = float(i) + 10.0;
			float r = rate * (0.3 + 0.4 * h1(fi + seed));
			float ep = floor(TIME * r + h1(fi * 5.3 + seed) * 5.0);
			float k = ep * 2.11 + fi * 7.7 + seed;
			if (h1(k) < 0.55) continue;
			float ang = h1(k + 1.0) * 6.28318;
			vec2 dir = vec2(cos(ang), sin(ang));
			vec2 a = dir * plate * 0.8;
			vec2 b = dir / max(abs(dir.x), abs(dir.y)) * box * 0.985;  // on the box edge
			light += bolt(p, a, b, k, 0.35, w * 1.1) * 0.75;
		}
		// the box edge itself flickers faintly where an arc lands
		light *= step(max(abs(p.x), abs(p.y)), box);
	} else {
		// arcs jumping up from the plate
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float r = rate * (0.5 + 0.8 * h1(fi + seed));
			float ep = floor(TIME * r + h1(fi * 2.3 + seed) * 9.0);
			float k = ep * 1.73 + fi * 13.1 + seed;
			if (h1(k) < 0.3) continue;
			float x0 = (h1(k + 1.0) * 2.0 - 1.0) * plate * 0.9;
			float x1 = (h1(k + 2.0) * 2.0 - 1.0) * plate * 0.9;
			float lo = min(x0, x1);
			float span = max(abs(x1 - x0), 0.3);
			float u = (p.x - lo) / span;
			if (u < 0.0 || u > 1.0) continue;
			float hgt = min(span * (0.2 + 0.25 * h1(k + 3.0)), plate * 0.36);  // stays inside the quad
			float y = hgt * sin(3.14159 * u) + jag(p.x * 3.0 + k * 11.0) * 0.12 * sin(3.14159 * u);
			float slope = hgt * 3.14159 / span * cos(3.14159 * u);
			float dist = abs(p.y - y) / sqrt(1.0 + slope * slope);  // across the arc, not straight down
			float wv = max(width, fwidth(p.y) * 1.2);
			light += glint(dist, wv);
		}
	}
	float flick = 0.8 + 0.2 * h1(floor(TIME * 30.0) + seed);
	vec3 c = bolt_color * light + vec3(0.9, 0.95, 1.0) * clamp(light - 0.9, 0.0, 1.0);
	ALBEDO = c * energy * flick;
}
