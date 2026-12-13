// Planet ground: world-space multi-scale procedural soil. Sand/dust with wind ripples, gravel, rock
// outcrop patches, dried-mud crack plates (voronoi), moss, and the grit of a used place: grime gathering at the
// base of every object, oil / chemical stains, hover-scorch, skid and scuff marks along the scripted movers'
// lanes and around the player start, muted colours and a low specular. Every parameter is set per planet by
// scripts/art/environment_art.gd; the lane / footprint data and the relief come from GroundDetail
// (scripts/art/ground_detail.gd, shaders/ground_height.gdshaderinc).
// Two materials use it: the big flat ground plane (displace = false) and the finely tessellated patch that
// follows the player (displace = true: the visual relief, 0..~0.2 m, collision stays the flat y = 0 plane).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/ground_height.gdshaderinc"

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec3 color_a : source_color = vec3(0.62, 0.52, 0.41);   // main soil
uniform vec3 color_b : source_color = vec3(0.46, 0.37, 0.29);   // darker soil
uniform vec3 patch_color : source_color = vec3(0.38, 0.34, 0.31); // rock / gravel / moss patches
uniform vec3 speck_color : source_color = vec3(0.25, 0.22, 0.2);  // pebbles
uniform float patch_amount = 0.35;
uniform float ripple_amount = 0.5;
uniform float ripple_scale = 2.2;       // ripples per metre
uniform float crack_amount = 0.0;
uniform float speck_amount = 0.5;
uniform float wet_amount = 0.0;         // darker, glossier low spots (planet 4)
uniform float roughness_base = 0.92;
uniform float normal_strength = 0.6;
uniform float fade_distance = 60.0;     // fine detail fades to macro colour beyond this

// grit (GroundDetail / EnvironmentArt PRESETS)
uniform bool displace = false;          // the near-player patch: relief from ground_height.gdshaderinc
uniform bool grit = false;              // GroundDetail turns it on (needs its gd_mask); off = the plain soil
uniform float crack_scale = 1.6;        // dried-mud plates per metre
uniform float crack_width = 0.07;
uniform vec3 mud_color : source_color = vec3(0.55, 0.45, 0.35); // dried-mud plates (lighter, dusty)
uniform vec3 grime_color : source_color = vec3(0.2, 0.18, 0.16);
uniform float grime_amount = 0.6;       // dark grime gathering at the base of objects
uniform vec3 oil_color : source_color = vec3(0.06, 0.055, 0.05);
uniform float oil_amount = 0.5;         // oil / chemical stains
uniform vec3 chem_color : source_color = vec3(0.32, 0.36, 0.22); // the odd chemical (yellow-green) stain
uniform float scorch_amount = 0.7;      // hover scorch along the lanes and at the player start
uniform float skid_amount = 0.6;        // skid / track marks along the lanes
uniform vec3 iron_color : source_color = vec3(0.4, 0.2, 0.12);  // rust-red soil patches (planet 4: the original's red ground)
uniform float iron_amount = 0.0;
uniform float saturation = 0.85;
uniform float specular_level = 0.25;
uniform float parallax_depth = 0.025;   // fine layer parallax (m)

vec2 gd_hash2(vec2 c) {
	c = vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)));
	return fract(sin(c) * 43758.5453);
}

// Voronoi edge distance (cell units) and the direction to the own cell's centre.
vec3 gd_voronoi(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	vec2 mg = vec2(0.0);
	vec2 mr = vec2(0.0);
	float md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = gd_hash2(n + g) * 0.8 + 0.1;
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mg = g;
			}
		}
	}
	md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 o = gd_hash2(n + g) * 0.8 + 0.1;
			vec2 r = g + o - f;
			if (dot(mr - r, mr - r) > 0.00001) {
				md = min(md, dot(0.5 * (mr + r), normalize(r - mr)));
			}
		}
	}
	return vec3(md, mr);
}

void vertex() {
	if (displace) {
		// the patch node sits at gd_patch (only translated): world xz without MODEL_MATRIX
		vec2 p = VERTEX.xz + gd_patch.xz;
		float h = gd_height(p);
		VERTEX.y += h;
		if (h > 0.0001) {
			float e = 0.12;
			float hx = gd_height(p + vec2(e, 0.0));
			float hz = gd_height(p + vec2(0.0, e));
			NORMAL = normalize(vec3(h - hx, e, h - hz));
		}
	}
}

