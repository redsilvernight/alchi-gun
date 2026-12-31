extends BossBase

const PIXEL_SCALE := 2.6
const SOLID_ACTIONS: Array[StringName] = [&"dormant", &"intro", &"walk", &"phase2", &"phase3"]
const COMMITTED_ACTIONS: Array[StringName] = [&"spray", &"spray_back", &"slam", &"lob", &"burst"]
const MIRRORED_SUFFIX := "_back"
const BEAK: JSON = preload("res://assets/enemies/cornue/bec.json")
const BELLY := Vector2(0, -62)
const INTRO_DURATION := 1.4
const INTRO_JET_TIME := 1.1
const INTRO_FILL := Vector2(0.1, 0.8)
const PHASE_BREAK_TIMES: Array[float] = [0.6, 0.5]
const COLLAPSE_TIME := 0.77
const LEVEL_SPEED := 0.6
const LIQUID_PARAMETERS: Array[StringName] = [&"flash", &"tint", &"stretch", &"recoil", &"feet"]
const SPRAY_ANGLES: Array[float] = [-55.0, -52.0, -42.0, -28.0, -10.0, 10.0, 28.0, 42.0, 52.0, 55.0]
const SPRAY_DURATION := 1.0
const SPRAY_RECOVER_DURATION := 0.33
const SLAM_DURATION := 0.6
const SLAM_CONTACT_TIME := 0.1
const LUNGE_SHARE := 0.75
const LOB_DURATION := 0.43
const LOB_RELEASE_TIME := 0.07
const BURST_DURATION := 0.43
const BURST_RELEASE_TIME := 0.07
const REGROUP_DURATION := 0.67
const GHOST_INTERVAL := 0.05
const LANE_ROOM_MARGIN := 64.0
const WALL_THICKNESS := 20.0
const WALK_MARGIN := 190.0
const WALK_TOP_MARGIN := 170.0

@export_group("Arrosage")
@export var spray_damage := 10.0
@export var spray_inner_radius := 125.0
@export var spray_outer_radius := 490.0
@export var spray_jet_half_angle := 7.0
@export var spray_windup_by_phase: Array[float] = [0.7, 0.6]
@export var puddle_damage := 6.0
@export var puddle_radius := 56.0
@export var puddle_warning := 0.4
@export var puddle_duration := 2.6
@export var puddle_count_by_phase: Array[int] = [3, 4]

@export_group("Coup de bec")
@export var slam_damage := 12.0
@export var slam_radius := 105.0
@export var slam_lunge := 460.0
@export var slam_near_distance := 190.0
@export var slam_windup_by_phase: Array[float] = [0.65, 0.55]

@export_group("Gouttes")
@export var drop_damage := 8.0
@export var drop_radius := 64.0
@export var drop_flight := 0.62
@export var drop_stagger := 0.04
@export var drop_count := 6
@export var lob_windup := 0.5

@export_group("Fuites")
@export var leak_radius := 30.0
@export var leak_step := 70.0
@export var leak_warning := 0.4
@export var leak_duration := 2.2

@export_group("Rafale")
@export var shard_damage := 8.0
@export var shard_radius := 34.0
@export var shard_reach := 620.0
@export var shard_count := 10
@export var shard_flight := 0.3
@export var burst_windup := 0.5
@export var exposed_duration := 1.2

@onready var _liquid: AnimatedSprite2D = $Sprite2D/Liquide

var _level := 0.0
var _attack_index := 0
var _strafe_side := 1.0
var _has_turned := false
var _lunge_start := Vector2.ZERO
var _lunge_end := Vector2.ZERO
var _leak_from := Vector2.INF
var _sweep: SweepZone = null
var _jet: PixelEffect = null
var _shards: PixelEffect = null
var _lane_ends := PackedVector2Array()

func _ready() -> void:
	_is_acid = true
	super()

func _next_action() -> void:
	match action:
		&"dormant":
			_start(&"intro", INTRO_DURATION)
		&"walk":
			_attack()
		&"spray_windup":
			_start(&"spray", SPRAY_DURATION)
		&"spray_windup_back":
			_start(&"spray_back", SPRAY_DURATION)
		&"spray":
			_start(&"spray_recover", SPRAY_RECOVER_DURATION)
		&"spray_back":
			_start(&"spray_recover_back", SPRAY_RECOVER_DURATION)
		&"slam_windup":
			_start(&"slam", SLAM_DURATION)
		&"lob_windup":
			_start(&"lob", LOB_DURATION)
		&"burst_windup":
			_start(&"burst", BURST_DURATION)
		&"burst":
			_start(&"exposed", exposed_duration)
		&"exposed":
			_start(&"regroup", REGROUP_DURATION)
		_:
			_start_walk()

