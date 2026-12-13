// Remade cockpit windscreen: a faint tinted-glass layer over the 3D view (visor band at the top, darkening
// toward the frame, two soft diagonal reflections). Drawn under the cockpit render, over the world.
shader_type canvas_item;

uniform vec4 tint : source_color = vec4(0.55, 0.75, 1.0, 1.0);
uniform float strength = 1.0;

void fragment() {
	vec2 uv = UV;
	float edge = min(min(uv.x, 1.0 - uv.x) * 2.2, min(uv.y, 1.0 - uv.y) * 1.0);
	float vignette = 1.0 - smoothstep(0.0, 0.22, edge);
	float visor = 1.0 - smoothstep(0.0, 0.18, uv.y);
	float d = uv.x * 0.9 - uv.y * 0.45;
	float band1 = smoothstep(0.06, 0.0, abs(d - 0.18)) * 0.6 + smoothstep(0.012, 0.0, abs(d - 0.26)) * 0.5;
	float band2 = smoothstep(0.1, 0.0, abs(d - 0.78)) * 0.35;
	float refl = (band1 + band2) * (0.4 + 0.6 * uv.y);
	vec3 col = mix(vec3(0.0), tint.rgb * 0.25, visor);
	float a = vignette * 0.28 + visor * 0.16;
	col = mix(col, vec3(1.0), refl / max(a + refl, 1e-3));
	a += refl * 0.045;
	COLOR = vec4(col, clamp(a, 0.0, 0.6) * strength);
}
