shader_type canvas_item;
render_mode unshaded;

#include "zone_common.gdshaderinc"

// Bord en fleches tournees vers le centre, qui avancent par crans.
int rim(float edge, float angle, float dither) {
	float side = abs(fract(angle * floor(radius / 9.0)) - 0.5) * 2.0;
	float slide = fract(age * 1.6) * 7.0;
	float arrow = edge - slide - 2.0 + side * 5.0;
	if (edge < 1.0) {
		return 4;
	}
	if (edge < 2.0) {
		return 2;
	}
	return edge < 13.0 && side < 0.6 && arrow > 3.0 && arrow < 5.0 ? 5 : 0;
}

// Sol deforme : les lignes d'un dallage tordues et etirees vers un trou noir, bras de spirale par-dessus.
int pattern(vec2 cell, float depth, float angle, float dither) {
	float hole = 0.13 + 0.012 * sin(age * 7.0);
	if (depth < hole) {
		return 1;
	}
	if (depth < hole + 5.0 / (radius / PIXEL)) {
		return depth < hole + 2.0 / (radius / PIXEL) ? 6 : 4;
	}
	float pull = 1.0 - depth;
	float arm = fract(angle * 3.0 + 0.55 * log(depth) + age * 0.9);
	float width = 0.06 + 0.1 * depth;
	if (arm < width) {
		return arm < width * 0.4 ? 5 : 4;
	}
	if (arm < width * 2.2) {
		return dither < 0.7 ? 3 : 2;
	}
	float twist = pull * pull * 2.6 + age * 0.15;
	vec2 bent = mat2(vec2(cos(twist), sin(twist)), vec2(-sin(twist), cos(twist))) * cell * (1.0 + 1.6 * pull * pull);
	vec2 tile = abs(mod(bent, 16.0) - 8.0);
	float line = min(tile.x, tile.y);
	if (line < 0.6 + 0.5 * pull) {
		return depth < 0.55 ? 3 : 2;
	}
	return dither < pull * 1.25 - 0.1 ? 1 : (dither > 0.93 ? 2 : 0);
}

#include "zone_fragment.gdshaderinc"
