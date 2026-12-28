shader_type spatial;
render_mode depth_draw_never;
#include "pose.gdshaderinc"

uniform float growth;
uniform float coat;

vec2 jitter(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(.1021,.1083,.1151));
	p += dot(p, p.yzx + 33.33);
	return fract((p.xx + p.yz) * p.zy);
}

// Blend the individual projected follicles into the broad shadow at distance.
void vertex() {
	if (moving) pose_skin(VERTEX, NORMAL, CUSTOM0.xyz, vec3(0.));
}

void fragment() {
	vec2 p = UV * vec2(1.13, .88);
	vec2 cell = floor(p);
	vec2 noise = jitter(cell);
	vec2 d = fract(p) - (.25 + .5 * noise);
	float pixel = max(length(dFdx(p)), length(dFdy(p)));
	d.x += .15*d.y;
	d.y /= 1.15 + growth;
	float spot = 1.0 - smoothstep(.06, .11 + pixel * .35, length(d));
	float fade = 1.0 - smoothstep(.19, .91, pixel);
	float coverage = .16 + .2 * growth + .46 * coat;
	ALPHA = COLOR.a * clamp(coverage + fade * (spot - .08) * .71, 0.0, .94);
	ALBEDO = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = .89;
	SPECULAR = .09;
}
