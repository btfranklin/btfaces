shader_type spatial;

// Millimetre coordinates follow the parts through the rigid skinning rig.
uniform bool metal;

float grain(vec2 point) {
	vec3 h = fract(point.xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

void fragment() {
	vec2 p = UV;
	float pitch = max(length(dFdx(p)), length(dFdy(p)));
	float grit = (grain(floor(p * 2.)) - .5) * (1. - smoothstep(.3, 1.1, pitch));
	float brush = (grain(floor(p * vec2(.13, 3.))) - .5) * (1. - smoothstep(.2, .8, pitch));
	float wear = metal ? .12 * brush + .085 * grit : .12 * grit;
	vec3 base = COLOR.rgb * (1. + wear);
	ALBEDO = OUTPUT_IS_SRGB ? base : pow(base, vec3(2.2));
	METALLIC = metal ? .76 : .22;
	ROUGHNESS = (metal ? .35 : .54) + wear;
	SPECULAR = metal ? .42 : .32;
}
