shader_type spatial;
render_mode unshaded, blend_mix;

// Thin tinted cover with a grazing reflection and two softbox highlights.
void fragment() {
	vec3 n = normalize(NORMAL);
	float edge = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.4);
	vec3 ray = reflect(-VIEW, n);
	float key = smoothstep(.964, .982, dot(ray, normalize(vec3(-.68, .81, .24))));
	float strip = smoothstep(.98, .994, dot(normalize(ray.xz), normalize(vec2(.96, -.25))))
			* smoothstep(-.7, .2, ray.y) * (1.0 - smoothstep(.6, .76, ray.y));
	float glint = .63 * key + .54 * strip;
	ALBEDO = mix(vec3(.24, .64, .8), vec3(.98), glint + edge * .38);
	ALPHA = min(.94, .105 + .72 * edge + glint);
}
