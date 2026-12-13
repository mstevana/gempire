// AGE original look for the shell screens (cockpit / HUD, documentation computer, intro): a 320x200 VGA screen
// held as two R8 textures (TEXTURE = colour index; `mask` = 255 where the screen is opaque, 0 where it is a window
// onto what lies behind, e.g. the 3D view), shown through a 256-colour palette (a 256x1 texture: the level's live palette,
// or a CLT) and scaled up with "sharp bilinear" as the rooms and GE's classic screens: each original pixel a
// solid block, only the screen pixel where two blocks meet blended. Palette applied before blending.
shader_type canvas_item;

uniform sampler2D palette : filter_nearest, repeat_disable;
uniform sampler2D mask : filter_nearest, repeat_disable;
// the same texture as the TextureRect's (TEXTURE can only be read in fragment())
uniform sampler2D src : filter_nearest, repeat_disable;
// palette fade toward black (1 = full colour), as the original's DAC fades
uniform float brightness = 1.0;
// fade toward white (the logo's white flash, 0578:0303)
uniform float whiteness = 0.0;

vec4 texel(ivec2 p) {
	float i = texelFetch(src, p, 0).r;
	vec3 c = texelFetch(palette, ivec2(int(i * 255.0 + 0.5), 0), 0).rgb;
	return vec4(c, texelFetch(mask, p, 0).r);
}

void fragment() {
	ivec2 size = textureSize(src, 0);
	vec2 t = UV * vec2(size) - 0.5;
	vec2 base = floor(t);
	vec2 f = t - base;
	vec2 k = 1.0 / max(fwidth(UV * vec2(size)), vec2(1e-5));
	f = clamp((f - 0.5) * k + 0.5, 0.0, 1.0);
	ivec2 b = ivec2(base);
	ivec2 hi = size - 1;
	vec4 c00 = texel(clamp(b, ivec2(0), hi));
	vec4 c10 = texel(clamp(b + ivec2(1, 0), ivec2(0), hi));
	vec4 c01 = texel(clamp(b + ivec2(0, 1), ivec2(0), hi));
	vec4 c11 = texel(clamp(b + ivec2(1, 1), ivec2(0), hi));
	vec4 c = mix(mix(c00, c10, f.x), mix(c01, c11, f.x), f.y);
	c.rgb = mix(c.rgb * brightness, vec3(1.0), whiteness);
	COLOR = c;
}
