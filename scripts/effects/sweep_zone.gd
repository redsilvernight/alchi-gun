class_name SweepZone
extends Node2D

const SHADER: Shader = preload("res://scripts/effects/sweep_zone.gdshader")

var inner: float
var outer: float
var aim: float
var half_angle: float
var turn: float
var jet_half_angle: float
var jet := -INF
var room: Rect2

var _material := ShaderMaterial.new()

static func spawn(parent: Node, at: Vector2, radii: Vector2, direction: Vector2, half: float, jet_half: float, turn_side: float, floor_area: Rect2) -> SweepZone:
	var zone := SweepZone.new()
	zone.inner = radii.x
	zone.outer = radii.y
	zone.aim = direction.angle()
	zone.half_angle = half
	zone.jet_half_angle = jet_half
	zone.turn = turn_side
	zone.room = floor_area
	zone.z_index = PixelEffect.BELOW
	zone.light_mask = 0
	zone._material.shader = SHADER
	zone.material = zone._material
	for parameter: StringName in [&"inner", &"outer", &"aim", &"half_angle", &"turn", &"jet_half_angle"]:
		zone._material.set_shader_parameter(parameter, zone.get(parameter))
	zone._material.set_shader_parameter("ground_ratio", MeleeStrikeVfx.GROUND_RATIO)
	zone._material.set_shader_parameter("block", PixelEffect.BLOCK)
	zone._material.set_shader_parameter("room", Vector4(floor_area.position.x, floor_area.position.y, floor_area.end.x, floor_area.end.y))
	zone.add_to_group(PixelEffect.ALERTS)
	parent.add_child(zone)
	zone.global_position = at
	return zone

func warn(progress: float, clock: float) -> void:
	_material.set_shader_parameter("progress", progress)
	_material.set_shader_parameter("clock", clock)

func spray(jet_angle: float, clock: float) -> void:
	jet = jet_angle
	_material.set_shader_parameter("spraying", true)
	_material.set_shader_parameter("jet", jet)
	_material.set_shader_parameter("clock", clock)

func warns_at(point: Vector2) -> bool:
	var angle := _angle_at(point)
	return _is_in_range(point) and angle >= maxf(-half_angle, jet - jet_half_angle) and angle <= half_angle

func jet_covers(point: Vector2) -> bool:
	return _is_in_range(point) and absf(_angle_at(point) - jet) <= jet_half_angle

func point_at(angle: float, reach: float) -> Vector2:
	return global_position + Vector2.from_angle(aim + angle * turn) * reach * Vector2(1.0, MeleeStrikeVfx.GROUND_RATIO)

func _to_ground(point: Vector2) -> Vector2:
	return (point - global_position) / Vector2(1.0, MeleeStrikeVfx.GROUND_RATIO)

func _angle_at(point: Vector2) -> float:
	return angle_difference(aim, _to_ground(point).angle()) * turn

func _is_in_range(point: Vector2) -> bool:
	var reach := _to_ground(point).length()
	return reach >= inner and reach <= outer and room.has_point(point)

func _draw() -> void:
	var half := Vector2(outer, outer * MeleeStrikeVfx.GROUND_RATIO) + Vector2.ONE * PixelEffect.BLOCK * 2.0
	draw_rect(Rect2(-half, half * 2.0), Color.WHITE)
