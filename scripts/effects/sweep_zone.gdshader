shader_type canvas_item;
render_mode unshaded;

// Secteur balaye par un jet. "sweep" va de -half_angle a +half_angle dans le sens du jet ; tout ce que le jet a depasse disparait.
uniform float inner = 120.0;
uniform float outer = 480.0;
uniform float aim = 0.0;
uniform float half_angle = 1.0;
uniform float turn = 1.0;
uniform float jet = 0.0;
uniform float jet_half_angle = 0.1;
uniform bool spraying = false;
uniform float progress = 0.0;
uniform float clock = 0.0;
uniform float ground_ratio = 0.6;
uniform float block = 2.6;
uniform vec4 room = vec4(-100000.0, -100000.0, 100000.0, 100000.0);

const vec3 OUTLINE = vec3(0.24, 0.12, 0.12);
const vec3 WARNING = vec3(1.0, 0.3, 0.2);
const vec3 ACID_BODY = vec3(0.14, 0.34, 0.17);
const vec3 ACID_LIGHT = vec3(0.38, 0.65, 0.24);
const vec3 ACID_RIM = vec3(0.66, 0.84, 0.35);

varying vec2 local;
varying vec2 world;

float hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

float sweep_angle(vec2 point) {
	float angle = atan(point.y, point.x) - aim;
	return (angle - TAU * floor(angle / TAU + 0.5)) * turn;
}

float depth(vec2 cell) {
	vec2 point = cell / vec2(1.0, ground_ratio);
	float reach = length(point);
	float angle = sweep_angle(point);
	float start = spraying ? jet - jet_half_angle : -half_angle;
	return min(min(outer - reach, reach - inner), min(angle - start, half_angle - angle) * reach);
}

bool is_rim(vec2 cell, float width) {
	return depth(cell + vec2(width, 0.0)) < 0.0 || depth(cell - vec2(width, 0.0)) < 0.0
		|| depth(cell + vec2(0.0, width)) < 0.0 || depth(cell - vec2(0.0, width)) < 0.0;
}

void vertex() {
	local = VERTEX;
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 cell = (floor(local / block) + 0.5) * block;
	vec2 big_cell = floor(local / (block * 2.0));
	vec4 color = vec4(0.0);
	bool in_room = world.x > room.x && world.y > room.y && world.x < room.z && world.y < room.w;
	if (in_room && depth(cell) >= 0.0) {
		vec2 point = cell / vec2(1.0, ground_ratio);
		float reach = length(point);
		float angle = sweep_angle(point);
		bool last_call = spraying || progress > 0.82;
		bool filled = spraying || reach <= mix(inner, outer, progress / 0.82);
		float along = angle * reach + abs(reach - (inner + outer) * 0.5) * 0.7 - clock * 260.0;
		if (mod(big_cell.x + big_cell.y, 2.0) < 0.5 && filled) {
			color = vec4(WARNING, last_call ? 0.62 : 0.34);
		}
		if (mod(along, 156.0) < 18.0 && abs(reach - (inner + outer) * 0.5) < (outer - inner) * 0.3) {
			color = vec4(WARNING, last_call ? 0.95 : 0.6);
		}
		if (is_rim(cell, block * 2.0)) {
			color = vec4(WARNING, 1.0);
		} else if (is_rim(cell, block * 3.0)) {
			color = vec4(OUTLINE, 0.8);
		}
		if (spraying && angle < jet + jet_half_angle) {
			float foam = hash(big_cell + floor(clock * 14.0));
			color = vec4(foam > 0.8 ? ACID_RIM : (foam > 0.4 ? ACID_LIGHT : ACID_BODY), 1.0);
		}
	}
	COLOR = color;
}
