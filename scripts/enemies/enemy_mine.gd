extends EnemyBase

const GROUND_POINT := Vector2(0.0, 8.0)
const BLINK_COLOR := Color(1.0, 0.36, 0.28)
const SLOW_BLINK := 0.16
const FAST_BLINK := 0.07
const ARMING_SFX := "ui_toggle"

@export var explosion_damage: float = 16.0
@export var explosion_radius: float = 140.0
@export var trigger_radius: float = 90.0
@export var arming_duration: float = 0.7
@onready var _sprite: Sprite2D = $Sprite2D
var _is_armed: bool = false
var _warning: GroundZone = null
var _next_blink: float = 0.0

func _ready() -> void:
	super()
	if multiplayer.is_server():
		multiplayer.peer_connected.connect(_on_peer_connected)

func _exit_tree() -> void:
	if is_instance_valid(_warning):
		_warning.queue_free()

func _on_peer_connected(peer_id: int) -> void:
	if is_instance_valid(_warning):
		_rpc_arm.rpc_id(peer_id, _warning._time)

func _physics_process(_delta: float) -> void:
	if _is_armed:
		_blink()
		return
	if not multiplayer.is_server() or is_dead:
		return
	var player: Node2D = _closest_living_player()
	var ground := global_position + GROUND_POINT
	if player != null and GroundZone.covers(player.global_position + MeleeStrike.GROUND_OFFSET, ground, ground, trigger_radius):
		_rpc_arm.rpc()

func take_damage(_degat: float) -> void:
	if multiplayer.is_server() and not is_dead and not _is_armed:
		_rpc_arm.rpc()

@rpc("authority", "call_local", "reliable")
func _rpc_arm(elapsed: float = 0.0) -> void:
	_is_armed = true
	_next_blink = elapsed
	var ground := global_position + GROUND_POINT
	_warning = GroundZone.spawn(get_parent(), ground, ground, explosion_radius, arming_duration, 0.0, 0.0, explosion_damage)
	_warning._time = elapsed
	_warning.landed.connect(_explode)

func _blink() -> void:
	if not is_instance_valid(_warning) or _warning._time < _next_blink:
		return
	var is_lit := _sprite.material == null
	_next_blink += SLOW_BLINK if _warning._time < arming_duration * 0.55 else FAST_BLINK
	_sprite.material = SpriteMotion.flat_material(BLINK_COLOR) if is_lit else null
	if is_lit:
		AudioManager.play_sfx_at(ARMING_SFX, global_position)

func _explode() -> void:
	_sprite.visible = false
	AttackVfx.explosion(get_parent(), global_position + GROUND_POINT, explosion_radius)
	if not multiplayer.is_server():
		return
	is_dead = true
	_on_death()
	queue_free()
