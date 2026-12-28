shader_type spatial;

void fragment() {
	// Reference-space masks keep the tear duct and wet margin on the lids.
	float wet = UV2.x;
	float duct = UV2.y;
	vec3 color = mix(COLOR.rgb, vec3(0.58, 0.26, 0.22), duct * 0.74);
	ALBEDO = color * (1.0 - 0.12 * wet);
	ROUGHNESS = mix(0.78, 0.21, max(wet, duct));
	SPECULAR = mix(0.5, 0.64, wet);
}
