class_name AnnouncedAttack
extends Node

const WARNING_TINT := Color(1.0, 0.3, 0.24, 0.8)
const FEET_OFFSET := 30.0
const GROUND_OFFSET := Vector2(0.0, 52.0)
const TREMBLE_DISTANCE := 2.0
const TREMBLE_PERIOD := 0.066
const TINT_START := 0.6
const TINT_END := 0.85

@export var windup := 0.48

@onready var _enemy: CharacterBody2D = get_parent()
@onready var _sprite: AnimatedSprite2D = _enemy.get_node("Sprite2D")
@onready var _rest_position: Vector2 = _sprite.position
@onready var _rest_scale: Vector2 = _sprite.scale

var _time := -1.0
var _direction := Vector2.DOWN
var _warning: Node2D = null
var _warning_voice: AudioStreamPlayer2D = null
var _warning_stream: AudioStream = null

func _ready() -> void:
	_sprite.animation_changed.connect(_on_animation_changed)
	_enemy.died.connect(_on_died)
	if multiplayer.is_server():
		multiplayer.peer_connected.connect(_on_peer_connected)

func _exit_tree() -> void:
	_clear_warning()

func _on_died() -> void:
	_clear_warning()
	_stop_warning_sfx()
	_time = -1.0

func _on_animation_changed() -> void:
	if not multiplayer.is_server() and not is_striking():
		_sprite.play()

func _on_peer_connected(peer_id: int) -> void:
	if is_striking():
		_send_state(peer_id)

func _send_state(_peer_id: int) -> void:
	pass

func is_striking() -> bool:
	return _time >= 0.0

func direction() -> Vector2:
	return _direction

func is_busy() -> bool:
	return is_striking()

func _physics_process(delta: float) -> void:
	if is_striking():
		_time += delta
	if not multiplayer.is_server() or _enemy.is_dead:
		return
	if is_striking() and (_enemy.is_being_pulled() or not _enemy.active):
		cancel()
		return
	_server_tick(delta)

func _process(_delta: float) -> void:
	if is_striking():
		_animate()

func _server_tick(_delta: float) -> void:
	pass

func _animate() -> void:
	pass

func cancel() -> void:
	_rpc_cancel.rpc()

@rpc("authority", "call_local", "reliable")
func _rpc_cancel() -> void:
	_clear_warning()
	_stop_warning_sfx()
	if is_striking():
		_finish()

func _clear_warning() -> void:
	if is_instance_valid(_warning):
		_warning.queue_free()

func _play_warning_sfx(key: String, elapsed: float) -> void:
	_warning_voice = AudioManager.play_sfx_at(key, _enemy.global_position, 0.0, 1.0, elapsed)
	_warning_stream = _warning_voice.stream if _warning_voice != null else null

func _stop_warning_sfx() -> void:
	# La voix est partagée : un autre son a pu la reprendre.
	if _warning_voice != null and _warning_voice.stream == _warning_stream:
		_warning_voice.stop()
	_warning_voice = null

func _begin(direction: Vector2, elapsed: float) -> void:
	_clear_warning()
	_enemy.velocity = Vector2.ZERO
	_time = elapsed
	_face(direction)

func _face(direction: Vector2) -> void:
	_direction = direction
	_sprite.animation = StringName("attack-" + FacingDirection.label_for(direction))
	_sprite.pause()

func _hurt(player: Node2D, damage: float) -> void:
	var life_before: float = player.lifepoint
	player.take_damage(damage)
	if player.lifepoint < life_before:
		_rpc_impact.rpc(player.get_path())

@rpc("authority", "call_local", "reliable")
func _rpc_impact(player_path: NodePath) -> void:
	var player := get_node_or_null(player_path) as Node2D
	if player != null:
		MeleeStrikeVfx.impact(_enemy.get_parent(), player.global_position - _direction * 14.0, _direction)

func _warn_on_body(progress: float) -> void:
	if progress > TINT_START:
		_shift(Vector2.RIGHT * (TREMBLE_DISTANCE if fmod(_time, TREMBLE_PERIOD) < TREMBLE_PERIOD * 0.5 else -TREMBLE_DISTANCE))
	_enemy.motion.set_tint(WARNING_TINT if progress > TINT_START and progress < TINT_END else Color.TRANSPARENT)

func _pose(frame: int, stretch: Vector2) -> void:
	_sprite.frame = mini(frame, _sprite.sprite_frames.get_frame_count(_sprite.animation) - 1)
	_sprite.scale = _rest_scale * stretch
	_sprite.position = _rest_position + Vector2(0.0, FEET_OFFSET * _rest_scale.y * (1.0 - stretch.y))

func _shift(offset: Vector2) -> void:
	_sprite.position += offset / _enemy.global_scale

func _finish() -> void:
	_time = -1.0
	_sprite.position = _rest_position
	_sprite.scale = _rest_scale
	_enemy.motion.set_tint(Color.TRANSPARENT)
	if String(_sprite.animation).begins_with("attack"):
		_sprite.animation = StringName("walk-" + FacingDirection.label_for(_direction))
	_sprite.play()
