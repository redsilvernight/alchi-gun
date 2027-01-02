extends Area2D
class_name Bullet

enum TrajectoryType { LINEAR, ARC, HOMING }

const TRAIL_AMOUNT: int = 12

@export var spark_color: Color = Color.TRANSPARENT

var velocity: Vector2 = Vector2.ZERO
var damage: float = 0.0
var lifetime: float = 3.0
var _base_speed: float = 0.0
var trajectory: TrajectoryType = TrajectoryType.LINEAR
var impact_effect: ImpactEffect = null
var shooter_id: int = 0
var impact_sfx_key: String = "impact_water"
var impact_sfx_pitch: float = 1.0

var _arc_time: float = 0.0
var _arc_height: float = 90.0
var _arc_duration: float = 1.1
var _arc_direction: Vector2 = Vector2.RIGHT
var _arc_start_position: Vector2 = Vector2.ZERO
var _arc_landed: bool = false
var _arc_vertical_dir: Vector2 = Vector2.UP

var _homing_target: Node2D = null
var _homing_turn_speed: float = 5.0
const HOMING_ACQUIRE_RANGE: float = 500.0

const SPAWN_WALL_GRACE_TIME: float = 0.15
var _time_since_launch: float = 0.0

const WALL_STRUCTURE_LAYER: int = 8

var _sprite_offset: Vector2 = Vector2.ZERO

var bounces_remaining: int = 0
var _hit_targets: Array[Node] = []

func _ready() -> void:
	if spark_color.a > 0.0:
		_add_trail()

func _add_trail() -> void:
	var trail := CPUParticles2D.new()
	trail.amount = TRAIL_AMOUNT
	trail.lifetime = 0.3
	trail.local_coords = false
	trail.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	trail.emission_sphere_radius = 5.0
	trail.gravity = Vector2.ZERO
	trail.scale_amount_min = PixelEffect.BLOCK
	trail.scale_amount_max = PixelEffect.BLOCK * 2.0
	trail.color = spark_color
	trail.show_behind_parent = true
	add_child(trail)

func set_bounce(count: int) -> void:
	bounces_remaining = count

func setup(p_damage: float, p_speed: float, p_lifetime: float = 3.0, p_trajectory: TrajectoryType = TrajectoryType.LINEAR) -> void:
	damage = p_damage
	_base_speed = p_speed
	lifetime = p_lifetime
	trajectory = p_trajectory

func set_impact_effect(effect: ImpactEffect) -> void:
	impact_effect = effect

func set_arc_params(height: float, duration: float) -> void:
	_arc_height = height
	_arc_duration = duration

func set_homing_target(target: Node2D, turn_speed: float = 5.0) -> void:
	_homing_target = target
	_homing_turn_speed = turn_speed

func launch(from_position: Vector2, aim_direction: Vector2) -> void:
	if not is_inside_tree():
		return
	global_position = from_position
	_arc_direction = aim_direction.normalized()
	_arc_vertical_dir = _arc_bulge_direction(_arc_direction)
	velocity = _arc_direction * _base_speed
	rotation = velocity.angle()
	if shooter_id > 0:
		_start_at_muzzle(from_position)
	_arc_start_position = global_position
	if trajectory == TrajectoryType.HOMING:
		_acquire_homing_target()
	if impact_effect != null:
		impact_effect.spawn_projectile_visual(self)
	if multiplayer.is_server():
		var timer := get_tree().create_timer(lifetime, false)
		timer.timeout.connect(queue_free)

func _arc_bulge_direction(direction: Vector2) -> Vector2:
	return Vector2.UP if direction.y <= 0.0 else Vector2.DOWN

func _acquire_homing_target() -> void:
	var target_group: String = "Enemies" if shooter_id > 0 else "Players"
	var closest: Node2D = null
	var closest_distance: float = HOMING_ACQUIRE_RANGE * HOMING_ACQUIRE_RANGE
	for node in get_tree().get_nodes_in_group(target_group):
		if node.is_dead:
			continue
		var distance: float = global_position.distance_squared_to(node.global_position)
		if distance < closest_distance:
			closest_distance = distance
			closest = node
	set_homing_target(closest)

func _physics_process(delta: float) -> void:
	_time_since_launch += delta
	match trajectory:
		TrajectoryType.LINEAR:
			_process_linear(delta)
		TrajectoryType.ARC:
			_process_arc(delta)
		TrajectoryType.HOMING:
			_process_homing(delta)
	if _sprite_offset != Vector2.ZERO:
		_apply_sprite_offset()

# La collision reste sur la ligne de visee ; seule l'image porte la hauteur du canon.
func _start_at_muzzle(origin: Vector2) -> void:
	var offset: Vector2 = HeroMotion.muzzle_offset(_arc_direction)
	var ahead: float = maxf(offset.dot(_arc_direction), 0.0)
	_sprite_offset = offset - _arc_direction * ahead
	var collision_shape: CollisionShape2D = $CollisionShape2D
	var reach: float = (collision_shape.shape as CapsuleShape2D).height * 0.5 + collision_shape.position.x
	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var ray := PhysicsRayQueryParameters2D.create(origin, origin + _arc_direction * (ahead + reach), WALL_STRUCTURE_LAYER)
	var hit: Dictionary = space_state.intersect_ray(ray)
	if hit.is_empty():
		global_position = origin + _arc_direction * ahead
		var overlap := PhysicsShapeQueryParameters2D.new()
		overlap.shape = collision_shape.shape
		overlap.transform = collision_shape.global_transform
		overlap.collision_mask = WALL_STRUCTURE_LAYER
		ray.from = global_position
		ray.to = global_position + _arc_direction * (reach + _base_speed * SPAWN_WALL_GRACE_TIME)
		if space_state.intersect_shape(overlap, 1).is_empty() or not space_state.intersect_ray(ray).is_empty():
			_time_since_launch = SPAWN_WALL_GRACE_TIME
	else:
		global_position = hit["position"] - _arc_direction * (reach + 1.0)
		_time_since_launch = SPAWN_WALL_GRACE_TIME
	_apply_sprite_offset()

