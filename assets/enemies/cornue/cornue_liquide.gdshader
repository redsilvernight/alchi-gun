shader_type canvas_item;
// Calque de vitriol de La Cornue. Les planches de assets/enemies/cornue/liquide ne sont pas des couleurs :
// rouge = seuil de la paroi arriere, vert = seuil de la paroi avant, bleu = indice de ton x 40.

uniform float niveau : hint_range(0.0, 1.0) = 1.0;
uniform vec3 tons[5] : source_color;
uniform vec3 surface : source_color;
uniform vec3 menisque : source_color;

// Memes reglages que sprite_motion.gdshader : le calque suit le corps (coup recu, apparition).
uniform vec4 flash = vec4(0.0);
uniform vec4 tint = vec4(0.0);
uniform vec2 stretch = vec2(1.0);
uniform vec2 recoil = vec2(0.0);
uniform float feet = 30.0;

void vertex() {
	VERTEX = (VERTEX - vec2(0.0, feet)) * stretch + vec2(0.0, feet) + round(recoil);
}

void fragment() {
	vec4 data = texture(TEXTURE, UV);
	float level = niveau > 0.0 ? mix(0.06, 0.72, niveau) : -1.0;
	vec3 color = surface;
	if (level >= data.g) {
		color = level - data.g < 0.022 ? menisque : tons[int(round(data.b * 255.0 / 40.0))];
	}
	COLOR = vec4(mix(mix(color, flash.rgb, flash.a), tint.rgb, tint.a), data.a * step(data.r, level));
}
