// Galactic Empire remake: creature shader (animals, see scripts/art/animal_art.gd).
// Organic skin / scales / chitin / fur / membranes / eyes, plus a cheap bone-less rig in the vertex shader.
//
// Vertex data (written by scripts/art/creature_kit.gd):
//   COLOR.rgb = linear tint, COLOR.a = flex weight (how much a vertex follows its channel's secondary motion)
//   CUSTOM0.xyz = channel pivot in model space (metres), CUSTOM0.w = channel code (see RIG CODES)
// Per-instance state (set every frame by scripts/art/animal_rig.gd): gait/flap phases, head dip, jaw...
// Textures are object-space triplanar in the REST pose, so they stick to moving parts.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/fx_tint.gdshaderinc"

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform float tex_scale = 3.0;
uniform float var_amount = 0.2;
uniform float macro_amount = 0.15;
uniform float grain_amount = 0.08;
uniform float spot_amount = 0.0;        // dark cellular spots (pores, freckles)
uniform float scale_amount = 0.0;       // cell outlines = scales / plates
uniform float mottle_amount = 0.0;      // large blotches (camouflage)
uniform vec3 mottle_color : source_color = vec3(0.25, 0.18, 0.2);
uniform float roughness_base : hint_range(0.0, 1.0) = 0.6;
uniform float roughness_var = 0.2;
uniform float metallic_base : hint_range(0.0, 1.0) = 0.0;
uniform float specular_level : hint_range(0.0, 1.0) = 0.5;
uniform float normal_fine = 0.3;
uniform float normal_coarse = 0.2;
uniform float bump_cells = 0.0;         // bump from the cellular pattern (raised scales / pores / cells)
uniform float bump_wrinkle = 0.0;       // bump from the fbm (skin wrinkles, folds)
uniform float stretch_y = 1.0;
uniform float iridescence = 0.0;        // chitin sheen
uniform float backlight_amount = 0.0;   // membranes, thin skin
uniform float sheen = 0.0;              // fur / velvet rim light
uniform float clearcoat_amount = 0.0;   // wet eyes, lacquered chitin
uniform float glow_energy = 0.0;        // emission = tint * energy (eyes, glands)
uniform float glow_pulse = 0.0;
uniform float dirt_amount = 0.35;       // dust on the feet
uniform float dirt_height = 0.25;
uniform vec3 dirt_color : source_color = vec3(0.24, 0.2, 0.15);

#include "res://shaders/creature_rig.gdshaderinc"

// Only copies of the rest-pose attributes cross to fragment(): no varying derived from the pose, TIME or
// MODEL_MATRIX, so the depth prepass (where such varyings are dead code) and the colour pass compile the
// posed position identically (the z-fighting rule, art/README.md "leopard blotches").
varying vec3 v_pos;
varying vec3 v_nrm;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	vec3 p = VERTEX;
	v_pos = VERTEX;
	v_nrm = NORMAL;
	mat3 R = creature_pose(p, CUSTOM0, COLOR.a, TIME + seed * 37.0);
	VERTEX = p;
	NORMAL = normalize(R * NORMAL);
}

vec4 tri4(sampler2D tx, vec3 p, vec3 w) {
	return texture(tx, p.zy) * w.x + texture(tx, p.xz) * w.y + texture(tx, p.xy) * w.z;
}

