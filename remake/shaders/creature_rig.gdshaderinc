// Galactic Empire remake: the bone-less creature rig (see art/README.md "Animals"), shared by
// creature.gdshader and creature_outline.gdshader (the FX outline shell, so it follows the pose).
// Instance uniform slots are explicit (0..8) so every material on the animal's Detail node, the outline
// overlay included, reads the same per-instance values; fx_tint is slot 15.
// ---- rig (shared frame of every animal part, metres; see art/README.md "Animals")
uniform vec3 neck_pivot = vec3(-0.4375, 1.3125, 0.0);   // (-7, 21, 0) original units
uniform vec3 hip_pivot = vec3(0.0, 0.75, 0.40625);      // (0, 12, +-6.5), z sign = side
instance uniform float gait_phase : instance_index(0) = 0.0;    // walk cycles (1 = one full stride)
instance uniform float gait_amount : instance_index(1) = 0.0;   // 0 idle .. 1 full stride
instance uniform float tuck : instance_index(2) = 0.0;          // hop legs: -0.5 pushed off .. 0 standing .. 1 tucked
instance uniform float flap_phase : instance_index(3) = 0.0;    // wing cycles
instance uniform float flap_amount : instance_index(4) = 0.0;   // 0 folded/gliding .. 1 full flap
instance uniform float head_dip : instance_index(5) = 0.0;      // radians about the neck, + = nose down
instance uniform float jaw_open : instance_index(6) = 0.0;      // 0..1
instance uniform float idle_amount : instance_index(7) = 1.0;   // 0 = frozen (dead / paralysed)
instance uniform float seed : instance_index(8) = 0.0;

// RIG CODES (CUSTOM0.w)
const int C_BODY = 0;       // breathing about pivot (weight = COLOR.a)
const int C_HEAD = 1;       // rigid head: dip / look / nod about neck_pivot
const int C_JAW = 2;        // jaw hinge at pivot, then head
const int C_HEAD_FLEX = 3;  // ears, fins, trunk: flutter about pivot, then head
const int C_LEG = 4;        // walking thigh: swings about hip_pivot (z by side)
const int C_SHIN = 5;       // walking shin + foot: knee at pivot, then thigh
const int C_WING = 6;       // wing: flaps about X at pivot, tip lags with weight
const int C_TAIL = 7;       // tail: sways about pivot with weight
const int C_STATIC = 8;
const int C_BODY_FLEX = 9;  // sails, spines on the body: flutter about pivot
const int C_HOP_THIGH = 10; // hopping thigh: about X at hip
const int C_HOP_SHIN = 11;  // hopping shin + foot: about X at knee pivot, then thigh
const int C_HEAD_PULSE = 12;// throat sacs, gills: swell about pivot, then head


mat3 rot_axis(vec3 a, float ang) {
	float c = cos(ang);
	float s = sin(ang);
	float t = 1.0 - c;
	return mat3(
		vec3(c + t * a.x * a.x, t * a.x * a.y + s * a.z, t * a.x * a.z - s * a.y),
		vec3(t * a.x * a.y - s * a.z, c + t * a.y * a.y, t * a.y * a.z + s * a.x),
		vec3(t * a.x * a.z + s * a.y, t * a.y * a.z - s * a.x, c + t * a.z * a.z));
}

void rot_about(inout vec3 p, inout mat3 R, vec3 piv, vec3 axis, float ang) {
	mat3 M = rot_axis(axis, ang);
	p = piv + M * (p - piv);
	R = M * R;
}


void head_xf(inout vec3 p, inout mat3 R, float t, float ph) {
	float idle = idle_amount;
	// look around (slow, two incommensurate sines), nod with the steps, dip = original TETE frame B
	float look = idle * (0.28 * sin(t * 0.31) * sin(t * 0.13 + 1.3) + 0.05 * sin(t * 1.1));
	float nod = gait_amount * 0.07 * sin(ph * 2.0) + idle * 0.035 * sin(t * 0.7);
	rot_about(p, R, neck_pivot, vec3(0.0, 0.0, 1.0), head_dip + nod);
	rot_about(p, R, neck_pivot, vec3(0.0, 1.0, 0.0), look);
}

void leg_xf(inout vec3 p, inout mat3 R, float side, float ph) {
	float a = gait_amount * 0.42 * sin(ph + (side > 0.0 ? PI : 0.0));
	rot_about(p, R, vec3(hip_pivot.xy, hip_pivot.z * side), vec3(0.0, 0.0, 1.0), a);
}

