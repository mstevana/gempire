// Classic conversation screen: the 320x200 colour-index buffer (an R8 texture, one byte per pixel) shown
// through the conversation palette (EMPIRE DS:08A8), scaled to fill the window
// (scripts/dialogue/classic_dialogue.gd). At a non-whole scale, "sharp bilinear": each original pixel stays a
// solid block and only the one screen pixel where two blocks meet is blended, so the blocks look even instead
// of alternating 4 and 5 screen pixels wide. The palette is applied before blending (indices can't be mixed).
shader_type canvas_item;

uniform vec3 pal[16];

vec3 colour(float r) {
	return pal[int(r * 255.0 + 0.5) & 15];
}

void fragment() {
	ivec2 size = textureSize(TEXTURE, 0);
	vec2 t = UV * vec2(size) - 0.5;
	vec2 base = floor(t);
	vec2 f = t - base;
	// screen pixels per original pixel
	vec2 k = 1.0 / max(fwidth(UV * vec2(size)), vec2(1e-5));
	f = clamp((f - 0.5) * k + 0.5, 0.0, 1.0);
	ivec2 b = ivec2(base);
	ivec2 hi = size - 1;
	vec3 c00 = colour(texelFetch(TEXTURE, clamp(b, ivec2(0), hi), 0).r);
	vec3 c10 = colour(texelFetch(TEXTURE, clamp(b + ivec2(1, 0), ivec2(0), hi), 0).r);
	vec3 c01 = colour(texelFetch(TEXTURE, clamp(b + ivec2(0, 1), ivec2(0), hi), 0).r);
	vec3 c11 = colour(texelFetch(TEXTURE, clamp(b + ivec2(1, 1), ivec2(0), hi), 0).r);
	vec3 c = mix(mix(c00, c10, f.x), mix(c01, c11, f.x), f.y);
	COLOR = vec4(c, 1.0);
}
