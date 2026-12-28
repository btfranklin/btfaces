shader_type spatial;
render_mode cull_disabled, depth_draw_never;

// Widen subpixel strips in the projected width direction, conserving
// integrated coverage. The strand stays anchored in object space.
varying float coverage;
varying float across;

void vertex() {
	vec4 p = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 d = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(CUSTOM0.xyz, 0.0);
	vec2 projected = (d.xy - d.w * p.xy / p.w) * VIEWPORT_SIZE / p.w;
	float pixels = max(length(projected), .0001);
	float expansion = max(1., 1.75 / pixels);
	p.xy += (d.xy - d.w * p.xy / p.w) * (expansion - 1.0);
	POSITION = p;
	coverage = UV.y / expansion;
	across = UV.x;
}

void fragment() {
	ALBEDO = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = .8;
	SPECULAR = .12;
	ALPHA = coverage * (1.0 - smoothstep(.3, 1., abs(across)));
}