void hop_thigh_xf(inout vec3 p, inout mat3 R, float side) {
	rot_about(p, R, vec3(hip_pivot.xy, hip_pivot.z * side), vec3(1.0, 0.0, 0.0), -side * tuck * 0.55);
}

// Poses a rest-pose vertex `p` (model space, metres) of rig channel `c0` (CUSTOM0: pivot xyz, code w) with
// flex weight `w` (COLOR.a) at rig time `t` (TIME + seed * 37). Returns the rotation for its normal.
mat3 creature_pose(inout vec3 p, vec4 c0, float w, float t) {
	mat3 R = mat3(1.0);
	int code = int(c0.w + 0.5);
	vec3 piv = c0.xyz;
	float idle = idle_amount;
	float side = piv.z >= 0.0 ? 1.0 : -1.0;
	if (code == C_LEG || code == C_HOP_THIGH || code == C_WING) {
		side = p.z >= 0.0 ? 1.0 : -1.0;
	}
	float ph = gait_phase * TAU;
	float breath = idle * sin(t * (1.7 + gait_amount * 1.5));

	if (code == C_BODY) {
		p = piv + (p - piv) * (1.0 + 0.022 * w * breath);
	} else if (code == C_HEAD) {
		head_xf(p, R, t, ph);
	} else if (code == C_JAW) {
		float open = clamp(jaw_open + idle * 0.08 * (0.5 + 0.5 * sin(t * 0.83)), 0.0, 1.0);
		rot_about(p, R, piv, vec3(0.0, 0.0, 1.0), open * 0.55);
		head_xf(p, R, t, ph);
	} else if (code == C_HEAD_FLEX) {
		float f = w * (idle * 0.16 * sin(t * 2.3 + piv.x * 11.0 + piv.z * 7.0) + gait_amount * 0.1 * sin(ph * 2.0 - w));
		rot_about(p, R, piv, vec3(1.0, 0.0, 0.0), f * side);
		rot_about(p, R, piv, vec3(0.0, 0.0, 1.0), f * 0.6);
		head_xf(p, R, t, ph);
	} else if (code == C_HEAD_PULSE) {
		float s = 1.0 + w * (0.09 * (0.5 + 0.5 * breath) + 0.12 * jaw_open);
		p = piv + (p - piv) * s;
		head_xf(p, R, t, ph);
	} else if (code == C_LEG) {
		leg_xf(p, R, side, ph);
	} else if (code == C_SHIN) {
		float bend = gait_amount * 0.75 * max(0.0, -cos(ph + (side > 0.0 ? PI : 0.0)));
		rot_about(p, R, piv, vec3(0.0, 0.0, 1.0), bend);
		leg_xf(p, R, side, ph);
	} else if (code == C_WING) {
		// rest pose = the original AILES02 key (wings up); the downstroke reaches AILES01 (wings down)
		float fp = flap_phase * TAU - w * 0.7;             // the tip lags behind the root
		float a = mix(0.5 + idle * 0.05 * sin(t * 1.3), 0.66 * (1.0 + sin(fp)), flap_amount);
		a *= 1.0 + 0.2 * w;
		rot_about(p, R, piv, vec3(1.0, 0.0, 0.0), side * a);
	} else if (code == C_TAIL) {
		float sway = w * (idle * 0.22 * sin(t * 1.1) + gait_amount * 0.2 * sin(ph - w * 1.5));
		rot_about(p, R, piv, vec3(0.0, 1.0, 0.0), sway);
		rot_about(p, R, piv, vec3(0.0, 0.0, 1.0), w * idle * 0.06 * sin(t * 0.8 + 1.0));
	} else if (code == C_BODY_FLEX) {
		float f = w * (idle * 0.1 * sin(t * 2.0 + piv.x * 9.0) + gait_amount * 0.08 * sin(ph * 2.0));
		rot_about(p, R, piv, vec3(1.0, 0.0, 0.0), f);
	} else if (code == C_HOP_THIGH) {
		hop_thigh_xf(p, R, side);
	} else if (code == C_HOP_SHIN) {
		rot_about(p, R, piv, vec3(1.0, 0.0, 0.0), side * tuck * 1.05);
		hop_thigh_xf(p, R, side);
	}

	// whole-body motion: step bob and roll, hover bob for flyers
	if (code != C_STATIC) {
		float bob = gait_amount * 0.025 * (abs(cos(ph)) - 0.6);
		bob += flap_amount * 0.05 * sin(flap_phase * TAU - 1.2);
		p.y += bob;
		float roll = gait_amount * 0.035 * sin(ph);
		rot_about(p, R, vec3(0.0, 0.75, 0.0), vec3(1.0, 0.0, 0.0), roll);
	}
	return R;
}
