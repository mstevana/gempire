// Remake addition (QoL, user request 2026-10-04): a red vignette on the 3D view's borders while health is
// below 30 % (scripts/fx/low_health_vignette.gd sets the uniforms). Drawn on a ColorRect that covers exactly the
// 3D view (the whole screen in the modern HUD, the windscreen in the remade cockpits), on a canvas layer under the
// HUD, so meters and text stay readable. Edges and corners tint, the centre stays clear.
shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;  // strength x the pulse (0 = nothing drawn)
uniform float aspect = 1.7778;                          // the rect's width / height
uniform vec3 edge_color : source_color = vec3(0.86, 0.04, 0.02);
uniform vec3 deep_color : source_color = vec3(0.32, 0.0, 0.0);

void fragment() {
	// distance to the nearest left / right and top / bottom edge in view heights: the band is equally wide on
	// every side at any aspect ratio and window size
	float dx = min(UV.x, 1.0 - UV.x) * aspect;
	float dy = min(UV.y, 1.0 - UV.y);
	float w = mix(0.13, 0.36, intensity);
	float ex = 1.0 - smoothstep(0.0, w, dx);
	float ey = 1.0 - smoothstep(0.0, w, dy);
	float v = 1.0 - (1.0 - ex) * (1.0 - ey);  // corners get both edges: darker
	v = v * v * (3.0 - 2.0 * v);
	vec3 c = mix(edge_color, deep_color, clamp(v * v * 0.8, 0.0, 1.0));
	COLOR = vec4(c, v * intensity * 0.78);
}
