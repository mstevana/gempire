// Talking-head eyeball (scripts/art/heads_kit.gd eye mesh: unit-ish sphere, looking down +Z, cornea bulge).
// Procedural sclera (veins, pink corners), iris (radial fibres, crypts, collarette, limbal ring) seen through
// the cornea with a parallax offset, pupil size per instance (fear dilates). Wet, glossy.
// Alien options (per instance): `sclera` colour (dark = no whites), `iris_size` (0.47 human .. 0.95 = the
// iris fills the eye), `slit` (0 round .. 1 thin slit pupil), `slit_h` (1 = horizontal slit), `glow`.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float eye_radius = 0.0115;
instance uniform float iris_size = 0.47;   // iris radius, fraction of the eye radius (in the xy plane)
uniform float iris_depth = 0.12;      // parallax depth (fraction of radius)
instance uniform vec3 iris_color : source_color = vec3(0.25, 0.42, 0.68);
instance uniform vec3 iris_color2 : source_color = vec3(0.55, 0.45, 0.25);   // inner ring (collarette)
instance uniform float pupil = 0.36;   // pupil radius as a fraction of the iris radius
instance uniform vec3 sclera : source_color = vec3(0.86, 0.84, 0.8);
instance uniform float slit = 0.0;
instance uniform float slit_h = 0.0;
instance uniform float glow = 0.0;

varying vec3 v_obj;

// vertex() stays position-only (plus a copy of VERTEX): the object-space view direction is derived in
// fragment(), since a varying computed from MODEL_MATRIX here makes the depth prepass and the colour pass
// compile the position differently and the eye z-fights itself (worst at the heads' x66 scale).
void vertex() {
	v_obj = VERTEX / eye_radius;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec3 o = v_obj;
	// parallax: refract the view ray to the (recessed, flat) iris plane
	vec3 w_frag = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 vd = normalize(inverse(mat3(MODEL_MATRIX)) * (w_frag - CAMERA_POSITION_WORLD));
	float iris_radius = iris_size;
	float plane_z = sqrt(max(1.0 - iris_radius * iris_radius, 0.0)) - iris_depth;
	vec2 ip = o.xy;
	if (o.z > plane_z && vd.z < -0.05) {
		float t = (o.z - plane_z) / -vd.z;
		ip = o.xy + vd.xy * t * 0.6;
	}
	float r = length(ip) / iris_radius;       // 0 centre .. 1 limbus
	float ang = atan(ip.y, ip.x);
	// sclera
	vec3 sc = sclera;
	float human = step(0.6, dot(sclera, vec3(0.333)));
	float side = abs(o.x);
	sc = mix(sc, vec3(0.9, 0.62, 0.58), smoothstep(0.55, 0.98, side) * 0.55 * human);
	float vein = texture(noise_tex, vec2(ang * 0.35, length(o.xy) * 0.9)).a;
	sc = mix(sc, vec3(0.75, 0.25, 0.22), smoothstep(0.62, 0.9, vein) * smoothstep(0.45, 0.95, length(o.xy)) * 0.5 * human);
	sc *= mix(1.0, 0.75 + 0.5 * vein, 1.0 - human);
	sc *= mix(1.0, 0.72, smoothstep(0.0, -0.9, o.z));   // back of the ball is in shadow anyway
	// iris
	float fib = texture(noise_tex, vec2(ang / 6.2831 * 9.0, r * 0.35)).g;
	float fib2 = texture(noise_tex, vec2(ang / 6.2831 * 23.0 + 0.3, r * 0.8)).g;
	float crypt = texture(noise_tex, vec2(ang / 6.2831 * 5.0, r * 0.6 + 0.2)).b;
	vec3 ic = mix(iris_color2, iris_color, smoothstep(pupil + 0.1, pupil + 0.38, r));
	ic *= 0.72 + 0.55 * fib * fib2;
	ic *= mix(0.6, 1.0, smoothstep(0.25, 0.6, crypt));
	ic = mix(ic, ic * 0.35, smoothstep(0.78, 0.98, r));            // limbal ring
	ic = mix(ic, ic * 1.25, smoothstep(0.1, 0.0, abs(r - (pupil + 0.18))) * 0.6);   // collarette ridge
	// pupil: round, or an ellipse squeezed into a slit (vertical, or horizontal with slit_h)
	vec2 q = ip / iris_radius;
	q = mix(q, q.yx, slit_h);
	float pw = pupil * mix(1.0, 0.28, slit);
	float ph = min(pupil * mix(1.0, 2.3, slit), 0.98);
	float pd = length(vec2(q.x / pw, q.y / ph));      // < 1 inside the pupil
	float pr = 1.0 + 0.03 * sin(ang * 7.0) * (1.0 - slit);
	vec3 pc = vec3(0.012);
	vec3 col = r < 1.0 ? ic : sc;
	// soft edges
	col = mix(col, sc, smoothstep(0.97, 1.05, r) * float(r >= 1.0 || r > 0.97));
	float pin = 1.0 - smoothstep(pr - 0.08, pr + 0.08, pd);
	col = mix(col, pc, pin);
	// upper lid shadow band (the lids also cast real shadows)
	col *= mix(1.0, 0.55, smoothstep(0.25, 0.75, o.y));
	ALBEDO = col;
	EMISSION = col * glow * (1.0 - pin) * step(r, 1.0);
	ROUGHNESS = 0.04;
	SPECULAR = 0.6;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.02;
}
