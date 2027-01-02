class_name HealChannel
extends AnnouncedAttack

const HAND_HEIGHT := 2.0
const HAND_DISTANCE := 34.0
const CHANNEL_TINT := Color(0.62, 0.88, 0.5, 0.35)
const CHANNEL_SFX := "enemy_heal_channel"
const HEAL_SFX := "enemy_heal_bloom"

@export var recover := 0.3
@export var aim_frame := 5

var _target: Node2D = null
var _has_healed := false
var _has_bloomed := false

func duration() -> float:
	return windup + recover

func start(target: Node2D) -> void:
	_rpc_channel.rpc(target.get_path())

func _send_state(peer_id: int) -> void:
	if _is_target_alive():
		_rpc_channel.rpc_id(peer_id, _target.get_path(), _time)

func _is_target_alive() -> bool:
	return is_instance_valid(_target) and _target.is_inside_tree() and not _target.is_dead

func _server_tick(_delta: float) -> void:
	if not is_striking() or _has_healed:
		return
	if not _is_target_alive():
		cancel()
	elif _time >= windup:
		_has_healed = true
		# Le soin garde le meme poids face aux PV mis a l'echelle de l'etage.
		var scale: float = _target._floor_lifepoint_multiplier() if _target is EnemyBase else 1.0
		_target.heal(_enemy.heal_amount * scale)

@rpc("authority", "call_local", "reliable")
func _rpc_channel(target_path: NodePath, elapsed := 0.0) -> void:
	_target = get_node_or_null(target_path)
	if _target == null:
		return
	_begin(_enemy.global_position.direction_to(_target.global_position), elapsed)
	_has_healed = false
	_has_bloomed = false
	_play_warning_sfx(CHANNEL_SFX, elapsed)
	_warning = PixelEffect.spawn(_enemy.get_parent(), _enemy.global_position, INF, PixelEffect.ABOVE, _paint_stream)

func _animate() -> void:
	if _time < windup:
		var progress := _time / windup
		var breath := 0.05 * roundf(sin(_time * 18.0))
		_pose(mini(int(progress * 6.0), aim_frame), Vector2(1.0 - breath, 1.0 + breath + 0.05 * progress))
		_enemy.motion.set_tint(CHANNEL_TINT if fmod(_time, 0.24) < 0.12 else Color.TRANSPARENT)
	elif _time < duration():
		_clear_warning()
		_enemy.motion.set_tint(Color.TRANSPARENT)
		if not _has_bloomed:
			_has_bloomed = true
			_bloom()
		var rest := 1.0 - (_time - windup) / recover
		_pose(aim_frame, Vector2(1.0 + 0.12 * rest, 1.0 - 0.1 * rest))
	else:
		_finish()

func _bloom() -> void:
	if _is_target_alive():
		AudioManager.play_sfx_at(HEAL_SFX, _target.global_position)
		AttackVfx.heal_bloom(_enemy.get_parent(), _target.global_position)

func _paint_stream(effect: PixelEffect, _progress: float) -> void:
	if _is_target_alive():
		var hand := _enemy.global_position + _direction * HAND_DISTANCE + Vector2.UP * HAND_HEIGHT
		AttackVfx.paint_heal(effect, hand - effect.global_position, _target.global_position - effect.global_position, _time / windup, _time)
