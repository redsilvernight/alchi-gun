class_name MeleeStrike
extends AnnouncedAttack

const VERTICAL_GAP := 30.0
const TRAIL_COUNT := 3
const TRAIL_GAP := 26.0
const BACK_ADVANCE := 0.6
const FADE_END := 0.55
const REAPPEAR := 0.75

@export var lunge := 0.1
@export var hold := 0.26
@export var recover := 0.33
@export var cooldown := 0.6
@export var trigger_range := 100.0
@export var lunge_distance := 80.0
@export var contact_distance := 54.0
@export var holds_ground := true
@export var pull_back := 16.0
@export var crouch := 0.1
@export var hop_height := 18.0
@export var squash := 0.15
@export var strike_frame := 5
@export var zone_radius := 0.0
@export var is_blast := false
@export var fade := 1.0
@export var arm_length := 50.0
@export var max_advance := 24.0
@export var windup_sfx := ""
@export var lunge_sfx := "enemy_attack_melee"
@export var slam_sfx := ""

@onready var _area: Area2D = _enemy.get_node("CollisionArea")

var _cooldown_left := 0.0
var _zone_center := Vector2.ZERO
var _resolved := false
var _landed := false
var _trail_count := 0
var _has_slam_sfx := false

func is_busy() -> bool:
	return is_striking() or (holds_ground and is_in_contact())

func is_in_contact() -> bool:
	var player: Node2D = _enemy._closest_living_player()
	return player != null and _gap_to(player) <= 0.0

func _gap_to(player: Node2D) -> float:
	var offset := player.global_position - _enemy.global_position
	return offset.length() - contact_distance - VERTICAL_GAP * absf(offset.normalized().y)

func ready_now() -> void:
	_cooldown_left = 0.0

func _server_tick(delta: float) -> void:
	if not is_striking():
		_cooldown_left -= delta
		_try_start()
	elif _time >= windup and _time < windup + lunge:
		_lunge(delta)
	elif _time >= windup + lunge and not _resolved:
		_resolved = true
		_resolve_hit()

func _try_start() -> void:
	if _cooldown_left > 0.0 or not _enemy.active or _enemy.is_being_pulled():
		return
	var player: Node2D = _enemy._closest_living_player()
	if player == null or not _is_in_trigger(player.global_position):
		return
	_rpc_strike.rpc(_enemy.global_position.direction_to(player.global_position), _enemy.global_position if is_blast else player.global_position)

func _is_in_trigger(point: Vector2) -> bool:
	if is_blast:
		return GroundZone.covers(point, _enemy.global_position, _enemy.global_position, trigger_range)
	return _enemy.global_position.distance_to(point) <= trigger_range

func _lunge(delta: float) -> void:
	var player: Node2D = _enemy._closest_living_player()
	if player == null or is_in_contact():
		return
	_enemy.velocity = _direction * minf(lunge_distance / lunge, _gap_to(player) / delta)
	_enemy.move_and_slide()

func _resolve_hit() -> void:
	_enemy.velocity = Vector2.ZERO
	for player: Node2D in _players_in_reach():
		_hurt(player, _enemy.damage)

func _players_in_reach() -> Array[Node]:
	if zone_radius > 0.0:
		return get_tree().get_nodes_in_group("Players").filter(func(player: Node2D) -> bool:
			return not player.is_dead and GroundZone.covers(player.global_position, _zone_center, _zone_center, zone_radius))
	var players: Array[Node] = []
	for area in _area.get_overlapping_areas():
		var body := area.get_parent()
		if body.is_in_group("Players") and not body.is_dead and _direction.dot(body.global_position - _enemy.global_position) >= 0.0:
			players.append(body)
	return players

func _send_state(peer_id: int) -> void:
	_rpc_strike.rpc_id(peer_id, _direction, _zone_center, _time)

