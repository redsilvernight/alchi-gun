shader_type canvas_item;
render_mode unshaded;

const float PIXEL = 3.0;
const float BAYER[16] = { 0.03, 0.53, 0.16, 0.66, 0.78, 0.28, 0.91, 0.41, 0.22, 0.72, 0.09, 0.59, 0.97, 0.47, 0.84, 0.34 };

uniform vec4 palette[10];
uniform vec3 blobs[10];
uniform float radius = 100.0;
uniform float grow = 1.0;
uniform float life = 1.0;
uniform float age = 0.0;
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

int embers(vec2 cell, float depth, float dither) {
	vec2 p = cell + noise_offset;
	float crack = abs(noise(p * 0.11) - 0.5);
	float char_density = noise(p * 0.16) * 0.7 + (1.0 - depth) * 0.75;
	if (crack < 0.045 && char_density > 0.45) {
		return noise(p * 0.08 + vec2(0.0, age * 1.6)) > 0.45 ? 4 : 3;
	}
	if (crack < 0.075 && char_density > 0.45) {
		return 2;
	}
	return char_density > 0.45 + dither * 0.45 ? 7 : 0;
}

int oil(vec2 cell, float dither) {
	float field = 0.0;
	for (int i = 0; i < 10; i++) {
		vec2 delta = cell * PIXEL - blobs[i].xy;
		field += blobs[i].z * blobs[i].z / max(dot(delta, delta), 1.0);
	}
	float flicker = noise(cell * 0.2 + vec2(noise_offset, -age * 3.0));
	if (field < 1.0) {
		return field > 0.72 && dither < 0.35 ? 7 : 0;
	}
	if (field < 1.18) {
		return 1;
	}
	if (field < 1.75) {
		return flicker > 0.62 ? 5 : (flicker > 0.4 ? 4 : 3);
	}
	if (field < 2.0) {
		return 2;
	}
	float sheen = noise(vec2(cell.x * 0.07 + age * 0.35, cell.y * 0.22) + noise_offset);
	return sheen > 0.66 ? 9 : 8;
}

int wisps(vec2 cell, float depth, float angle, float dither) {
	float arm = fract(angle * 3.0 + depth * 1.1 - age * 0.55);
	if (arm < 0.16 * depth + 0.03) {
		return arm < 0.05 ? 5 : 4;
	}
	if (arm < 0.24 * depth + 0.05) {
		return 2;
	}
	return dither < 0.2 ? 7 : 0;
}

int lava(vec2 cell, float depth) {
	vec2 p = cell * 0.075 + noise_offset;
	p += normalize(cell + 0.01) * -age * 0.05;
	vec2 base = floor(p);
	float nearest = 8.0;
	float second = 8.0;
	vec2 to_nearest = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 corner = base + vec2(float(x), float(y));
			vec2 delta = corner + 0.15 + 0.7 * vec2(hash(corner), hash(corner + 17.0)) - p;
			float distance_to_seed = length(delta);
			if (distance_to_seed < nearest) {
				second = nearest;
				nearest = distance_to_seed;
				to_nearest = delta;
			} else {
				second = min(second, distance_to_seed);
			}
		}
	}
	float heat = 0.05 * sin(age * 2.5 - depth * 7.0) + 0.14 * smoothstep(0.55, 1.0, depth);
	float seam = second - nearest - heat;
	if (seam < 0.05) {
		return 5;
	}
	if (seam < 0.12) {
		return 4;
	}
	if (seam < 0.19) {
		return 3;
	}
	if (seam < 0.25) {
		return 1;
	}
	return to_nearest.x + to_nearest.y > 0.18 ? 9 : 8;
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

void fragment() {
	vec2 cell = floor(local / PIXEL) + 0.5;
	float reach = radius * grow;
	float dist = length(cell) * PIXEL;
	ivec2 dither_cell = ivec2(cell + 512.0) % ivec2(4);
	float dither = BAYER[dither_cell.y * 4 + dither_cell.x];
	if (dist > reach || hash(floor(cell * 0.5) + noise_offset) > life) {
		discard;
	}
	float angle = atan(cell.y, cell.x) / 6.2832 + 0.5;
	int level = rim((reach - dist) / PIXEL, angle, dither);
	if (level == 0 && !ring_only) {
		float depth = dist / radius;
		if (motif == 2) {
			level = oil(cell, dither);
		} else if (motif == 3) {
			level = wisps(cell, depth, angle, dither);
		} else if (motif == 4) {
			level = lava(cell, depth);
		} else {
			level = embers(cell, depth, dither);
		}
	}
	if (level == 0) {
		discard;
	}
	COLOR = vec4(palette[level].rgb, 1.0);
}
