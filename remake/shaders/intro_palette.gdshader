// Intro animation (scripts/intro_anim.gd): the texture holds colour INDICES (red = index / 255) and each
// index is mapped through `pal`, the current VGA palette, so the original's palette animation works.
// Sampling is "sharp bilinear" like shaders/cockpit_pixel.gdshader, done on the palette-mapped colours
// (the 320x200 frame is shown at the original 4:3 aspect).
shader_type canvas_item;

uniform vec3 pal[24];

// (a macro: TEXTURE is only visible inside fragment())
#define LOOK(p) pal[clamp(int(texelFetch(TEXTURE, clamp(p, ivec2(0), size - ivec2(1)), 0).r * 255.0 + 0.5), 0, 23)]

void fragment() {
	ivec2 size = textureSize(TEXTURE, 0);
	vec2 texel = UV * vec2(size);
	vec2 scale = 1.0 / max(fwidth(texel), vec2(1e-4));   // screen pixels per source pixel
	vec2 d = fract(texel) - 0.5;
	vec2 range = 0.5 - 0.5 / scale;
	vec2 c = floor(texel) + (d - clamp(d, -range, range)) * scale + 0.5;  // sharpened sample point
	vec2 p = c - 0.5;
	ivec2 i0 = ivec2(floor(p));
	vec2 w = p - floor(p);
	vec3 a = mix(LOOK(i0), LOOK(i0 + ivec2(1, 0)), w.x);
	vec3 b = mix(LOOK(i0 + ivec2(0, 1)), LOOK(i0 + ivec2(1, 1)), w.x);
	COLOR = vec4(mix(a, b, w.y), COLOR.a);  // COLOR arrives multiplied by the (index) texture: keep only its alpha
}
