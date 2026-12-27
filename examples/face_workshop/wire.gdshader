shader_type spatial;
render_mode unshaded;
varying vec3 barycentric;
void vertex() {
	barycentric = vec3(0.0);
	barycentric[VERTEX_ID % 3] = 1.0;
}
void fragment() {
	vec3 edge = smoothstep(vec3(0.0), fwidth(barycentric) * 0.85, barycentric);
	ALBEDO = mix(vec3(0.31, 0.78, 0.71), vec3(0.04, 0.08, 0.14), min(edge.x, min(edge.y, edge.z)));
}