func _is_committed() -> bool:
	return action in COMMITTED_ACTIONS

func _is_passable() -> bool:
	return action not in SOLID_ACTIONS

func _start_walk() -> void:
	_strafe_side = 1.0 if randf() < 0.5 else -1.0
	_has_turned = false
	_leak_from = Vector2.INF
	super()

func _attack() -> void:
	var player := _closest_living_player()
	if player == null or not active:
		return
	if phase == 3:
		_start_burst(player)
		return
	var attacks: Array[Callable] = [_try_spray, _try_slam]
	if phase == 2:
		attacks.append(_try_lob)
	for i in attacks.size():
		if attacks[(_attack_index + i) % attacks.size()].call(player):
			_attack_index = (_attack_index + i + 1) % attacks.size()
			return
	_start_walk()

func _ground_offset_to(player: Node2D) -> Vector2:
	return (player.global_position - global_position) / Vector2(1.0, MeleeStrikeVfx.GROUND_RATIO)

# Les images n'existent que dans huit directions : le jet et le bec suivent la plus proche de la cible.
func _snapped_direction(player: Node2D) -> Vector2:
	return Vector2.from_angle(snappedf(_ground_offset_to(player).angle(), PI / 4.0))

func _try_spray(player: Node2D) -> bool:
	var distance := _ground_offset_to(player).length()
	if distance < spray_inner_radius or distance > spray_outer_radius:
		return false
	var is_mirrored := phase >= 2 and randf() < 0.5
	_start(&"spray_windup_back" if is_mirrored else &"spray_windup", spray_windup_by_phase[phase - 1], _snapped_direction(player))
	return true

func _try_slam(_closest: Node2D) -> bool:
	var living := get_tree().get_nodes_in_group("Players").filter(func(player: Node2D) -> bool: return not player.is_dead)
	var player: Node2D = living.pick_random()
	var direction := _snapped_direction(player)
	var beak := _beak_offset("slam", direction, 1)
	var target := player.global_position + GROUND_OFFSET
	var is_near := _ground_offset_to(player).length() < slam_near_distance
	var travel := Vector2.ZERO if is_near else _clear_travel((target - ground_position() - beak).limit_length(slam_lunge))
	var center := ground_position() + travel + beak
	# Cible sous le corps : elle suivrait un recul, donc le col s'abat sur place, du corps jusqu'au bec.
	var from := ground_position() if is_near else center
	if not GroundZone.covers(target, from, center, slam_radius * 0.75):
		return false
	_lunge_start = global_position
	_lunge_end = global_position + travel
	var windup := slam_windup_by_phase[phase - 1]
	_start(&"slam_windup", windup, direction)
	_rpc_zone.rpc(from, center, slam_radius, windup + SLAM_CONTACT_TIME, 0.0, 0.0, slam_damage * _damage_multiplier)
	return true

func _try_lob(player: Node2D) -> bool:
	_start(&"lob_windup", lob_windup, _snapped_direction(player))
	return true

func _start_burst(player: Node2D) -> void:
	var direction := _ground_offset_to(player).normalized()
	_start(&"burst_windup", burst_windup, direction)
	var ends := PackedVector2Array()
	for i in shard_count:
		ends.append(_lane_end(direction.rotated(TAU * i / shard_count)))
	_rpc_lanes.rpc(ground_position(), ends)

func _lane_end(direction: Vector2) -> Vector2:
	var area := _room_area(LANE_ROOM_MARGIN)
	var from := ground_position()
	var step := direction * shard_reach * Vector2(1.0, MeleeStrikeVfx.GROUND_RATIO)
	var share := 1.0
	for axis in 2:
		if not is_zero_approx(step[axis]):
			var limit := area.end[axis] if step[axis] > 0.0 else area.position[axis]
			share = minf(share, maxf(0.0, (limit - from[axis]) / step[axis]))
	return from + step * share

@rpc("authority", "call_local", "reliable")
func _rpc_lanes(from: Vector2, ends: PackedVector2Array) -> void:
	_lane_ends = ends
	for end in ends:
		_add_zone(from, end, shard_radius, burst_windup + BURST_RELEASE_TIME + shard_flight)

