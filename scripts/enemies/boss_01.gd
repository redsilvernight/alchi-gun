extends BossBase

const PIXEL_SCALE := 2.6
const WALL_MASK := 92
const WALL_CLEARANCE := 4.0
const ROOM_MARGIN := 110.0
const MOUTH_OPEN: Dictionary[String, Vector2] = {
	"east": Vector2(51, -12), "south-east": Vector2(38, 0), "south": Vector2(0, 8), "south-west": Vector2(-38, 0),
	"west": Vector2(-51, -12), "north-west": Vector2(-38, -41), "north": Vector2(0, -50), "north-east": Vector2(38, -41),
}
const CHIMNEY := Vector2(-15, -215)
const INTRO_DURATION := 1.4
const ROAR_TIME := 1.1
const PHASE_BREAK_TIME := 0.6
const SPIT_DURATION := 0.43
const SPIT_RELEASE_TIME := 0.07
const COLLAPSE_TIME := 0.6
const GHOST_INTERVAL := 0.05
const WARNING_TINT := Color(1.0, 0.3, 0.2, 0.7)

@export_group("Charge")
@export var charge_damage := 12.0
@export var charge_radius := 100.0
@export var charge_speed := 950.0
@export var charge_distance := 660.0
@export var charge_windup_by_phase: Array[float] = [0.75, 0.68, 0.6]
@export var stun_duration := 1.3
@export var trail_damage := 6.0
@export var trail_radius := 58.0
@export var trail_duration := 2.6

@export_group("Crachat")
@export var ember_damage := 10.0
@export var ember_radius := 62.0
@export var ember_flight := 0.7
@export var ember_stagger := 0.06
@export var ember_count_by_phase: Array[int] = [3, 5, 6]
@export var spit_windup_by_phase: Array[float] = [0.73, 0.65, 0.5]

@export_group("Coulures")
@export var drip_count := 3
@export var drip_radius := 50.0
@export var drip_warning := 0.6
@export var drip_duration := 3.0

var _charge_start := Vector2.ZERO
var _charge_end := Vector2.ZERO
var _charge_hits_wall := false
var _next_is_spit := false

func _next_action() -> void:
	match action:
		&"dormant":
			_start(&"intro", INTRO_DURATION)
		&"walk":
			_attack()
		&"charge_windup":
			_start_charge()
		&"charge":
			if _charge_hits_wall:
				_start(&"stunned", stun_duration)
			else:
				_start(&"charge_recover", 0.45)
		&"charge_recover", &"stunned":
			if phase == 3:
				_start_spit()
			else:
				_start_walk()
		&"spit_windup":
			_start(&"spit", SPIT_DURATION)
		_:
			_start_walk()

func _is_committed() -> bool:
	return action == &"charge" or action == &"spit"

func _start_walk() -> void:
	super()
	if phase == 3:
		_drip()

func _attack() -> void:
	var player := _closest_living_player()
	if player == null or not active:
		return
	facing = global_position.direction_to(player.global_position)
	var travel := _clear_travel(facing * charge_distance)
	if _next_is_spit or travel.length() < charge_radius:
		_next_is_spit = false
		_start_spit()
		return
	_next_is_spit = phase < 3
	_charge_hits_wall = travel.length() < charge_distance - 1.0
	_charge_start = global_position
	_charge_end = global_position + travel
	var windup := charge_windup_by_phase[phase - 1]
	_start(&"charge_windup", windup, facing)
	_rpc_zone.rpc(ground_position(), _charge_end + GROUND_OFFSET, charge_radius, windup + travel.length() / charge_speed, 0.0, 0.0, 0.0)

func _clear_travel(travel: Vector2) -> Vector2:
	var collision: CollisionShape2D = $CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collision.shape
	query.transform = collision.global_transform
	query.collision_mask = WALL_MASK
	query.motion = travel
	var free_ratio := get_world_2d().direct_space_state.cast_motion(query)[0]
	return travel if free_ratio >= 1.0 else travel.limit_length(maxf(0.0, travel.length() * free_ratio - WALL_CLEARANCE))

