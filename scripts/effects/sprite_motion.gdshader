shader_type canvas_item;

uniform vec4 flash = vec4(0.0);
uniform vec4 tint = vec4(0.0);
uniform vec2 stretch = vec2(1.0);
uniform vec2 recoil = vec2(0.0);
uniform float feet = 30.0;
uniform vec2 pose = vec2(1.0);
uniform vec2 lift = vec2(0.0);
uniform float lean = 0.0;

varying float height;
varying vec4 vertex_color;

void vertex() {
	height = feet - VERTEX.y;
	vertex_color = COLOR;
	VERTEX = (VERTEX - vec2(0.0, feet)) * stretch * pose + vec2(0.0, feet) + round(recoil) + round(lift);
}

void fragment() {
	if (lean != 0.0) {
		COLOR = texture(TEXTURE, UV - vec2(round(lean * floor(height)) * TEXTURE_PIXEL_SIZE.x, 0.0)) * vertex_color;
	}
	COLOR.rgb = mix(mix(COLOR.rgb, flash.rgb, flash.a), tint.rgb, tint.a);
}
