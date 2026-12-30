shader_type canvas_item;

uniform vec4 flash = vec4(0.0);
uniform vec4 tint = vec4(0.0);
uniform vec2 stretch = vec2(1.0);
uniform vec2 recoil = vec2(0.0);
uniform float feet = 30.0;

void vertex() {
	VERTEX = (VERTEX - vec2(0.0, feet)) * stretch + vec2(0.0, feet) + round(recoil);
}

void fragment() {
	COLOR.rgb = mix(mix(COLOR.rgb, flash.rgb, flash.a), tint.rgb, tint.a);
}