func _walk_to_target() -> void:
	var player := _closest_living_player()
	moving = player != null and active
	if not moving:
		return
	facing = _ground_offset_to(player).normalized()
	var toward := global_position.direction_to(player.global_position)
	var distance := _ground_offset_to(player).length()
	if distance > preferred_range:
		move_toward_position(player.global_position, speed)
	else:
		var drift := toward.orthogonal() * _strafe_side
		if distance < retreat_range:
			drift -= toward
		var inside := _inside_walk_area(global_position)
		if inside != global_position:
			drift += global_position.direction_to(inside) * 2.0
		move(drift.normalized(), speed)
		if is_on_wall() and not _has_turned:
			_has_turned = true
			_strafe_side = -_strafe_side
	if phase >= 2:
		_leak()

# Marge haute plus grande : le col est haut et sortirait de l'ecran contre le mur nord.
func _inside_walk_area(point: Vector2) -> Vector2:
	var area := _room_area(WALK_MARGIN).grow_side(SIDE_TOP, -WALK_TOP_MARGIN)
	return point.clamp(area.position, area.end)

func _leak() -> void:
	var at := ground_position()
	if not _leak_from.is_finite():
		_leak_from = at
	elif _leak_from.distance_to(at) >= leak_step:
		_rpc_zone.rpc(_leak_from, at, leak_radius, leak_warning, leak_duration, 0.0, puddle_damage * _damage_multiplier)
		_leak_from = at

func _on_action_started() -> void:
	if action not in [&"spray", &"spray_back"]:
		_clear_sweep()
	match action:
		&"intro":
			_play_sfx("boss_cornue_intro", "boss_phase")
			MeleeStrikeVfx.dust(get_parent(), ground_position())
		&"spray_windup", &"spray_windup_back":
			_play_sfx("boss_cornue_sweep", "boss_attack_ranged")
		&"lob":
			_play_sfx("boss_cornue_lob", "boss_attack_ranged")
		&"phase2", &"phase3":
			_play_sfx("boss_cornue_phase", "boss_phase")
			_shake(3.0, PHASE_BREAK_TIMES[phase - 2])
		&"burst":
			_play_sfx("boss_cornue_burst", "boss_attack_ranged")

func _play_sfx(key: String, fallback: String) -> void:
	AudioManager.play_sfx_at(key if has_sfx(key) else fallback, global_position)

func _on_action_tick() -> void:
	match action:
		&"intro":
			_intro_tick()
		&"spray_windup", &"spray_windup_back":
			_warn_with_tint()
			_ensure_sweep()
			_sweep.warn(_action_time / _action_duration, _action_time)
		&"spray", &"spray_back":
			_spray_tick()
		&"slam_windup":
			_warn_with_tint()
			_lunge_tick()
		&"slam":
			if _passed(SLAM_CONTACT_TIME):
				_strike_ground()
		&"lob_windup", &"burst_windup":
			_warn_with_tint()
		&"lob":
			if _passed(LOB_RELEASE_TIME):
				_shake(4.0, 0.12)
				CornueVfx.acid(get_parent(), _beak_position(), Vector2.UP, 14, 360.0, 35.0)
				if multiplayer.is_server():
					_rpc_drops.rpc(_landing_points(drop_count), drop_damage * _damage_multiplier)
		&"burst":
			_burst_tick()
		&"phase2", &"phase3":
			if _passed(PHASE_BREAK_TIMES[phase - 2]):
				_break_open()

func _intro_tick() -> void:
	if _passed(0.2) or _passed(0.45) or _passed(0.7):
		CornueVfx.acid(get_parent(), global_position + BELLY, Vector2.UP, 6, 160.0, 60.0)
	if _passed(INTRO_JET_TIME):
		CornueVfx.acid(get_parent(), _beak_position(), Vector2.UP, 24, 520.0, 28.0)
		AthanorVfx.roar(get_parent(), global_position + BELLY, CornueVfx.ACID)
		MeleeStrikeVfx.dust(get_parent(), ground_position())
		_shake(9.0, 0.45)

func _ensure_sweep() -> void:
	if not is_instance_valid(_sweep):
		var half := deg_to_rad(SPRAY_ANGLES[-1] + spray_jet_half_angle)
		_sweep = SweepZone.spawn(get_parent(), ground_position(), Vector2(spray_inner_radius, spray_outer_radius), facing, half,
			deg_to_rad(spray_jet_half_angle), -1.0 if _is_mirrored() else 1.0, _room_area(WALL_THICKNESS))

func _spray_angle(time: float) -> float:
	var frame := clampf(time / SPRAY_DURATION * SPRAY_ANGLES.size() - 0.5, 0.0, SPRAY_ANGLES.size() - 1.0)
	var index := mini(int(frame), SPRAY_ANGLES.size() - 2)
	return deg_to_rad(lerpf(SPRAY_ANGLES[index], SPRAY_ANGLES[index + 1], frame - index))

