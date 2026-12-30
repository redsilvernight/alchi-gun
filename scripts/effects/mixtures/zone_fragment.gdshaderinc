// A inclure apres : int pattern(vec2 cell, float depth, float angle, float dither), indice de palette ou 0.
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
	float shade = 1.0;
	int level = rim((reach - dist) / PIXEL, angle, dither);
	if (level == 0 && !ring_only) {
		shade = dim;
		level = pattern(cell, dist / radius, angle, dither);
	}
	if (level == 0) {
		discard;
	}
	COLOR = vec4(palette[level].rgb * shade, 1.0);
}
