shader_type spatial;
uniform int detail_level = 0;
#include "../internal/pose.gdshaderinc"

// The same program shades every person. All distances use reference millimeters.
uniform vec3 pigment : source_color;
uniform float maturity;
uniform float facial_profile;
uniform vec4 seniority; // eyes, midface, lower face, skin
uniform float drawn_brow = 1.0;
uniform float undertone;
uniform float freckling;
uniform float marks;
uniform float grain;
uniform float sun = 0.;
uniform float strain = 0.;
uniform float lines;
uniform mat4 collar;
uniform vec2 collar_radii = vec2(0.);
varying vec3 rest;
varying float nostril;

// Depth behind the tilted nostril rim, measured on the reference mesh.
// The same vertices stay in shadow through growth and portrait motion.
float nasal_cavity(vec3 p) {
	float x = abs(p.x);
	float depth = p.y + 41. + .36 * (p.z + 36.);
	// The inner wall widens behind the opening and meets the septum.
	float inner = smoothstep(2.3, 4., x + 4. * smoothstep(-41., -37., p.y));
	float outer = 1. - smoothstep(12., 14., x - 1.8 * smoothstep(-34., -30., p.z));
	float roof = p.z - 1.4 * max(0., p.y + 36.) - 1.6 * max(0., x - 10.);
	float wall = smoothstep(-42., -39., roof) * (1. - smoothstep(-17., -13., p.z));
	return inner * outer * wall * (1. - smoothstep(-27., -24., p.y)) * smoothstep(-2.45, 1.3, depth);
}

void vertex() {
	if (moving) pose_skin(VERTEX, NORMAL, CUSTOM0.xyz, CUSTOM1.xyz);
	rest = CUSTOM0.xyz;
	nostril = nasal_cavity(rest);
	// Keep the jaw free. Blend the throat and nape toward the collar
	// after head motion so the base stays with the torso at every LOD.
	if (collar_radii.x > 0. && rest.y < -78.) {
		float depth = -rest.y;
		float weight = smoothstep(78., 147., depth) * smoothstep(-5., 25., rest.z);
		vec2 radial = normalize(rest.xz - vec2(0., 86.));
		vec2 rim = radial * collar_radii;
		float height = max(-.031, (148. - depth) * .00082);
		vec3 target = (collar * vec4(rim.x, height, rim.y, 1.)).xyz;
		vec2 slope = radial / collar_radii;
		vec3 outward = normalize(mat3(collar) * vec3(slope.x, 0., slope.y));
		VERTEX = mix(VERTEX, target, weight);
		NORMAL = normalize(mix(NORMAL, outward, weight));
	}
}

float bell(vec2 d) {
	return exp(-dot(d,d));
}

float hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

// Trilinear value noise follows the face across ears, scalp and neck.
float field(vec3 p) {
	vec3 b = floor(p);
	vec3 w = fract(p);
	w = w*w*(3.0-2.0*w);
	vec3 x = vec3(1,0,0), y = vec3(0,1,0), z = vec3(0,0,1);
	float a = mix(mix(hash3(b), hash3(b+x), w.x), mix(hash3(b+y), hash3(b+x+y), w.x), w.y);
	float c = mix(mix(hash3(b+z), hash3(b+x+z), w.x), mix(hash3(b+y+z), hash3(b+x+y+z), w.x), w.y);
	return mix(a, c, w.z) - 0.5;
}

float spots(vec2 p, float seed, float density, float pixel) {
	vec3 cell = vec3(floor(p), seed * 83.0);
	vec2 jitter = vec2(hash3(cell + 8.0), hash3(cell + 14.0));
	float r = 0.05 + 0.13 * hash3(cell + 22.0);
	float d = length(fract(p) - (0.24 + 0.52 * jitter));
	return step(hash3(cell), density) * (1.0 - smoothstep(r * 0.45, r + pixel, d));
}

#include "../internal/creases.gdshaderinc"

