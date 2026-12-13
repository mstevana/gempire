// Ground scatter: alien grass / plant tufts (GroundDetail, scripts/art/ground_detail.gd), one MultiMesh per chunk
// and tuft kind. Wind sway from the foliage include (shaders/foliage_sway.gdshaderinc, COLOR.a = flex), sitting
// on the visual ground relief (ground_height.gdshaderinc), trampled flat under creatures / moving objects
// (the relief's dynamic flat discs), shrinking away past a per-instance fade distance (density thins out).
// COLOR.rgb = blade tint, UV.y along the blade (0 base .. 1 tip), UV.x across.
// INSTANCE_CUSTOM: r brightness, g hue shift towards `alt_color`, b dryness, a fade threshold (0..1).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/foliage_sway.gdshaderinc"
#include "res://shaders/ground_height.gdshaderinc"

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tip_color : source_color = vec3(0.7, 0.65, 0.4);
uniform float tip_amount = 0.5;
uniform vec3 alt_color : source_color = vec3(0.5, 0.35, 0.4);
uniform vec3 dry_color : source_color = vec3(0.5, 0.45, 0.33);
uniform vec3 dust_color : source_color = vec3(0.6, 0.5, 0.4);
uniform float dust_amount = 0.3;
uniform float backlight_amount = 0.35;
uniform float saturation = 0.8;
uniform float fade_near = 18.0;
uniform float fade_far = 34.0;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	vec3 o = MODEL_MATRIX[3].xyz;
	float lim = mix(fade_near, fade_far, INSTANCE_CUSTOM.a);
	float s = 1.0 - smoothstep(lim - 4.0, lim, distance(o.xz, gd_view.xz));
	float trample = mix(0.15, 1.0, gd_dynamic_free(o.xz));
	VERTEX.xz *= s;
	VERTEX.y *= s * trample;
	VERTEX += foliage_sway(VERTEX, COLOR.a * trample, MODEL_MATRIX, TIME);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(0.0, gd_height(o.xz) - 0.01, 0.0);
}

void fragment() {
	float along = UV.y;
	vec3 col = mix(COLOR.rgb, alt_color, v_custom.g * 0.7) * (0.75 + 0.5 * v_custom.r);
	col = mix(col, dry_color, v_custom.b * 0.8 * smoothstep(0.2, 1.0, along));
	col = mix(col, tip_color, smoothstep(0.5, 1.0, along) * tip_amount);
	float across = abs(UV.x - 0.5) * 2.0;
	col *= 1.0 - (1.0 - smoothstep(0.0, 0.12, across)) * 0.15 * step(0.1, along);   // midrib
	col *= mix(0.4, 1.0, smoothstep(0.0, 0.45, along));   // dark, grimy base (self-shadow, dirt)
	col = mix(col, dust_color, dust_amount * (1.0 - smoothstep(0.0, 0.6, along)));
	col = mix(vec3(dot(col, vec3(0.3, 0.55, 0.15))), col, saturation);
	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = 0.75;
	SPECULAR = 0.2;
	BACKLIGHT = col * backlight_amount;
	if (dot(NORMAL, VIEW) < 0.0) {
		NORMAL = -NORMAL;
	}
}
