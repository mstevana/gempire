// AGE remade ground (AGE art pass, 2026-10-03; games/age/scripts/art/age_env_art.gd): shaders/ground.gdshader (GE's
// planet ground: soil, ripples, cracks, grime at object bases, stains, scorch, skid marks, parallax, the relief
// patch through ground_height.gdshaderinc and GroundDetail) plus AGE's roads. The road field is GroundDetail's
// lane mask (gd_lane: games/age/data/worlds/ground_roads_<LEVEL>.json, 0.5 on the edge of the .3DW ground
// polygons, 1 inside): worn asphalt (patches, tar-sealed and open cracks, potholes holding water, polished tyre
// tracks, faded edge paint), concrete slabs or metal deck plates (road_tile > 0: seams, chipped corners, per-slab
// tint, rivets), dirt tracks; dirt spilled along the edges. Keep the GE part in step with ground.gdshader.
// Acid (2026-10-05): the tag-3 ground polygons are acid channels / pools (acid_field: the signed distance to their
// edge, games/age/data/worlds/ground_acid_<LEVEL>.json): a sunken concrete channel (interior-mapped walls, no
// geometry) holding a glowing, flowing, bubbling corrosive liquid with scum and foam, a chipped concrete coping,
// worn yellow / black warning stripes and corrosion stains on the banks.
// Quicksand (2026-10-08): the tag-6 polygon (M2_00, zone 118; sand_field, ground_quicksand_<LEVEL>.json, same
// format): wet, darkened sand with a water film in the hollows mirroring the sky, slow swells, slurry welling up
// in rings, a dried, cracked crust breaking up along the edge, a damp halo and a pale silt line on the banks, and
// vehicle tracks running in from the banks that fill with water and sink out of sight a few metres in.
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

// AGE roads (on gd_lane)
uniform float road_amount = 0.0;
uniform vec3 road_color : source_color = vec3(0.2, 0.2, 0.21);   // asphalt / concrete / deck
uniform vec3 road_color2 : source_color = vec3(0.13, 0.13, 0.14); // repair patches, tar
uniform vec3 road_paint : source_color = vec3(0.62, 0.55, 0.32);  // faded edge paint
uniform float road_paint_amount = 0.6;
uniform float road_tile = 0.0;          // slab / plate size (m); 0 = continuous asphalt / dirt
uniform float road_metal = 0.0;         // deck plates: rivets, scuffed bright metal, rust
uniform float road_crack = 0.8;
uniform float road_pothole = 0.5;
uniform vec3 road_spill : source_color = vec3(0.4, 0.36, 0.3);    // dirt washed onto the edges
uniform float road_dirt = 0.0;          // 1 = a dirt track (no paving)
// rust-glow city (AgeCityArt, M1_00 / M3_00, Display.rust_glow_city; 0 = off): a wet film on the roads that
// mirrors the city's light (a fake reflection: no SSR / probes), stronger at night (the neon) and dusk
uniform float city_wet = 0.0;
uniform vec3 city_reflect : source_color = vec3(1.0, 0.45, 0.2);
uniform vec3 city_reflect_b : source_color = vec3(0.9, 0.7, 0.4);
uniform vec3 city_neon : source_color = vec3(1.0, 0.3, 0.1);
// AGE street lamps (AgeStreetLamps, the segment repeaters as lamp posts): their light pools baked into a field
// (r = 0..1 summed falloff under the lantern heads, 1.5 m texels); lamp_light = sodium colour x energy x on (0 by day)
uniform sampler2D lamp_field : hint_default_black, filter_linear, repeat_disable;
uniform vec4 lamp_rect = vec4(0.0, 0.0, 0.001, 0.001);   // xy: world xz of the field's corner, zw: 1 / size (m)
uniform vec3 lamp_light = vec3(0.0);
// night road readability (AgeEnvArt.update, every remake look): the paved roads keep a little of the city's / sky's
// glow at night (0 by day), so their edges and markings read against the verges
uniform float road_night_lift = 0.0;