void fragment() {
	// guarded: an interpolated normal can be (near) zero, and normalize(0) = NaN
	vec3 n = dot(v_nrm, v_nrm) > 1e-10 ? normalize(v_nrm) : vec3(0.0, 1.0, 0.0);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 p = v_pos * tex_scale + vec3(seed * 5.3, seed * 2.1, seed * 3.7);
	p.y /= stretch_y;

	vec4 nz = tri4(noise_tex, p, w);
	vec4 macro = tri4(noise_tex, p * 0.21 + 0.37, w);

	vec4 nx = texture(normal_tex, p.zy);
	vec4 ny = texture(normal_tex, p.xz);
	vec4 nzz = texture(normal_tex, p.xy);
	vec2 dx = (nx.rg * 2.0 - 1.0) * normal_fine + (nx.ba * 2.0 - 1.0) * normal_coarse;
	vec2 dy = (ny.rg * 2.0 - 1.0) * normal_fine + (ny.ba * 2.0 - 1.0) * normal_coarse;
	vec2 dz = (nzz.rg * 2.0 - 1.0) * normal_fine + (nzz.ba * 2.0 - 1.0) * normal_coarse;

	vec3 col = COLOR.rgb;
	col *= 1.0 + (nz.r - 0.5) * 2.0 * var_amount;
	col *= 1.0 + (macro.r - 0.5) * 2.0 * macro_amount;
	col *= 1.0 + (nz.g - 0.5) * 2.0 * grain_amount;
	col *= 1.0 - spot_amount * smoothstep(0.3, 0.05, nz.b);
	// scale / plate outlines from the cellular distance field
	float cell_edge = smoothstep(0.5, 0.8, nz.b);
	col *= 1.0 - scale_amount * cell_edge * 0.6;
	float rough = roughness_base + (nz.g - 0.5) * roughness_var + scale_amount * cell_edge * 0.2;
	// camouflage blotches
	float mot = smoothstep(0.55, 0.7, macro.g * 0.7 + nz.r * 0.3) * mottle_amount;
	col = mix(col, col * mottle_color * 2.0, mot);

	// dust on the lowest parts (feet)
	float dh = v_pos.y + (nz.r - 0.5) * dirt_height * 0.6;
	float dirt = (1.0 - smoothstep(0.0, dirt_height, dh)) * dirt_amount;
	col = mix(col, dirt_color * (0.8 + nz.g * 0.4), clamp(dirt, 0.0, 1.0));
	rough = mix(rough, 0.95, dirt);

	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	if (iridescence > 0.0) {
		vec3 hue = 0.5 + 0.5 * cos(6.2831 * (fr * 0.8 + nz.r * 0.6 + vec3(0.0, 0.33, 0.67)));
		col = mix(col, col * 0.45 + hue * 0.3, iridescence * fr);
	}

	vec3 tnx = vec3(dx + n.zy, abs(n.x));
	vec3 tny = vec3(dy + n.xz, abs(n.y));
	vec3 tnz = vec3(dz + n.xy, abs(n.z));
	tnx.z *= n.x < 0.0 ? -1.0 : 1.0;
	tny.z *= n.y < 0.0 ? -1.0 : 1.0;
	tnz.z *= n.z < 0.0 ? -1.0 : 1.0;
	vec3 on = normalize(tnx.zyx * w.x + tny.xzy * w.y + tnz.xyz * w.z);
	// the detail normal is built in the rest pose; carry it onto the posed surface with the shortest rotation
	// from the rest normal to the posed (interpolated) NORMAL. It equals the rig rotation up to a twist about
	// the normal, which the noise detail doesn't show.
	mat3 mv = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX);
	vec3 ra = normalize(mv * n);
	vec3 rb = normalize(NORMAL);
	vec3 on_v = normalize(mv * on);
	float rc = dot(ra, rb);
	if (rc > -0.999) {
		vec3 rk = cross(ra, rb);
		on_v = on_v * rc + cross(rk, on_v) + rk * (dot(rk, on_v) / (1.0 + rc));
	}
	NORMAL = normalize(on_v);

	// screen-space bump mapping from the procedural height (scales, wrinkles): Mikkelsen's surface gradient
	if (bump_cells > 0.0 || bump_wrinkle > 0.0) {
		float h = (1.0 - smoothstep(0.1, 0.75, nz.b)) * bump_cells + (nz.r * 0.6 + nz.g * 0.4) * bump_wrinkle;
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		float dhdx = dFdx(h);
		float dhdy = dFdy(h);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dhdx * r1 + dhdy * r2);
		NORMAL = normalize(abs(det) * NORMAL - grad * 0.012);
	}
	ALBEDO = clamp(fx_albedo(col), 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	METALLIC = metallic_base;
	SPECULAR = specular_level;
	if (clearcoat_amount > 0.0) {
		CLEARCOAT = clearcoat_amount;
		CLEARCOAT_ROUGHNESS = 0.15;
	}
	if (backlight_amount > 0.0) {
		BACKLIGHT = col * backlight_amount;
	}
	if (sheen > 0.0) {
		RIM = sheen;
		RIM_TINT = 0.6;
	}
	if (glow_energy > 0.0) {
		float pulse = 1.0 + glow_pulse * sin((TIME + seed * 37.0) * 2.6 + nz.r * 6.0);
		EMISSION = COLOR.rgb * glow_energy * pulse;
	}
	EMISSION += fx_emission();
}
