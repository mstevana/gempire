// Window glass with a lit (or dark) interior behind it. UV 0..1 over the pane.
// COLOR.rg = per-pane random seed. Per-instance hash decides lit/dark and colour temperature; parallax fakes interior depth.
shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/fx_tint.gdshaderinc"

uniform vec3 glass_tint : source_color = vec3(0.12, 0.16, 0.2);
uniform vec3 light_color : source_color = vec3(1.0, 0.78, 0.5);
uniform float light_energy = 1.4;
uniform float lit_chance = 0.7;
uniform float blinds = 0.5;

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float hh = hash(floor(o * 3.0) + vec3(COLOR.r * 17.0, COLOR.g * 5.0, 0.0));
	float lit = step(hh, lit_chance);
	// fake interior: gradient + ceiling light blob, shifted by view angle
	vec3 vd = normalize((inverse(mat3(VIEW_MATRIX)) * VIEW));
	vec2 par = UV + vd.xy * 0.08;
	float room = smoothstep(1.1, 0.0, length(par - vec2(0.5, 0.15)));
	float slats = blinds * step(0.5, fract(par.y * 18.0)) * step(0.55, hh * 1.7);
	vec3 interior = light_color * (0.25 + room) * (1.0 - slats * 0.7) * lit * light_energy;
	interior *= mix(vec3(1.0), vec3(0.75, 0.9, 1.2), step(0.5, fract(hh * 13.0)));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = fx_albedo(glass_tint);
	METALLIC = 0.2;
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
	EMISSION = interior * (1.0 - fres * 0.8);
	EMISSION += fx_emission();
}