// AGE acid channels (acid_field: v = 0.5 + 0.5 * d / acid_range, d metres to the edge, > 0 inside)
uniform sampler2D acid_field : hint_default_black, filter_linear, repeat_disable;
uniform vec4 acid_rect = vec4(0.0, 0.0, 0.001, 0.001);   // xy: world xz of the field's corner, zw: 1 / size (m)
uniform float acid_range = 4.0;
uniform float acid_amount = 0.0;        // 0 = no acid in this level
uniform float acid_depth = 0.7;         // the liquid lies this far under the coping (m)
uniform vec3 acid_color : source_color = vec3(0.2, 0.42, 0.04);    // the liquid
uniform vec3 acid_deep : source_color = vec3(0.025, 0.07, 0.012);      // deep / shadowed liquid
uniform vec3 acid_glow : source_color = vec3(0.45, 1.0, 0.1);       // emission
uniform float acid_glow_energy = 0.45;
uniform float acid_night = 0.0;         // 0 day .. 1 night (AgeEnvArt.update): the glow shows in the dark
uniform vec3 acid_reflect : source_color = vec3(0.45, 0.5, 0.55);  // the sky's horizon colour mirrored by the liquid
uniform vec3 acid_scum : source_color = vec3(0.2, 0.17, 0.07);     // floating crust
uniform vec3 acid_wall : source_color = vec3(0.34, 0.33, 0.3);      // channel concrete
uniform vec3 acid_stain : source_color = vec3(0.38, 0.4, 0.12);     // corrosion on the banks
uniform vec3 acid_stripe : source_color = vec3(0.78, 0.6, 0.08);    // warning paint
uniform float acid_wall_tilt = 0.0;     // channel walls battered (sloped): their normal tilted up by this (lit by the sky)
uniform float acid_wall_fill = 0.0;     // daylight bounced into the channel from the banks (emission, off at night)

// AGE quicksand (sand_field: as acid_field)
uniform sampler2D sand_field : hint_default_black, filter_linear, repeat_disable;
uniform vec4 sand_rect = vec4(0.0, 0.0, 0.001, 0.001);
uniform float sand_range = 4.0;
uniform float sand_amount = 0.0;        // 0 = no quicksand in this level
uniform vec3 sand_tint : source_color = vec3(1.0, 0.86, 0.68);   // wet sand = the soil darkened, warmed by this
uniform vec3 sand_crust : source_color = vec3(0.7, 0.6, 0.47);   // dried crust / silt line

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

float acid_sd(vec2 p) {
	float v = textureLod(acid_field, (p - acid_rect.xy) * acid_rect.zw, 0.0).r;
	return (v - 0.5) * 2.0 * acid_range;
}

float sand_sd(vec2 p) {
	float v = textureLod(sand_field, (p - sand_rect.xy) * sand_rect.zw, 0.0).r;
	return (v - 0.5) * 2.0 * sand_range;
}

