// All distances except the final parent-space transform are millimeters.
uniform bool moving = false;
uniform mat4 head_turn;
uniform vec3 eye_left;
uniform vec3 eye_right;
uniform vec4 eye_pose; // left closure, right closure, horizontal and vertical gaze
uniform vec3 brow_pose; // elevation, medial pinch, cheek elevation
uniform vec3 mouth_pose; // corners, press, jaw

void turn_head(inout vec3 p, inout vec3 n) {
	p = (head_turn * vec4(p, 1.0)).xyz;
	n = mat3(head_turn) * n;
}

vec3 hinge(vec3 p, float angle) {
	float c = cos(angle), s = sin(angle);
	return vec3(p.x, c*p.y - s*p.z, s*p.y + c*p.z);
}

vec3 open_jaw(vec3 p, float weight) {
	vec3 pivot = vec3(0., -32., 48.);
	float angle = -.108 * mouth_pose.z * (1. - .75 * mouth_pose.y) * weight;
	return pivot + hinge(p - pivot, angle);
}

float falloff(vec2 d) {
	return exp(-dot(d,d));
}

// Both the skin and its attached hairs evaluate the same reference-space
// muscle fields. Limit the jaw hinge to the mandible and the lower lip.
vec3 expression(vec3 q, vec3 p, float lip_side) {
	float x = abs(q.x), y = q.y, side = sign(q.x);
	float front = 1. - smoothstep(15., 49., q.z);
	vec3 offset = vec3(0.);
	if (y > 3.) {
		float arch = falloff(vec2((x - 30.) / 23., (y - 17.) / 14.)) * smoothstep(5., 14., y);
		float pinch = brow_pose.y * arch * (1. - smoothstep(15., 39., x));
		offset = vec3(-side * 3.3 * pinch * smoothstep(0., 12., x),
				brow_pose.x * 5.4 * arch - 3.5 * pinch, -1.4 * pinch);
	}
	if (y < -5.) {
		float cheek = brow_pose.z * falloff(vec2((x - 37.) / 21., (y + 29.) / 19.)) * smoothstep(7., 18., -y);
		offset += vec3(0., 3.6, -2.1) * cheek;
		float corner = falloff(vec2((x - 24.) / 18., (y + 68.) / 21.)) * smoothstep(0., 19., x);
		float smile = mouth_pose.x;
		if (smile > 0.) {
			// A broad center and an upward arc at the corners. Lifting
			// the inner lip flanks independently makes a pointed smile.
			float span = min(x / 26., 1.);
			float arc = smoothstep(.08, 1., span) * (.17 + .83 * span);
			float mouth = falloff(vec2(max(x - 27., 0.) / 17., (y + 69.) / 20.));
			offset += vec3(side * span * 6.1, 1.6 + 8.7 * arc + .75 * exp(-x*x / 43.),
					1.0 + 2.4 * arc) * mouth * smile;
		} else {
			offset += vec3(side * 5., 5.8, 2.6) * corner * smile;
		}
		float lip = (1. - smoothstep(11., 21., x)) * (1. - smoothstep(5., 11., abs(y + 69.))) * smoothstep(15., 22., -q.z);
		float lower = lip_side >= 0. ? lip_side : smoothstep(63., 75., -y);
		float jaw = mix(smoothstep(56., 97., -y), lower, lip);
		offset += (open_jaw(p, jaw) - p) * smoothstep(-146., -111., y);
		offset.y += lip * ((lower - .5) * 2.4 * mouth_pose.y + (1. - lower) * max(smile, 0.) * .9);
		offset.z += lip * mouth_pose.y * .9;
	}
	return offset * front;
}

// Closed rim anchors are fitted to the actual generated globe. A forward
// arc during descent clears the corneal bulge at intermediate closures.
vec3 lid_motion(vec3 binding, float blink) {
	float follow = binding.z * eye_pose.w * (1. - blink);
	// Cheek lift narrows the eyes from below. Release at full closure
	// so both edges still meet on their fitted seam.
	float squint = brow_pose.z * binding.z * (1. - blink);
	float lift = mix(-.7, 1.6, smoothstep(-2., .6, binding.x)) * squint;
	return vec3(0., binding.x * blink + follow * 1.55 + lift,
			binding.y * blink - abs(binding.x) * .29 * blink * (1. - blink) - .55 * abs(follow) - .45 * abs(lift));
}

void pose_skin(inout vec3 position, inout vec3 normal, vec3 q, vec3 lid) {
	vec3 p = position * 1000.;
	float lip_side = lid.z < 0. ? lid.x : -1.;
	vec3 d = expression(q, p, lip_side);
	// Transport the normal by the local inverse transpose to first order.
	vec3 dx = expression(q + vec3(.5,0.,0.), p + vec3(.5,0.,0.), lip_side) - d;
	vec3 dy = expression(q + vec3(0.,.5,0.), p + vec3(0.,.5,0.), lip_side) - d;
	vec3 dz = expression(q + vec3(0.,0.,.5), p + vec3(0.,0.,.5), lip_side) - d;
	normal = normalize(normal - 2. * vec3(dot(dx,normal),dot(dy,normal),dot(dz,normal)));
	if (lid.z > 0.) {
		float blink = p.x < 0. ? eye_pose.x : eye_pose.y;
		vec3 center = p.x < 0. ? eye_left : eye_right;
		d += lid_motion(lid, blink);
		normal = normalize(mix(normal, normalize(p + d - center), blink * lid.z * .87));
	}
	position += d * .001;
	turn_head(position, normal);
}
