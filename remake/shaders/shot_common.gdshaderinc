// Shared vertex helpers of the shot effect shaders (scripts/fx/shot_fx.gd). The puffs, streaks and strands are
// MultiMesh instances of a 1 x 1 quad: MODEL_MATRIX[3] = the instance's world position, length(MODEL_MATRIX[0]) =
// its size (billboards) or width (axial quads), MODEL_MATRIX[1] = an axial quad's axis (direction x length).
// INSTANCE_CUSTOM: x = rotation (rad), y = age (0..1 of its life), z = energy, w = mode + seed (fraction).
// All of them are additive or alpha blended with no depth write (no depth prepass), so reading MODEL_MATRIX in
// vertex() is safe here (README shader rule); the shaders use skip_vertex_transform (VERTEX in view space).

// A camera-facing quad turned by `ang`, in view space.
vec3 shot_billboard(vec3 v, mat4 model, mat4 view, float ang) {
	float sc = length(model[0].xyz);
	mat2 rot = mat2(vec2(cos(ang), -sin(ang)), vec2(sin(ang), cos(ang)));
	vec2 xy = rot * v.xy * sc;
	return (view * vec4(model[3].xyz, 1.0)).xyz + vec3(xy, 0.0);
}

// A quad stretched along MODEL_MATRIX[1] (y -0.5 = tail, +0.5 = head), turned about that axis to face the camera.
vec3 shot_axial(vec3 v, mat4 model, mat4 view, mat4 inv_view) {
	vec3 pos = model[3].xyz;
	vec3 axis = model[1].xyz;
	float width = length(model[0].xyz);
	vec3 to_cam = inv_view[3].xyz - pos;
	vec3 side = cross(axis, to_cam);
	side = length(side) > 1e-7 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	vec3 w = pos + side * v.x * width + axis * v.y;
	return (view * vec4(w, 1.0)).xyz;
}

// Depth fade against the opaque scene (soft particles): 0 where the quad meets a surface, 1 `soft` metres in front.
float shot_soft(sampler2D depth_tex, vec2 screen_uv, mat4 inv_proj, float view_z, float soft) {
	float depth = textureLod(depth_tex, screen_uv, 0.0).r;
	vec4 world = inv_proj * vec4(screen_uv * 2.0 - 1.0, depth, 1.0);
	world.xyz /= world.w;
	return clamp((view_z - world.z) / soft, 0.0, 1.0);
}