func _spray_tick() -> void:
	_ensure_sweep()
	_sweep.spray(_spray_angle(_action_time), _action_time)
	if not is_instance_valid(_jet) and _action_time < SPRAY_DURATION:
		_jet = CornueVfx.jet(get_parent(), ground_position(), SPRAY_DURATION - _action_time, facing.y < -0.3, spray_outer_radius, _jet_aim)
	if floori(_action_time * 5.0) != floori(_previous_time * 5.0):
		_shake(3.0, 0.2)
	if not multiplayer.is_server():
		return
	for player: Node2D in get_tree().get_nodes_in_group("Players"):
		if not player.is_dead and _sweep.jet_covers(player.global_position + GROUND_OFFSET):
			player.take_damage(spray_damage * _damage_multiplier)
	var count := puddle_count_by_phase[phase - 1]
	for i in count:
		if _passed(SPRAY_DURATION * (i + 0.5) / count):
			var reach := lerpf(spray_inner_radius, spray_outer_radius, 0.4 if i % 2 == 0 else 0.75)
			var point := _inside_room(_sweep.point_at(_sweep.jet, reach))
			_rpc_zone.rpc(point, point, puddle_radius, puddle_warning, puddle_duration, 0.0, puddle_damage * _damage_multiplier)

func _jet_aim() -> Array:
	var angle := _sweep.aim + _sweep.jet * _sweep.turn if is_instance_valid(_sweep) else facing.angle()
	return [_beak_position() - ground_position(), Vector2.from_angle(angle) * Vector2(1.0, MeleeStrikeVfx.GROUND_RATIO)]

func _lunge_tick() -> void:
	if _action_time < _action_duration * LUNGE_SHARE and floori(_action_time / GHOST_INTERVAL) != floori(_previous_time / GHOST_INTERVAL):
		MeleeStrikeVfx.trail(_sprite, get_parent(), Vector2.ZERO, 0.6, CornueVfx.TRAIL)
		MeleeStrikeVfx.dust(get_parent(), ground_position())
	if multiplayer.is_server():
		global_position = _lunge_start.lerp(_lunge_end, smoothstep(0.0, _action_duration * LUNGE_SHARE, _action_time))

func _strike_ground() -> void:
	var at := ground_position() + _beak_offset("slam", facing, 1)
	_play_sfx("boss_cornue_peck", "enemy_attack_melee")
	MeleeStrikeVfx.ground_slam(get_parent(), at, slam_radius)
	CornueVfx.splash(get_parent(), at, slam_radius * 0.8)
	_shake(9.0, 0.25)
	if phase == 2 and multiplayer.is_server():
		_rpc_zone.rpc(at, at, puddle_radius, 0.0, puddle_duration, 0.0, puddle_damage * _damage_multiplier)

@rpc("authority", "call_local", "reliable")
func _rpc_drops(points: PackedVector2Array, damage: float) -> void:
	for i in points.size():
		var delay := drop_stagger * i
		var duration := drop_flight + delay
		var zone := _add_zone(points[i], points[i], drop_radius, duration, 0.0, 0.0, damage)
		var arc := AthanorVfx.ember_arc(get_parent(), _beak_position(), points[i], delay, duration, facing.y < -0.3, CornueVfx.ACID)
		zone.tree_exiting.connect(arc.queue_free)
		zone.landed.connect(_on_drop_landed.bind(points[i]))

func _on_drop_landed(at: Vector2) -> void:
	CornueVfx.splash(get_parent(), at, drop_radius)
	_shake(3.0, 0.1)

func _burst_tick() -> void:
	if _passed(BURST_RELEASE_TIME):
		_shake(10.0, 0.3)
		AthanorVfx.roar(get_parent(), global_position + BELLY, CornueVfx.ACID)
		CornueVfx.acid(get_parent(), global_position + BELLY, Vector2.UP, 24, 420.0, 180.0)
		var hold := BURST_DURATION - BURST_RELEASE_TIME - shard_flight + exposed_duration
		_shards = CornueVfx.shards(get_parent(), ground_position(), GROUND_OFFSET.y - BELLY.y, _lane_ends, Vector3(shard_flight, hold, REGROUP_DURATION * 0.6))
	if not multiplayer.is_server():
		return
	var from := clampf((_previous_time - BURST_RELEASE_TIME) / shard_flight, 0.0, 1.0)
	var to := clampf((_action_time - BURST_RELEASE_TIME) / shard_flight, 0.0, 1.0)
	if to <= from:
		return
	for end in _lane_ends:
		GroundZone.damage_players(get_tree(), ground_position().lerp(end, from), ground_position().lerp(end, to), shard_radius, shard_damage * _damage_multiplier)

