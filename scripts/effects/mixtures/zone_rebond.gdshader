shader_type canvas_item;
render_mode unshaded;

#include "zone_common.gdshaderinc"

// Anneau net au point de choc, puis un second trait plus fin a l'interieur.
int rim(float edge, float angle, float dither) {
	if (edge < 1.0) {
		return 1;
	}
	if (edge < 3.0) {
		return 6;
	}
	if (edge < 4.0) {
		return 4;
	}
	if (edge < 5.0) {
		return 1;
	}
	return edge > 8.0 && edge < 9.0 ? 3 : 0;
}

// Ondes concentriques regulieres.
int pattern(vec2 cell, float depth, float angle, float dither) {
	float wave = fract(depth * 4.0 - age * 1.5);
	return wave < 0.1 ? 5 : (wave < 0.18 ? 3 : 0);
}

#include "zone_fragment.gdshaderinc"
