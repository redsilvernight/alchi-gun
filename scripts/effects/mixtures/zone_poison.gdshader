shader_type canvas_item;
render_mode unshaded;

#include "zone_common.gdshaderinc"

// Bourrelet liquide : lobes ronds qui gonflent lentement.
int rim(float edge, float angle, float dither) {
	float lobes = angle * floor(radius / 11.0) + noise_offset;
	float bulge = 1.0 - pow(abs(fract(lobes) - 0.5) * 2.0, 2.0);
	float swell = 0.6 + 0.4 * sin(age * 1.8 + hash(vec2(floor(lobes), 5.0)) * 6.28);
	float thickness = 2.5 + 5.0 * bulge * swell;
	if (edge < 1.0) {
		return 1;
	}
	if (edge < thickness) {
		return edge < 2.0 ? 5 : (edge > thickness - 1.2 ? 3 : 4);
	}
	return edge < thickness + 1.0 ? 1 : 0;
}

// Bulles posees sur une grille decalee : chacune gonfle, creve en anneau, puis renait.
int bubbles(vec2 cell, float size, float share) {
	float row = floor(cell.y / size);
	vec2 id = vec2(floor(cell.x / size + mod(row, 2.0) * 0.5), row);
	float seed = hash(id + noise_offset);
	if (seed > share) {
		return 0;
	}
	vec2 p = cell - (id + vec2(0.5 - mod(row, 2.0) * 0.5, 0.5)) * size;
	p -= (vec2(hash(id + 3.0), hash(id + 9.0)) - 0.5) * size * 0.25;
	float life_ratio = fract(age * (0.25 + 0.2 * seed) + seed * 17.0);
	float r = size * 0.38 * smoothstep(0.0, 0.7, life_ratio);
	float d = length(p);
	if (life_ratio > 0.85) {
		return abs(d - r * (1.0 + (life_ratio - 0.85) * 3.0)) < 0.6 && fract(atan(p.y, p.x) * 1.27) > 0.4 ? 5 : 0;
	}
	if (d > r + 0.9 || r < 0.8) {
		return 0;
	}
	if (d > r - 0.2) {
		return 1;
	}
	if (length(p + r * 0.4) < max(r * 0.25, 0.7)) {
		return 6;
	}
	return d > r - 1.4 ? (p.x + p.y < 0.0 ? 5 : 3) : 4;
}

// Flaque epaisse : courbes de niveau qui derivent, bord brillant.
int slime(vec2 cell, float dither) {
	float field = 0.0;
	for (int i = 0; i < 10; i++) {
		vec2 delta = cell * PIXEL - blobs[i].xy;
		field += blobs[i].z * blobs[i].z / max(dot(delta, delta), 1.0);
	}
	field += (noise(cell * 0.14 + vec2(noise_offset, age * 0.3)) - 0.5) * 0.35;
	if (field < 0.62) {
		return field > 0.52 && dither < 0.5 ? 2 : 0;
	}
	if (field < 0.72) {
		return 1;
	}
	if (field < 0.84) {
		return 5;
	}
	if (field < 1.0) {
		return 4;
	}
	float flow = fract(noise(cell * 0.06 + vec2(age * 0.12, noise_offset)) * 5.0 + age * 0.12);
	return flow < 0.16 ? 9 : (flow > 0.9 ? 3 : 8);
}

// Nuage de spores : nappes molles qui tournent lentement, points en suspension.
int spores(vec2 cell, float depth, float dither) {
	float turn = age * 0.12 + depth;
	vec2 p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * cell;
	float cloud = noise(p * 0.085 + noise_offset) * 0.7 + noise(p * 0.19 - noise_offset) * 0.3;
	vec2 id = floor(p / 7.0);
	vec2 inside = mod(p, 7.0) - 3.5 - (hash(id + noise_offset) - 0.5) * 3.0;
	if (hash(id + 40.0) > 0.62) {
		float d = length(inside);
		if (d < 1.1) {
			return 5;
		}
		if (d < 2.1) {
			return 2;
		}
	}
	if (cloud > 0.58) {
		return dither < 0.8 ? 9 : 8;
	}
	return cloud > 0.38 && dither < (cloud - 0.36) * 4.5 ? 8 : (cloud > 0.33 && dither < 0.25 ? 7 : 0);
}

// Moisissure : filaments ramifies autour de foyers sombres.
int mould(vec2 cell, float depth, float dither) {
	float vein = abs(noise(cell * 0.1 + noise_offset) - 0.5);
	float fine = abs(noise(cell * 0.23 + noise_offset * 2.0) - 0.5);
	float patch_density = noise(cell * 0.07 + noise_offset * 3.0) + 0.2 - depth * 0.15;
	if (vein < 0.025) {
		return noise(cell * 0.08 + age * 0.5) > 0.6 ? 5 : 3;
	}
	if (vein < 0.06) {
		return 1;
	}
	if (fine < 0.03 && patch_density > 0.45) {
		return 2;
	}
	return patch_density > 0.45 + dither * 0.25 ? (hash(floor(cell)) > 0.86 ? 9 : 8) : 0;
}

int pattern(vec2 cell, float depth, float angle, float dither) {
	if (motif == 2) {
		return slime(cell, dither);
	}
	if (motif == 3) {
		return spores(cell, depth, dither);
	}
	if (motif == 4 && variant == 7) {
		return mould(cell, depth, dither);
	}
	int level = bubbles(cell, motif == 4 ? 15.0 : 10.0, motif == 4 ? 0.8 : 0.45);
	if (level > 0) {
		return level;
	}
	float swirl = noise(cell * 0.09 + vec2(noise_offset, age * 0.2));
	if (motif == 4) {
		return swirl > 0.62 ? 9 : (swirl < 0.3 ? 2 : 8);
	}
	return swirl > 0.35 + dither * 0.35 ? 8 : 0;
}

#include "zone_fragment.gdshaderinc"
