shader_type canvas_item;
render_mode unshaded;

uniform vec2 reach = vec2(0.0);
uniform float radius = 60.0;
uniform float ground_ratio = 0.6;
uniform float block = 2.6;
uniform float progress = 0.0;
uniform float clock = 0.0;
uniform float cooling = 0.0;
uniform bool active = false;
uniform bool acid = false;
uniform bool mercury = false;
uniform bool only_rim = false;

const vec3 OUTLINE = vec3(0.24, 0.12, 0.12);
const vec3 WARNING = vec3(1.0, 0.3, 0.2);
const vec3 CRUST = vec3(0.2, 0.1, 0.1);
const vec3 EMBER = vec3(0.78, 0.2, 0.08);
const vec3 LAVA = vec3(1.0, 0.45, 0.1);
const vec3 CORE = vec3(1.0, 0.82, 0.36);
const vec3 ACID_DEEP = vec3(0.07, 0.19, 0.12);
const vec3 ACID_BODY = vec3(0.14, 0.34, 0.17);
const vec3 ACID_LIGHT = vec3(0.26, 0.52, 0.22);
const vec3 ACID_RIM = vec3(0.66, 0.84, 0.35);
const vec3 MERCURY_DARK = vec3(0.11, 0.1, 0.13);
const vec3 MERCURY_BODY = vec3(0.5, 0.51, 0.54);
const vec3 MERCURY_LIGHT = vec3(0.76, 0.77, 0.79);
const vec3 MERCURY_SHINE = vec3(1.0, 1.0, 0.98);

varying vec2 local;
varying vec2 world;

float hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = smoothstep(0.0, 1.0, fract(point));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), blend.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), blend.x), blend.y);
}

float along(vec2 point) {
	return clamp(dot(point, reach) / max(dot(reach, reach), 0.001), 0.0, 1.0);
}

float depth(vec2 cell) {
	vec2 point = cell / vec2(1.0, ground_ratio);
	return radius - distance(point, reach * along(point));
}

bool is_rim(vec2 cell, float width) {
	return depth(cell + vec2(width, 0.0)) < 0.0 || depth(cell - vec2(width, 0.0)) < 0.0
		|| depth(cell + vec2(0.0, width)) < 0.0 || depth(cell - vec2(0.0, width)) < 0.0;
}

vec3 acid_color(vec2 cell, vec2 at) {
	float swirl = noise(at * vec2(0.02, 0.034) + vec2(floor(clock * 6.0) * 0.03, 0.0));
	vec3 color = swirl > 0.6 ? ACID_LIGHT : (swirl > 0.36 ? ACID_BODY : ACID_DEEP);
	vec2 bubble = floor(at / vec2(26.0, 18.2));
	vec2 center = (bubble + 0.3 + 0.4 * vec2(hash(bubble), hash(bubble + 7.0))) * vec2(26.0, 18.2);
	float age = fract(clock * 0.9 + hash(bubble + 3.0));
	float ring = distance(at, center) - 9.0 * age;
	if (hash(bubble + 11.0) > 0.45 && age < 0.85 && abs(ring) < block * 0.7) {
		color = ACID_RIM;
	}
	return is_rim(cell, block) ? ACID_DEEP : (is_rim(cell, block * 2.0) ? ACID_RIM : color);
}

vec3 mercury_color(vec2 cell, vec2 at) {
	float wave = noise(at * vec2(0.022, 0.05) + vec2(floor(clock * 8.0) * 0.05, floor(clock * 8.0) * -0.03));
	float ripple = noise(at * vec2(0.05, 0.11) - vec2(floor(clock * 8.0) * 0.06, 0.0));
	vec3 color = wave > 0.52 ? MERCURY_LIGHT : MERCURY_BODY;
	if (abs(wave - 0.52) < 0.03) {
		color = MERCURY_DARK;
	}
	if (ripple > 0.74) {
		color = MERCURY_SHINE;
	}
	if (is_rim(cell, block * 1.0)) {
		return MERCURY_DARK;
	}
	return is_rim(cell, block * 3.0) ? (depth(cell - vec2(0.0, block * 3.0)) < 0.0 ? MERCURY_SHINE : MERCURY_BODY * 0.7) : color;
}

void vertex() {
	local = VERTEX;
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 cell = (floor(local / block) + 0.5) * block;
	vec2 big_cell = floor(local / (block * 2.0));
	float inside = depth(cell);
	vec4 color = vec4(0.0);
	if (only_rim) {
		if (inside >= 0.0 && is_rim(cell, block * 2.0)) {
			color = active ? vec4(MERCURY_SHINE, 0.55) : vec4(WARNING, 0.9);
		}
	} else if (inside >= 0.0 && !active) {
		vec2 point = cell / vec2(1.0, ground_ratio);
		float extent = length(reach);
		vec2 axis = extent > 1.0 ? reach / extent : vec2(1.0, 0.0);
		float forward = dot(point, axis);
		float side = abs(dot(point, vec2(-axis.y, axis.x)));
		bool last_call = progress > 0.82;
		bool filled = extent > 1.0 ? forward <= mix(-radius, extent + radius, progress / 0.82) : radius - inside <= radius * progress / 0.82;
		bool chevron = extent > 1.0 && mod(forward + side * 0.7 - clock * 260.0, 78.0) < 18.0 && side < radius * 0.62;
		if (mod(big_cell.x + big_cell.y, 2.0) < 0.5 && filled) {
			color = vec4(WARNING, last_call ? 0.62 : 0.34);
		}
		if (chevron) {
			color = vec4(WARNING, last_call ? 0.95 : 0.6);
		}
		if (is_rim(cell, block * 2.0)) {
			color = vec4(WARNING, 1.0);
		} else if (is_rim(cell, block * 3.0)) {
			color = vec4(OUTLINE, 0.8);
		}
	} else if (inside >= 0.0) {
		float beat = floor(clock * 8.0) / 8.0;
		vec2 field = (floor(world / (block * 2.0))) * vec2(0.17, 0.28);
		float heat = noise(field + vec2(beat * 0.35, -beat * 0.2)) * 0.65 + noise(field * 2.3 - vec2(beat * 0.5, 0.0)) * 0.35;
		float vein = abs(heat - 0.5);
		color = vec4(vein < 0.035 ? CORE : (vein < 0.1 ? LAVA : (heat > 0.5 ? EMBER : CRUST * 1.6)), 1.0);
		if (is_rim(cell, block * 1.0)) {
			color.rgb = CRUST;
		} else if (is_rim(cell, block * 3.0)) {
			color.rgb = CORE;
		}
		if (acid) {
			color.rgb = acid_color(cell, (floor(world / block) + 0.5) * block);
		}
		if (mercury) {
			color.rgb = mercury_color(cell, (floor(world / block) + 0.5) * block);
		}
		if (cooling > 0.0) {
			color.rgb = acid || mercury ? color.rgb : mix(CRUST, EMBER, step(cooling, 0.3) * step(0.55, heat));
			color.a = step(cooling, hash(big_cell));
		}
	}
	COLOR = color;
}
