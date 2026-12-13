// FORMEC01 vision-slit glass: dark AMBER tinted, glossy and fully OPAQUE (nobody is seen inside; there is no
// pilot or cockpit mesh). The amber comes from the albedo, a faint warm inner glow (reads yellowish even in
// shade) and a warm tint on the reflections. Besides the engine's own sky reflection (a smooth dielectric), a painted-on "car glass"
// reflection keeps it reading as glass under any light, like the canopy of the box-cover art: a sky gradient
// over a dark horizon band in the reflected direction, stronger at grazing angles (fresnel), and a soft
// diagonal glint. No fx_tint include: an FX-tinted pod keeps its glass. Set up by scripts/art/materials.gd.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 albedo : source_color = vec3(0.36, 0.27, 0.025);
uniform vec3 inner_col : source_color = vec3(0.62, 0.48, 0.06);
uniform float inner_amount = 0.32;
uniform vec3 reflect_tint : source_color = vec3(1.0, 0.85, 0.55);
uniform vec3 sky_col : source_color = vec3(0.5, 0.58, 0.68);
uniform vec3 horizon_col : source_color = vec3(0.2, 0.17, 0.14);
uniform vec3 ground_col : source_color = vec3(0.025, 0.025, 0.028);
uniform float reflect_amount = 0.3;
uniform float glint_amount = 0.12;
uniform float roughness : hint_range(0.0, 1.0) = 0.06;
uniform float specular : hint_range(0.0, 1.0) = 0.7;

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
	// soft diagonal glint across the canopy (object space, so it rides with the pod)
	float g = abs(fract(v_obj.y * 1.7 - v_obj.z * 0.9 + abs(v_obj.x) * 0.25) - 0.5);
	float glint = smoothstep(0.1, 0.0, abs(g - 0.34)) * glint_amount;
	ALBEDO = albedo;
	METALLIC = 0.0;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	EMISSION = (env * fres * reflect_amount + sky_col * glint * (0.3 + fres)) * reflect_tint
		+ inner_col * inner_amount * (1.0 - fres);
}
