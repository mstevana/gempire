// Ground scatter: rocks, pebbles, slabs and scrap / junk bits (GroundDetail, scripts/art/ground_detail.gd), one
// MultiMesh per chunk and kind. Each instance sits on the visual ground relief (ground_height.gdshaderinc, the same
// function the ground patch uses), shrinks away past its fade distance (per-instance threshold: the density
// thins out with distance) and is dusty on top, grimy at its base, muted.
// metal = 1: scrap (vertex COLOR.rgb = faded paint where COLOR.a = 1, bare metal where 0), rusting in patches.
// INSTANCE_CUSTOM: r brightness, g pattern offset, b tint mix, a fade threshold (0..1).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/ground_height.gdshaderinc"

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 color_a : source_color = vec3(0.5, 0.46, 0.42);
uniform vec3 color_b : source_color = vec3(0.32, 0.3, 0.29);
uniform vec3 tint : source_color = vec3(0.45, 0.3, 0.22);   // per-instance tint (INSTANCE_CUSTOM.b)
uniform vec3 dust_color : source_color = vec3(0.6, 0.5, 0.4);
uniform float dust_amount = 0.6;
uniform float metal = 0.0;
uniform vec3 bare_color : source_color = vec3(0.36, 0.36, 0.35);
uniform vec3 rust_color : source_color = vec3(0.32, 0.15, 0.07);
uniform float rust_amount = 0.6;
uniform float sink = 0.25;              // fraction of the (unit) mesh below the ground, scaled by the instance
uniform float fade_near = 20.0;
uniform float fade_far = 40.0;
uniform float saturation = 0.8;
uniform float pattern_scale = 1.6;

varying vec3 v_local;
varying vec4 v_custom;

void vertex() {
	v_local = VERTEX;
	v_custom = INSTANCE_CUSTOM;
	vec3 o = MODEL_MATRIX[3].xyz;
	float lim = mix(fade_near, fade_far, INSTANCE_CUSTOM.a);
	float s = 1.0 - smoothstep(lim - 3.0, lim, distance(o.xz, gd_view.xz));
	VERTEX *= s;
	VERTEX.y -= sink;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(0.0, gd_height(o.xz), 0.0);
}

void fragment() {
	vec3 nw = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec2 off = vec2(v_custom.g * 7.3, v_custom.g * 3.1);
	vec4 nz = texture(noise_tex, (v_local.xz + v_local.y * 0.7) * pattern_scale * 0.35 + off);
	vec4 nz2 = texture(noise_tex, (v_local.xy + v_local.z * 0.5) * pattern_scale * 1.1 + off.yx);
	vec3 col;
	float rough;
	float metallic = 0.0;
	if (metal > 0.5) {
		col = mix(bare_color, COLOR.rgb, COLOR.a) * (0.8 + nz2.g * 0.3);
		float chip = smoothstep(0.55, 0.62, nz2.r) * COLOR.a;   // paint chipped to bare metal
		col = mix(col, bare_color, chip);
		float rust = smoothstep(0.35, 0.65, nz.r * 0.6 + nz2.b * 0.4) * rust_amount;
		col = mix(col, rust_color * (0.7 + nz2.r * 0.6), rust);
		rough = mix(mix(0.5, 0.65, COLOR.a), 0.92, rust);
		metallic = (1.0 - COLOR.a * (1.0 - chip)) * (1.0 - rust) * 0.7;
	} else {
		col = mix(color_b, color_a, smoothstep(0.3, 0.7, nz.r)) * (0.75 + 0.5 * v_custom.r);
		col = mix(col, tint, v_custom.b * 0.6);
		float strata = smoothstep(0.45, 0.5, fract(v_local.y * 4.0 + nz.g * 1.5)) * 0.08;
		col *= 1.0 - strata + (nz2.g - 0.5) * 0.15;
		rough = 0.82 + (nz2.g - 0.5) * 0.1;
	}
	// dust settled on top, grime at the base where it meets the ground
	float up = smoothstep(0.25, 0.85, nw.y) * dust_amount * (0.55 + 0.45 * nz2.b);
	col = mix(col, dust_color * (0.85 + nz.g * 0.3), up);
	col *= mix(0.55, 1.0, smoothstep(-sink - 0.05, 0.35 - sink, v_local.y));
	col = mix(vec3(dot(col, vec3(0.3, 0.55, 0.15))), col, saturation);
	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = clamp(rough + up * 0.1, 0.05, 1.0);
	METALLIC = metallic;
	SPECULAR = 0.25;
}
