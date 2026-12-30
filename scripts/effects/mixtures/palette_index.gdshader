shader_type canvas_item;
render_mode unshaded;

uniform vec4 palette[10];

varying float opacity;

const float BAYER[16] = { 0.03, 0.53, 0.16, 0.66, 0.78, 0.28, 0.91, 0.41, 0.22, 0.72, 0.09, 0.59, 0.97, 0.47, 0.84, 0.34 };

void vertex() {
	opacity = COLOR.a;
}

void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	int level = int(round(texel.r * 255.0 / 25.0));
	ivec2 cell = ivec2(UV / TEXTURE_PIXEL_SIZE) % ivec2(4);
	if (texel.a < 0.5 || level == 0 || opacity < BAYER[cell.y * 4 + cell.x]) {
		discard;
	}
	COLOR = vec4(palette[level].rgb, 1.0);
}
