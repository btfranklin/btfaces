shader_type spatial;
render_mode unshaded;

// A coated objective over a blackened optical stop. Keep the element opaque
// so several lenses can share a surface even under the transparent canopy.
float window(vec3 ray, vec3 axis, vec2 extent, float blur) {
	vec3 right = normalize(cross(vec3(0., 1., 0.), axis));
	vec2 p = vec2(dot(ray, right), dot(ray, cross(axis, right)));
	vec2 mask = smoothstep(extent, extent + blur, abs(p));
	return (1. - mask.x) * (1. - mask.y) * step(0., dot(ray, axis));
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 ray = reflect(-VIEW, n);
	float grazing = 1. - clamp(dot(n, VIEW), 0., 1.);
	vec2 p = UV;
	float r = length(p);
	vec3 coating = COLOR.rgb;
	// The internal baffles and iris appear at different depths behind the front glass.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec2 du = dFdx(p);
	vec2 dv = dFdy(p);
	vec3 u = normalize(dx * dv.y - dy * du.y);
	vec3 v = normalize(dy * du.x - dx * dv.x);
	vec2 offset = vec2(dot(u, VIEW), dot(v, VIEW)) + p * .54;
	vec2 q = p + .32 * offset;
	float d = length(q);
	float a = atan(q.y, q.x) + .18;
	float iris = d * cos(mod(a, .785398) - .392699);
	float baffle = smoothstep(.36, .375, iris) * (1. - smoothstep(.77, .81, d));
	float grooves = .5 + .5 * cos(d * 160.);
	vec3 col = vec3(.009, .016, .024) + baffle * (.028 + grooves * .019) * vec3(.8, .94, 1.);
	col += coating * (.24 * exp(-20. * abs(iris - .38)) + .14 * exp(-46. * abs(d - .75)));
	col += vec3(.17, .20, .22) * exp(-80. * abs(r - .87));
	// Multiple reflections of a long overhead source and a narrow side strip.
	vec3 key = normalize(vec3(-.44, .67, .72));
	vec3 strip = normalize(vec3(.85, .16, .47));
	vec3 inner = normalize(ray + vec3(offset.x, offset.y, 0.) * .64);
	col += coating * (.52 * window(inner, key, vec2(.4, .105), .09)
			+ .26 * window(inner, strip, vec2(.07, .37), .08));
	col += vec3(.24, .31, .55) * smoothstep(.05, .93, ray.y);
	col += vec3(.74, .87, 1.) * (.68 * window(ray, key, vec2(.43, .105), .035)
			+ .43 * window(ray, strip, vec2(.045, .47), .025));
	col += coating * (.48 * pow(max(0., dot(ray, normalize(vec3(.38, -.73, .56)))), 19.)
			+ .18 * smoothstep(.18, .92, r));
	col = mix(col, vec3(.69, .80, .92), pow(grazing, 2.6));
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(col, vec3(2.2));
}
