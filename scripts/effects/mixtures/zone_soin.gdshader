shader_type canvas_item;
render_mode unshaded;

#include "zone_common.gdshaderinc"

// Couronne de feuilles tournees vers l'allie, bord clair et adouci par trame.
int rim(float edge, float angle, float dither) {
	int kind = variant % 3;
	float leaves = angle * floor(radius / (kind == 1 ? 5.0 : 9.0)) + age * (kind == 2 ? -1.2 : 0.6);
	float side = fract(leaves) - 0.5;
	float leaf = 7.0 * (1.0 - pow(abs(side) * 2.0, 1.4));
	if (edge < 1.0) {
		return 3;
	}
	if (edge < 2.5) {
		return 6;
	}
	if (kind == 2) {
		float bead = length(vec2(side * 9.0, edge - 6.5));
		return bead < 1.3 ? 6 : (bead < 2.8 ? 9 : (bead < 3.8 ? 1 : 0));
	}
	if (kind == 0) {
		float petal = 2.5 + 8.0 * sqrt(1.0 - pow(abs(side) * 2.0, 2.0));
		return edge < petal - 1.5 ? (abs(side) > 0.4 ? 2 : 3) : (edge < petal ? 6 : 0);
	}
	if (edge < leaf) {
		return abs(side) < 0.08 ? 6 : (side < 0.0 ? 5 : 4);
	}
	return edge < 10.0 && dither < 0.45 - edge * 0.04 ? 5 : 0;
}

// Prairie claire : petales semes sur une grille.
int pattern(vec2 cell, float depth, float angle, float dither) {
	vec2 id = floor(cell / 7.0);
	vec2 inside = abs(mod(cell, 7.0) - 3.5);
	if (hash(id + noise_offset) > 0.6 && min(inside.x, inside.y) < 1.0 && max(inside.x, inside.y) < 2.5) {
		return max(inside.x, inside.y) < 1.0 ? 9 : 6;
	}
	return dither < 0.3 - depth * 0.2 ? 5 : 0;
}

#include "zone_fragment.gdshaderinc"
