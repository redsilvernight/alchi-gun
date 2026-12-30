// Uniformes, bruit et bord communs. La famille ecrit ensuite pattern(), puis inclut zone_fragment.gdshaderinc.
const float PIXEL = 3.0;
const float BAYER[16] = { 0.03, 0.53, 0.16, 0.66, 0.78, 0.28, 0.91, 0.41, 0.22, 0.72, 0.09, 0.59, 0.97, 0.47, 0.84, 0.34 };

uniform vec4 palette[10];
uniform vec3 blobs[10];
uniform float radius = 100.0;
uniform float grow = 1.0;
uniform float life = 1.0;
uniform float age = 0.0;
uniform float dim = 1.0;
uniform float noise_offset = 0.0;
uniform int motif = 1;
uniform bool ring_only = false;

varying vec2 local;

void vertex() {
	local = VERTEX;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

int rim(float edge, float angle, float dither) {
	float arc = angle * 6.2832 * radius / PIXEL;
	float flicker = noise(vec2(arc * 0.22, age * 5.0 + noise_offset));
	float thickness = 2.6 + 4.5 * flicker * flicker;
	if (motif == 3 && fract(arc / 14.0 + age * 0.9) > 0.6) {
		thickness = 1.9;
	} else if (motif == 4) {
		thickness += 1.5;
	}
	if (edge < 1.0) {
		return 1;
	}
	if (edge < thickness) {
		return edge < 2.0 ? 5 : (edge < thickness * 0.6 ? 4 : 3);
	}
	return edge < thickness + 1.0 ? 2 : 0;
}
