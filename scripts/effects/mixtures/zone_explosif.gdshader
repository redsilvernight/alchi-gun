shader_type canvas_item;
render_mode unshaded;

#include "zone_common.gdshaderinc"

const float PULSE_RATE = 2.4;

// Double cercle qui bat comme une charge : trait franc au rayon, tirets de suie a l'interieur.
int rim(float edge, float angle, float dither) {
	float beat = pow(1.0 - fract(age * PULSE_RATE), 2.0);
	float thickness = 1.8 + 2.4 * beat;
	if (edge < 1.0) {
		return 1;
	}
	if (edge < 1.0 + thickness) {
		return beat > 0.5 ? 6 : (edge < 2.2 ? 5 : 4);
	}
	if (edge < 2.0 + thickness) {
		return 1;
	}
	return edge > 7.0 && edge < 9.0 && fract(angle * floor(radius / 9.0)) < 0.6 ? 7 : 0;
}

// Onde seche : front clair mince, trainee de fumee, repartant du centre a chaque battement.
int wave(float depth, float dither, float bend) {
	float front = sqrt(fract(age * PULSE_RATE * 0.5)) * 1.1;
	float behind = (front - depth + bend) * radius / PIXEL;
	if (behind < 0.0 || front > 1.05) {
		return 0;
	}
	if (behind < 1.6) {
		return 6;
	}
	if (behind < 3.2) {
		return 4;
	}
	return behind < 12.0 && dither > behind / 12.0 ? 7 : 0;
}

// Rayures de suie projetees du centre, longueurs inegales.
int scorch(vec2 cell, float depth, float angle, float dither, float count) {
	float turn = angle * count + noise_offset;
	float id = mod(floor(turn), count);
	float side = abs(fract(turn) - 0.5) * 2.0;
	float tip = 0.4 + 0.55 * hash(vec2(id, noise_offset));
	if (depth < 0.16 + 0.04 * noise(cell * 0.4)) {
		return depth < 0.07 + 0.05 * pow(1.0 - fract(age * PULSE_RATE), 2.0) ? 6 : (depth < 0.12 ? 4 : 1);
	}
	if (side < (1.0 - depth / tip) * 1.1 && depth < tip) {
		return hash(floor(cell)) > 0.9 ? 9 : (side < 0.35 ? 1 : 8);
	}
	return hash(floor(cell * 0.5) + noise_offset) > 0.965 ? 9 : 0;
}

// Trainee de poudre en spirale : la meche court dessus.
int powder(vec2 cell, float depth, float angle, float dither, float turns) {
	float spiral = depth * turns - angle;
	float lane = abs(fract(spiral) - 0.5);
	float place = (floor(spiral) + angle) / turns;
	float burnt = fract(age * 0.9) * 1.15;
	float width = 0.16 + 0.1 * noise(cell * 0.35);
	if (lane < width) {
		float gap = burnt - place;
		if (abs(gap) < 0.05) {
			return dither < 0.5 ? 6 : 5;
		}
		if (gap > 0.0 && gap < 0.22) {
			return gap < 0.1 ? 4 : 7;
		}
		return gap > 0.0 ? 1 : (hash(floor(cell)) > 0.6 ? 9 : 8);
	}
	return hash(floor(cell) + noise_offset) > 0.95 ? 8 : 0;
}

// Anneaux qui gonflent et se resserrent, dechires par le bruit.
int unstable(vec2 cell, float depth, float angle, float dither) {
	float breath = sin(age * 9.0) * 0.08 * depth;
	float tear = (noise(normalize(cell) * 4.0 + vec2(noise_offset, age * 4.0)) - 0.5) * 0.12;
	float ring = fract((depth + breath + tear) * 4.0 - age * 1.4);
	if (depth < 0.12 + breath) {
		return 6;
	}
	if (ring < 0.13) {
		return 5;
	}
	if (ring < 0.24) {
		return 4;
	}
	if (ring < 0.32) {
		return 1;
	}
	return ring < 0.6 ? (dither < 0.9 - ring ? 8 : 0) : (ring > 0.85 && dither < 0.4 ? 9 : 0);
}

// Terre soulevee : dalles separees par des failles qui rayonnent, coeur incandescent.
int quake(vec2 cell, float depth, float angle) {
	float bend = (noise(cell * 0.11 + noise_offset) - 0.5) * 0.09;
	float sectors = 9.0;
	float turn = (angle + bend) * sectors;
	float gap = abs(fract(turn) - 0.5);
	float across = (0.5 - gap) * depth * 6.2832 / sectors * radius / PIXEL;
	float shell = depth * 3.6 + hash(vec2(mod(floor(turn), sectors), 2.0)) * 0.8 + bend * 3.0;
	float between = min(fract(shell), 1.0 - fract(shell)) * radius / PIXEL / 3.6;
	float crack = min(across, between);
	float open = 0.8 + 2.2 * (1.0 - depth);
	if (crack < open) {
		return depth < 0.35 + 0.2 * pow(1.0 - fract(age * PULSE_RATE), 2.0) ? (crack < open * 0.4 ? 5 : 3) : 1;
	}
	if (crack < open + 1.0) {
		return fract(turn) < 0.5 ? 9 : 1;
	}
	return hash(floor(cell * 0.5) + noise_offset) > 0.86 ? 9 : 8;
}

int pattern(vec2 cell, float depth, float angle, float dither) {
	int level = motif == 3 ? 0 : wave(depth, dither, (noise(cell * 0.12) - 0.5) * 0.06);
	if (level > 0) {
		return level;
	}
	if (motif == 2) {
		return powder(cell, depth, angle, dither, variant == 1 ? 3.0 : 5.0);
	}
	if (motif == 3) {
		return unstable(cell, depth, angle, dither);
	}
	if (motif == 4 && variant != 7) {
		return quake(cell, depth, angle);
	}
	return scorch(cell, depth, angle, dither, variant == 5 ? 26.0 : (variant == 7 ? 9.0 : 15.0));
}

#include "zone_fragment.gdshaderinc"
