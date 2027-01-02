class_name BossBase
extends EnemyBase

const GROUND_OFFSET := MeleeStrike.GROUND_OFFSET
const LIFEPOINT_GROWTH_PER_FLOOR := 0.10
const DAMAGE_GROWTH_PER_FLOOR := 0.05
const PAUSE_REDUCTION_PER_FLOOR := 0.03
const MIN_PAUSE_MULTIPLIER := 0.5
const PHASE_CHANGE_DURATION := 1.0
const FREE_MARGIN := 0.3
const HIT_POSE_DURATION := 0.21
const HIT_POSE_INTERVAL := 0.8
const HIT_STRENGTH := 0.4
const SHAKE_RANGE := 1000.0
const PLAYER_LAYER := 1
const BODY_LAYER := 2
const WALL_MASK := 92
const WALL_CLEARANCE := 4.0
const ROOM_MARGIN := 110.0
const WARNING_TINT := Color(1.0, 0.3, 0.2, 0.7)
const SILHOUETTE_COLOR := Color(0.96, 0.95, 0.86)
const SILHOUETTE_ALPHA := 0.8
const SILHOUETTE_FADE_SPEED := 6.0
const SILHOUETTE_MARGIN := 12.0
const SHADOW_COLOR := Color(0.06, 0.04, 0.07, 0.42)

@export var display_name := "Boss"
@export var boss_max_lifepoint := 200.0
@export var speed := 100.0
@export var preferred_range := 230.0
@export var retreat_range := 180.0
@export var shadow_radius := 130.0
@export var pause_by_phase: Array[float] = [1.0, 0.8, 0.6]
@export var phase_thresholds: Array[float] = [0.5, 0.2]
@export var death_duration := 1.2

@onready var _sprite: AnimatedSprite2D = $Sprite2D

var phase := 1
var action := &"dormant"
var facing := Vector2.DOWN
var moving := false

var _damage_multiplier := 1.0
var _pause_multiplier := 1.0
var _action_time := 0.0
var _previous_time := 0.0
var _action_duration := INF
var _hit_pose_age := HIT_POSE_INTERVAL
var _has_exploded := false
var _zones: Array[GroundZone] = []
var _silhouettes: Dictionary[Node2D, Sprite2D] = {}
var _is_acid := false
var _room := Rect2()

func _ready() -> void:
	var floor_bonus: int = RunManager.current_floor - 1
	max_lifepoint = boss_max_lifepoint * (1.0 + LIFEPOINT_GROWTH_PER_FLOOR * floor_bonus)
	_damage_multiplier = 1.0 + DAMAGE_GROWTH_PER_FLOOR * floor_bonus
	_pause_multiplier = maxf(MIN_PAUSE_MULTIPLIER, 1.0 - PAUSE_REDUCTION_PER_FLOOR * floor_bonus)
	super()
	add_to_group("Boss")
	can_take_damage = false
	motion.ground_line = (GROUND_OFFSET.y - _sprite.position.y) / _sprite.scale.y
	died.disconnect(motion.die)
	died.connect(_on_died)
	if multiplayer.is_server():
		multiplayer.peer_connected.connect(_send_state)
	_animate()

# Le boss a sa propre progression (LIFEPOINT_GROWTH_PER_FLOOR).
func _floor_lifepoint_multiplier() -> float:
	return 1.0

@rpc("any_peer", "call_local", "reliable")
func _rpc_reveal() -> void:
	visible = true
	if multiplayer.is_server() and action == &"dormant" and _action_duration == INF:
		_start(&"dormant", _dormant_duration())

func _dormant_duration() -> float:
	return 0.6

func _start(next_action: StringName, duration: float, direction := facing) -> void:
	_rpc_action.rpc(next_action, duration, direction)

