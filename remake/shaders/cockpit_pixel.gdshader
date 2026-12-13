// Classic cockpit: "sharp bilinear" sampling. Each source pixel is drawn as a solid block and only the
// one-screen-pixel seam between blocks is blended, so non-integer scales (the 320x200 frame shown at a
// 4:3 aspect) stay crisp without the uneven columns of plain nearest filtering.
// Needs a linearly filtered texture (the CanvasItem's texture_filter = LINEAR). Untextured draws
// (rects) sample Godot's 1x1 white texture, so they are unaffected.
// Classic look only: the conversation's palette fade (ClassicFade; 30AF:03C6). Everything on the classic cockpit
// screen takes its colours from DAC entries 0..15, so stepping those entries = stepping each 6-bit channel of
// the drawn colour: minus fade_k (fade out) or capped at fade_k (fade in from black).
shader_type canvas_item;

uniform int fade_k = 0;
uniform bool fade_in = false;
uniform bool fade_on = false;

// The modulate (vertex colour) alone: in fragment() COLOR already holds it times the default texture read, so
// multiplying that by the sharp sample squared every textured colour (the EMPFD frame came out far too dark;
// found in the DOSBox check 2026-10-04: 0x7175CF drawn as 0x3236A8).
varying vec4 modulate;

void vertex() {
	modulate = COLOR;
}

void fragment() {
	vec2 tex_size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 texel = UV * tex_size;
	vec2 scale = 1.0 / max(fwidth(texel), vec2(1e-4));   // screen pixels per source pixel
	vec2 base = floor(texel);
	vec2 d = fract(texel) - 0.5;
	vec2 range = 0.5 - 0.5 / scale;
	vec2 f = (d - clamp(d, -range, range)) * scale + 0.5;
	COLOR = modulate * texture(TEXTURE, (base + f) / tex_size);
	if (fade_on) {
		vec3 v = floor(COLOR.rgb * 255.0 / 4.0 + 0.01);   // the 6-bit DAC value (colours are dac8(v))
		v = fade_in ? min(v, vec3(float(fade_k))) : max(v - float(fade_k), vec3(0.0));
		COLOR.rgb = (v * 4.0 + floor(v / 16.0)) / 255.0;
	}
}
