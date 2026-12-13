// FORMEC01 hover-pod livery: a copy of surface.gdshader whose tint comes from per-instance colours
// (GeometryInstance3D.set_instance_shader_parameter), so every NPC shares one mesh + material yet wears its
// own paint. Vertex COLOR.rgb are channel weights: r -> livery_a (role paint), g -> livery_b (the NPC's
// original EGA colour: pinstripe, plate), b -> livery_c (the role's accent stripe). COLOR.a = edge mask as in
// surface.gdshader.
// Set up by scripts/art/formec_pod.gd.
// Galactic Empire remake: uber surface shader for hard-surface and organic materials.
// Object-space triplanar mapping (textures stick to moving objects), per-instance offset so repeated
// walls don't look identical. Vertex COLOR.rgb = linear tint (lets one material colour many parts),
// COLOR.a = edge mask (1 on bevels) that drives edge wear.
// Textures (baked by scripts/art/texture_baker.gd):
//   noise_tex RGBA: R = fbm blotches, G = fine grain, B = cellular spots, A = vertical streaks
//   normal_tex RGBA: RG = fine normal xy, BA = coarse normal xy
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/fx_tint.gdshaderinc"

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec3 base_tint : source_color = vec3(1.0);
instance uniform vec3 livery_a : source_color, instance_index(0) = vec3(0.62, 0.64, 0.66);
instance uniform vec3 livery_b : source_color, instance_index(1) = vec3(0.3, 0.33, 0.36);
instance uniform vec3 livery_c : source_color, instance_index(2) = vec3(0.85, 0.85, 0.82);
uniform float tex_scale = 0.5;          // tiles per metre
uniform float var_amount = 0.25;        // large-scale albedo variation
uniform float macro_amount = 0.15;      // very large-scale variation (breaks tiling)
uniform float grain_amount = 0.1;
uniform float spot_amount = 0.0;        // cellular darkening (pores, pitting, organic cells)
uniform float roughness_base : hint_range(0.0, 1.0) = 0.7;
uniform float roughness_var = 0.2;
uniform float metallic_base : hint_range(0.0, 1.0) = 0.0;
uniform float specular_level : hint_range(0.0, 1.0) = 0.5;
uniform float normal_fine = 0.5;
uniform float normal_coarse = 0.0;
uniform float stretch_y = 1.0;          // >1 stretches the texture vertically (bark, brushed metal)

uniform float wear_amount : hint_range(0.0, 1.0) = 0.0;   // chipped paint on edges
uniform vec3 wear_color : source_color = vec3(0.56, 0.55, 0.53);
uniform float wear_metallic = 0.85;
uniform float wear_roughness = 0.35;

uniform float grime_amount : hint_range(0.0, 1.0) = 0.3;  // dirt rising from the ground
uniform float grime_height = 0.8;
uniform vec3 grime_color : source_color = vec3(0.22, 0.18, 0.14);
uniform float streak_amount : hint_range(0.0, 1.0) = 0.2; // rain / rust streaks on vertical faces
uniform vec3 streak_color : source_color = vec3(0.2, 0.16, 0.12);

uniform float rust_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 rust_color : source_color = vec3(0.36, 0.15, 0.06);

uniform float panel_size = 0.0;         // procedural panel seams + rivets (metres), 0 = off
uniform float seam_width = 0.01;
uniform float rivets = 1.0;

uniform float iridescence = 0.0;        // chitin sheen
uniform float backlight_amount = 0.0;   // thin organic membranes
uniform float emission_spots = 0.0;     // bioluminescent spots (organic), colour = emission_color
uniform vec3 emission_color : source_color = vec3(0.3, 1.0, 0.8);

varying vec3 v_pos;
varying vec3 v_nrm;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_pos = VERTEX;
	v_nrm = NORMAL;
}

vec4 tri4(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z;
}

