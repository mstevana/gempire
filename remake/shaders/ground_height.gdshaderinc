// Galactic Empire remake: the visual ground relief (GroundDetail, scripts/art/ground_detail.gd), shared by the
// ground (ground.gdshader, the displaced patch around the player) and the scatter that sits on it
// (ground_rock.gdshader: rocks / pebbles / junk, ground_grass.gdshader: alien grass), so both agree exactly.
// Collision stays the flat original ground (y = 0): the relief is visual only, 0..~0.2 m, and it is 0 under and
// near every object footprint, along the scripted movers' lanes, along the danger cordons, at the player start
// and under every creature / moving object near the view (gd_flat). Every material using this include gets
// the same uniforms from GroundDetail every frame.
// Never derive a varying from MODEL_MATRIX in vertex() (README "Shader rule"); these functions only feed VERTEX.

uniform sampler2D gd_noise : hint_default_white, filter_linear_mipmap, repeat_enable;
// R: distance to the nearest object footprint / 4 m, G: distance to a cordon zone edge / 4 m
uniform sampler2D gd_mask : hint_default_white, filter_linear, repeat_disable;
uniform sampler2D gd_lane : hint_default_black, filter_linear, repeat_disable;  // mover lane (1 on it)
uniform vec4 gd_mask_rect = vec4(0.0, 0.0, 0.001, 0.001);  // xy: world xz of the mask's corner, zw: 1 / size
uniform vec4 gd_start = vec4(0.0, 0.0, 0.0, 3.0);          // player start xz (x, y), flat radius (w)
uniform vec3 gd_view = vec3(0.0);                          // the camera (not snapped): relief and scatter fade out from it
uniform vec3 gd_patch = vec3(0.0);                         // the patch node's origin (camera snapped to 2 grid cells)
uniform vec4 gd_flat[16];                                  // dynamic flat discs: xz centre (x, y), radius (z)
uniform int gd_flat_count = 0;
uniform float gd_amp = 1.0;                                // per-planet relief scale
uniform float gd_mound = 0.11;                             // mound height (m) before gd_amp
uniform float gd_fade = 22.0;                              // relief gone at this distance from gd_view

vec4 gd_mask_at(vec2 p) {
	// (r: footprint distance / 4 m, g: lane, b: cordon distance / 4 m)
	vec2 uv = (p - gd_mask_rect.xy) * gd_mask_rect.zw;
	vec2 m = textureLod(gd_mask, uv, 0.0).rg;
	return vec4(m.r, textureLod(gd_lane, uv, 0.0).r, m.g, 1.0);
}

// 1 in the open, 0 on footprints, lanes, cordon bands and the player start (static part).
float gd_static_free(vec2 p) {
	vec4 m = gd_mask_at(p);
	float f = smoothstep(0.45, 1.9, m.r * 4.0) * smoothstep(0.95, 1.9, m.b * 4.0);
	f *= 1.0 - smoothstep(0.02, 0.45, m.g);
	f *= smoothstep(gd_start.w, gd_start.w + 2.0, distance(p, gd_start.xy));
	return f;
}

// 1 away from the creatures / moving objects near the view, 0 under them.
float gd_dynamic_free(vec2 p) {
	float f = 1.0;
	for (int i = 0; i < gd_flat_count; i++) {
		vec4 c = gd_flat[i];
		f *= smoothstep(c.z, c.z + 1.3, distance(p, c.xy));
	}
	return f;
}

// Raw relief (m, >= 0): broad swells, mounds and small lumps.
float gd_raw_height(vec2 p) {
	float macro = textureLod(gd_noise, p * 0.021 + vec2(0.13, 0.57), 0.0).r;
	float mid = textureLod(gd_noise, p * 0.083 + vec2(0.71, 0.29), 0.0).r;
	float lump = textureLod(gd_noise, p * 0.37 + vec2(0.4, 0.1), 0.0).r;
	float h = 0.045 * smoothstep(0.25, 0.75, macro);
	h += gd_mound * pow(smoothstep(0.52, 0.86, mid * 0.75 + macro * 0.25), 1.6);
	h += 0.022 * lump;
	return h * gd_amp;
}

float gd_view_fade(vec2 p) {
	return 1.0 - smoothstep(gd_fade * 0.7, gd_fade, distance(p, gd_view.xz));
}

// The relief drawn at world xz `p` (m above y = 0).
float gd_height(vec2 p) {
	float f = gd_view_fade(p);
	if (f <= 0.0) {
		return 0.0;
	}
	return gd_raw_height(p) * gd_static_free(p) * gd_dynamic_free(p) * f;
}
