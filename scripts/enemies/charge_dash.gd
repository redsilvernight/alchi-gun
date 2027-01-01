class_name ChargeDash
extends AnnouncedAttack

const WALL_MASK := 92
const WALL_CLEARANCE := 4.0
const GHOST_INTERVAL := 0.05
const PULL_BACK := 14.0
const WINDUP_SFX := "enemy_charger_windup"
const LUNGE_SFX := "enemy_charger_dash"
const CRASH_SFX := "enemy_charger_crash"
const STAND_UP_TIME := 0.35

@export var charge_range := 380.0
@export var dash_speed := 650.0
@export var dash_duration := 0.45
@export var recover := 1.2
@export var lane_radius := 46.0

@onready var _rest_layer: int = _enemy.collision_layer

var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _hits_wall := false
var _ghost_count := 0
var _has_arrived := false
var _has_stopped := false

func _dash_time() -> float:
	return _from.distance_to(_to) / dash_speed

func _server_tick(_delta: float) -> void:
	if not is_striking():
		_try_start()
	elif _time >= windup and not _has_arrived:
		var before := _enemy.global_position
		_enemy.global_position = _from.move_toward(_to, dash_speed * (_time - windup))
		_has_arrived = _enemy.global_position == _to
		for player: Node2D in get_tree().get_nodes_in_group("Players"):
			if not player.is_dead and GroundZone.covers(player.global_position, before, _enemy.global_position, lane_radius):
				_hurt(player, _enemy.damage)

func _try_start() -> void:
	var player: Node2D = _enemy._closest_living_player()
	if player == null or not _enemy.active or _enemy.is_being_pulled() or _enemy.global_position.distance_to(player.global_position) > charge_range:
		return
	var from := _enemy.global_position
	var direction := from.direction_to(player.global_position)
	var full := direction * dash_speed * dash_duration
	var travel := _clear_travel(full)
	_rpc_charge.rpc(from, from + travel, direction, travel != full)

func _clear_travel(travel: Vector2) -> Vector2:
	var collision: CollisionShape2D = _enemy.get_node("CollisionShape2D")
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collision.shape
	query.transform = collision.global_transform
	query.collision_mask = WALL_MASK
	query.motion = travel
	var free_ratio := _enemy.get_world_2d().direct_space_state.cast_motion(query)[0]
	return travel if free_ratio >= 1.0 else travel.limit_length(maxf(0.0, travel.length() * free_ratio - WALL_CLEARANCE))

func _send_state(peer_id: int) -> void:
	_rpc_charge.rpc_id(peer_id, _from, _to, _direction, _hits_wall, _time)

@rpc("authority", "call_local", "reliable")
func _rpc_charge(from: Vector2, to: Vector2, direction: Vector2, hits_wall: bool, elapsed := 0.0) -> void:
	_begin(direction, elapsed)
	_has_arrived = false
	_from = from
	_to = to
	_hits_wall = hits_wall
	_ghost_count = 0
	_has_stopped = false
	var lane := GroundZone.spawn(_enemy.get_parent(), from + GROUND_OFFSET, to + GROUND_OFFSET, lane_radius, windup + _dash_time())
	lane._time = elapsed
	_warning = lane
	_play_warning_sfx(WINDUP_SFX, elapsed)

func _animate() -> void:
	var dash_end := windup + _dash_time()
	if _time < windup:
		var progress := _time / windup
		_pose(int(progress * 5.0), Vector2(1.0 + 0.14 * progress, 1.0 - 0.16 * progress))
		_shift(-_direction * PULL_BACK * progress)
		_warn_on_body(progress)
	elif _time < dash_end:
		_pose_dash()
	elif _time < dash_end + recover:
		_pose_recover(_time - dash_end)
	else:
		_finish()

func _pose_dash() -> void:
	_enemy.motion.set_tint(Color.TRANSPARENT)
	_pose(5, Vector2(1.2, 0.86).lerp(Vector2(0.9, 1.16), absf(_direction.y)))
	if _ghost_count == 0:
		_enemy.collision_layer = 0
		AudioManager.play_sfx_at(LUNGE_SFX, _enemy.global_position)
	if _time >= windup + _ghost_count * GHOST_INTERVAL:
		_ghost_count += 1
		MeleeStrikeVfx.trail(_sprite, _enemy.get_parent(), Vector2.ZERO, 1.0)
		MeleeStrikeVfx.dust(_enemy.get_parent(), _enemy.motion.feet_position())

func _pose_recover(since: float) -> void:
	if not _has_stopped:
		_has_stopped = true
		_stop()
	var flattening := (0.34 if _hits_wall else 0.18) * maxf(0.0, 1.0 - since / STAND_UP_TIME)
	var panting := 0.03 * roundf(sin(since * 14.0)) if since > STAND_UP_TIME else 0.0
	var is_side := absf(_direction.x) > absf(_direction.y)
	_pose(5 if since < STAND_UP_TIME else (2 if since < recover * 0.7 else 0), Vector2(1.0 - flattening, 1.0 + flattening * 0.5) if _hits_wall and is_side else Vector2(1.0 + flattening, 1.0 - flattening - panting))

func _stop() -> void:
	_enemy.collision_layer = _rest_layer
	_enemy.motion.set_tint(Color.TRANSPARENT)
	var world := _enemy.get_parent()
	MeleeStrikeVfx.dust(world, _enemy.motion.feet_position())
	if not _hits_wall:
		return
	AudioManager.play_sfx_at(CRASH_SFX, _enemy.global_position)
	MeleeStrikeVfx.ground_slam(world, _to + GROUND_OFFSET + _direction * lane_radius * 0.5, lane_radius * 1.3)
	MeleeStrikeVfx.impact(world, _to + _direction * 40.0, -_direction)

func _finish() -> void:
	super()
	_enemy.collision_layer = _rest_layer
