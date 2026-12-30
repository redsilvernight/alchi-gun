extends EnemyBase

const PARRY_PITCH := 1.8
const PARRY_STRENGTH := 0.3

@export var speed: float = 90.0
@export var damage: float = 9.0
@export var block_angle_degrees: float = 70.0
@export var turn_speed: float = 3.5
var target: Node2D = null
@onready var sprite: AnimatedSprite2D = $Sprite2D
var _last_facing_direction: Vector2 = Vector2.DOWN

var state_machine: EnemyStateMachine

func _ready() -> void:
	super()
	state_machine = EnemyStateMachine.new(EnemyStateIdle.new(self, EnemyStateChase.new(self)))
	sprite.play()

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	if is_dead:
		return
	if not _process_pull(delta) and not _is_busy():
		state_machine.physics_process(delta)
	_update_facing(delta)

func _update_facing(delta: float) -> void:
	if _is_striking():
		_last_facing_direction = _strike.direction()
		return
	_update_target()
	if target != null and is_instance_valid(target):
		var to_target: Vector2 = target.global_position - global_position
		if to_target.length() >= 0.001:
			_last_facing_direction = _last_facing_direction.slerp(to_target.normalized(), turn_speed * delta)
	var anim_name := StringName("walk-" + FacingDirection.label_for(_last_facing_direction))
	if sprite.animation != anim_name:
		sprite.play(anim_name)

func _update_target() -> void:
	target = _closest_living_player()

func take_damage(degat: float) -> void:
	if _is_hit_blocked():
		_rpc_parry.rpc(_last_facing_direction.normalized())
		_strike.ready_now()
		return
	super(degat)

func _is_hit_blocked() -> bool:
	if target == null or not is_instance_valid(target):
		return false
	var to_target: Vector2 = target.global_position - global_position
	if to_target.length() < 0.001:
		return false
	var facing_dot: float = _last_facing_direction.normalized().dot(to_target.normalized())
	var threshold: float = cos(deg_to_rad(block_angle_degrees / 2.0))
	return facing_dot >= threshold

@rpc("authority", "call_local", "reliable")
func _rpc_parry(direction: Vector2) -> void:
	AudioManager.play_sfx_at("hit_enemy", global_position, 0.0, PARRY_PITCH)
	motion.hit(-direction, SpriteMotion.RECOIL_DISTANCE, PARRY_STRENGTH)
	AttackVfx.parry(get_parent(), global_position, direction)
