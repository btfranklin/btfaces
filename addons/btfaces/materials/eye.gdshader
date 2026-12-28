shader_type spatial;
uniform int detail_level = 0;
#include "../internal/pose.gdshaderinc"

// Both slots use the same projected coordinates, in iris radii.
uniform vec3 iris : source_color = vec3(0.36, 0.245, 0.16);

void vertex() {
	if (moving) {
		vec3 center = (VERTEX.x < 0. ? eye_left : eye_right) * .001;
		float yaw = eye_pose.z * .26;
		float c = cos(yaw), s = sin(yaw);
		mat3 turn = mat3(vec3(c,0.,-s), vec3(0.,1.,0.), vec3(s,0.,c));
		VERTEX = center + turn * hinge(VERTEX - center, eye_pose.w * .19);
		NORMAL = turn * hinge(NORMAL, eye_pose.w * .19);
		turn_head(VERTEX, NORMAL);
	}
}

void fragment() {
	float radius = length(UV);
	float pixel = max(fwidth(radius), 0.002);
	float iris_mask = 1.0 - smoothstep(0.96 - pixel, 1.04 + pixel, radius);
	// Parallax inside the cornea. The limbus stays attached to its rim.
	vec2 p = UV - VIEW.xy * 0.12 * max(0.0, 1.0 - radius);
	float r = length(p);
	float fiber = 0., rays = 0., fine = 0.;
	if (detail_level == 0) {
		float angle = atan(p.y, p.x + 0.00001);
		fine = 1.0 - smoothstep(0.025, 0.13, pixel);
		fiber = sin(angle * 46.0 + sin(angle * 13.0) * 3.0 + 4.0 * r);
		rays = sin(angle * 102.0 + fiber * 2.0);
	}
	vec3 pigment = iris * (1.05 + fine * (0.19 * fiber + 0.10 * rays));
	pigment *= 1.0 - 0.66 * smoothstep(0.75, 1.01, radius);
	pigment = mix(vec3(0.018, 0.012, 0.011), pigment, smoothstep(0.38 - pixel, 0.42 + pixel, r));
	float edge = smoothstep(1.25, 2.35, abs(UV.x));
	vec3 white = mix(vec3(0.68, 0.655, 0.605), vec3(0.58, 0.36, 0.31), edge);
	// The upper lid shades the eye. Only the scene lights supply highlights.
	float shade = 1.0 - 0.48 * smoothstep(-0.12, 0.90, UV.y);
	shade *= 1.0 - 0.21 * smoothstep(0.9, 2.15, abs(UV.x));
	ALBEDO = mix(white, pigment, iris_mask) * shade;
	ROUGHNESS = mix(0.27, 0.16, iris_mask) + 0.13 * (1.0 - fine);
	SPECULAR = 0.53;
}