// No other vertex() work: the world position is derived in fragment(). A vertex() varying computed from
// MODEL_MATRIX makes the depth prepass (where it is dead code) and the colour pass compile the position
// differently, and the surface z-fights itself (art/README.md, "leopard blotches").
void fragment() {
	vec3 w_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = w_pos.xz;
	vec3 to_cam = CAMERA_POSITION_WORLD - w_pos;
	float dist = length(to_cam);
	float fine_w = 1.0 - smoothstep(fade_distance * 0.5, fade_distance, dist);
	float near_w = 1.0 - smoothstep(10.0, 22.0, dist);

	vec4 macro = texture(noise_tex, p * 0.0071 + 0.31);
	vec4 mid = texture(noise_tex, p * 0.043);
	// fine layers with a one-step parallax offset (pebbles and grit look embedded, not painted)
	vec3 vw = to_cam / max(dist, 0.001);
	float ph0 = texture(noise_tex, p * 0.37).g;
	vec2 par = grit ? -vw.xz / max(vw.y, 0.3) * parallax_depth * (ph0 - 0.5) * near_w : vec2(0.0);
	vec2 pf = p + par;
	vec4 fine = texture(noise_tex, pf * 0.37);
	vec4 fine2 = texture(noise_tex, pf * 1.9 + 0.5);

	float m = macro.r * 0.6 + mid.r * 0.4;
	vec3 col = mix(color_b, color_a, smoothstep(0.3, 0.7, m));
	col *= 0.88 + macro.g * 0.24;

	// rust-red iron soil (planet 4)
	float iron = smoothstep(0.58, 0.72, texture(noise_tex, p * 0.019 + 0.77).r * 0.7 + mid.b * 0.3) * iron_amount;
	col = mix(col, iron_color * (0.8 + fine.g * 0.4), iron);

	// rock / gravel / moss patches
	float pm = smoothstep(1.0 - patch_amount, 1.0 - patch_amount + 0.12, mid.b * 0.5 + macro.r * 0.35 + fine.r * 0.25);
	pm *= step(0.001, patch_amount);
	col = mix(col, patch_color * (0.8 + fine.g * 0.4), pm);

	// wind ripples (sand), direction warped by noise
	float warp = (mid.r - 0.5) * 3.0 + (fine.r - 0.5) * 0.6;
	float ph = (p.x * 0.8 + p.y * 0.6) * ripple_scale * 6.2831 + warp * 6.0;
	float rip = sin(ph);
	float rip_m = ripple_amount * (1.0 - pm) * fine_w * smoothstep(0.25, 0.6, macro.b + 0.2);

	vec2 dn = vec2(0.0);
	float crack = 0.0;
	float rough_add = 0.0;
	float spec_add = 0.0;
	if (grit) {
		// footprint / lane data
		vec4 gm = gd_mask_at(p);
		float d_obj = gm.r * 4.0;
		float lane = gm.g;
		// dried-mud crack plates, in patches
		float plates = smoothstep(0.48, 0.66, mid.g * 0.5 + macro.b * 0.5) * crack_amount * fine_w;
		if (plates > 0.001) {
			vec3 v = gd_voronoi(pf * crack_scale + (fine.rg - 0.5) * 0.5);
			float edge = v.x;
			float c = 1.0 - smoothstep(crack_width * 0.4, crack_width, edge);
			float lip = (1.0 - smoothstep(crack_width, crack_width * 3.5, edge)) * (1.0 - c);
			col = mix(col, mud_color * (0.85 + fine.r * 0.3), plates * 0.35);
			col *= 1.0 + lip * 0.12 * plates;           // curled, dusty plate edges
			crack = c * plates;
			dn += normalize(v.yz + 0.0001) * (lip * 0.5 - c * 0.9) * plates;
		}
		// grime at the base of objects
		float grime = (1.0 - smoothstep(0.15, 1.9, d_obj)) * (0.55 + 0.45 * smoothstep(0.3, 0.7, mid.g + (fine.r - 0.5) * 0.6));
		grime *= grime_amount;
		col = mix(col, grime_color * (0.8 + fine2.g * 0.4), grime * 0.75);
		rough_add -= grime * 0.05;
		// skid / track marks along the lanes: contour lines of the lane field run parallel to it
		float s = abs(fract(lane * 3.0 + (fine.r - 0.5) * 0.08) - 0.5);
		float skid = (1.0 - smoothstep(0.035, 0.09, s)) * smoothstep(0.08, 0.2, lane) * (1.0 - smoothstep(0.9, 0.99, lane));
		skid *= smoothstep(0.3, 0.55, mid.b + fine.g * 0.3) * skid_amount * fine_w;
		col = mix(col, grime_color * 0.6, skid * 0.55);
		// hover scorch: soot blooms along the lanes and a burnt ring at the player start
		float soot_n = smoothstep(0.35, 0.75, texture(noise_tex, p * 0.11 + 0.21).b * 0.6 + fine.r * 0.4);
		float scorch = lane * soot_n * 0.35;
		float sr = distance(p, gd_start.xy) / max(gd_start.w * 1.4, 0.5);
		float ang = atan(p.y - gd_start.y, p.x - gd_start.x);
		float streaks = 0.65 + 0.35 * sin(ang * 23.0 + fine.r * 6.0) * sin(ang * 7.0 + 1.3);
		scorch = max(scorch, (1.0 - smoothstep(0.35, 1.05, sr)) * streaks);
		scorch *= scorch_amount;
		col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(0.42, 0.37, 0.33), scorch * 0.55);  // sooty, a little warm
		// scuffs: lighter rubbed dust next to the lanes and objects
		float scuff = smoothstep(0.55, 0.8, fine2.r) * (max(lane, 1.0 - smoothstep(0.5, 3.0, d_obj)) * 0.8) * fine_w;
		col = mix(col, color_a * 1.12, scuff * 0.25);
		// oil / chemical stains: sparse, more near lanes and objects
		float on = texture(noise_tex, p * 0.061 + 0.43).r * 0.55 + texture(noise_tex, p * 0.29 + 0.9).b * 0.45;
		float busy = 0.25 + lane * 0.6 + (1.0 - smoothstep(0.5, 4.0, d_obj)) * 0.5;
		float oil = smoothstep(0.8 - busy * 0.12, 0.84 - busy * 0.12, on) * oil_amount;
		float chem = step(0.72, texture(noise_tex, p * 0.013 + 0.5).g);
		vec3 stain = mix(oil_color, chem_color, chem);
		col = mix(col, stain * (0.8 + fine2.g * 0.4), oil * 0.8);
		rough_add -= oil * 0.4 * (1.0 - chem);
		spec_add += oil * 0.25 * (1.0 - chem);
		// muted, desaturated
		col = mix(vec3(dot(col, vec3(0.3, 0.55, 0.15))), col, saturation);
	}
	col *= 1.0 + rip * 0.05 * rip_m;

	// dried-mud cracks (the plain soil's speckle cracks when the grit is off)
	if (!grit) {
		crack = smoothstep(0.62, 0.72, fine.b) * crack_amount * (1.0 - pm) * fine_w;
	}
	col *= 1.0 - crack * 0.5;

	// pebbles / speckle
	float speck = smoothstep(0.1, 0.02, fine2.b) * speck_amount * fine_w;
	col = mix(col, speck_color * (0.7 + fine2.r * 0.6), speck);
	col *= 0.93 + fine2.g * 0.14 * fine_w;

	// wet / lush low spots
	float wet = smoothstep(0.55, 0.75, macro.b * 0.7 + mid.g * 0.3) * wet_amount;
	col *= 1.0 - wet * 0.35;

	float rough = roughness_base - wet * 0.45 + (fine.g - 0.5) * 0.1 + rough_add;

	// normal: fine + coarse texture normals, ripples, cracks, on top of the relief's own normal
	vec4 n1 = texture(normal_tex, pf * 0.37);
	vec4 n2 = texture(normal_tex, pf * 1.9 + 0.5);
	dn += (n1.ba * 2.0 - 1.0) * (0.6 + pm) + (n2.rg * 2.0 - 1.0) * 0.6 * fine_w;
	dn += vec2(0.8, 0.6) * cos(ph) * 0.35 * rip_m;
	dn *= normal_strength;
	vec3 base_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 wn = normalize(base_n + vec3(dn.x, 0.0, dn.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	SPECULAR = specular_level + wet * 0.3 + spec_add;
}
