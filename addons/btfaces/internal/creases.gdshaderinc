// Reference millimeters. Pairs follow CREASE_REGIONS in left/right order.
uniform vec4 crease_path[14]; // displacement, bend, reach, spacing
uniform vec4 crease_depth[14]; // fork, phase, history, expression gain

float pressure(vec4 depth, float action) {
	return min(1.28, depth.z + (moving ? action * depth.w : 0.));
}

// A shallow channel tapers along its length. Widen its footprint when
// viewed obliquely and attenuate its contrast by the same ratio.
float channel(float t, float d, float width, float pixel) {
	float r = sqrt(width * width + .22 * pixel * pixel);
	float f = d / r;
	float taper = 1. - smoothstep(.23, 1., abs(t));
	return taper * width / r * (.72 * exp(-f*f) + .28 * exp(-.25*f*f));
}

float fork_line(float t, float d, vec4 depth, float pixel) {
	float split = t - (.12 + .28 * depth.x);
	float offset = (depth.x < .5 ? -1. : 1.) * split * (3. + 4. * depth.x);
	return smoothstep(.0, .24, split) * abs(depth.x - .5) * channel((t - .55) * 2.7, d + offset, .51, pixel);
}

float forehead_paths(vec3 p, float jitter, float pixel) {
	// Cross the centre continuously. Outer ends follow each brow independently.
	float side = smoothstep(-13., 13., p.x);
	vec4 a = mix(crease_path[0], crease_path[1], side);
	vec4 b = mix(crease_depth[0], crease_depth[1], side);
	float t = p.x / (50. * a.z);
	float arch = (4.2 - 4.8 * a.y) * t*t - 1.55 * sin(4.2 * t + b.y);
	arch += .53 * sin(t * 9. - b.y) + .42 * cos(t * 15. + 3. * a.x);
	float d = p.y - 37. - 4. * a.x + arch + 1.45 * jitter;
	float upper = d - 7.9 * a.w + 2.4 * t + .9 * cos(t * 6. + b.y);
	float lower = d + 6.5 * a.w - 1.9 * t*t - 1.2 * sin(t * 5. + b.y);
	float line = channel(t, d, .93, pixel) + fork_line(abs(t), d, b, pixel);
	line += (.53 + .38 * b.x) * channel(.83 * t + .13, upper, .76, pixel);
	line += (.87 - .37 * b.x) * channel(1.27 * t - .18, lower, .72, pixel);
	line += .54 * b.x * channel(1.82*t + .43, upper - 4.5 - t * 4., .6, pixel);
	return 1.33 * line * pressure(b, max(0., brow_pose.x)) * smoothstep(18., 27., p.y);
}

float furrows(vec2 q, int side, float jitter, float pixel) {
	vec4 a = crease_path[2 + side], b = crease_depth[2 + side];
	float t = (q.y - 14. - 2.8 * a.x) / (11.5 * a.z);
	float d = q.x - 4.9 * a.w - (1.7 + a.y) * t - 2.3 * a.y * t*t + .55 * cos(t*3.2 + b.y) + jitter;
	float line = channel(t, d, 1.29, pixel) + fork_line(t, d, b, pixel);
	return .79 * line * pressure(b, brow_pose.y) * smoothstep(0., 2., q.x);
}

float orbit_paths(vec2 q, int side, float jitter, float pixel) {
	float lid = side == 0 ? eye_pose.x : eye_pose.y;
	float squint = min(1., 1.35 * lid + .83 * brow_pose.z);
	vec4 a = crease_path[4 + side], b = crease_depth[4 + side];
	float x = q.x - 41.;
	float t = (x - 8.6 * a.z) / (12. * a.z);
	float d = q.y + 1.6 - a.x * 2. + x * (.1 + .17 * a.y) + .9 * a.y * t*t + jitter;
	float fan = channel(t, d, .74, pixel) + fork_line(t, d, b, pixel);
	fan += (.37 + .51 * b.x) * channel(t * 1.12 - .12, d - (.38 * x + 1.2) * a.w, .53, pixel);
	fan += (.88 - .32 * b.x) * channel(.88 * t, d + (.34 * x + 1.8) * a.w + .65 * sin(t * 4. + b.y), .7, pixel);
	float spray = channel(.97 * t - .1, d + (.66 * x + 3.1) * a.w + .7 * cos(b.y + 3. * t), .57, pixel);
	fan += (.31 + .61 * b.x) * spray;
	fan *= pressure(b, squint) * smoothstep(42., 46., q.x);
	a = crease_path[6 + side];
	b = crease_depth[6 + side];
	t = (q.x - 32.) / (19. * a.z);
	d = q.y + 12. - 1.9 * a.x - (.013 + .005 * a.y) * (q.x-30.) * (q.x-30.) + jitter;
	float lid_line = channel(t, d, .77, pixel) + fork_line(t, d, b, pixel);
	lid_line += .60 * channel(t * 1.25 - .25, d + 3.8 * a.w - 1.1*t, .52, pixel);
	return 1.39 * fan + .98 * lid_line * pressure(b, squint) * (1. - smoothstep(-9., -6., q.y));
}

// Use the same centre lines for the broad hollow and the fine channel.
// One contribution per fold keeps the shadow aligned at every level.
vec2 mouth_paths(vec2 q, int side, float jitter, float pixel) {
	vec4 a = crease_path[8 + side], b = crease_depth[8 + side];
	float t = (-q.y - 53.) / (22. * a.z);
	float d = q.x - 19.5 + .38 * (q.y + 40.) - a.x * 1.4 + (2.8 + a.y) * t*t + jitter*.73;
	float weight = pressure(b, max(0., mouth_pose.x)) * smoothstep(15., 19., q.x);
	float shadow = weight * channel(t, d, 3.7 * a.w, 0.);
	float line = 0.;
	if (detail_level == 0) line = .59 * weight * (channel(t, d, 1.28, pixel) + fork_line(t, d, b, pixel));
	a = crease_path[10 + side];
	b = crease_depth[10 + side];
	t = (-q.y - 79.) / (15. * a.z);
	d = q.x - 26. + .15 * (q.y + 70.) - a.x * 2. - a.y * 2.4 * t*t + jitter;
	weight = pressure(b, max(0., -mouth_pose.x)) * smoothstep(20., 25., q.x);
	shadow += .7 * weight * channel(t, d, 3.3 * a.w, 0.);
	if (detail_level == 0) line += .57 * weight * (channel(t, d, .93, pixel) + fork_line(t, d, b, pixel));
	return vec2(line, shadow);
}

float lip_paths(vec2 q, int side, float jitter, float pixel) {
	vec4 a = crease_path[12 + side], b = crease_depth[12 + side];
	float t = (q.y + 56.) / (7.5 * a.z);
	float d = q.x - 10. - a.x * 2. + a.y * t * 1.8 + jitter;
	float line = channel(t, d, .49, pixel) + fork_line(t, d, b, pixel);
	line += .65 * channel(t * 1.31 - .18, d - a.w * 5.5 + t, .46, pixel);
	line += .6 * channel((q.y + 80.) / (6.2 * a.z), q.x - 8. + 1.9*a.x + jitter, .52, pixel);
	return line * pressure(b, mouth_pose.y) * smoothstep(2., 5., q.x);
}