@rpc("authority", "call_local", "reliable")
func _rpc_action(next_action: StringName, duration: float, direction: Vector2) -> void:
	if is_dead:
		return
	action = next_action
	facing = direction
	moving = false
	velocity = Vector2.ZERO
	_action_duration = duration
	_action_time = 0.0
	_previous_time = -1.0
	can_take_damage = not (action in [&"dormant", &"intro"] or _is_changing_phase())
	motion.set_tint(Color.TRANSPARENT)
	if _is_changing_phase():
		phase += 1
		_clear_zones()
	_on_action_started()

func _is_changing_phase() -> bool:
	return action.begins_with("phase")

func _physics_process(delta: float) -> void:
	_previous_time = _action_time if _action_time > 0.0 else -1.0
	_action_time += delta
	_hit_pose_age += delta
	if is_dead:
		_on_death_tick()
		if _action_time >= death_duration and not _has_exploded:
			_has_exploded = true
			queue_redraw()
			_on_explode()
			motion.die()
		return
	_on_action_tick()
	_update_body()
	if not multiplayer.is_server():
		return
	if action == &"walk" and not _process_pull(delta):
		_walk_to_target()
	if _action_time >= _action_duration:
		_advance()

func _is_passable() -> bool:
	return false

func _update_body() -> void:
	var is_solid := collision_layer != 0
	var should_be_solid := not _is_passable() and (is_solid or not _overlaps_player())
	if should_be_solid != is_solid:
		collision_layer = BODY_LAYER if should_be_solid else 0
		set_collision_mask_value(PLAYER_LAYER, should_be_solid)

func _overlaps_player() -> bool:
	var query := _body_query(PLAYER_LAYER)
	query.margin = 2.0
	return get_world_2d().direct_space_state.intersect_shape(query).any(func(hit: Dictionary) -> bool:
		return hit["collider"].is_in_group("Players") and not hit["collider"].is_dead)

func _body_query(mask: int) -> PhysicsShapeQueryParameters2D:
	var collision: CollisionShape2D = $CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collision.shape
	query.transform = collision.global_transform
	query.collision_mask = mask
	return query

func _clear_travel(travel: Vector2) -> Vector2:
	var query := _body_query(WALL_MASK)
	query.motion = travel
	var free_ratio := get_world_2d().direct_space_state.cast_motion(query)[0]
	return travel if free_ratio >= 1.0 else travel.limit_length(maxf(0.0, travel.length() * free_ratio - WALL_CLEARANCE))

