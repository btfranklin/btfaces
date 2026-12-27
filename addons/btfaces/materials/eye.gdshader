shader_type spatial;

uniform vec3 iris : source_color = vec3(0.36, 0.245, 0.16);

void fragment() {
	// UV is the projection of the original eye measured in iris radii.
	float r = length(UV);
	float angle = atan(UV.y, UV.x + 0.000001);
	float fibers = sin(63.0 * angle + sin(12.0 * angle) * 4.0 + r);
	vec3 pigment = iris * (0.9 + 0.18 * fibers + 0.18 * cos(angle * 103.0));
	pigment *= 1.0 - 0.7 * smoothstep(0.78, 0.98, r);
	pigment = mix(vec3(0.004), pigment, smoothstep(0.38, 0.43, r));
	ALBEDO = mix(pigment, vec3(0.74, 0.685, 0.62), smoothstep(0.99, 1.04, r));
	ROUGHNESS = 0.2;
	SPECULAR = 0.36;
}
