shader_type canvas_item;
render_mode unshaded;

#include "zone_common.gdshaderinc"

// Bord de lances droites, tournees vers le centre, figees une fois poussees.
int rim(float edge, float angle, float dither) {
	float tooth = angle * floor(radius / 7.0) + noise_offset;
	float side = fract(tooth);
	float spear = (1.5 + 9.0 * pow(hash(vec2(floor(tooth), 3.0)), 2.0)) * (1.0 - abs(side - 0.5) * 2.0) * smoothstep(0.0, 0.35, age) + 1.8;
	if (edge < 1.0) {
		return 5;
	}
	if (edge < spear) {
		return side < 0.45 ? 6 : (side < 0.62 ? 5 : 3);
	}
	return edge < spear + 1.0 ? 1 : 0;
}

// Givre a six branches, repete par symetrie : trois tailles d'epines.
int dendrite(vec2 cell, float angle, float dither, float arms) {
	float reach = radius / PIXEL;
	float sector = fract(angle * arms + noise_offset * 0.1) - 0.5;
	float theta = sector * 6.2832 / arms;
	vec2 p = length(cell) * vec2(cos(theta), abs(sin(theta)));
	float spine = p.y;
	float spacing = reach * 0.17;
	float along = p.x - p.y * 0.6;
	float index = floor(along / spacing);
	float branch = abs(along - (index + 0.5) * spacing) * 0.86;
	float branch_length = reach * (0.1 + 0.22 * fract(index * 0.62)) * (1.05 - along / reach);
	if (spine < 1.0) {
		return 6;
	}
	if (branch < 0.75 && p.y < branch_length) {
		return 5;
	}
	if (spine < 2.2 || (branch < 1.7 && p.y < branch_length + 1.0)) {
		return 2;
	}
	float frost = noise(cell * 0.12 + noise_offset) + 0.25 - 0.35 * length(cell) / reach;
	return frost > 0.42 + dither * 0.35 ? 8 : 0;
}

// Plaque lisse et noire : reflets obliques qui glissent lentement, fissures blanches.
int black_ice(vec2 cell, float dither) {
	float field = 0.0;
	for (int i = 0; i < 10; i++) {
		vec2 delta = cell * PIXEL - blobs[i].xy;
		field += blobs[i].z * blobs[i].z / max(abs(delta.x) * abs(delta.x) + abs(delta.y) * abs(delta.y) * 1.5, 1.0);
	}
	if (field < 0.7) {
		return dither < 0.15 ? 7 : 0;
	}
	if (field < 0.85) {
		return 5;
	}
	float gleam = fract((cell.x + cell.y * 0.5) * 0.045 - age * 0.12 + noise_offset);
	if (gleam < 0.1 || (gleam > 0.16 && gleam < 0.2)) {
		return 6;
	}
	return gleam < 0.3 ? 9 : 8;
}

// Bourrasque : filets de neige en spirale ; variante brume, nappes basses sans bras.
int blizzard(vec2 cell, float depth, float angle, float dither) {
	if (variant == 6) {
		float fog = noise(cell * 0.06 + vec2(age * 0.25, noise_offset)) * 0.65 + noise(cell * 0.15 - vec2(age * 0.4, noise_offset)) * 0.35;
		if (fog > 0.62) {
			return dither < 0.75 ? 9 : 5;
		}
		if (fog > 0.4) {
			return dither < (fog - 0.4) * 4.0 ? 8 : 0;
		}
		return 0;
	}
	float arm = fract(angle * 4.0 - depth * 1.6 + age * 0.35);
	float streak = noise(vec2(depth * 26.0, angle * 14.0 + age * 0.8));
	if (arm < 0.3 && streak > 0.52) {
		return arm < 0.12 ? 6 : 9;
	}
	if (arm < 0.42 && dither < 0.4) {
		return 8;
	}
	return hash(floor(cell * 0.5) + floor(age * 4.0)) > 0.988 ? 6 : 0;
}

// Corolle de lames : secteurs de longueurs inegales, deux pans par lame.
int bloom(vec2 cell, float depth, float angle) {
	for (int layer = 0; layer < 2; layer++) {
		float count = layer == 0 ? 9.0 : 15.0;
		float turn = angle * count + float(layer) * 0.5 + noise_offset * 0.13;
		float id = mod(floor(turn), count) + float(layer) * 31.0;
		float side = fract(turn) - 0.5;
		float tip = (layer == 0 ? 0.5 : 0.78) + 0.17 * hash(vec2(id, noise_offset));
		float half_width = 0.5 * (depth < tip * 0.55 ? 1.0 : 1.0 - (depth - tip * 0.55) / (tip * 0.45));
		float border = (half_width - abs(side)) * depth * 6.2832 / count * radius / PIXEL;
		if (depth < tip && border > 0.0) {
			if (border < 1.0) {
				return 1;
			}
			if (abs(side) * depth * 6.2832 / count * radius / PIXEL < 0.7) {
				return 6;
			}
			return side < 0.0 ? (layer == 0 ? 5 : 9) : (layer == 0 ? 9 : 8);
		}
	}
	return 0;
}

int pattern(vec2 cell, float depth, float angle, float dither) {
	if (motif == 2) {
		return black_ice(cell, dither);
	}
	if (motif == 3 && variant != 7) {
		return blizzard(cell, depth, angle, dither);
	}
	if (motif == 4) {
		return variant == 9 ? dendrite(cell, angle, dither, 6.0) : bloom(cell, depth, angle);
	}
	if (variant == 5) {
		return dendrite(cell, angle, dither, 4.0);
	}
	float sparkle = hash(floor(cell / 3.0) + noise_offset);
	vec2 inside = abs(mod(cell, 3.0) - 1.5);
	if (sparkle > 0.86 && inside.x + inside.y < (fract(sparkle * 57.0 + age * 0.8) > 0.6 ? 2.0 : 0.8)) {
		return 6;
	}
	return noise(cell * 0.13 + noise_offset) > 0.4 + dither * 0.4 ? (sparkle > 0.5 ? 9 : 8) : 0;
}

#include "zone_fragment.gdshaderinc"
