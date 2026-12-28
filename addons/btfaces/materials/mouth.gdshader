shader_type spatial;
#include "../internal/pose.gdshaderinc"
uniform vec3 tint : source_color;
uniform float roughness;
varying float occlusion;

void vertex() {
	occlusion = 1.;
	if (moving) {
		float opened = smoothstep(0., .3, abs(mouth_pose.x) + mouth_pose.z + mouth_pose.y);
		occlusion = mix(1., .12 + .44 * smoothstep(10., 29., -VERTEX.z * 1000.), opened);
		VERTEX = open_jaw(VERTEX * 1000., UV.x) * .001;
		NORMAL = hinge(NORMAL, -.108 * mouth_pose.z * (1. - .75 * mouth_pose.y) * UV.x);
		turn_head(VERTEX, NORMAL);
	}
}

void fragment() {
	ALBEDO = tint * occlusion;
	SPECULAR = .5 * occlusion;
	ROUGHNESS = roughness;
}
