// Heat shimmer (scripts/art/hazard_fx.gd): billboarded particle quads that ripple what is behind them
// (screen texture, offset by rising noise) with a faint warm tint. Unshaded, no depth write, no shadows.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float strength = 0.012;   // screen-space offset at full effect
uniform vec3 tint : source_color = vec3(1.0, 0.72, 0.45);
uniform float tint_amount = 0.12;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

varying float v_seed;

void vertex() {
	v_seed = float(INSTANCE_ID) * 0.37;
	mat4 bb = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX.xy *= length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float mask = smoothstep(1.0, 0.2, length(c)) * COLOR.a;
	float seed = v_seed;
	vec2 q = UV * 4.0 + vec2(seed, -TIME * 1.6);
	vec2 off = vec2(vnoise(q) - 0.5, vnoise(q + 17.3) - 0.5) * 2.0;
	// the offset shrinks with distance so far shimmer stays subtle
	float k = strength * mask / max(1.0, -VERTEX.z * 0.12);
	vec3 bg = textureLod(screen_tex, SCREEN_UV + off * k, 0.0).rgb;
	ALBEDO = mix(bg, bg * tint * 1.4, tint_amount * mask);
	ALPHA = mask;
}
