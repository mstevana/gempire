// Hazard haze puff (scripts/art/hazard_fx.gd): billboarded particle quads of drifting gas / heat glow / frost
// mist. Alpha blended, no depth write, no shadows; lit (so it sits in the scene's light) with a self-lit share
// so it stays readable inside dark houses. Soft edges against walls and floors (depth fade).
// Particle COLOR (colour ramp) fades each puff in and out; INSTANCE_CUSTOM.x = the puff's rotation angle.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled;

uniform vec3 haze_color : source_color = vec3(0.62, 0.78, 0.16);
uniform float density = 0.5;
uniform float glow = 0.45;         // self-lit share
uniform float soft = 0.6;          // depth fade distance, metres
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;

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
	v_seed = float(INSTANCE_ID) * 0.173;
	// camera-facing, keeping the particle's scale and rotating by its angle (as StandardMaterial3D particle billboards)
	mat4 bb = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float sc = length(MODEL_MATRIX[0].xyz);
	float ang = INSTANCE_CUSTOM.x;
	mat2 rot = mat2(vec2(cos(ang), -sin(ang)), vec2(sin(ang), cos(ang)));
	VERTEX.xy = rot * VERTEX.xy * sc;
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float seed = v_seed;
	float n = vnoise(UV * 3.0 + vec2(seed * 7.0, TIME * 0.08)) * 0.65 + vnoise(UV * 7.0 - vec2(TIME * 0.05, seed)) * 0.35;
	float puff = smoothstep(1.0, 0.15, r) * smoothstep(0.2, 0.75, n);
	// soft against the geometry behind
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 world = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	world.xyz /= world.w;
	float fade = clamp((VERTEX.z - world.z) / soft, 0.0, 1.0);
	ALBEDO = haze_color * (0.8 + 0.3 * n);
	EMISSION = haze_color * glow;
	ALPHA = clamp(puff * density * COLOR.a * fade, 0.0, 1.0);
}