func _break_open() -> void:
	CornueVfx.rupture(get_parent(), global_position + BELLY, 9 if phase == 2 else 18)
	if phase == 3:
		for side: Vector2 in [Vector2(-120, 10), Vector2(120, 10), Vector2(-50, 45), Vector2(60, 40)]:
			CornueVfx.splash(get_parent(), ground_position() + side, 60.0)
	_shake(11.0 if phase == 2 else 15.0, 0.45)
	HitStop.trigger_for_damage(1.0, 1.0)

func _on_death_tick() -> void:
	if _passed(0.0) or _passed(0.25) or _passed(0.5):
		CornueVfx.acid(get_parent(), global_position + Vector2(randf_range(-60.0, 60.0), randf_range(-120.0, -20.0)), Vector2.UP, 14, 340.0, 80.0)
		CornueVfx.glass(get_parent(), global_position + BELLY, 8, 300.0)
		_shake(5.0, 0.15)
	if _passed(COLLAPSE_TIME):
		MeleeStrikeVfx.ground_slam(get_parent(), ground_position(), 140.0)
		for side: Vector2 in [Vector2(-130, 0), Vector2(130, 0), Vector2(0, 40)]:
			CornueVfx.splash(get_parent(), ground_position() + side, 70.0)
		MeleeStrikeVfx.dust(get_parent(), ground_position())
		_shake(10.0, 0.3)

func _on_explode() -> void:
	CornueVfx.rupture(get_parent(), ground_position() + Vector2(0.0, -30.0), 16)
	_shake(14.0, 0.45)
	HitStop.trigger_for_damage(1.0, 1.0)

func _beak_offset(base: String, direction: Vector2, frame: int) -> Vector2:
	var frames: Array = BEAK.data[base][FacingDirection.label_for(direction)]
	var pixel: Array = frames[mini(frame, frames.size() - 1)]
	return Vector2(pixel[0], pixel[1]) * PIXEL_SCALE

func _beak_position() -> Vector2:
	var offset := _beak_offset(_sprite.animation.get_slice("-", 0), _animation_facing(), _sprite.frame)
	return ground_position() + offset * Vector2(-1.0 if _is_mirrored() else 1.0, 1.0)

func _is_mirrored() -> bool:
	return action.ends_with(MIRRORED_SUFFIX)

func _animation_facing() -> Vector2:
	return facing * Vector2(-1.0, 1.0) if _is_mirrored() else facing

func _animation_base() -> String:
	return "burst" if action == &"exposed" else super().trim_suffix(MIRRORED_SUFFIX)

func _process(delta: float) -> void:
	var target := lifepoint / max_lifepoint
	if action == &"dormant":
		_level = 0.0
	elif action == &"intro":
		_level = clampf(inverse_lerp(INTRO_FILL.x, INTRO_FILL.y, _action_time), 0.0, 1.0)
	else:
		_level = move_toward(_level, target, LEVEL_SPEED * delta) if _level > 0.0 else target
	super(delta)

func _animate() -> void:
	super()
	if action == &"exposed":
		_sprite.frame = _sprite.sprite_frames.get_frame_count(_sprite.animation) - 1
	_sprite.flip_h = _is_mirrored()
	_liquid.visible = _liquid.sprite_frames.has_animation(_sprite.animation)
	if not _liquid.visible:
		return
	_liquid.animation = _sprite.animation
	_liquid.frame = _sprite.frame
	_liquid.flip_h = _sprite.flip_h
	var liquid_material: ShaderMaterial = _liquid.material
	liquid_material.set_shader_parameter("niveau", _level)
	for parameter in LIQUID_PARAMETERS:
		liquid_material.set_shader_parameter(parameter, _sprite.material.get_shader_parameter(parameter))

func _clear_sweep() -> void:
	for effect in [_sweep, _jet]:
		if is_instance_valid(effect):
			effect.queue_free()
	_sweep = null
	_jet = null

func _clear_zones() -> void:
	super()
	_clear_sweep()
	if is_instance_valid(_shards):
		_shards.queue_free()

func _get_death_sfx_key() -> String:
	return "boss_cornue_death" if has_sfx("boss_cornue_death") else "boss_death"