func _apply_sprite_offset() -> void:
	($Sprite2D as Sprite2D).position = _sprite_offset.rotated(-rotation)

func drawn_position() -> Vector2:
	var sprite: Node2D = get_node_or_null("Sprite2D")
	return to_global(sprite.position) if sprite != null else global_position

func _process_linear(delta: float) -> void:
	global_position += velocity * delta

func _process_arc(delta: float) -> void:
	if _arc_landed:
		return
	_arc_time += delta
	var t: float = clamp(_arc_time / _arc_duration, 0.0, 1.0)
	var forward_distance: float = _base_speed * _arc_duration * t
	var offset: Vector2 = _arc_direction * forward_distance
	var height_offset: float = 4.0 * _arc_height * t * (1.0 - t)
	global_position = _arc_start_position + offset + _arc_vertical_dir * height_offset
	var height_rate: float = 4.0 * _arc_height * (1.0 - 2.0 * t) / _arc_duration
	var tangent: Vector2 = _arc_direction * _base_speed + _arc_vertical_dir * height_rate
	if tangent.length_squared() > 0.0:
		rotation = tangent.angle()
	if t >= 1.0:
		_land_arc()

func _land_arc() -> void:
	_arc_landed = true
	_trigger_impact_effect(self)
	if multiplayer.is_server():
		queue_free()

func _process_homing(delta: float) -> void:
	if is_instance_valid(_homing_target):
		var desired_direction: Vector2 = (_homing_target.global_position - global_position).normalized()
		var current_direction: Vector2 = velocity.normalized()
		var new_direction: Vector2 = current_direction.slerp(desired_direction, _homing_turn_speed * delta)
		velocity = new_direction * _base_speed
		rotation = velocity.angle()
	global_position += velocity * delta

func _on_body_entered(body: Node) -> void:
	if body.has_node("Hurtbox"):
		return
	if body.name == "Floor" and _time_since_launch < SPAWN_WALL_GRACE_TIME:
		return
	if _try_wall_bounce():
		_hit_targets.clear()
		_trigger_impact_effect(self)
		return
	_resolve_hit(body)


func _on_area_entered(area: Area2D) -> void:
	_resolve_hit(area.get_parent())


func _resolve_hit(target: Node) -> void:
	if target in _hit_targets:
		return
	_hit_targets.append(target)
	var is_damageable: bool = target.has_method("take_damage")
	_trigger_impact_effect(target)
	if is_damageable and _try_bounce(target):
		return
	if not multiplayer.is_server():
		return
	queue_free()

func _trigger_impact_effect(target: Node) -> void:
	if not multiplayer.is_server():
		return
	_rpc_show_impact.rpc(global_position, target.get_path())
	if target.has_method("take_damage"):
		target.take_damage(damage)
	if impact_effect != null:
		impact_effect.apply(target, global_position, shooter_id)

# Joue par le serveur : la disparition de la balle peut arriver au client avant sa propre collision.
@rpc("authority", "call_local", "reliable")
func _rpc_show_impact(at: Vector2, target_path: NodePath) -> void:
	var target: Node = get_node_or_null(target_path)
	AudioManager.play_sfx_at(impact_sfx_key, at, 0.0, impact_sfx_pitch)
	if impact_effect != null:
		impact_effect.spawn_visual(get_tree(), at, target, _find_shooter())
	if spark_color.a > 0.0:
		AttackVfx.shot_impact(get_parent(), at, velocity.normalized(), spark_color)
	if target != null and target.has_method("take_damage"):
		_notify_local_shooter_hit(target)

func _notify_local_shooter_hit(target: Node) -> void:
	var shooter: Node = _find_shooter()
	if shooter != null and shooter.is_multiplayer_authority():
		shooter.on_hit_dealt(damage, target.max_lifepoint)

func _find_shooter() -> Node:
	if shooter_id <= 0:
		return null
	for player in get_tree().get_nodes_in_group("Players"):
		if player.name.is_valid_int() and int(player.name) == shooter_id:
			return player
	return null

func _try_bounce(hit_target: Node) -> bool:
	if bounces_remaining <= 0:
		return false
	if not (hit_target is Node2D):
		return false
	var normal: Vector2 = global_position - (hit_target as Node2D).global_position
	if normal.length() < 0.01:
		normal = -velocity.normalized()
	normal = normal.normalized()
	global_position += normal * 8.0
	_bounce_off(normal)
	return true

func _try_wall_bounce() -> bool:
	if bounces_remaining <= 0:
		return false
	var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")
	if collision_shape == null or collision_shape.shape == null:
		return false
	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	if space_state == null:
		return false
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collision_shape.shape
	query.transform = collision_shape.global_transform
	query.collision_mask = WALL_STRUCTURE_LAYER
	query.exclude = [get_rid()]
	var result: Dictionary = space_state.get_rest_info(query)
	if result.is_empty():
		return false
	var normal: Vector2 = result.get("normal", Vector2.ZERO)
	if normal == Vector2.ZERO:
		return false
	global_position += normal * 4.0
	_bounce_off(normal)
	return true

func _bounce_off(normal: Vector2) -> void:
	bounces_remaining -= 1
	velocity = velocity.bounce(normal)
	rotation = velocity.angle()
	_arc_time = 0.0
	_arc_start_position = global_position
	_arc_direction = velocity.normalized()
	_arc_vertical_dir = _arc_bulge_direction(_arc_direction)
	_homing_target = null
