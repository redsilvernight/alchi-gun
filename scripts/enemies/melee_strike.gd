class_name MeleeStrike
extends Node

const WARNING_TINT := Color(1.0, 0.3, 0.24, 0.8)
const FEET_OFFSET := 30.0
const GROUND_OFFSET := Vector2(0.0, 52.0)
const VERTICAL_GAP := 30.0
const HOP_HEIGHT := 18.0
const TREMBLE_PERIOD := 0.066
const TRAIL_COUNT := 3
const TRAIL_GAP := 26.0
const BACK_ADVANCE := 0.6
const LUNGE_SFX := "enemy_attack_melee"

@export var windup := 0.48
@export var lunge := 0.1
@export var hold := 0.26
@export var recover := 0.33
@export var cooldown := 0.6
@export var trigger_range := 100.0
@export var lunge_distance := 80.0
@export var contact_distance := 54.0
@export var pull_back := 16.0
@export var squash := 0.15
@export var zone_radius := 0.0
@export var arm_length := 50.0
@export var max_advance := 24.0
@export var windup_sfx := ""
@export var slam_sfx := ""

@onready var _enemy: CharacterBody2D = get_parent()
@onready var _sprite: AnimatedSprite2D = _enemy.get_node("Sprite2D")
@onready var _area: Area2D = _enemy.get_node("CollisionArea")
@onready var _rest_position: Vector2 = _sprite.position
@onready var _rest_scale: Vector2 = _sprite.scale

var _time := -1.0
var _cooldown_left := 0.0
var _direction := Vector2.DOWN
var _zone_center := Vector2.ZERO
var _warning: PixelEffect = null
var _resolved := false
var _landed := false
var _trail_count := 0
var _has_slam_sfx := false

func _ready() -> void:
	_sprite.animation_changed.connect(_on_animation_changed)
	_enemy.died.connect(_on_died)

func _on_died() -> void:
	_clear_warning()
	_time = -1.0

func _clear_warning() -> void:
	if is_instance_valid(_warning):
		_warning.queue_free()

func _on_animation_changed() -> void:
	if not multiplayer.is_server() and not is_striking():
		_sprite.play()

func is_striking() -> bool:
	return _time >= 0.0

func is_in_contact() -> bool:
	var player: Node2D = _enemy._closest_living_player()
	return player != null and _gap_to(player) <= 0.0

func _gap_to(player: Node2D) -> float:
	var offset := player.global_position - _enemy.global_position
	return offset.length() - contact_distance - VERTICAL_GAP * absf(offset.normalized().y)

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or _enemy.is_dead:
		return
	if not is_striking():
		_cooldown_left -= delta
		_try_start()
		return
	if _enemy.is_being_pulled():
		_rpc_cancel.rpc()
		return
	if _time >= windup and _time < windup + lunge:
		_lunge(delta)
	elif _time >= windup + lunge and not _resolved:
		_resolved = true
		_resolve_hit()

func _try_start() -> void:
	if _cooldown_left > 0.0 or not _enemy.active or _enemy.is_being_pulled():
		return
	var player: Node2D = _enemy._closest_living_player()
	if player == null or _enemy.global_position.distance_to(player.global_position) > trigger_range:
		return
	_enemy.velocity = Vector2.ZERO
	_rpc_strike.rpc(_enemy.global_position.direction_to(player.global_position), player.global_position)

func _lunge(delta: float) -> void:
	var player: Node2D = _enemy._closest_living_player()
	if player == null or is_in_contact():
		return
	_enemy.velocity = _direction * minf(lunge_distance / lunge, _gap_to(player) / delta)
	_enemy.move_and_slide()

func _resolve_hit() -> void:
	_enemy.velocity = Vector2.ZERO
	for player: Node2D in _players_in_reach():
		var life_before: float = player.lifepoint
		player.take_damage(_enemy.damage)
		if player.lifepoint < life_before:
			_rpc_impact.rpc(player.get_path())

func _players_in_reach() -> Array[Node]:
	if zone_radius > 0.0:
		return get_tree().get_nodes_in_group("Players").filter(func(player: Node2D) -> bool:
			var offset := player.global_position - _zone_center
			offset.y /= MeleeStrikeVfx.GROUND_RATIO
			return not player.is_dead and offset.length() <= zone_radius)
	var players: Array[Node] = []
	for area in _area.get_overlapping_areas():
		var body := area.get_parent()
		if body.is_in_group("Players") and not body.is_dead:
			players.append(body)
	return players

