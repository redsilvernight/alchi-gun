class_name GroundZone
extends Node2D

signal landed

const SHADER: Shader = preload("res://scripts/effects/ground_zone.gdshader")
const COOLING_TIME := 0.45

var _reach := Vector2.ZERO
var _radius: float
var _warning: float
var _linger: float
var _grow: float
var _damage: float
var _ratio := MeleeStrikeVfx.GROUND_RATIO
var _time := 0.0
var _has_landed := false
var _material := ShaderMaterial.new()
var _contour: Node2D = null

static func spawn(parent: Node, from: Vector2, to: Vector2, radius: float, warning: float, linger := 0.0, grow := 0.0, damage := 0.0) -> GroundZone:
	var zone := GroundZone.new()
	zone._reach = to - from
	zone._radius = radius
	zone._warning = warning
	zone._linger = linger
	zone._grow = grow
	zone._damage = damage
	zone.z_index = PixelEffect.BELOW
	zone.light_mask = 0
	zone._material.shader = SHADER
	zone._material.set_shader_parameter("radius", radius)
	zone._material.set_shader_parameter("ground_ratio", MeleeStrikeVfx.GROUND_RATIO)
	zone._material.set_shader_parameter("block", PixelEffect.BLOCK)
	zone.material = zone._material
	zone.add_to_group(PixelEffect.ALERTS)
	parent.add_child(zone)
	zone.global_position = from
	zone._update_shader()
	return zone

func set_acid(is_acid: bool) -> void:
	_material.set_shader_parameter("acid", is_acid)

func set_mercury() -> void:
	_material.set_shader_parameter("mercury", true)

# Bord de l'annonce repete au-dessus des corps, pour rester lisible sous un grand boss.
func show_contour() -> void:
	_contour = Node2D.new()
	_contour.z_index = PixelEffect.ABOVE - PixelEffect.BELOW
	_contour.light_mask = 0
	_contour.material = _material.duplicate()
	_contour.material.set_shader_parameter("only_rim", true)
	_contour.draw.connect(func() -> void: _contour.draw_rect(_bounds(), Color.WHITE))
	add_child(_contour)

# Cercle vu a l'ecran (1.0) au lieu de l'ellipse au sol : l'interieur de l'anneau de L'Ouroboros.
func set_ratio(ratio: float) -> void:
	_ratio = ratio
	_material.set_shader_parameter("ground_ratio", ratio)
	queue_redraw()

static func covers(point: Vector2, from: Vector2, to: Vector2, radius: float, ratio := MeleeStrikeVfx.GROUND_RATIO) -> bool:
	var flatten := Vector2(1.0, ratio)
	var local := (point - from) / flatten
	return local.distance_to(Geometry2D.get_closest_point_to_segment(local, Vector2.ZERO, (to - from) / flatten)) <= radius

static func damage_players(tree: SceneTree, from: Vector2, to: Vector2, radius: float, damage: float, ratio := MeleeStrikeVfx.GROUND_RATIO) -> void:
	for player: Node2D in tree.get_nodes_in_group("Players"):
		if not player.is_dead and covers(player.global_position + MeleeStrike.GROUND_OFFSET, from, to, radius, ratio):
			player.take_damage(damage)

func warns_at(point: Vector2) -> bool:
	return covers(point, global_position, global_position + _reach, _radius, _ratio)

func is_burning() -> bool:
	return _has_landed and _time < _warning + _linger

func current_end() -> Vector2:
	var grown := clampf((_time - _warning) / _grow, 0.0, 1.0) if _grow > 0.0 else 1.0
	return global_position + _reach * grown

func _physics_process(delta: float) -> void:
	_time += delta
	if _time >= _warning and not _has_landed:
		_has_landed = true
		landed.emit()
		if _linger <= 0.0:
			_hurt()
			queue_free()
			return
	if is_burning():
		_hurt()
	if _time >= _warning + _linger + COOLING_TIME:
		queue_free()
	_update_shader()

func _hurt() -> void:
	if _damage > 0.0 and multiplayer.is_server():
		damage_players(get_tree(), global_position, current_end(), _radius, _damage, _ratio)

func _update_shader() -> void:
	var reach := current_end() - global_position
	_material.set_shader_parameter("reach", reach / Vector2(1.0, _ratio))
	_material.set_shader_parameter("clock", _time)
	_material.set_shader_parameter("active", _time >= _warning)
	_material.set_shader_parameter("progress", _time / maxf(_warning, 0.001))
	_material.set_shader_parameter("cooling", maxf(0.0, (_time - _warning - _linger) / COOLING_TIME))
	if _contour != null:
		_contour.visible = _time < _warning + _linger
		_contour.material.set_shader_parameter("reach", reach / Vector2(1.0, _ratio))
		_contour.material.set_shader_parameter("active", _time >= _warning)

func _bounds() -> Rect2:
	var margin := Vector2(_radius, _radius * _ratio) + Vector2.ONE * PixelEffect.BLOCK * 2.0
	return Rect2(Vector2.ZERO, _reach).abs().grow_individual(margin.x, margin.y, margin.x, margin.y)

func _draw() -> void:
	draw_rect(_bounds(), Color.WHITE)
