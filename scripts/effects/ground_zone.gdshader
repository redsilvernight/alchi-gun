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

const vec3 OUTLINE = vec3(0.24, 0.12, 0.12);
const vec3 WARNING = vec3(1.0, 0.3, 0.2);
const vec3 CRUST = vec3(0.2, 0.1, 0.1);
const vec3 EMBER = vec3(0.78, 0.2, 0.08);
const vec3 LAVA = vec3(1.0, 0.45, 0.1);
const vec3 CORE = vec3(1.0, 0.82, 0.36);

varying vec2 local;

float hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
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

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 cell = (floor(local / block) + 0.5) * block;
	vec2 big_cell = floor(local / (block * 2.0));
	float inside = depth(cell);
	vec4 color = vec4(0.0);
	if (inside >= 0.0 && !active) {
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
		float heat = hash(big_cell + floor(clock * 3.0 + hash(big_cell) * 3.0) * 7.0);
		float vein = sin(big_cell.x * 0.55 + clock * 1.7) + sin(big_cell.y * 0.9 - clock * 1.3) + heat * 0.9;
		color = vec4(vein > 1.35 ? CORE : (vein > -0.25 ? LAVA : EMBER), 1.0);
		if (is_rim(cell, block * 1.0)) {
			color.rgb = CRUST;
		} else if (is_rim(cell, block * 3.0)) {
			color.rgb = CORE;
		}
		if (cooling > 0.0) {
			color.rgb = mix(CRUST, EMBER, step(cooling, 0.3) * step(0.6, heat));
			color.a = step(cooling, hash(big_cell));
		}
	}
	COLOR = color;
}
