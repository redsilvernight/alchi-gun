extends EnemyBase

const SWELL := 0.32
const SWELL_DURATION := 0.5

@export var speed: float = 95.0
@export var damage: float = 8.0
@export var split_scene_path: String = "res://scenes/enemies/enemy_splitter_shard.tscn"
@export var split_count: int = 2
@export var split_spawn_radius: float = 48.0
var target: Node2D = null
var _has_split: bool = false
var _swell: Tween = null
@onready var sprite: AnimatedSprite2D = $Sprite2D
var _last_facing_direction: Vector2 = Vector2.DOWN

var state_machine: EnemyStateMachine

func _ready() -> void:
	super()
	state_machine = EnemyStateMachine.new(EnemyStateIdle.new(self, EnemyStateChase.new(self)))
	sprite.play()
	if multiplayer.is_server():
		multiplayer.peer_connected.connect(_on_peer_connected)

func _on_peer_connected(peer_id: int) -> void:
	if _swell != null and _swell.is_running():
		_rpc_split.rpc_id(peer_id, _swell.get_total_elapsed_time())

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	if is_dead:
		return
	if not _process_pull(delta) and not _has_split and not _is_busy():
		state_machine.physics_process(delta)
	_update_facing(velocity)

func _update_facing(direction: Vector2) -> void:
	if _has_split or _is_striking():
		return
	if direction.length() < 0.001:
		return
	_last_facing_direction = direction
	var anim_name := StringName("walk-" + FacingDirection.label_for(direction))
	if sprite.animation != anim_name:
		sprite.play(anim_name)

func _update_target() -> void:
	target = _closest_living_player()

func take_damage(degat: float) -> void:
	if not multiplayer.is_server():
		super(degat)
		return
	var was_above_half: bool = lifepoint > max_lifepoint * 0.5
	super(degat)
	if not _has_split and was_above_half and lifepoint > 0.0 and lifepoint <= max_lifepoint * 0.5:
		_split()

func _split() -> void:
	can_take_damage = false
	_strike.cancel()
	_rpc_split.rpc()

@rpc("authority", "call_local", "reliable")
func _rpc_split(elapsed := 0.0) -> void:
	_has_split = true
	AudioManager.play_sfx_at("enemy_split", global_position, 0.0, 1.0, elapsed)
	_strike.process_mode = PROCESS_MODE_DISABLED
	sprite.pause()
	var rest_position := sprite.position
	var rest_scale := sprite.scale
	var swell := func(progress: float) -> void:
		var beat := floorf(progress * 8.0) / 8.0
		sprite.scale = rest_scale * Vector2(1.0 + SWELL * beat, 1.0 + SWELL * beat * (0.6 if int(progress * 8.0) % 2 == 0 else 1.0))
		sprite.position = rest_position + Vector2(5.0 * beat * (1.0 if int(progress * 16.0) % 2 == 0 else -1.0), -24.0 * beat)
	_swell = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_swell.tween_method(swell, 0.0, 1.0, SWELL_DURATION)
	_swell.tween_callback(_burst)
	if elapsed > 0.0:
		_swell.custom_step(elapsed)

func _burst() -> void:
	AudioManager.play_sfx_at("creature_shatter", global_position)
	motion.die()
	if not multiplayer.is_server():
		return
	var game: Node = get_tree().get_first_node_in_group("Game")
	if game != null:
		game.request_enemy_split(split_scene_path, global_position, split_count, split_spawn_radius, origin_room)
	get_tree().create_timer(DEATH_FREE_DELAY, false).timeout.connect(queue_free)
