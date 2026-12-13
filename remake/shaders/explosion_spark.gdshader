// Explosion sparks (scripts/fx/explosion.gd): additive streaks stretched along the particle's velocity
// (ParticleProcessMaterial align_y: the particle's Y axis is its velocity, its length the streak length),
// turned about that axis to face the camera; white-hot cooling to orange over the life (INSTANCE_CUSTOM.y).
// Additive, no depth write: no depth prepass, so the MODEL_MATRIX use in vertex() is safe here.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, shadows_disabled, unshaded, skip_vertex_transform;
#include "res://shaders/explosion_common.gdshaderinc"

uniform float width = 0.045;

varying float v_age;

void vertex() {
	v_age = INSTANCE_CUSTOM.y;
	vec3 pos = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[1].xyz;
	float len = max(length(axis), 1e-4);
	axis /= len;
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - pos;
	vec3 side = cross(axis, to_cam);
	side = length(side) > 1e-5 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	vec3 w = pos + side * VERTEX.x * width * 2.0 + axis * VERTEX.y * len;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.8, UV.y);
	float t = clamp(1.0 - v_age * 1.1, 0.0, 1.0);
	ALBEDO = ex_heat(0.45 + 0.55 * t) * (2.0 + 9.0 * t) * across * along * COLOR.a;
}
