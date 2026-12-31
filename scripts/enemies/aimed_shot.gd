class_name AimedShot
extends AnnouncedAttack

const SHOT_MASK := 72
const MIN_FLIGHT := 0.8
const MAX_FLIGHT := 1.6
const SHELL_FALL_SFX := "enemy_shell_fall"
const SHELL_FALL_TIME := 0.8

@export var lock := 0.15
@export var recover := 0.25
@export var shot_count := 1
@export var shot_interval := 0.2
@export var recoil := 10.0
@export var pull_back := 7.0
@export var crouch := 0.08
@export var aim_length := 120.0
@export var muzzle_distance := 40.0
@export var muzzle_height := 0.0
@export var aim_frame := 3
@export var fire_frame := 5
@export var flash_color := Color(1.0, 0.7, 0.3)
@export var zone_radius := 0.0
@export var shell_texture: Texture2D = null
@export var aim_sfx := ""

var _target: Node2D = null
var _is_locked := false
var _shots_fired := 0
var _flash_count := 0
var _aim_reach := 0.0
var _shell_zone: GroundZone = null

func duration() -> float:
	return windup + shot_interval * (shot_count - 1) + recover

func start(target: Node2D) -> void:
	_rpc_aim.rpc(target.get_path(), _enemy.global_position.direction_to(target.global_position))

func _on_peer_connected(peer_id: int) -> void:
	super(peer_id)
	if is_instance_valid(_shell_zone):
		_rpc_lob.rpc_id(peer_id, _shell_zone.global_position, _shell_zone._warning, _shell_zone._time)

func _send_state(peer_id: int) -> void:
	if is_instance_valid(_target):
		_rpc_aim.rpc_id(peer_id, _target.get_path(), _direction, _time)
	if _is_locked:
		_rpc_lock.rpc_id(peer_id, _direction)

@rpc("authority", "call_local", "reliable")
func _rpc_aim(target_path: NodePath, direction: Vector2, elapsed := 0.0) -> void:
	_begin(direction, elapsed)
	_target = get_node_or_null(target_path)
	_is_locked = false
	_shots_fired = 0
	_flash_count = 0
	_aim_reach = 0.0
	if aim_sfx != "":
		_play_warning_sfx(aim_sfx, elapsed)
	if aim_length > 0.0:
		_warning = PixelEffect.spawn(_enemy.get_parent(), _enemy.global_position, INF, PixelEffect.BELOW, _paint_line)

@rpc("authority", "call_local", "reliable")
func _rpc_lock(direction: Vector2) -> void:
	if is_striking():
		_is_locked = true
		_face(direction)

func _server_tick(_delta: float) -> void:
	if not is_striking():
		return
	if not _is_locked and _time >= windup - lock:
		_rpc_lock.rpc(_aim_direction())
	if _shots_fired < shot_count and _time >= windup + _shots_fired * shot_interval:
		_shots_fired += 1
		_fire()

func _fire() -> void:
	if zone_radius <= 0.0:
		_enemy.launch_projectile(_direction)
		return
	var point: Vector2 = (_target.global_position if is_instance_valid(_target) else _enemy.global_position + _direction * _enemy.preferred_range) + GROUND_OFFSET
	var flight := clampf(_enemy.global_position.distance_to(point) / _enemy.projectile_speed, MIN_FLIGHT, MAX_FLIGHT)
	_rpc_lob.rpc(point, flight)

@rpc("authority", "call_local", "reliable")
func _rpc_lob(point: Vector2, flight: float, elapsed := 0.0) -> void:
	var world := _enemy.get_parent()
	AudioManager.play_sfx_at(_enemy.attack_sfx_key, _enemy.global_position)
	_shell_zone = GroundZone.spawn(world, point, point, zone_radius, flight, 0.0, 0.0, _enemy.damage)
	_shell_zone._time = elapsed
	var shell := AttackVfx.shell(world, shell_texture, _muzzle_position(), point, flight, elapsed)
	_shell_zone.tree_exiting.connect(shell.queue_free)
	_shell_zone.create_tween().tween_callback(AudioManager.play_sfx_at.bind(SHELL_FALL_SFX, point)).set_delay(maxf(flight - SHELL_FALL_TIME - elapsed, 0.0))
	_shell_zone.landed.connect(AttackVfx.explosion.bind(world, point, zone_radius))

func _aim_direction() -> Vector2:
	if not is_instance_valid(_target) or _enemy.global_position.is_equal_approx(_target.global_position):
		return _direction
	return _enemy.global_position.direction_to(_target.global_position)

func _muzzle_position() -> Vector2:
	return _enemy.global_position + _direction * muzzle_distance + Vector2.UP * muzzle_height

func _animate() -> void:
	if _time < windup:
		_pose_windup(_time / windup)
		return
	while _flash_count < shot_count and _time >= windup + _flash_count * shot_interval:
		_flash_count += 1
		AttackVfx.muzzle(_enemy.get_parent(), _muzzle_position(), _direction, flash_color)
	if _flash_count >= shot_count:
		_clear_warning()
	_enemy.motion.set_tint(Color.TRANSPARENT)
	var since := _time - windup - (_flash_count - 1) * shot_interval
	var kick := 1.0 - minf(floorf(since / (shot_interval if _flash_count < shot_count else recover) * 5.0) / 4.0, 1.0)
	_pose(fire_frame, Vector2(1.0 + 0.1 * kick, 1.0 - 0.12 * kick))
	_shift(-_direction * recoil * kick)
	if _time >= duration():
		_finish()

func _pose_windup(progress: float) -> void:
	if not _is_locked:
		_face(_aim_direction())
	if aim_length > 0.0:
		_aim_reach = _clear_reach()
	_pose(mini(int(progress * (aim_frame + 1)), aim_frame), Vector2(1.0 + crouch * progress, 1.0 - crouch * progress))
	_shift(-_direction * pull_back * progress)
	_warn_on_body(progress)

func _clear_reach() -> float:
	var from := _enemy.global_position
	var hit := _enemy.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, from + _direction * aim_length, SHOT_MASK))
	return aim_length if hit.is_empty() else from.distance_to(hit["position"])

func _paint_line(effect: PixelEffect, _progress: float) -> void:
	var from := _direction * muzzle_distance
	AttackVfx.paint_aim(effect, _enemy.global_position - effect.global_position + from, _direction, maxf(0.0, _aim_reach - muzzle_distance), _is_locked, _time)
