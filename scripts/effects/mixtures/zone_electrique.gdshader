shader_type canvas_item;
render_mode unshaded;

#include "zone_common.gdshaderinc"

const float TICK_RATE = 9.0;

// Bord en trait brise : le trace saute a chaque battement, avec des coupures.
int rim(float edge, float angle, float dither) {
	float tick = floor(age * TICK_RATE);
	float arc = angle * floor(radius / 3.5);
	float id = floor(arc);
	float from = hash(vec2(id, tick + noise_offset));
	float to = hash(vec2(mod(id + 1.0, floor(radius / 3.5)), tick + noise_offset));
	float line = mix(from, to, fract(arc)) * 6.5 + 1.0;
	if (edge < 1.0) {
		return 3;
	}
	bool is_cut = hash(vec2(floor(angle * 17.0), tick)) > 0.6;
	if (!is_cut && abs(edge - line) < 0.55) {
		return 6;
	}
	if (!is_cut && abs(edge - line) < 1.3) {
		return 4;
	}
	return edge < 2.0 ? 2 : 0;
}

int spark(float distance_to_arc, float width) {
	if (distance_to_arc < width) {
		return 6;
	}
	if (distance_to_arc < width + 1.0) {
		return 4;
	}
	return distance_to_arc < width + 2.0 ? 2 : 0;
}

// Eclairs rayonnants : chaque bras a son angle et son trace, retires au sort a chaque battement.
int bolts(float depth, float angle, float count, float tick, float from) {
	float best = 99.0;
	float steps = 7.0;
	for (float k = 0.0; k < count; k++) {
		vec2 key = vec2(k * 7.0 + noise_offset, tick + k);
		if (hash(key) < 0.35) {
			continue;
		}
		float joint = floor(depth * steps);
		float bend = mix(hash(key + joint * 3.1), hash(key + (joint + 1.0) * 3.1), fract(depth * steps)) - 0.5;
		float target = (k + hash(key + 50.0) * 0.8) / count + bend * 0.17 / max(depth, 0.25);
		float gap = abs(fract(angle - target + 0.5) - 0.5) * 6.2832 * depth * radius / PIXEL;
		best = min(best, gap);
	}
	return depth > from ? spark(best, 0.7) : 0;
}

// Flaques de resine reliees par des arcs.
int resin(vec2 cell, float tick, float dither) {
	float field = 0.0;
	float arc = 99.0;
	vec2 wobble = vec2(noise(cell * 0.2 + tick * 7.0), noise(cell * 0.2 - tick * 5.0)) * 12.0 - 6.0;
	for (int i = 0; i < 10; i++) {
		vec2 delta = cell * PIXEL - blobs[i].xy;
		field += blobs[i].z * blobs[i].z / max(dot(delta, delta), 1.0);
		if (hash(vec2(float(i), tick)) > 0.5) {
			arc = min(arc, segment(cell + wobble, blobs[i].xy / PIXEL, blobs[(i + 1) % 10].xy / PIXEL));
		}
	}
	int level = spark(arc, 0.7);
	if (level > 2) {
		return level;
	}
	if (field > 1.12) {
		return noise(cell * vec2(0.08, 0.2) + noise_offset) > 0.62 ? 9 : 8;
	}
	if (field > 0.95) {
		return 1;
	}
	return level;
}

// Charge statique : points alignes qui s'allument par plaques, anneaux qui avancent par crans.
int grid_charge(vec2 cell, float depth, float angle, float tick) {
	float ring = floor(tick * 0.5) / 4.0;
	float band = fract(depth * 2.0 - ring);
	if (variant == 7) {
		vec2 inside = abs(mod(cell, 6.0) - 3.0);
		vec2 id = floor(cell / 6.0);
		float lit = hash(id + tick * 3.0 + noise_offset);
		if (inside.x + inside.y < (band < 0.3 ? 2.6 : 1.1)) {
			return lit > 0.8 ? 6 : (band < 0.3 ? 9 : 8);
		}
		return lit > 0.93 && min(inside.x, inside.y) < 0.6 ? 5 : 0;
	}
	float sweep = fract(angle * 3.0 + depth * 0.45 + floor(tick * 0.5) / 7.0);
	float claw = min(min(abs(sweep - 0.12), abs(sweep - 0.27)), abs(sweep - 0.42)) * depth * radius / PIXEL * 2.1;
	float taper = 2.4 * sin(clamp(depth * 1.15 - 0.12, 0.0, 1.0) * 3.1416);
	if (claw < taper * 0.45) {
		return 6;
	}
	if (claw < taper) {
		return 9;
	}
	return claw < taper + 1.0 && taper > 0.3 ? 2 : 0;
}

int pattern(vec2 cell, float depth, float angle, float dither) {
	float tick = floor(age * TICK_RATE);
	if (motif == 2) {
		return resin(cell, tick, dither);
	}
	if (motif == 3) {
		return grid_charge(cell, depth, angle, tick);
	}
	bool is_storm = motif == 4;
	int level = bolts(depth, angle, is_storm ? 7.0 : 4.0, tick, is_storm ? 0.3 : 0.04);
	if (level > 0) {
		return level;
	}
	if (is_storm) {
		float turn = age * 0.25;
		vec2 p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * cell;
		float cloud = noise(p * 0.1 + noise_offset) * 0.7 + noise(p * 0.24) * 0.3;
		bool is_flash = hash(vec2(floor(age * 2.0), noise_offset)) > 0.7;
		if (cloud > 0.55) {
			return is_flash ? 2 : 9;
		}
		return cloud > 0.4 ? 8 : (cloud > 0.32 ? 1 : (dither < 0.5 ? 1 : 0));
	}
	return noise(cell * 0.15 + noise_offset) > 0.58 + dither * 0.3 ? 8 : 0;
}

#include "zone_fragment.gdshaderinc"