// Bubbles on the liquid at q (cells of 1 / 2.2 m): x = a rising dome (0..1), y = the ring when it pops.
vec2 acid_bubbles(vec2 q, float t) {
	vec2 c = floor(q);
	vec2 f = fract(q);
	vec2 r = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 h = gd_hash2(c + g);
			vec2 o = g + h * 0.7 + 0.15 - f;
			float ph = fract(t * (0.25 + h.x * 0.35) + h.y * 7.0);
			float rad = 0.04 + h.y * 0.09;
			float d = length(o);
			if (h.x < 0.45) {
				continue;   // about half the cells hold a bubble
			}
			if (ph < 0.82) {
				float rr = rad * smoothstep(0.0, 0.82, ph);
				r.x = max(r.x, sqrt(max(0.0, 1.0 - (d * d) / max(rr * rr, 1e-4))) * step(d, rr));
			} else {
				float k = (ph - 0.82) / 0.18;
				float rr = rad * (1.0 + k * 1.6);
				r.y = max(r.y, (1.0 - smoothstep(0.0, 0.03 + k * 0.03, abs(d - rr))) * (1.0 - k));
			}
		}
	}
	return r;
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

	// quicksand: signed distance (m, > 0 inside); its inside is in the lane field but is no road
	float qs = sand_amount > 0.0 ? sand_sd(p) : -sand_range;
	// --- AGE roads (the lane field)
	float road = 0.0;
	float road_wet = 0.0;
	float road_spec = 0.0;
	vec2 road_dn = vec2(0.0);
	if (grit && road_amount > 0.0) {
		float ln = gd_mask_at(p).g;
		float jag = (fine.r - 0.5) * 0.22 + (mid.g - 0.5) * 0.25;
		road = smoothstep(0.42, 0.58, ln + jag) * road_amount * (1.0 - smoothstep(-0.4, 0.0, qs));
		// dirt / sand washed onto the road edge and the verge just outside it
		float spill = smoothstep(0.22, 0.45, ln + jag * 0.5) * (1.0 - smoothstep(0.5, 0.66, ln + jag * 0.5));
		spill *= 0.6 + 0.4 * smoothstep(0.3, 0.7, fine2.r);
		if (road > 0.001) {
			vec3 rc = road_color * (0.86 + macro.g * 0.2 + (fine.g - 0.5) * 0.16);
			// repair patches / tar seal (asphalt)
			float patchy = smoothstep(0.62, 0.66, texture(noise_tex, floor(p * 0.35) * 0.137 + 0.21).r * 0.6 + mid.r * 0.4);
			if (road_tile > 0.0) {
				// slabs / plates: per-slab tint, replaced slabs, seams, chipped corners
				vec2 tc = p / road_tile;
				vec2 cell = floor(tc);
				vec2 f = fract(tc);
				rc *= 0.84 + gd_hash2(cell).x * 0.3;
				rc = mix(rc, road_color2, step(0.86, gd_hash2(cell + 7.0).y) * 0.7);
				vec2 e = min(f, 1.0 - f) * road_tile;
				float seam = 1.0 - smoothstep(0.012, 0.035, min(e.x, e.y));
				float chip = (1.0 - smoothstep(0.04, 0.16, length(e))) * step(0.55, gd_hash2(cell + floor(f + 0.5) * 3.1).x);
				rc *= 1.0 - seam * 0.55 - chip * 0.3;
				vec2 sdir = e.x < e.y ? vec2(step(0.5, f.x) * 2.0 - 1.0, 0.0) : vec2(0.0, step(0.5, f.y) * 2.0 - 1.0);
				road_dn += sdir * seam * 0.6;
				if (road_metal > 0.0) {
					// rivets near the plate corners, bright scuffs, rust blooms along the seams
					vec2 rq = abs(f - 0.5) * road_tile - vec2(road_tile * 0.5 - 0.09);
					float rivet = 1.0 - smoothstep(0.012, 0.02, length(rq));
					rc = mix(rc, road_color * 1.5, rivet * road_metal * 0.7);
					float scuff = smoothstep(0.55, 0.85, texture(noise_tex, vec2(p.x * 0.6, p.y * 3.0) + 0.3).r) * road_metal;
					rc = mix(rc, road_color * 1.6 + 0.03, scuff * 0.3);
					float rust = smoothstep(0.5, 0.8, mid.b + seam * 0.4 + fine.r * 0.2) * road_metal;
					rc = mix(rc, iron_color * 0.8, rust * 0.45);
					road_spec += road_metal * (0.25 + scuff * 0.35) * (1.0 - rust);
				}
			} else if (road_dirt < 0.5) {
				rc = mix(rc, road_color2 * (0.9 + fine.r * 0.2), patchy * 0.8);
				// aggregate: lighter stones and binder grain in the worn surface, ravelled (stony, lighter) wear
				rc *= 1.0 + smoothstep(0.72, 0.9, fine2.r) * 0.3 * fine_w;
				rc *= 0.9 + fine2.g * 0.2 * fine_w + (texture(noise_tex, pf * 7.3).r - 0.5) * 0.18 * near_w;
				float ravel = smoothstep(0.55, 0.75, mid.b * 0.6 + fine.g * 0.4) * (1.0 - patchy);
				rc = mix(rc, rc * 1.25 + vec3(0.02), ravel * 0.35);
			}
			if (road_dirt > 0.5) {
				// a dirt track: packed earth, rutted wheel tracks along the lane contours
				rc = mix(color_b, road_color, 0.6) * (0.85 + fine.g * 0.3);
				float rut = abs(fract(ln * 4.0 + (fine.r - 0.5) * 0.06) - 0.5);
				float r2 = (1.0 - smoothstep(0.05, 0.16, rut)) * smoothstep(0.55, 0.65, ln);
				rc *= 1.0 - r2 * 0.22;
				road_dn += vec2(0.3, 0.5) * r2 * (fine.g - 0.5) * 2.0;
			} else {
				// cracks: an open network (dark), part of it tar-sealed (glossy black lines)
				vec3 v = gd_voronoi(pf * (road_tile > 0.0 ? 1.4 : 0.55) + (fine.rg - 0.5) * 0.35);
				float cw = 0.035 + mid.r * 0.02;
				float cr = (1.0 - smoothstep(cw * 0.4, cw, v.x)) * smoothstep(0.42, 0.62, mid.g + macro.b * 0.3) * road_crack * fine_w;
				float sealed = step(0.5, texture(noise_tex, p * 0.05 + 0.6).g);
				rc = mix(rc, mix(road_color2 * 0.35, vec3(0.03), sealed), cr * 0.85);
				road_dn += normalize(v.yz + 0.0001) * cr * -0.8;
				road_spec += cr * sealed * 0.3;
				// potholes holding dirty water
				float ph = smoothstep(0.78, 0.82, texture(noise_tex, p * 0.09 + 0.17).r * 0.7 + fine.b * 0.3) * road_pothole;
				rc = mix(rc, road_color2 * 0.45, ph * 0.8);
				road_wet = max(road_wet, ph * smoothstep(0.4, 0.6, mid.r));
			}
			// polished tyre / hover tracks along the road (lane contours) and the faded edge paint
			float trk = abs(fract(ln * 5.0 + 0.5 + (fine.r - 0.5) * 0.05) - 0.5);
			float polish = (1.0 - smoothstep(0.08, 0.22, trk)) * smoothstep(0.62, 0.8, ln) * (1.0 - road_dirt);
			rc *= 1.0 - polish * 0.12;
			road_spec += polish * 0.12 * (1.0 - road_dirt);
			float paint = (1.0 - smoothstep(0.012, 0.03, abs(ln - 0.6 - (fine.r - 0.5) * 0.01))) * road_paint_amount * (1.0 - road_dirt);
			paint *= smoothstep(0.35, 0.65, fine2.g * 0.6 + mid.b * 0.4);   // worn off in places
			rc = mix(rc, road_paint * (0.8 + fine.g * 0.3), paint * 0.75);
			col = mix(col, rc, road);
			pm *= 1.0 - road;
		}
		col = mix(col, road_spill * (0.8 + fine.r * 0.35), spill * 0.55 * road_amount);
		road_spec *= road;
	}

	// wind ripples (sand), direction warped by noise
	float warp = (mid.r - 0.5) * 3.0 + (fine.r - 0.5) * 0.6;
	float ph = (p.x * 0.8 + p.y * 0.6) * ripple_scale * 6.2831 + warp * 6.0;
	float rip = sin(ph);
	float rip_m = ripple_amount * (1.0 - pm) * fine_w * smoothstep(0.25, 0.6, macro.b + 0.2) * (1.0 - road);

	vec2 dn = vec2(0.0);
	float crack = 0.0;
	float rough_add = 0.0;
	float spec_add = 0.0;
	if (grit) {
		// footprint / lane data
		vec4 gm = gd_mask_at(p);
		float d_obj = gm.r * 4.0;
		float lane = gm.g;
		// AGE: the lane field is the road network (wide): the GE mover-lane soot / scuffs stay off it
		float lane_fx = road_amount > 0.0 ? 0.0 : lane;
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
		float scorch = lane_fx * soot_n * 0.35;
		float sr = distance(p, gd_start.xy) / max(gd_start.w * 1.4, 0.5);
		float ang = atan(p.y - gd_start.y, p.x - gd_start.x);
		float streaks = 0.65 + 0.35 * sin(ang * 23.0 + fine.r * 6.0) * sin(ang * 7.0 + 1.3);
		scorch = max(scorch, (1.0 - smoothstep(0.35, 1.05, sr)) * streaks);
		scorch *= scorch_amount;
		col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(0.42, 0.37, 0.33), scorch * 0.55);  // sooty, a little warm
		// scuffs: lighter rubbed dust next to the lanes and objects
		float scuff = smoothstep(0.55, 0.8, fine2.r) * (max(lane_fx, 1.0 - smoothstep(0.5, 3.0, d_obj)) * 0.8) * fine_w;
		col = mix(col, color_a * 1.12, scuff * 0.25 * (1.0 - road));  // AGE: no soil scuffs on the roads
		// oil / chemical stains: sparse, more near lanes and objects
		float on = texture(noise_tex, p * 0.061 + 0.43).r * 0.55 + texture(noise_tex, p * 0.29 + 0.9).b * 0.45;
		float busy = 0.25 + lane_fx * 0.6 + (1.0 - smoothstep(0.5, 4.0, d_obj)) * 0.5;
		float oil = smoothstep(0.8 - busy * 0.12, 0.84 - busy * 0.12, on) * oil_amount * (1.0 - road * 0.75);  // AGE: sparse on roads
		float chem = step(0.72, texture(noise_tex, p * 0.013 + 0.5).g) * (1.0 - road);  // AGE: plain dark oil on the roads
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
	float wet = max(smoothstep(0.55, 0.75, macro.b * 0.7 + mid.g * 0.3) * wet_amount * (1.0 - road), road_wet * road);
	col *= 1.0 - wet * 0.35;

	float rough = roughness_base - wet * 0.45 + (fine.g - 0.5) * 0.1 + rough_add;

	// normal: fine + coarse texture normals, ripples, cracks, on top of the relief's own normal
	vec4 n1 = texture(normal_tex, pf * 0.37);
	vec4 n2 = texture(normal_tex, pf * 1.9 + 0.5);
	dn += (n1.ba * 2.0 - 1.0) * (0.6 + pm) + (n2.rg * 2.0 - 1.0) * 0.6 * fine_w;
	dn += vec2(0.8, 0.6) * cos(ph) * 0.35 * rip_m;
	dn = dn * (1.0 - road * 0.6) + road_dn * road;   // roads: smoother than the soil, with their own cracks / seams
	dn *= normal_strength;
	vec3 base_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 wn = normalize(base_n + vec3(dn.x, 0.0, dn.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	float spec = specular_level + wet * 0.3 + spec_add + road_spec;
	vec3 emit = vec3(0.0);

	// --- rust-glow city: a damp, rain-slick road film (slicker in the puddles) mirroring the city's lights: a faint
	// sheen of the lit fog / sky everywhere, sparse long streaks of window light and red / orange neon toward the
	// viewer, broken along their length (dark glossy asphalt, not painted glow); Fresnel-weighted
	float lamp_film = 0.0;
	if (city_wet > 0.0 && road > 0.01) {
		float pud = smoothstep(0.42, 0.72, texture(noise_tex, p * 0.031 + 0.13).g * 0.65 + mid.r * 0.35);
		pud = max(pud, road_wet);
		float film = mix(0.3, 1.0, pud) * road * city_wet;
		vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float fres = pow(1.0 - clamp(vw.y, 0.0, 1.0), 5.0);
		vec2 sd = normalize(vw.xz + vec2(1e-4));
		vec2 q = vec2(dot(p, vec2(sd.y, -sd.x)), dot(p, sd));
		float st = texture(noise_tex, vec2(q.x * 0.013, q.y * 0.0016) + 0.71).r;
		float st2 = texture(noise_tex, vec2(q.x * 0.031, q.y * 0.003) + 0.19).b;
		float brk = texture(noise_tex, vec2(q.x * 0.011, q.y * 0.02) + 0.37).g;
		float lights = (smoothstep(0.58, 0.82, st) + smoothstep(0.66, 0.9, st2) * 0.5) * smoothstep(0.2, 0.75, brk);
		float hue = texture(noise_tex, vec2(q.x * 0.006, 0.53)).b;
		vec3 lc = mix(city_reflect_b, city_neon, smoothstep(0.42, 0.6, hue));
		vec3 refl = city_reflect + lc * lights * mix(0.5, 1.0, pud);
		col *= 1.0 - film * 0.4;
		rough = mix(rough, 0.07, film);
		spec += film * 0.25;
		emit += refl * film * (0.08 + fres * 0.92);
		lamp_film = film;
	}

	// --- AGE acid channels: the banks (stains, stripes, coping), then the sunken channel (walls, liquid)
	if (acid_amount > 0.0) {
		float s = acid_sd(p);
		if (s > -3.2) {
			float wear = texture(noise_tex, p * 0.21 + 0.37).r * 0.6 + fine.g * 0.4;
			if (s <= 0.0) {
				// corrosion stains: a yellow-green crust and a dark wet seep, patchy, fading out from the edge
				float st = (1.0 - smoothstep(0.0, 3.0 + mid.r * 1.2, -s)) * smoothstep(0.25, 0.7, mid.g * 0.6 + fine.r * 0.5);
				col = mix(col, acid_stain * (0.7 + fine2.r * 0.5), st * 0.75 * acid_amount);
				float seep = (1.0 - smoothstep(0.0, 1.6, -s)) * smoothstep(0.45, 0.7, macro.b * 0.5 + fine.b * 0.5);
				col *= 1.0 - seep * 0.45;
				rough -= seep * 0.35;
				// warning stripes (diagonal, worn) between 0.35 and 0.95 m from the edge
				float band = smoothstep(-0.8, -0.76, s) * (1.0 - smoothstep(-0.42, -0.38, s));
				float u = (p.x + p.y) * 2.2;
				float aa = fwidth(u) * 1.2;
				float stripe = smoothstep(0.5 - aa, 0.5 + aa, fract(u)) * (1.0 - smoothstep(1.0 - aa, 1.0, fract(u)));
				float worn = smoothstep(0.38, 0.62, wear) * (0.6 + 0.4 * fine2.g);
				vec3 paint = mix(vec3(0.05, 0.05, 0.045), acid_stripe * (0.7 + fine.g * 0.3) * mix(1.0, 0.75, st), stripe);
				col = mix(col, paint, band * worn * 0.8 * acid_amount);
				// the concrete coping, its lip chipped and acid-pitted
				float cop = smoothstep(-0.36, -0.3, s);
				float pit = smoothstep(0.68, 0.8, fine2.b + (1.0 - smoothstep(0.0, 0.2, -s)) * 0.25);
				vec3 cc = acid_wall * (1.05 + fine.g * 0.3) * (1.0 - pit * 0.45);
				col = mix(col, mix(cc, acid_stain * 0.7, pit * 0.5), cop * acid_amount);
				dn = mix(dn, dn * 0.4 + vec2(fine.r - 0.5, fine.b - 0.5) * pit * 1.6, cop);
				vec3 wn3 = normalize(base_n + vec3(dn.x, 0.0, dn.y) * normal_strength);
				NORMAL = normalize((VIEW_MATRIX * vec4(wn3, 0.0)).xyz);
				// the glow spills over the edge (emission: it shows most at night)
				emit += acid_glow * acid_glow_energy * 0.06 * (1.0 - smoothstep(0.0, 1.2, -s)) * acid_amount;
			} else {
				// inside: march the view ray down the channel (interior mapping); it hits a wall or the liquid
				vec3 vd = to_cam / max(dist, 0.001);
				vec2 off = -vd.xz / max(vd.y, 0.04);
				float d = acid_depth;
				float tw = -1.0;
				float sp = s;
				float tp = 0.0;
				for (int i = 1; i <= 8; i++) {
					float t = d * float(i) / 8.0;
					float si = acid_sd(p + off * t);
					if (si <= 0.0) {
						tw = mix(tp, t, sp / max(sp - si, 1e-4));
						break;
					}
					sp = si;
					tp = t;
				}
				vec3 wn_a;
				if (tw >= 0.0) {
					// the channel wall: board-marked concrete, darker down, wet streaks, a corroded tide band at
					// the liquid line, lit from below by the liquid
					vec2 q = p + off * tw;
					float e = 0.06;
					vec2 gr = vec2(acid_sd(q + vec2(e, 0.0)) - acid_sd(q - vec2(e, 0.0)),
						acid_sd(q + vec2(0.0, e)) - acid_sd(q - vec2(0.0, e)));
					vec3 n = normalize(vec3(gr.x, 0.0, gr.y) + vec3(1e-4, 0.0, 0.0));
					float along = dot(q, vec2(n.z, -n.x));
					float hn = tw / d;
					float board = abs(fract(tw * 5.0) - 0.5);
					vec3 wc = acid_wall * (0.75 + texture(noise_tex, vec2(along * 0.4, tw * 1.5)).r * 0.4);
					wc *= 1.0 - (1.0 - smoothstep(0.02, 0.06, board)) * 0.15;
					wc *= mix(1.15, 0.6, hn);
					float streak = smoothstep(0.55, 0.85, texture(noise_tex, vec2(along * 1.7, tw * 0.15)).g) * hn;
					wc = mix(wc, acid_stain * 0.35, streak * 0.6);
					float tide = smoothstep(0.62, 0.85, hn + (texture(noise_tex, vec2(along * 0.9, 0.3)).r - 0.5) * 0.12);
					wc = mix(wc, mix(acid_scum * 0.6, acid_deep * 1.6, fine.r), tide * 0.85);
					col = wc;
					wn_a = normalize(n + vec3(0.0, acid_wall_tilt, 0.0));
					emit += wc * acid_wall_fill * (1.0 - acid_night) * mix(1.0, 0.55, hn);
					rough = mix(0.85, 0.35, tide);
					spec = 0.3;
					emit += acid_glow * acid_glow_energy * pow(hn, 3.0) * 0.18;
				} else {
					// the liquid: two flowing noise layers, scum, foam along the walls, bubbles rising and popping,
					// a pulsing glow from within; murkier in the channel's shadow by the walls
					vec2 q = p + off * d;
					float t = TIME;
					float sq = acid_sd(q);
					vec4 f1 = texture(noise_tex, q * 0.11 + vec2(t * 0.012, t * 0.007));
					vec4 f2 = texture(noise_tex, q * 0.47 - vec2(t * 0.021, -t * 0.016));
					vec4 f3 = texture(noise_tex, q * 1.7 + vec2(t * 0.05, t * 0.03));
					float churn = f1.r * 0.55 + f2.g * 0.35 + f3.b * 0.1;
					vec3 lc = mix(acid_deep, acid_color, smoothstep(0.25, 0.75, churn));
					lc = mix(lc, acid_color * 1.5 + vec3(0.04, 0.05, 0.0), smoothstep(0.72, 0.92, f2.r) * 0.45);
					// dark oily streaks drawn out along the flow
					float oil = smoothstep(0.6, 0.8, texture(noise_tex, vec2(q.x * 0.06, q.y * 0.6) + vec2(t * 0.01, 0.0)).g);
					lc = mix(lc, acid_deep * 0.6, oil * 0.5);
					float scum = smoothstep(0.62, 0.72, f1.g * 0.6 + f2.b * 0.4);
					lc = mix(lc, acid_scum * (0.7 + f3.r * 0.5), scum * 0.75);
					float foam = (1.0 - smoothstep(0.05, 0.45 + f2.r * 0.3, sq)) * smoothstep(0.35, 0.65, f3.g);
					lc = mix(lc, vec3(0.55, 0.6, 0.32), foam * 0.5);
					float near = 1.0 - smoothstep(9.0, 22.0, dist);
					vec2 bb = near > 0.0 ? acid_bubbles(q * 2.2, t) : vec2(0.0);
					lc = mix(lc, acid_color * 1.4 + 0.03, bb.x * 0.3 * near);
					lc = mix(lc, vec3(0.45, 0.55, 0.25), bb.y * 0.25 * near);
					float shade = smoothstep(0.0, 0.8, sq);
					lc *= mix(0.45, 1.0, shade);
					// a dull mirror of the sky at grazing angles (the scene has no reflection probes)
					float fres = pow(1.0 - clamp(vd.y, 0.0, 1.0), 4.0) * (1.0 - scum);
					lc = mix(lc, acid_reflect * 0.55, fres * 0.55);
					col = lc;
					vec2 nn = (f2.rg - 0.5) * 0.35 + (f3.rg - 0.5) * 0.25;
					wn_a = normalize(vec3(nn.x, 1.0, nn.y));
					rough = mix(0.07, 0.6, scum);
					spec = mix(0.7, 0.3, scum);
					float pulse = 0.85 + 0.15 * sin(t * 1.3 + f1.b * 6.0);
					float hot = smoothstep(0.5, 0.85, churn) * 0.8 + smoothstep(0.72, 0.92, f2.r) * 0.6;
					emit += acid_glow * acid_glow_energy * mix(0.2, 1.0, acid_night) * (0.12 + hot + bb.y * 0.6 + bb.x * 0.25)
						* (1.0 - scum * 0.8) * (1.0 - oil * 0.6) * mix(0.35, 1.0, shade) * pulse;
				}
				NORMAL = normalize((VIEW_MATRIX * vec4(wn_a, 0.0)).xyz);
			}
		}
	}

	// --- AGE quicksand: the banks (damp halo, silt line, tracks running in), then the wet sand itself
	if (sand_amount > 0.0 && qs > -3.0) {
		float t = TIME;
		vec3 vd = to_cam / max(dist, 0.001);
		// across-the-edge frame: g points inward, tg runs along the edge
		float ge = 0.25;
		vec2 g = vec2(sand_sd(p + vec2(ge, 0.0)) - sand_sd(p - vec2(ge, 0.0)),
			sand_sd(p + vec2(0.0, ge)) - sand_sd(p - vec2(0.0, ge)));
		g = normalize(g + vec2(1e-5, 0.0));
		vec2 tg = vec2(-g.y, g.x);
		// vehicle tracks: a pair of ruts in some 7 m bands along the edge, running in, filling, sinking
		float u = dot(p, tg) + sin(dot(p, g) * 0.35) * 0.4 + (macro.r - 0.5) * 1.5;
		vec2 bh = gd_hash2(vec2(floor(u / 9.0), 3.7));
		float tc = (fract(u / 9.0) - 0.5) * 9.0 - (bh.y - 0.5) * 4.0;
		float rd = abs(abs(tc) - 0.8);
		float rut = (1.0 - smoothstep(0.16, 0.36, rd)) * step(0.3, bh.x);
		float reach = 1.6 + bh.y * 1.9;                    // how far in they show before the sand takes them (< the field's range)
		float trk = rut * (1.0 - smoothstep(reach * 0.4, reach, qs)) * (1.0 - smoothstep(1.5, 3.0, -qs)) * fine_w;
		float sink = smoothstep(0.0, reach, qs);          // 0 on the bank .. 1 where they vanish
		vec2 rut_dn = -tg * sign(abs(tc) - 0.8) * sign(tc) * (1.0 - smoothstep(0.0, 0.3, rd)) * trk * 0.9;
		if (qs <= 0.0) {
			// banks: the sand darkens and dampens toward the edge, a pale wavy silt line, the tracks as dry ruts
			float damp = 1.0 - smoothstep(0.0, 1.2 + mid.r * 0.8, -qs);
			col = mix(col, col * vec3(0.8, 0.76, 0.72), damp * 0.8 * sand_amount);
			rough -= damp * 0.12;
			float silt = 1.0 - smoothstep(0.03, 0.1, abs(-qs - 0.9 - (fine.r - 0.5) * 0.5 - (mid.b - 0.5) * 0.6));
			col = mix(col, sand_crust * (0.85 + fine2.g * 0.25), silt * 0.2 * smoothstep(0.3, 0.6, fine.g + 0.25) * sand_amount);
			col *= 1.0 - trk * 0.3;
			vec2 bdn = dn + rut_dn;
			vec3 wb = normalize(base_n + vec3(bdn.x, 0.0, bdn.y) * normal_strength);
			NORMAL = normalize((VIEW_MATRIX * vec4(wb, 0.0)).xyz);
		} else {
			float in_w = smoothstep(0.0, 0.25, qs) * sand_amount;
			// wet sand: the soil darkened and warmed, wetter (darker, glossier) further in
			vec3 soil = mix(color_b, color_a, smoothstep(0.3, 0.7, m)) * sand_tint;
			float deep = smoothstep(0.5, 6.0, qs);
			vec3 sc = soil * mix(0.62, 0.46, deep) * (0.9 + macro.g * 0.15 + (fine.g - 0.5) * 0.12);
			// slow swells (the surface heaves) and slurry welling up in rings from a few vents
			vec4 sw1 = texture(noise_tex, p * 0.07 + vec2(t * 0.004, -t * 0.003));
			vec4 sw2 = texture(noise_tex, p * 0.29 - vec2(t * 0.006, t * 0.005));
			vec2 sdn = (sw1.rg - 0.5) * 0.5 + (sw2.gb - 0.5) * 0.3;
			vec2 vc = floor(p / 3.5);
			float ring = 0.0;
			float vent = 0.0;
			for (int j = -1; j <= 1; j++) {
				for (int i = -1; i <= 1; i++) {
					vec2 c = vc + vec2(float(i), float(j));
					vec2 hh = gd_hash2(c + 11.3);
					if (hh.x < 0.6) {
						continue;
					}
					vec2 dv = p - (c + 0.2 + hh * 0.6) * 3.5;
					float d = length(dv);
					float k = fract(t * (0.05 + hh.y * 0.04) + hh.x * 5.0);
					float rr = k * 1.7;
					float wv = (1.0 - smoothstep(0.0, 0.14, abs(d - rr))) * (1.0 - k) * smoothstep(0.0, 0.1, k);
					ring = max(ring, wv);
					sdn += dv / max(d, 1e-3) * cos((d - rr) * 22.0) * wv * 0.35;
					vent = max(vent, 1.0 - smoothstep(0.08, 0.45, d));
				}
			}
			sc *= 1.0 - vent * 0.25 - ring * 0.08;
			// gas blisters rising and popping (near)
			float near = 1.0 - smoothstep(8.0, 18.0, dist);
			vec2 bb = near > 0.0 ? acid_bubbles(p * 1.6, t * 0.35) : vec2(0.0);
			sc *= (1.0 - bb.y * 0.25 * near) * (1.0 + bb.x * 0.12 * near);
			sdn += vec2(fine.r - 0.5, fine.b - 0.5) * bb.x * near * 0.8;
			// a water film in the hollows (more of it further in), slowly shifting
			float film = 0.8 * smoothstep(0.45, 0.85, sw1.b * 0.6 + mid.r * 0.25 + deep * 0.3 + vent * 0.3 - (1.0 - in_w) * 0.5);
			// the dried crust breaking up along the edge: pale plates, dark wet cracks, gone a metre or two in
			float crust_w = 1.0 - smoothstep(0.1, 0.5 + mid.b * 1.2 + (fine.r - 0.5) * 0.6, qs);
			vec3 cv = gd_voronoi(pf * 2.3 + (fine.rg - 0.5) * 0.25);
			float plate = smoothstep(0.05 + (1.0 - crust_w) * 0.35, 0.12 + (1.0 - crust_w) * 0.35, cv.x) * crust_w * smoothstep(0.3, 0.5, fine.b * 0.5 + mid.g * 0.5 + crust_w * 0.25);
			sc = mix(sc, mix(soil * 0.88, sand_crust, 0.3) * (0.85 + fine2.r * 0.25), plate * 0.85);
			film *= 1.0 - plate;
			// the tracks: deeper ruts filling with slurry and water, blurred as they sink
			float rut_in = trk * (1.0 - plate * 0.5);
			sc *= 1.0 - rut_in * mix(0.4, 0.55, sink);
			film = max(film, rut_in * smoothstep(0.15, 0.6, sink) * 0.9);
			sdn += rut_dn * (1.0 - sink * 0.6);
			// the water film mirrors the sky at grazing angles
			float fres = pow(1.0 - clamp(vd.y, 0.0, 1.0), 4.0);
			sc = mix(sc, mix(sc * 0.85, acid_reflect * 0.6, fres * 0.7), film);
			sc = mix(vec3(dot(sc, vec3(0.3, 0.55, 0.15))), sc, saturation);
			col = mix(col, sc, in_w);
			vec2 qdn = mix(dn, sdn * (1.0 - film * 0.7) + vec2(fine.r - 0.5, fine.g - 0.5) * 0.25 * plate, in_w);
			vec3 wq = normalize(base_n + vec3(qdn.x, 0.0, qdn.y) * normal_strength);
			NORMAL = normalize((VIEW_MATRIX * vec4(wq, 0.0)).xyz);
			rough = mix(rough, mix(mix(0.5, 0.82, plate), 0.08, film), in_w);
			spec = mix(spec, mix(0.35, 0.65, film), in_w);
		}
	}

	// --- street lamps: the pools under the lanterns (light from above: albedo x light, a little sheen on the film)
	if (lamp_light.r > 0.0) {
		vec2 lu = (p - lamp_rect.xy) * lamp_rect.zw;
		if (lu.x > 0.0 && lu.y > 0.0 && lu.x < 1.0 && lu.y < 1.0) {
			vec3 ll = lamp_light * texture(lamp_field, lu).r;
			emit += clamp(col, 0.0, 1.0) * ll * (1.0 - lamp_film * 0.25) + ll * lamp_film * 0.05;
		}
	}
	if (road_night_lift > 0.0) {
		emit += clamp(col, 0.0, 1.0) * road * road_night_lift * vec3(1.0, 0.86, 0.72);
	}

	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	SPECULAR = spec;
	EMISSION = emit;
}