func _start_charge() -> void:
	var from := global_position + GROUND_OFFSET
	var duration := _charge_start.distance_to(_charge_end) / charge_speed
	_start(&"charge", duration)
	if phase >= 2:
		_rpc_zone.rpc(from, _charge_end + GROUND_OFFSET, trail_radius, 0.0, trail_duration, duration, trail_damage * _damage_multiplier)

func _start_spit() -> void:
	var player := _closest_living_player()
	var direction := global_position.direction_to(player.global_position) if player != null else facing
	_start(&"spit_windup", spit_windup_by_phase[phase - 1], direction)

func _on_action_started() -> void:
	match action:
		&"intro":
			AudioManager.play_sfx("boss_athanor_intro")
			MeleeStrikeVfx.dust(get_parent(), ground_position())
		&"charge_windup":
			AudioManager.play_sfx_at("boss_athanor_charge", global_position)
		&"spit":
			AudioManager.play_sfx_at("boss_athanor_spit", global_position)
		&"stunned":
			_crash()
		&"charge_recover":
			MeleeStrikeVfx.dust(get_parent(), ground_position())
			_shake(4.0, 0.15)
		&"phase2", &"phase3":
			AudioManager.play_sfx("boss_athanor_phase")
			_shake(3.0, PHASE_BREAK_TIME)

func _crash() -> void:
	AudioManager.play_sfx_at("boss_athanor_impact", global_position)
	var ahead := ground_position() + facing * Vector2(charge_radius, charge_radius * MeleeStrikeVfx.GROUND_RATIO)
	MeleeStrikeVfx.ground_slam(get_parent(), ahead, charge_radius * 1.2)
	AthanorVfx.bricks(get_parent(), ahead + Vector2(0.0, -60.0))
	AthanorVfx.embers(get_parent(), ahead + Vector2(0.0, -60.0), -facing, 10, 380.0, 60.0)
	motion.hit(-facing)
	_shake(12.0, 0.35)
	HitStop.trigger_for_damage(1.0, 1.0)

func _on_action_tick() -> void:
	match action:
		&"intro":
			if _passed(0.35) or _passed(0.7):
				AthanorVfx.smoke(get_parent(), global_position + CHIMNEY, 0.9)
			if _passed(ROAR_TIME):
				_roar()
		&"charge_windup":
			_warn_with_tint()
			if _passed(0.0) or _passed(0.25) or _passed(0.5):
				AthanorVfx.smoke(get_parent(), global_position + CHIMNEY, 0.8)
		&"spit_windup":
			_warn_with_tint()
		&"charge":
			_charge_tick()
		&"spit":
			if _passed(SPIT_RELEASE_TIME):
				_shake(4.0, 0.12)
				AthanorVfx.embers(get_parent(), _mouth_position(), facing, 10, 320.0, 35.0)
				if multiplayer.is_server():
					_rpc_embers.rpc(_landing_points(), ember_damage * _damage_multiplier)
		&"stunned":
			if _passed(0.3) or _passed(0.7):
				AthanorVfx.smoke(get_parent(), global_position + CHIMNEY * Vector2(1.0, 0.7), 1.1)
		&"phase2", &"phase3":
			if _passed(PHASE_BREAK_TIME):
				_break_open()

func _warn_with_tint() -> void:
	var progress := _action_time / _action_duration
	motion.set_tint(WARNING_TINT if progress > 0.6 and progress < 0.85 and int(_action_time * 20.0) % 2 == 0 else Color.TRANSPARENT)

func _roar() -> void:
	AthanorVfx.roar(get_parent(), global_position + Vector2(0.0, -40.0))
	AthanorVfx.embers(get_parent(), global_position + CHIMNEY, Vector2.UP, 16, 380.0, 40.0)
	MeleeStrikeVfx.dust(get_parent(), ground_position())
	_shake(9.0, 0.45)

func _break_open() -> void:
	var body := global_position + (Vector2(0.0, -60.0) if phase == 2 else CHIMNEY)
	AthanorVfx.roar(get_parent(), body)
	AthanorVfx.bricks(get_parent(), body)
	AthanorVfx.embers(get_parent(), body, Vector2.UP, 24, 460.0, 90.0)
	AthanorVfx.smoke(get_parent(), body, 1.5)
	_shake(11.0, 0.4)
	HitStop.trigger_for_damage(1.0, 1.0)

