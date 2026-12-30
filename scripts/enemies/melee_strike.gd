class_name MeleeStrike
extends Node

const WINDUP := 0.48
const LUNGE := 0.1
const HOLD := 0.26
const RECOVER := 0.33
const COOLDOWN := 0.6
const TRIGGER_RANGE := 100.0
const LUNGE_DISTANCE := 80.0
const CONTACT_DISTANCE := 40.0
const FEET_OFFSET := 30.0
const WARNING_TINT := Color(1.8, 0.55, 0.45)

@onready var _enemy: CharacterBody2D = get_parent()
@onready var _sprite: AnimatedSprite2D = _enemy.get_node("Sprite2D")
@onready var _area: Area2D = _enemy.get_node("CollisionArea")
@onready var _rest_position: Vector2 = _sprite.position
@onready var _rest_scale: Vector2 = _sprite.scale

var _time := -1.0
var _cooldown := 0.0
var _direction := Vector2.DOWN
var _resolved := false
var _landed := false
var _trail_frames := 0

func _ready() -> void:
	_sprite.animation_changed.connect(_on_animation_changed)

func _on_animation_changed() -> void:
	if not multiplayer.is_server() and not is_striking():
		_sprite.play()

func is_striking() -> bool:
	return _time >= 0.0

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or _enemy.is_dead:
		return
	if not is_striking():
		_cooldown -= delta
		_try_start()
		return
	if _time >= WINDUP and _time < WINDUP + LUNGE:
		_lunge()
	elif _time >= WINDUP + LUNGE and not _resolved:
		_resolved = true
		_resolve_hit()

func _try_start() -> void:
	if _cooldown > 0.0 or not _enemy.active or _enemy.is_being_pulled():
		return
	var player: Node2D = _enemy._closest_living_player()
	if player == null or _enemy.global_position.distance_to(player.global_position) > TRIGGER_RANGE:
		return
	_enemy.velocity = Vector2.ZERO
	_rpc_strike.rpc(_enemy.global_position.direction_to(player.global_position))

func _lunge() -> void:
	if _enemy.is_being_pulled():
		return
	var player: Node2D = _enemy._closest_living_player()
	if player != null and _enemy.global_position.distance_to(player.global_position) <= CONTACT_DISTANCE:
		return
	_enemy.velocity = _direction * (LUNGE_DISTANCE / LUNGE)
	_enemy.move_and_slide()

func _resolve_hit() -> void:
	_enemy.velocity = Vector2.ZERO
	for area in _area.get_overlapping_areas():
		var body := area.get_parent() as Node2D
		if body.is_in_group("Players") and not body.is_dead:
			var life_before: float = body.lifepoint
			body.take_damage(_enemy.damage)
			if body.lifepoint < life_before:
				_rpc_impact.rpc(body.get_path())

@rpc("authority", "call_local", "reliable")
func _rpc_strike(direction: Vector2) -> void:
	_direction = direction
	_time = 0.0
	_resolved = false
	_landed = false
	_trail_frames = 0
	_sprite.animation = StringName("attack-" + FacingDirection.label_for(direction))
	_sprite.pause()

@rpc("authority", "call_local", "reliable")
func _rpc_impact(player_path: NodePath) -> void:
	var player := get_node_or_null(player_path) as Node2D
	if player == null:
		return
	MeleeStrikeVfx.impact(_enemy.get_parent(), player.global_position, _direction)
	MeleeStrikeVfx.flash(player.get_node("Sprite2D"))

func _process(delta: float) -> void:
	if not is_striking():
		return
	if String(_sprite.animation).begins_with("death"):
		_finish()
		return
	_time += delta
	if _time < WINDUP:
		_pose_windup(_time / WINDUP)
	elif _time < WINDUP + LUNGE:
		_pose_lunge()
	elif _time < WINDUP + LUNGE + HOLD:
		_pose_hold((_time - WINDUP - LUNGE) / HOLD)
	elif _time < WINDUP + LUNGE + HOLD + RECOVER:
		var progress := (_time - WINDUP - LUNGE - HOLD) / RECOVER
		_pose([4, 2, 0][mini(int(progress * 3.0), 2)], Vector2.ONE)
	else:
		_finish()

func _pose_windup(progress: float) -> void:
	_pose(mini(1 + int(progress * 4.0), 4), Vector2(1.0 + 0.1 * progress, 1.0 - 0.1 * progress))
	_sprite.position -= _direction * 16.0 * progress
	if progress > 0.6:
		_sprite.position.x += 3.0 if Engine.get_process_frames() % 4 < 2 else -3.0
		_sprite.self_modulate = WARNING_TINT if progress < 0.85 else Color.WHITE

func _pose_lunge() -> void:
	_pose(5, Vector2(1.2, 0.85))
	_sprite.self_modulate = Color.WHITE
	if _trail_frames == 0:
		AudioManager.play_sfx_at("enemy_attack_melee", _enemy.global_position)
	if _trail_frames % 2 == 0:
		MeleeStrikeVfx.trail(_sprite, _enemy.get_parent())
	_trail_frames += 1

func _pose_hold(progress: float) -> void:
	var squash := 0.15 * maxf(0.0, 1.0 - progress * 2.0)
	_pose(5, Vector2(1.0 + squash, 1.0 - squash))
	if not _landed:
		_landed = true
		MeleeStrikeVfx.dust(_enemy.get_parent(), _enemy.global_position)

func _pose(frame: int, squash: Vector2) -> void:
	_sprite.frame = mini(frame, _sprite.sprite_frames.get_frame_count(_sprite.animation) - 1)
	_sprite.scale = _rest_scale * squash
	_sprite.position = _rest_position + Vector2(0.0, FEET_OFFSET * _rest_scale.y * (1.0 - squash.y))

func _finish() -> void:
	_time = -1.0
	_cooldown = COOLDOWN
	_sprite.position = _rest_position
	_sprite.scale = _rest_scale
	_sprite.self_modulate = Color.WHITE
	if String(_sprite.animation).begins_with("attack"):
		_sprite.animation = StringName("walk-" + FacingDirection.label_for(_direction))
	_sprite.play()
