// FX colour tint of the art replacements (main.gd apply_fx: FX bits 3/8 colour cycling, 6/7/9 flat EGA colour).
// A per-instance colour set by scripts/art/fx_tint.gd on the Detail node (and its child parts), so the model keeps
// its shape, shading, texture detail and vertex animation (creature rig, foliage sway) while tinted.
// rgb = linear EGA colour, a = strength (0 = off). Fixed slot 15 so it never collides with other instance
// uniforms of materials sharing the same node (formec livery 0..5, creature rig 0..8, surface seed_origin 14).
instance uniform vec4 fx_tint : instance_index(15) = vec4(0.0);

// Lit materials: pull the albedo towards the tint, keeping the texture's light/dark detail.
vec3 fx_albedo(vec3 col) {
	if (fx_tint.a <= 0.0) {
		return col;
	}
	float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
	vec3 t = fx_tint.rgb * clamp(0.6 + 1.6 * l, 0.45, 1.3);
	return mix(col, t, fx_tint.a);
}

// A little self-light so the tint still reads in shadow (the original drew a flat colour).
vec3 fx_emission() {
	return fx_tint.rgb * fx_tint.a * 0.22;
}

// Unshaded / emissive materials (lamps, screens): the light takes the tint colour.
vec3 fx_light(vec3 col) {
	if (fx_tint.a <= 0.0) {
		return col;
	}
	float l = max(max(col.r, col.g), col.b);
	return mix(col, fx_tint.rgb * max(l, 0.6), fx_tint.a);
}
