// Alien foliage: leaves, fronds, grass blades. Two-sided, translucent backlight, wind sway.
// COLOR.rgb = linear tint, COLOR.a = flex (0 at the rooted base, 1 at the free tip).
// UV: x across the blade (0..1), y along it (0 base .. 1 tip) for veins/edge darkening.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/fx_tint.gdshaderinc"
#include "res://shaders/foliage_sway.gdshaderinc"

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 base_tint : source_color = vec3(1.0);
uniform vec3 tip_color : source_color = vec3(0.9, 0.85, 0.4);
uniform float tip_amount = 0.25;
uniform vec3 vein_color : source_color = vec3(0.85, 0.95, 0.7);
uniform float vein_amount = 0.35;
uniform float roughness_base = 0.55;
uniform float backlight_amount = 0.55;
uniform float glow = 0.0;           // bioluminescent tips
uniform vec3 glow_color : source_color = vec3(0.3, 1.0, 0.9);

varying vec3 v_pos;

void vertex() {
	v_pos = VERTEX;
	VERTEX += foliage_sway(VERTEX, COLOR.a, MODEL_MATRIX, TIME);
}

void fragment() {
	vec4 nz = texture(noise_tex, v_pos.xz * 0.7 + v_pos.y * 0.3);
	vec3 col = base_tint * COLOR.rgb;
	col *= 0.8 + nz.r * 0.4;
	float along = UV.y;
	float across = abs(UV.x - 0.5) * 2.0;
	float mid = 1.0 - smoothstep(0.0, 0.08, across);
	float side = (1.0 - smoothstep(0.0, 0.07, abs(fract(along * 7.0 - across * 2.2) - 0.5))) * 0.5 * (1.0 - across);
	float vein = max(mid, side);
	col = mix(col, col * vein_color * 1.6, vein * vein_amount);
	col = mix(col, tip_color * COLOR.rgb * 1.3, smoothstep(0.55, 1.0, along) * tip_amount);
	col *= mix(0.55, 1.0, smoothstep(0.0, 0.35, along));   // darker at the base (self-shadow)
	col *= 1.0 - smoothstep(0.75, 1.0, across) * 0.3;
	ALBEDO = clamp(fx_albedo(col), 0.0, 1.0);
	ROUGHNESS = roughness_base + (nz.g - 0.5) * 0.2;
	SPECULAR = 0.4;
	BACKLIGHT = col * backlight_amount;
	// two-sided: light the side we see. The baked ribbon normals don't always agree with the winding once a
	// rig part has rotated a leaf past vertical (VERDUR's closed cone showed near-black undersides), so the
	// normal is turned towards the viewer instead of trusting FRONT_FACING.
	if (dot(NORMAL, VIEW) < 0.0) {
		NORMAL = -NORMAL;
	}
	if (glow > 0.0) {
		EMISSION = glow_color * glow * smoothstep(0.7, 1.0, along) * (0.7 + 0.3 * sin(TIME * 2.0 + v_pos.x * 3.0));
	}
	EMISSION += fx_emission();
}
