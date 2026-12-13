// Grimy cockpit / lamp / gauge glass of the props and vehicles (props detail pass, 2026-10-03): the yellowish
// amber of the FORMEC01 pods' glass (formec_glass.gdshader: opaque, dark amber, painted-on sky reflection) plus
// the gritty look: a film of dust and grime, heavier towards the lower edge of each pane and in blotches, water
// spots and wiper-less streaks, so the glass reads used rather than showroom. Fully OPAQUE (no sorting, nothing
// to see inside). No fx_tint include: like the pods' glass and the plain glass, an FX-tinted model keeps its
// glass. vertex() only copies the vertex attribute (shader rule: no per-instance maths there).
// Set up by scripts/art/materials.gd ("grimy_glass").
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 albedo : source_color = vec3(0.28, 0.2, 0.03);
uniform vec3 inner_col : source_color = vec3(0.58, 0.44, 0.08);
uniform float inner_amount = 0.2;
uniform vec3 reflect_tint : source_color = vec3(1.0, 0.86, 0.6);
uniform vec3 sky_col : source_color = vec3(0.48, 0.54, 0.6);
uniform vec3 horizon_col : source_color = vec3(0.2, 0.17, 0.14);
uniform vec3 ground_col : source_color = vec3(0.03, 0.028, 0.026);
uniform float reflect_amount = 0.3;
uniform vec3 dust_col : source_color = vec3(0.3, 0.27, 0.22);
uniform float dust_amount = 0.45;
uniform float dust_scale = 4.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.12;
uniform float specular : hint_range(0.0, 1.0) = 0.55;

varying vec3 v_obj;

void vertex() {
	v_obj = VERTEX;
}

void fragment() {
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 r = reflect(-vw, nw);
	float fres = 0.1 + 0.9 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 env = mix(ground_col, horizon_col, smoothstep(-0.4, -0.02, r.y));
	env = mix(env, sky_col, smoothstep(0.0, 0.3, r.y));
	env *= 0.8 + 0.4 * smoothstep(0.4, 0.95, r.y);
	// dust film: blotches + streaks running down + more at the bottom of the pane (object space)
	vec2 q = vec2(v_obj.x + v_obj.z * 0.7, v_obj.y) * dust_scale;
	vec4 nz = texture(noise_tex, q);
	vec4 st = texture(noise_tex, vec2(q.x * 2.3, q.y * 0.18) + 0.31);
	float blot = smoothstep(0.42, 0.78, nz.r * 0.7 + nz.g * 0.3);
	float streak = smoothstep(0.6, 0.9, st.a) * 0.6;
	float low = 1.0 - smoothstep(-0.25, 0.35, fract(v_obj.y * 1.6 + nz.b * 0.2) - 0.5);
	float spots = step(0.93, nz.b) * 0.5;
	float dust = clamp((blot * 0.6 + streak + low * 0.25 + spots) * dust_amount, 0.0, 0.85);
	ALBEDO = mix(albedo, dust_col * (0.75 + nz.g * 0.4), dust);
	METALLIC = 0.0;
	ROUGHNESS = mix(roughness, 0.85, dust);
	SPECULAR = specular * (1.0 - dust * 0.7);
	EMISSION = (env * fres * reflect_amount * (1.0 - dust * 0.8)) * reflect_tint
		+ inner_col * inner_amount * (1.0 - fres) * (1.0 - dust);
}