func _charge_tick() -> void:
	if floori(_action_time / GHOST_INTERVAL) != floori(_previous_time / GHOST_INTERVAL):
		MeleeStrikeVfx.trail(_sprite, get_parent(), Vector2.ZERO, 1.0, AthanorVfx.TRAIL)
		MeleeStrikeVfx.dust(get_parent(), ground_position())
	if multiplayer.is_server():
		global_position = _charge_start.move_toward(_charge_end, charge_speed * _action_time)
		GroundZone.damage_players(get_tree(), ground_position(), ground_position(), charge_radius, charge_damage * _damage_multiplier)

func _mouth_position() -> Vector2:
	return ground_position() + MOUTH_OPEN[FacingDirection.label_for(facing)] * PIXEL_SCALE

func _landing_points() -> PackedVector2Array:
	var points := PackedVector2Array()
	for player: Node2D in get_tree().get_nodes_in_group("Players"):
		if not player.is_dead:
			points.append(player.global_position + GROUND_OFFSET)
	if points.is_empty():
		return points
	var center := points[0]
	var extra := maxi(0, ember_count_by_phase[phase - 1] - points.size())
	var start_angle := randf() * TAU
	for i in extra:
		var ring := Vector2.from_angle(start_angle + TAU * i / extra) * randf_range(165.0, 230.0)
		points.append(_inside_room(center + ring * Vector2(1.0, MeleeStrikeVfx.GROUND_RATIO + 0.15)))
	return points

func _inside_room(point: Vector2) -> Vector2:
	var room_size := Vector2(Room.ROOM_WIDTH_PX, Room.ROOM_HEIGHT_PX)
	var corner := (global_position / room_size).floor() * room_size
	return point.clamp(corner + Vector2.ONE * ROOM_MARGIN, corner + room_size - Vector2.ONE * ROOM_MARGIN)

@rpc("authority", "call_local", "reliable")
func _rpc_embers(points: PackedVector2Array, damage: float) -> void:
	for i in points.size():
		var delay := ember_stagger * i
		var duration := ember_flight + delay
		var zone := _add_zone(points[i], points[i], ember_radius, duration, 0.0, 0.0, damage)
		var arc := AthanorVfx.ember_arc(get_parent(), _mouth_position(), points[i], delay, duration, facing.y < -0.3)
		zone.tree_exiting.connect(arc.queue_free)
		zone.landed.connect(_on_ember_landed.bind(points[i]))

func _on_ember_landed(at: Vector2) -> void:
	AthanorVfx.splash(get_parent(), at, ember_radius)
	AudioManager.play_sfx_at("boss_athanor_impact", at, -8.0)
	_shake(3.0, 0.1)

func _drip() -> void:
	var start_angle := randf() * TAU
	for i in drip_count:
		var offset := Vector2.from_angle(start_angle + TAU * i / drip_count) * randf_range(170.0, 240.0)
		var point := _inside_room(ground_position() + offset * Vector2(1.0, MeleeStrikeVfx.GROUND_RATIO))
		_rpc_zone.rpc(point, point, drip_radius, drip_warning, drip_duration, 0.0, trail_damage * _damage_multiplier)

func _on_death_tick() -> void:
	if _passed(0.0) or _passed(0.25) or _passed(0.45):
		var spot := global_position + Vector2(randf_range(-80.0, 80.0), randf_range(-150.0, -20.0))
		AthanorVfx.embers(get_parent(), spot, Vector2.UP, 12, 320.0, 80.0)
		AthanorVfx.smoke(get_parent(), spot, 0.9)
		_shake(5.0, 0.15)
	if _passed(COLLAPSE_TIME):
		MeleeStrikeVfx.ground_slam(get_parent(), ground_position(), charge_radius * 1.3)
		MeleeStrikeVfx.dust(get_parent(), ground_position())
		_shake(9.0, 0.3)

func _on_explode() -> void:
	AthanorVfx.blast(get_parent(), global_position + Vector2(0.0, -20.0), 130.0)
	_shake(14.0, 0.45)
	HitStop.trigger_for_damage(1.0, 1.0)

func _animation_base() -> String:
	return "charge_recover" if action == &"stunned" else super()

func _get_death_sfx_key() -> String:
	return "boss_athanor_death"