func _landing_points(count: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for player: Node2D in get_tree().get_nodes_in_group("Players"):
		if not player.is_dead:
			points.append(player.global_position + GROUND_OFFSET)
	if points.is_empty():
		return points
	var center := points[0]
	var extra := maxi(0, count - points.size())
	var start_angle := randf() * TAU
	for i in extra:
		var ring := Vector2.from_angle(start_angle + TAU * i / extra) * randf_range(165.0, 230.0)
		points.append(_inside_room(center + ring * Vector2(1.0, MeleeStrikeVfx.GROUND_RATIO + 0.15)))
	return points

func _room_area(margin: float) -> Rect2:
	if not _room.has_area():
		var room_size := Vector2(Room.ROOM_WIDTH_PX, Room.ROOM_HEIGHT_PX)
		_room = Rect2((global_position / room_size).floor() * room_size, room_size)
	return _room.grow(-margin)

func _inside_room(point: Vector2) -> Vector2:
	var area := _room_area(ROOM_MARGIN)
	return point.clamp(area.position, area.end)

func _warn_with_tint() -> void:
	var progress := _action_time / _action_duration
	motion.set_tint(WARNING_TINT if progress > 0.6 and progress < 0.85 and int(_action_time * 20.0) % 2 == 0 else Color.TRANSPARENT)

func _walk_to_target() -> void:
	var player := _closest_living_player()
	moving = false
	if player == null or not active:
		return
	facing = global_position.direction_to(player.global_position)
	var distance := global_position.distance_to(player.global_position)
	if distance > preferred_range:
		moving = true
		move_toward_position(player.global_position, speed)
	elif distance < retreat_range:
		moving = true
		move(-facing, speed)

func _on_nav_velocity_computed(safe_velocity: Vector2) -> void:
	if moving and action == &"walk" and not is_dead:
		super(safe_velocity)

func _advance() -> void:
	if _has_pending_phase():
		_start(StringName("phase%d" % (phase + 1)), PHASE_CHANGE_DURATION)
	else:
		_next_action()

func _has_pending_phase() -> bool:
	return phase <= phase_thresholds.size() and lifepoint <= max_lifepoint * phase_thresholds[phase - 1]

func take_damage(degat: float) -> void:
	super(degat)
	if multiplayer.is_server() and not is_dead and can_take_damage and not _is_committed() and _has_pending_phase():
		_advance()

func _start_walk() -> void:
	_start(&"walk", pause_by_phase[phase - 1] * _pause_multiplier)

func _passed(moment: float) -> bool:
	return _previous_time < moment and _action_time >= moment

func ground_position() -> Vector2:
	return global_position + GROUND_OFFSET

func _next_action() -> void:
	_start_walk()

func _is_committed() -> bool:
	return false

func _on_action_started() -> void:
	pass

func _on_action_tick() -> void:
	pass

func _on_death_tick() -> void:
	pass

func _on_explode() -> void:
	pass

func _animation_facing() -> Vector2:
	return facing

func _animation_base() -> String:
	if action == &"dormant":
		return "intro"
	if action == &"walk":
		if _hit_pose_age < HIT_POSE_DURATION:
			return "hit"
		return "walk" if moving else "idle"
	return action

func _process(delta: float) -> void:
	super(delta)
	if not _has_exploded:
		_animate()
	_show_hidden_players(delta)

func screen_rect() -> Rect2:
	var texture := SpriteMotion.current_texture(_sprite)
	var used := SpriteMotion.used_rect(texture)
	return _sprite.get_global_transform_with_canvas() * Rect2(used.position - texture.get_size() * 0.5, used.size)

func _show_hidden_players(delta: float) -> void:
	for player: Node2D in get_tree().get_nodes_in_group("Players"):
		var silhouette: Sprite2D = _silhouettes.get(player)
		var alpha := silhouette.modulate.a if silhouette != null else 0.0
		alpha = move_toward(alpha, SILHOUETTE_ALPHA if _hides(player, alpha > 0.0) else 0.0, SILHOUETTE_FADE_SPEED * delta)
		if silhouette == null and alpha > 0.0:
			silhouette = _add_silhouette(player)
		if silhouette != null:
			silhouette.modulate.a = alpha
			_match_silhouette(silhouette, player.get_node("Sprite2D"))

# La marge change de signe une fois la silhouette visible, pour ne pas clignoter au bord du corps.
func _hides(player: Node2D, is_shown: bool) -> bool:
	if is_dead or not visible or player.is_dead or player.global_position.y >= global_position.y:
		return false
	var collision: CollisionShape2D = $Hurtbox/CollisionShape2D
	var capsule: CapsuleShape2D = collision.shape
	var offset := player.global_position - collision.global_position
	var half := capsule.height * 0.5 - capsule.radius
	offset.y -= clampf(offset.y, -half, half)
	return offset.length() < capsule.radius + (SILHOUETTE_MARGIN if is_shown else -SILHOUETTE_MARGIN)

func _add_silhouette(player: Node2D) -> Sprite2D:
	var silhouette := Sprite2D.new()
	silhouette.material = SpriteMotion.flat_material(SILHOUETTE_COLOR)
	silhouette.z_index = PixelEffect.ABOVE
	silhouette.light_mask = 0
	add_child(silhouette)
	_silhouettes[player] = silhouette
	player.tree_exiting.connect(_remove_silhouette.bind(player))
	return silhouette

func _remove_silhouette(player: Node2D) -> void:
	_silhouettes[player].queue_free()
	_silhouettes.erase(player)

func _match_silhouette(silhouette: Sprite2D, hero: AnimatedSprite2D) -> void:
	silhouette.texture = SpriteMotion.current_texture(hero)
	silhouette.texture_filter = hero.texture_filter
	silhouette.global_transform = hero.global_transform
	silhouette.offset = hero.offset
	silhouette.flip_h = hero.flip_h
	silhouette.visible = silhouette.modulate.a > 0.0

func _animate() -> void:
	var base := _animation_base()
	var direction := "-" + FacingDirection.label_for(_animation_facing())
	var animation := StringName("%s_p%d%s" % [base, phase, direction])
	var frames := _sprite.sprite_frames
	if not frames.has_animation(animation):
		animation = StringName(base + direction)
	var count := frames.get_frame_count(animation)
	var frame := int(_action_time * frames.get_animation_speed(animation))
	if action == &"dormant":
		frame = 0
	elif base == "hit":
		frame = int(_hit_pose_age / HIT_POSE_DURATION * count)
	elif not frames.get_animation_loop(animation):
		frame = int(_action_time / _action_duration * count)
	_sprite.animation = animation
	_sprite.frame = frame % count if frames.get_animation_loop(animation) else mini(frame, count - 1)

func _flash_hit() -> void:
	var player := _closest_living_player()
	motion.hit(player.global_position.direction_to(global_position) if player != null else Vector2.ZERO, SpriteMotion.RECOIL_DISTANCE, HIT_STRENGTH)
	if _hit_pose_age >= HIT_POSE_INTERVAL:
		_hit_pose_age = 0.0

@rpc("authority", "call_local", "reliable")
func _rpc_zone(from: Vector2, to: Vector2, radius: float, warning: float, linger: float, grow: float, damage: float, elapsed := 0.0) -> void:
	_add_zone(from, to, radius, warning, linger, grow, damage)._time = elapsed

func _send_state(peer_id: int) -> void:
	_update_health.rpc_id(peer_id, max_lifepoint, lifepoint)
	for zone in _zones:
		if is_instance_valid(zone):
			var from := zone.global_position
			_rpc_zone.rpc_id(peer_id, from, from + zone._reach, zone._radius, zone._warning, zone._linger, zone._grow, 0.0, zone._time)

func _add_zone(from: Vector2, to: Vector2, radius: float, warning: float, linger := 0.0, grow := 0.0, damage := 0.0) -> GroundZone:
	_zones = _zones.filter(is_instance_valid)
	var zone := GroundZone.spawn(get_parent(), from, to, radius, warning, linger, grow, damage)
	zone.set_acid(_is_acid)
	_zones.append(zone)
	return zone

func _clear_zones() -> void:
	for zone in _zones:
		if is_instance_valid(zone):
			zone.set_physics_process(false)
			zone.queue_free()
	_zones.clear()

func _shake(amount: float, duration: float) -> void:
	for player in get_tree().get_nodes_in_group("Players"):
		if player.is_multiplayer_authority() and player.global_position.distance_to(global_position) < SHAKE_RANGE:
			player.shake_camera(amount, duration)

func _on_died() -> void:
	_clear_zones()
	motion.set_tint(Color.TRANSPARENT)
	action = &"death"
	moving = false
	_action_duration = death_duration
	_action_time = 0.0
	collision_layer = 0
	$Hurtbox.set_deferred("monitorable", false)

func _die_and_free() -> void:
	await get_tree().create_timer(death_duration + FREE_MARGIN, false).timeout
	queue_free()

func _exit_tree() -> void:
	_clear_zones()

func _draw() -> void:
	if _has_exploded:
		return
	var step := PixelEffect.BLOCK
	var height := shadow_radius * 0.42
	for row in range(-floori(height / step), floori(height / step) + 1):
		var half := floorf(shadow_radius * sqrt(maxf(0.0, 1.0 - pow(row * step / height, 2.0))) / step) * step
		draw_rect(Rect2(GROUND_OFFSET + Vector2(-half, row * step), Vector2(half * 2.0, step)), SHADOW_COLOR)