@rpc("authority", "call_local", "reliable")
func _rpc_strike(direction: Vector2, zone_center: Vector2, elapsed := 0.0) -> void:
	_begin(direction, elapsed)
	_zone_center = zone_center
	_resolved = false
	_landed = false
	_trail_count = 0
	_has_slam_sfx = EnemyBase.has_sfx(slam_sfx)
	if EnemyBase.has_sfx(windup_sfx):
		AudioManager.play_sfx_at(windup_sfx, _enemy.global_position)
	if zone_radius > 0.0:
		var warning := MeleeStrikeVfx.warning_zone(_enemy.get_parent(), _zone_center + GROUND_OFFSET, zone_radius, windup + lunge)
		warning._time = elapsed
		_warning = warning

func _animate() -> void:
	if _time < windup:
		_pose_windup(_time / windup)
	elif _time < windup + lunge:
		_pose_lunge((_time - windup) / lunge)
	elif _time < windup + lunge + hold:
		_pose_hold((_time - windup - lunge) / hold)
	elif _time < windup + lunge + hold + recover:
		var progress := (_time - windup - lunge - hold) / recover
		var step := mini(int(progress * 3.0), 2)
		_pose_strike([4, 2, 0][step], Vector2.ONE)
		_shift(_advance() * [0.6, 0.25, 0.0][step])
	else:
		_finish()

func _pose_strike(frame: int, stretch: Vector2) -> void:
	_pose(mini(frame, strike_frame), stretch)

func _pose_windup(progress: float) -> void:
	_pose_strike(mini(1 + int(progress * 4.0), 4), Vector2(1.0 + absf(crouch) * progress, 1.0 - crouch * progress))
	_sprite.position -= _direction * pull_back * progress
	_warn_on_body(progress)
	if fade < 1.0:
		_sprite.self_modulate.a = lerpf(1.0, fade, minf(floorf(progress / FADE_END * 5.0) / 5.0, 1.0)) if progress < REAPPEAR else 1.0

func _pose_lunge(progress: float) -> void:
	_enemy.motion.set_tint(Color.TRANSPARENT)
	if is_blast:
		return
	_pose_strike(5, Vector2(1.2, 0.85).lerp(Vector2(0.88, 1.2), absf(_direction.y)))
	_shift(_advance() * progress + Vector2.UP * hop_height * sin(progress * PI))
	if _trail_count == 0 and not _has_slam_sfx:
		AudioManager.play_sfx_at(lunge_sfx, _enemy.global_position)
	while _trail_count < TRAIL_COUNT and progress * TRAIL_COUNT >= _trail_count:
		_trail_count += 1
		MeleeStrikeVfx.trail(_sprite, _enemy.get_parent(), -_direction * TRAIL_GAP * (TRAIL_COUNT + 1 - _trail_count), lerpf(0.4, 1.0, float(_trail_count) / TRAIL_COUNT))

func _pose_hold(progress: float) -> void:
	var flattening := squash * maxf(0.0, 1.0 - progress * 2.0)
	_pose_strike(5, Vector2(1.0 + flattening, 1.0 - flattening))
	_shift(_advance())
	if not _landed:
		_landed = true
		_land()

func _land() -> void:
	if is_blast:
		AttackVfx.explosion(_enemy.get_parent(), _zone_center + GROUND_OFFSET, zone_radius)
		return
	if _has_slam_sfx:
		AudioManager.play_sfx_at(slam_sfx, _enemy.global_position)
	MeleeStrikeVfx.dust(_enemy.get_parent(), _enemy.motion.feet_position())
	if zone_radius > 0.0:
		MeleeStrikeVfx.ground_slam(_enemy.get_parent(), _zone_center + GROUND_OFFSET, zone_radius)

func _advance() -> Vector2:
	var along := (_zone_center - _enemy.global_position).dot(_direction)
	return _direction * clampf(along - arm_length * _direction.x * _direction.x, 0.0, max_advance * lerpf(1.0, BACK_ADVANCE, maxf(0.0, -_direction.y)))

func _finish() -> void:
	super()
	_cooldown_left = cooldown
	_sprite.self_modulate.a = 1.0
