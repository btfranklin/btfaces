shader_type spatial;
render_mode cull_disabled;
#include "pose.gdshaderinc"

uniform int detail = 0;
uniform float back_depth = 0.;
uniform mat4 chest;
uniform float pack_depth = 0.;
uniform bool loose = false;
uniform vec3 bend[42];

// A single opaque surface supports both the fitted foundation and tapered
// locks. Filter the fine highlights across a strand as it shrinks.
void vertex() {
	float trailing = smoothstep(.043, .154, -VERTEX.y);
	bool guided = loose && UV2.x > .5;
	if (guided) {
		float u = 6.0 * UV2.y;
		int j = min(5, int(u));
		int base = (int(UV2.x) - 1) * 7 + j;
		VERTEX += mix(bend[base], bend[base+1], u - float(j));
	}
	if (moving) turn_head(VERTEX, NORMAL);
	if (back_depth > 0. && UV.y > 1.5 && (guided || trailing > 0.)) {
		// Keep the free lengths behind the shoulders. Preserve depth between
		// layers, including the wave, as the hair approaches the shirt.
		vec3 offset = transpose(mat3(chest)) * (VERTEX - chest[3].xyz);
		float weight = trailing * smoothstep(-.144, .002, -offset.y);
		float back = back_depth + .042 + offset.z * .27;
		if (guided) {
			// Keep the outer strands of a bundle clear of the rolled blanket.
			float pack = pack_depth * (1. - smoothstep(.132, .205, abs(offset.x)));
			back = back_depth + .012 + pack;
			weight = smoothstep(0., .35, UV2.y) * (1. - smoothstep(.02, .12, offset.y));
			if (UV2.x < 4.5) {
				// Loose sections follow the rounded shoulder before the back
				// reaches its full depth. Leave cheek-length tips alone.
				weight = smoothstep(0., .42, UV2.y) * (1. - smoothstep(-.058, .091, offset.y));
				back -= .038 * smoothstep(-.085, .055, offset.y);
			}
		}
		float push = max(0., back - offset.z);
		VERTEX += chest[2].xyz * weight * push;
	}
}

void fragment() {
	vec3 pigment = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	if (UV.y < -1.0 && UV.x > -9.0) discard;
	if (detail >= 2) {
		// Only the baked flow and interpolated envelope normals survive.
		pigment *= UV.y > 1.5 ? .81 + .15 * smoothstep(2., 2.45, UV.y) : 1.;
	} else if (UV.y < -1.0) {
		if (UV.y < -20.) {
			float band = UV.y + .2 * UV.x + .9 * sin(UV.x * .19);
			float fade = 1. - smoothstep(2., 8., fwidth(band));
			pigment *= 1. + fade * (.048 * sin(.82 * band) + .026 * cos(1.32 * band));
		}
	} else {
		float u = UV.x + .035 * sin(UV.y * 7.0 + UV.x * 1.6);
		float strength = 1.0 - smoothstep(.035, .20, fwidth(u));
		float fiber = sin(33.0 * u) + sin(12.0 * u) + sin(49.0 * u);
		if (UV.y > 1.5) {
			pigment *= .72 + .25 * smoothstep(2.0, 2.4, UV.y);
			strength *= .72;
			if (detail == 0) {
				// The direction of constant U follows each lock in view space.
				// Vary the normal across fibers and soften the grazing highlight.
				vec3 axis = dFdx(VERTEX) * dFdy(UV.x) - dFdy(VERTEX) * dFdx(UV.x);
				axis *= inversesqrt(max(1e-18, dot(axis, axis)));
				vec3 across = cross(axis, NORMAL);
				NORMAL = normalize(NORMAL + across * (.093 * strength * fiber));
				float sheen = 1. - abs(dot(axis, VIEW));
				pigment += vec3(.043, .042, .041) * pow(max(0., sheen), 4.) * (.6 + .4 * strength);
			}
		}
		pigment *= (.47 + .51 * smoothstep(.0, .66, UV.y)) * (1.0 + .145 * strength * fiber);
	}
	ALBEDO = pigment;
	ROUGHNESS = .72;
	SPECULAR = .18;
}