@rpc("authority", "call_local", "reliable")
func _rpc_strike(direction: Vector2, zone_center: Vector2) -> void:
	_direction = direction
	_zone_center = zone_center
	_time = 0.0
	_resolved = false
	_landed = false
	_trail_count = 0
	_has_slam_sfx = EnemyBase.has_sfx(slam_sfx)
	if EnemyBase.has_sfx(windup_sfx):
		AudioManager.play_sfx_at(windup_sfx, _enemy.global_position)
	_sprite.animation = StringName("attack-" + FacingDirection.label_for(_direction))
	_sprite.pause()
	if zone_radius > 0.0:
		_warning = MeleeStrikeVfx.warning_zone(_enemy.get_parent(), _zone_center + GROUND_OFFSET, zone_radius, windup + lunge)

@rpc("authority", "call_local", "reliable")
func _rpc_cancel() -> void:
	_clear_warning()
	if is_striking():
		_finish()

@rpc("authority", "call_local", "reliable")
func _rpc_impact(player_path: NodePath) -> void:
	var player := get_node_or_null(player_path) as Node2D
	if player == null:
		return
	MeleeStrikeVfx.impact(_enemy.get_parent(), player.global_position - _direction * 14.0, _direction)

func _process(delta: float) -> void:
	if not is_striking():
		return
	_time += delta
	if _time < windup:
		_pose_windup(_time / windup)
	elif _time < windup + lunge:
		_pose_lunge((_time - windup) / lunge)
	elif _time < windup + lunge + hold:
		_pose_hold((_time - windup - lunge) / hold)
	elif _time < windup + lunge + hold + recover:
		var progress := (_time - windup - lunge - hold) / recover
		var step := mini(int(progress * 3.0), 2)
		_pose([4, 2, 0][step], Vector2.ONE)
		_shift(_advance() * [0.6, 0.25, 0.0][step])
	else:
		_finish()

func _pose_windup(progress: float) -> void:
	_pose(mini(1 + int(progress * 4.0), 4), Vector2(1.0 + 0.1 * progress, 1.0 - 0.1 * progress))
	_sprite.position -= _direction * pull_back * progress
	if progress > 0.6:
		_sprite.position.x += 3.0 if fmod(_time, TREMBLE_PERIOD) < TREMBLE_PERIOD * 0.5 else -3.0
		_enemy.motion.set_tint(WARNING_TINT if progress < 0.85 else Color.TRANSPARENT)

func _pose_lunge(progress: float) -> void:
	_pose(5, Vector2(1.2, 0.85).lerp(Vector2(0.88, 1.2), absf(_direction.y)))
	_shift(_advance() * progress + Vector2.UP * HOP_HEIGHT * sin(progress * PI))
	_enemy.motion.set_tint(Color.TRANSPARENT)
	if _trail_count == 0 and not _has_slam_sfx:
		AudioManager.play_sfx_at(LUNGE_SFX, _enemy.global_position)
	while _trail_count < TRAIL_COUNT and progress * TRAIL_COUNT >= _trail_count:
		_trail_count += 1
		MeleeStrikeVfx.trail(_sprite, _enemy.get_parent(), -_direction * TRAIL_GAP * (TRAIL_COUNT + 1 - _trail_count), lerpf(0.4, 1.0, float(_trail_count) / TRAIL_COUNT))

func _pose_hold(progress: float) -> void:
	var flattening := squash * maxf(0.0, 1.0 - progress * 2.0)
	_pose(5, Vector2(1.0 + flattening, 1.0 - flattening))
	_shift(_advance())
	if not _landed:
		_landed = true
		if _has_slam_sfx:
			AudioManager.play_sfx_at(slam_sfx, _enemy.global_position)
		MeleeStrikeVfx.dust(_enemy.get_parent(), _enemy.motion.feet_position())
		if zone_radius > 0.0:
			MeleeStrikeVfx.ground_slam(_enemy.get_parent(), _zone_center + GROUND_OFFSET, zone_radius)

func _pose(frame: int, stretch: Vector2) -> void:
	_sprite.frame = mini(frame, _sprite.sprite_frames.get_frame_count(_sprite.animation) - 1)
	_sprite.scale = _rest_scale * stretch
	_sprite.position = _rest_position + Vector2(0.0, FEET_OFFSET * _rest_scale.y * (1.0 - stretch.y))

func _advance() -> Vector2:
	var along := (_zone_center - _enemy.global_position).dot(_direction)
	return _direction * clampf(along - arm_length * _direction.x * _direction.x, 0.0, max_advance * lerpf(1.0, BACK_ADVANCE, maxf(0.0, -_direction.y)))

func _shift(offset: Vector2) -> void:
	_sprite.position += offset / _enemy.global_scale

func _finish() -> void:
	_time = -1.0
	_cooldown_left = cooldown
	_sprite.position = _rest_position
	_sprite.scale = _rest_scale
	_enemy.motion.set_tint(Color.TRANSPARENT)
	if String(_sprite.animation).begins_with("attack"):
		_sprite.animation = StringName("walk-" + FacingDirection.label_for(_direction))
	_sprite.play()
