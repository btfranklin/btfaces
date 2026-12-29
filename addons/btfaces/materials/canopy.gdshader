shader_type spatial;
render_mode unshaded, blend_mix;

// Sealed cover. Broad overhead and narrow vertical reflections stay
// clear of the central sightline as the camera moves around the head.
void fragment() {
	vec3 n = normalize(NORMAL);
	float facing = clamp(dot(n, VIEW), 0., 1.);
	float edge = pow(1. - facing, 3.2);
	vec3 ray = reflect(-VIEW, n);
	float key = smoothstep(.78, .81, ray.y) * (1. - smoothstep(.90, .93, ray.y))
			* smoothstep(.0, .19, ray.z) * (1. - smoothstep(.21, .24, ray.x));
	float strip = smoothstep(.97, .99, dot(normalize(ray.xz), normalize(vec2(.96, -.25))))
			* smoothstep(-.72, -.68, ray.y) * (1. - smoothstep(.61, .72, ray.y));
	float rim = smoothstep(.994, .998, dot(normalize(ray.xz), normalize(vec2(-.85, -.47))))
			* (1. - smoothstep(.28, .33, abs(ray.y)));
	float glint = .40 * key + .44 * strip + .51 * rim;
	vec3 tint = mix(vec3(.08, .23, .29), vec3(.58, .74, .87), smoothstep(.05, 1., ray.y));
	vec3 glass = mix(tint, vec3(.92, .97, 1.), min(1., 2. * glint + edge));
	ALBEDO = OUTPUT_IS_SRGB ? glass : pow(glass, vec3(2.2));
	ALPHA = min(.96, .058 + .8 * edge + .13 * max(0., ray.y) + glint);
}
