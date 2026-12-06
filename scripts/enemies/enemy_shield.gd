extends EnemyBase
@export var speed: float = 90.0
@export var damage: float = 9.0
@export var block_angle_degrees: float = 70.0
@export var turn_speed: float = 3.5
var target: Node2D = null
@onready var sprite: AnimatedSprite2D = $Sprite2D
var _last_facing_direction: Vector2 = Vector2.DOWN
var _block_flash_tween: Tween

var state_machine: EnemyStateMachine

func _ready() -> void:
	super()
	state_machine = EnemyStateMachine.new(EnemyStateIdle.new(self, EnemyStateChase.new(self)))
	sprite.play()
	health_changed.connect(_on_health_changed)
	died.connect(_on_death_animation)

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	if is_dead:
		return
	if not _process_pull(delta):
		state_machine.physics_process(delta)
	_update_facing(delta)

func _update_facing(delta: float) -> void:
	if (sprite.animation.begins_with("attack") or sprite.animation.begins_with("hit")) and sprite.is_playing():
		return
	if target != null and is_instance_valid(target):
		var to_target: Vector2 = target.global_position - global_position
		if to_target.length() >= 0.001:
			_last_facing_direction = _last_facing_direction.slerp(to_target.normalized(), turn_speed * delta)
	var anim_name := StringName("walk-" + FacingDirection.label_for(_last_facing_direction))
	if sprite.animation != anim_name:
		sprite.play(anim_name)

func _update_target() -> void:
	target = _closest_living_player()

func _on_collision_area_area_entered(area: Area2D) -> void:
	if is_dead:
		return
	var body: Node2D = area.get_parent()
	if body.is_in_group("Players"):
		body.take_damage(damage)
		sprite.play(StringName("attack-" + FacingDirection.label_for(_last_facing_direction)))
		AudioManager.play_sfx_at("enemy_attack_melee", global_position)

func take_damage(degat: float) -> void:
	if _is_hit_blocked():
		_flash_block.rpc()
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

@rpc("any_peer", "call_local", "reliable")
func _flash_block() -> void:
	if _block_flash_tween != null and _block_flash_tween.is_valid():
		_block_flash_tween.kill()
	sprite.modulate = Color.WHITE * Color(1.3, 1.3, 2.0, 1.0)
	_block_flash_tween = create_tween()
	_block_flash_tween.tween_property(sprite, "modulate", Color.WHITE, 0.12)

func _on_health_changed(_max_lifepoint: float, lifepoint: float) -> void:
	if lifepoint <= 0:
		return
	if sprite.animation.begins_with("attack"):
		return
	sprite.play(StringName("hit-" + FacingDirection.label_for(_last_facing_direction)))

func _on_death_animation() -> void:
	sprite.play(StringName("death-" + FacingDirection.label_for(_last_facing_direction)))

func _die_and_free() -> void:
	await sprite.animation_finished
	if is_instance_valid(self):
		queue_free()
