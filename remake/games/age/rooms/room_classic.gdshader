// AGE 2D room, original look: the 320x200 colour-index screen (an R8 texture, one byte per pixel) shown through
// the room's 256-colour VGA palette (its CLT), scaled to fill the window with square pixels. "Sharp bilinear" as
// GE's classic screens (shaders/classic_indexed.gdshader, 16 colours): each original pixel stays a solid block
// and only the one screen pixel where two blocks meet is blended. The palette is applied before blending.
shader_type canvas_item;

uniform sampler2D palette : filter_nearest, repeat_disable;

vec3 colour(float r) {
	return texelFetch(palette, ivec2(int(r * 255.0 + 0.5), 0), 0).rgb;
}

void fragment() {
	ivec2 size = textureSize(TEXTURE, 0);
	vec2 t = UV * vec2(size) - 0.5;
	vec2 base = floor(t);
	vec2 f = t - base;
	vec2 k = 1.0 / max(fwidth(UV * vec2(size)), vec2(1e-5));
	f = clamp((f - 0.5) * k + 0.5, 0.0, 1.0);
	ivec2 b = ivec2(base);
	ivec2 hi = size - 1;
	vec3 c00 = colour(texelFetch(TEXTURE, clamp(b, ivec2(0), hi), 0).r);
	vec3 c10 = colour(texelFetch(TEXTURE, clamp(b + ivec2(1, 0), ivec2(0), hi), 0).r);
	vec3 c01 = colour(texelFetch(TEXTURE, clamp(b + ivec2(0, 1), ivec2(0), hi), 0).r);
	vec3 c11 = colour(texelFetch(TEXTURE, clamp(b + ivec2(1, 1), ivec2(0), hi), 0).r);
	COLOR = vec4(mix(mix(c00, c10, f.x), mix(c01, c11, f.x), f.y), 1.0);
}