void fragment() {
	vec3 p = rest;
	vec2 q = vec2(abs(p.x), p.y);
	vec3 dx = dFdx(p), dy = dFdy(p);
	float mm = max(length(dx), length(dy));
	float fine = 1.0 - smoothstep(0.23, 0.8, mm);
	float medium = 1.0 - smoothstep(0.75, 2.5, mm);
	float front = 1.0 - smoothstep(0.0, 30.0, p.z);
	float cheek = bell((q - vec2(42,-29))/vec2(21,16)) * front;
	float nose = bell((q - vec2(0,-33))/vec2(17,15)) * front;
	float ear = smoothstep(65.0, 77.0, q.x) * bell(vec2(q.y/35.0, (p.z-78.0)/27.0));
	float socket = bell((q - vec2(31,0))/vec2(18,12)) * front;
	float under = bell((q - vec2(30,-9))/vec2(16,6)) * front;
	float arch = 17.0 + 2.6 * facial_profile - 0.017 * pow(abs(q.x-34.0), 2.0);
	float brow = bell(vec2((q.x-31.0)/19.0, (q.y-arch)/(4.8 - facial_profile))) * front;
	float lip_y = (q.y + 68.0 - 1.5 * exp(-pow(abs(q.x-6.0)/4.0, 2.0))) / 9.8;
	float lip = (1.0 - smoothstep(0.75, 1.14, length(vec2(q.x/25.0, lip_y)))) * (1.0 - smoothstep(-27.0,-19.0,p.z));
	// A coarse triangle can span both the waterline and the cheek.
	float moisture = detail_level == 0 ? 1. : (detail_level == 1 ? .62 : .12);
	float wet = max(UV2.x, UV2.y) * moisture;
	float broad = detail_level < 2 ? field(p * 0.071 + grain * 91.0) : 0.;
	float mottling = detail_level == 0 ? field((p + 0.35*p.yzx - 0.28*p.zxy) * 0.39 + grain * 63.0) * medium : 0.;
	vec3 skin = pigment * mix(vec3(1.012,0.965,1.025), vec3(0.99,1.025,0.95), undertone);
	skin *= 1.0 + 0.065 * broad + (0.047 + 0.034*maturity) * mottling;
	float blood = 0.95*cheek + 0.7*nose + ear;
	skin *= 1.0 + vec3(0.012,-0.095,-0.069) * blood;
	skin *= 1.0 - vec3(0.17,0.24,0.22)*socket - vec3(0.1,0.15,0.07)*under - 0.21*brow*drawn_brow;
	int side = p.x < 0. ? 0 : 1;
	float jitter = 1.85*broad + .54*mottling;
	float fold = 0.;
	float crease = 0.;
	if (detail_level < 3 && front > 0.) {
		if (q.y < -25.) {
			vec2 mouth = mouth_paths(q, side, jitter, mm) * (1. - lip);
			fold = .74 * mouth.y;
			crease = mouth.x;
		}
		float hood = bell(vec2((q.x - 33.) / 18., (q.y - 9. + .015 * (q.x - 31.) * (q.x - 31.) + jitter) / 2.6));
		float orbit = bell(vec2((q.x - 29.) / 18., (q.y + 18. - .24 * (q.x - 28.) + jitter) / 3.8));
		fold += seniority.x * (.38 * orbit + .54 * hood);
		fold *= front * (.86 + .28*lines + .30*broad);
		float hollow = bell((q-vec2(49,-52))/vec2(12,19)) * front;
		skin *= 1. - .28*fold - seniority.x * (.11*socket + .06*under) - seniority.y * .14*hollow;
		lip *= 1. - seniority.z * (.18 + .58*smoothstep(.32, 1., abs(lip_y)));
	}
	vec3 vermilion = pigment * vec3(0.87,0.67,0.76) + vec3(0.024,0.006,0.012);
	// Keep contrast around the upper eyelids when individual lashes
	// fall below pixel size. Use the same reference space as the socket.
	float upper_lid = bell((q - vec2(31., 4.)) / vec2(16., 4.)) * front;
	skin *= 1. - .15 * facial_profile * upper_lid;
	vermilion *= vec3(1.) + vec3(.045, -.105, -.055) * facial_profile;
	skin = mix(skin, vermilion * (0.97 + 0.07*mottling + 0.015*sin(q.x*3.0+5.0*broad+3.0*mottling)*fine), lip);
	skin = mix(skin, vec3(0.56,0.215,0.18), UV2.y * 0.68 * moisture);

	if (detail_level < 2) {
		float amount = freckling * freckling;
		vec2 plane = p.xy + vec2(0.21, 0.33) * p.z;
		float specks = spots(plane/3.8, freckling, 0.6*amount, mm/5.0) * (cheek+0.6*nose);
		float flecks = spots(plane/8.5, marks, 0.009 + 0.018*marks, mm/10.0);
		float visible = front * (1.0 - max(lip,socket)) * (1.0 - smoothstep(49.0,60.0,q.x));
		if (seniority.w > 0.) {
			vec2 irregular = (plane + vec2(broad, mottling)*1.6)/13.;
			float pigment_spots = spots(irregular, marks + .4, .09 + .21*marks, .055 + mm/13.);
			float exposed = visible * (1. - smoothstep(25., 43., abs(q.y + 9.)));
			skin *= 1. - vec3(.12,.17,.21) * pigment_spots * exposed * seniority.w * medium;
		}
		skin *= 1.0 - visible * (0.23 * specks * fine + 0.29 * flecks * medium);
	}

	if (sun > 0.) {
		float outside = smoothstep(-108.,-65.,p.y) * clamp(.35 * front + .6 * cheek + .75 * nose + .5 * ear,0.,1.);
		outside *= (1.-max(socket,lip)) * (1.-wet);
		float uneven = .36 + .83*broad + .87*mottling;
		if (detail_level < 2) {
			vec2 map = (p.xy + vec2(.32,.47)*p.z + 2.*vec2(broad,mottling))/9.;
			uneven += 1.64 * spots(map, marks+.7, .36, .07+mm/10.) * medium;
		}
		skin *= 1. - vec3(.107,.172,.214) * sun * outside * uneven;
		mottling *= 1. + sun*outside;
	}
	if (strain > 0.) {
		float dull = dot(skin,vec3(.3,.57,.13));
		skin = mix(skin,vec3(dull),strain*.29*smoothstep(-110.,-75.,p.y));
		skin *= 1. - strain * (.23*under + .16*socket + .07*cheek);
	}

	float forehead = bell((q-vec2(0,38))/vec2(39,14));
	if (detail_level == 0) {
		if (front > 0. && mm < 2.5) {
			if (q.y > 17.) crease += forehead_paths(p, jitter, mm);
			if (q.y > -4. && q.x < 24.) crease += furrows(q, side, jitter * .6, mm);
			if (abs(q.y) < 26.) crease += orbit_paths(q, side, jitter * .62, mm) * (1. - smoothstep(20., 26., abs(q.y)));
			if (q.y < -44. && q.x < 26.) crease += .84 * lip_paths(q, side, jitter * .44, mm);
		}
		crease = min(1.48, crease) * front * (1. - wet) * (1. - lip) * medium * (1. + .56*broad + .27*mottling);
		float pore = field(p*2.6 + 87.0*grain) * (1.0 - smoothstep(0.09,0.35,mm));
		float relief = (pore*0.024 + mottling*0.039 - .175*crease - .33*fold) * (1.0-wet);
		// Screen derivatives recover the tangent gradient of a surface-bound height.
		vec3 a = dFdx(VERTEX)*1000.0, b = dFdy(VERTEX)*1000.0;
		vec3 r1 = cross(b,NORMAL), r2 = cross(NORMAL,a);
		float det = dot(a,r1);
		vec3 slope = dFdx(relief)*r1 + dFdy(relief)*r2;
		NORMAL = normalize(NORMAL - sign(det)*slope/max(abs(det),0.00001));
	}
	// Suppress direct highlights as well as ambient and transmitted light.
	float cavity = smoothstep(.04, .88, nostril);
	ALBEDO = mix(vec3(1.), vec3(.29,.20,.17), cavity) * skin * (1.0 - (.125 + .045*seniority.w)*crease - 0.09*wet);
	ROUGHNESS = mix(clamp(0.65 - 0.16*nose - 0.08*forehead*front - 0.15*lip + 0.06*mottling,0.32,0.8), 0.21, wet);
	SPECULAR = mix(0.34, 0.63, wet) * (1. - smoothstep(.0, .38, nostril));
	BACKLIGHT = (1. - cavity) * skin * vec3(0.075,0.04,0.025) * (0.45 + blood);
}
