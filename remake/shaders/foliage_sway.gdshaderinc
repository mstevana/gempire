// Galactic Empire remake: the foliage wind sway, shared by foliage.gdshader and foliage_outline.gdshader (the
// FX outline shell of foliage surfaces, so the outline sways with the leaves; see art/README.md "FX tint").
// COLOR.a = flex (0 at the rooted base, 1 at the free tip). The phase comes from the world position, so
// neighbouring plants don't sway in lock-step; both shaders must call this with the same inputs.
uniform float sway = 0.08;          // metres at flex = 1
uniform float sway_speed = 1.3;

// Model-space offset of vertex `v` (flex `flex`) of an instance with transform `model` at time `t`.
vec3 foliage_sway(vec3 v, float flex, mat4 model, float t) {
	vec3 wp = (model * vec4(v, 1.0)).xyz;
	float ph = dot(wp, vec3(0.37, 0.0, 0.23));
	float f = flex * flex;
	vec3 wind = vec3(sin(t * sway_speed + ph), 0.0, cos(t * sway_speed * 0.83 + ph * 1.3) * 0.6);
	wind += vec3(sin(t * 4.1 + ph * 5.0), sin(t * 3.3 + ph * 4.0) * 0.4, 0.0) * 0.25;
	return (inverse(mat3(model)) * wind) * sway * f;
}