void fragment() {
	// Per-instance texture offset, computed here and NOT in vertex(): a vertex() that also derives varyings
	// from MODEL_MATRIX / instance uniforms compiles to slightly different position maths in the depth
	// prepass (where those varyings are dead code) and in the colour pass, so the colour pass failed the
	// depth test in per-triangle patches: the dark "leopard" blotches on the talking-head gear (the backdrop
	// showing through), worst with the heads' x66 model scale and MSAA. Keep vertex() position-only.
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = hash13(floor(o * 2.0) + 0.5);
	vec3 v_off = vec3(h, fract(h * 7.31), fract(h * 3.17)) * 13.0;
	// guarded: an interpolated normal can be (near) zero, and normalize(0) = NaN
	vec3 n = dot(v_nrm, v_nrm) > 1e-10 ? normalize(v_nrm) : vec3(0.0, 1.0, 0.0);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = v_pos * tex_scale + v_off;
	p.y /= stretch_y;

	vec4 nz = tri4(noise_tex, p, w);
	vec4 macro = tri4(noise_tex, p * 0.13 + 0.37, w);

	// ---- normals (whiteout-blended triplanar, packed fine RG / coarse BA)
	vec4 nx = texture(normal_tex, p.zy);
	vec4 ny = texture(normal_tex, p.xz);
	vec4 nzz = texture(normal_tex, p.xy);
	vec2 dx = (nx.rg * 2.0 - 1.0) * normal_fine + (nx.ba * 2.0 - 1.0) * normal_coarse;
	vec2 dy = (ny.rg * 2.0 - 1.0) * normal_fine + (ny.ba * 2.0 - 1.0) * normal_coarse;
	vec2 dz = (nzz.rg * 2.0 - 1.0) * normal_fine + (nzz.ba * 2.0 - 1.0) * normal_coarse;

	// ---- panel seams and rivets on the dominant plane
	float seam = 0.0;
	float rivet = 0.0;
	if (panel_size > 0.0) {
		vec2 q = (w.x > w.y && w.x > w.z) ? v_pos.zy : ((w.y > w.z) ? v_pos.xz : v_pos.xy);
		vec2 f = q / panel_size;
		vec2 g = abs(fract(f + 0.5) - 0.5) * panel_size;
		float d = min(g.x, g.y);
		seam = 1.0 - smoothstep(seam_width * 0.4, seam_width, d);
		float sp = 0.14;
		float ry = abs(fract(q.y / sp) - 0.5) * sp;
		float rx = abs(fract(q.x / sp) - 0.5) * sp;
		float r1 = length(vec2(g.x - seam_width * 3.0, ry));
		float r2 = length(vec2(g.y - seam_width * 3.0, rx));
		rivet = rivets * (1.0 - smoothstep(0.005, 0.009, min(r1, r2)));
	}

	// ---- albedo
	vec3 tint = base_tint * (livery_a * COLOR.r + livery_b * COLOR.g + livery_c * COLOR.b);
	vec3 col = tint;
	col *= 1.0 + (nz.r - 0.5) * 2.0 * var_amount;
	col *= 1.0 + (macro.r - 0.5) * 2.0 * macro_amount;
	col *= 1.0 + (nz.g - 0.5) * 2.0 * grain_amount;
	col *= 1.0 - spot_amount * smoothstep(0.35, 0.05, nz.b);

	float rough = roughness_base + (nz.g - 0.5) * roughness_var;
	float metal = metallic_base;

	// rust blotches
	float rust_m = smoothstep(1.0 - rust_amount, 1.0 - rust_amount + 0.12, nz.b * 0.45 + nz.r * 0.35 + macro.r * 0.3);
	rust_m *= step(0.001, rust_amount);
	vec3 rust = rust_color * (0.7 + nz.g * 0.6);
	col = mix(col, rust, rust_m);
	rough = mix(rough, 0.92, rust_m);
	metal = mix(metal, 0.0, rust_m);

	// edge wear: chipped paint revealing metal on bevels (and a few flat-surface chips)
	float wear_m = COLOR.a * wear_amount * 1.4 + (nz.g - 0.5) * 0.9 + (nz.r - 0.5) * 0.5;
	wear_m = max(wear_m, (nz.b < 0.06 ? 1.0 : 0.0) * wear_amount * step(0.6, nz.r));
	wear_m = smoothstep(0.62, 0.7, wear_m) * step(0.001, wear_amount);
	col = mix(col, wear_color * (0.75 + nz.g * 0.5), wear_m);
	rough = mix(rough, wear_roughness, wear_m);
	metal = mix(metal, wear_metallic, wear_m);

	// seams + rivets
	col *= 1.0 - seam * 0.55;
	rough = mix(rough, 0.9, seam);
	col = mix(col, wear_color * 0.6 + col * 0.4, rivet * 0.6);
	metal = mix(metal, 0.8, rivet);
	rough = mix(rough, 0.35, rivet);

	// vertical streaks
	float vert = 1.0 - abs(n.y);
	float streak = smoothstep(0.55, 0.95, nz.a) * vert * streak_amount;
	col = mix(col, streak_color, streak * 0.6);
	rough = mix(rough, 0.85, streak * 0.5);

	// grime from the ground up
	float gh = v_pos.y + (nz.r - 0.5) * grime_height * 0.8 + (macro.g - 0.5) * 0.3;
	float grime = (1.0 - smoothstep(0.0, grime_height, gh)) * grime_amount;
	grime = max(grime, smoothstep(0.7, 1.0, macro.r) * grime_amount * 0.35);
	col = mix(col, grime_color * (0.8 + nz.g * 0.4), clamp(grime, 0.0, 1.0));
	rough = mix(rough, 0.95, grime);
	metal = mix(metal, 0.0, grime);

	// iridescent chitin sheen
	if (iridescence > 0.0) {
		float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		vec3 hue = 0.5 + 0.5 * cos(6.2831 * (fr * 0.8 + nz.r * 0.6 + vec3(0.0, 0.33, 0.67)));
		col = mix(col, col * 0.4 + hue * 0.35, iridescence * fr);
	}

	// seam groove in the normal
	// whiteout blend; restore the sign of the dominant axis so faces pointing -X/-Y/-Z keep their facing
	vec3 tnx = vec3(dx + n.zy, abs(n.x));
	vec3 tny = vec3(dy + n.xz, abs(n.y));
	vec3 tnz = vec3(dz + n.xy, abs(n.z));
	tnx.z *= n.x < 0.0 ? -1.0 : 1.0;
	tny.z *= n.y < 0.0 ? -1.0 : 1.0;
	tnz.z *= n.z < 0.0 ? -1.0 : 1.0;
	vec3 on = normalize(tnx.zyx * w.x + tny.xzy * w.y + tnz.xyz * w.z);
	on = normalize(mix(on, n, clamp(seam + grime * 0.5 + rust_m * 0.0, 0.0, 1.0)));
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(on, 0.0))).xyz);

	ALBEDO = clamp(fx_albedo(col), 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	METALLIC = clamp(metal, 0.0, 1.0);
	SPECULAR = specular_level;
	if (backlight_amount > 0.0) {
		BACKLIGHT = col * backlight_amount;
	}
	if (emission_spots > 0.0) {
		float s = smoothstep(0.12, 0.02, nz.b) * emission_spots;
		EMISSION = emission_color * s * (0.8 + 0.4 * sin(TIME * 1.7 + nz.r * 20.0));
	}
	EMISSION += fx_emission();
}
