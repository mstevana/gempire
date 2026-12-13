// Remade cockpit display background: dark glass lit from inside in the planet's accent colour,
// fine scanlines and a darker bezel shadow at the edges. The readouts are drawn on top.
shader_type canvas_item;

uniform vec4 glow : source_color = vec4(0.35, 0.8, 1.0, 1.0);
uniform float lines = 1.0;

void fragment() {
	vec2 uv = UV;
	float centre = 1.0 - clamp(length((uv - 0.5) * vec2(1.0, 1.4)), 0.0, 1.0);
	vec3 base = vec3(0.008, 0.012, 0.016) + glow.rgb * (0.025 + 0.07 * centre);
	float scan = mix(1.0, 0.78 + 0.22 * sin(FRAGCOORD.y * 2.0944), lines);
	float edge = smoothstep(0.0, 0.07, min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y) * 1.6));
	COLOR = vec4(base * scan * mix(0.35, 1.0, edge), 0.97);
}
