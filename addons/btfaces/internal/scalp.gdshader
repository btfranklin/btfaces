shader_type spatial;
render_mode cull_disabled;
#include "pose.gdshaderinc"

// A single opaque surface supports both the fitted foundation and tapered
// locks. Filter the fine highlights across a strand as it shrinks.
void vertex() {
	if (moving) turn_head(VERTEX, NORMAL);
}

void fragment() {
	vec3 pigment = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	float u = UV.x + .035 * sin(UV.y * 7.0 + UV.x * 1.6);
	float texture_strength = 1.0 - smoothstep(.035, .20, fwidth(u));
	if (UV.y < -1.0) {
		if (UV.x > -9.0) discard;
		if (UV.y < -20.) {
			// Filter the broader clump shadows as the foundation replaces
			// separate locks. The full-detail mesh uses UV.y == -2.
			float band = UV.y + .2 * UV.x + .9 * sin(UV.x * .19);
			float fade = 1. - smoothstep(2., 8., fwidth(band));
			pigment *= 1. + fade * (.048 * sin(.82 * band) + .026 * cos(1.32 * band));
		}
	} else {
		float fiber = sin(33.0 * u) + sin(12.0 * u) + sin(49.0 * u);
		pigment *= (.47 + .51 * smoothstep(.0, .66, UV.y)) * (1.0 + .16 * texture_strength * fiber);
	}
	ALBEDO = pigment;
	ROUGHNESS = .72;
	SPECULAR = .18;
}
