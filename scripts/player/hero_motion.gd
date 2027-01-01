class_name HeroMotion
extends SpriteMotion

const WALK_SPEED := 330.0
const WALK_LEAN := 0.07
const DASH_LEAN := 0.16
const LEAN_STIFFNESS := 260.0
const LEAN_DAMPING := 15.0
const VELOCITY_SMOOTHING := 20.0
const TELEPORT_DISTANCE := 150.0
const MOVING_SPEED := 60.0
const STEP_HEIGHT := 2.0
const STEP_LENGTH := 132.0
const STEP_SQUASH := 0.07
const DASH_TRAIL_INTERVAL := 0.045
const DASH_TRAIL_COLOR := Color(0.17, 0.24, 0.3)
const DASH_TRAIL_STRENGTH := 0.6
const LANDING_DURATION := 0.2
const LANDING_SQUASH := Vector2(0.24, -0.24)
const KICK_DURATION := 0.16
const KICK_DISTANCE := 4.0
const AIM_DURATION := 0.12
const KNEES_FRAME := 2
const FALL_FRAME := 6
const WORLD_SCALE := 2.0
const MUZZLES: Dictionary[String, Vector2] = {
	"east": Vector2(30, -13), "south-east": Vector2(21, 9), "south": Vector2(4, -8), "south-west": Vector2(-21, 9),
	"west": Vector2(-30, -13), "north-west": Vector2(-26, -22), "north": Vector2(13, -27), "north-east": Vector2(26, -22),
}

var _velocity := Vector2.ZERO
var _last_position := Vector2.INF
var _lean := 0.0
var _lean_speed := 0.0
var _stride := 0.0
var _step_phase := 0.0
var _dash_time := 0.0
var _dash_direction := Vector2.ZERO
var _trail_time := 0.0
var _landing := 0.0
var _kick := 0.0
var _kick_direction := Vector2.ZERO
var _aim := 0.0
var _is_fallen := false
var _vial_palette: PackedColorArray

func _init(sprite: AnimatedSprite2D) -> void:
	super(sprite, FLASH_RED)
	ground_line = 29.0
	_sprite.frame_changed.connect(_on_frame_changed)

static func direction_of(label: String) -> Vector2:
	return Vector2.from_angle(FacingDirection.LABELS.find(label) * TAU / 8.0)

static func muzzle_offset(direction: Vector2) -> Vector2:
	return MUZZLES[FacingDirection.label_for(direction)] * WORLD_SCALE

func dash(direction: Vector2, duration: float) -> void:
	_dash_direction = direction
	_dash_time = duration
	_trail_time = 0.0
	HeroVfx.dust(_world(), feet_position(), -direction * 46.0, 8)

func aim(label: String, palette: PackedColorArray) -> void:
	_aim = 1.0
	HeroVfx.charge(_sprite, MUZZLES[label], palette)

func shoot(label: String, palette: PackedColorArray) -> void:
	_kick = 1.0
	_kick_direction = direction_of(label)
	HeroVfx.muzzle_flash(_sprite, MUZZLES[label], _kick_direction, palette)

func collapse(vial_palette: PackedColorArray) -> void:
	_is_fallen = true
	_vial_palette = vial_palette
	var at := _sprite.global_position
	_sprite.top_level = true
	_sprite.global_position = at
	_sprite.z_index = PixelEffect.BELOW
	_pose(Vector2.ONE, Vector2.ZERO, 0.0)

func lie_dead() -> void:
	if _tween != null:
		_tween.kill()
	_material.set_shader_parameter("stretch", Vector2.ONE)
	_sprite.frame = _sprite.sprite_frames.get_frame_count(_sprite.animation) - 1

func _process(delta: float) -> void:
	if _is_fallen or delta <= 0.0:
		return
	_measure_velocity(delta)
	_swing(delta)
	var lift := _walk(delta)
	var pose := Vector2.ONE + Vector2(STEP_SQUASH, -STEP_SQUASH) * maxf(0.0, 1.0 - _step_phase / 0.35) * float(_is_moving())
	pose *= _dash_pose(delta)
	_landing = maxf(0.0, _landing - delta / LANDING_DURATION)
	pose += LANDING_SQUASH * _landing * _landing
	_kick = maxf(0.0, _kick - delta / KICK_DURATION)
	_aim = maxf(0.0, _aim - delta / AIM_DURATION)
	pose += Vector2(0.08, -0.08) * _kick + Vector2(0.05, -0.05) * _aim
	lift -= _kick_direction * KICK_DISTANCE * _kick
	_pose(pose, lift, _lean - _kick_direction.x * 0.07 * _kick)

func _pose(pose: Vector2, lift: Vector2, lean: float) -> void:
	_material.set_shader_parameter("feet", ground_line)
	_material.set_shader_parameter("pose", pose)
	_material.set_shader_parameter("lift", lift)
	_material.set_shader_parameter("lean", lean)

func _measure_velocity(delta: float) -> void:
	var position: Vector2 = _sprite.owner.global_position
	var moved := position - _last_position if _last_position.is_finite() else Vector2.ZERO
	_last_position = position
	if moved.length() > TELEPORT_DISTANCE:
		moved = Vector2.ZERO
	_velocity = _velocity.lerp(moved / delta, 1.0 - exp(-VELOCITY_SMOOTHING * delta))

func _is_moving() -> bool:
	return _dash_time <= 0.0 and _velocity.length() > MOVING_SPEED

func _swing(delta: float) -> void:
	var target := clampf(_velocity.x / WALK_SPEED, -1.0, 1.0) * (DASH_LEAN if _dash_time > 0.0 else WALK_LEAN)
	var step := minf(delta, 0.033)
	_lean_speed += ((target - _lean) * LEAN_STIFFNESS - _lean_speed * LEAN_DAMPING) * step
	_lean += _lean_speed * step

func _walk(delta: float) -> Vector2:
	if not _is_moving():
		_step_phase = 0.0
		return Vector2.ZERO
	var phase := 0.0
	if _sprite.animation.begins_with("walk"):
		var count := _sprite.sprite_frames.get_frame_count(_sprite.animation)
		phase = fposmod((_sprite.frame + _sprite.frame_progress) * 2.0 / count, 1.0)
		_stride = phase * STEP_LENGTH
	else:
		_stride += _velocity.length() * delta
		phase = fposmod(_stride / STEP_LENGTH, 1.0)
	if phase < _step_phase:
		HeroVfx.dust(_world(), feet_position(), -_velocity.normalized() * 16.0, 3)
	_step_phase = phase
	return Vector2(0.0, -sin(PI * phase) * STEP_HEIGHT)

func _dash_pose(delta: float) -> Vector2:
	if _dash_time <= 0.0:
		return Vector2.ONE
	_dash_time -= delta
	_trail_time -= delta
	if _trail_time <= 0.0:
		_trail_time = DASH_TRAIL_INTERVAL
		MeleeStrikeVfx.trail(_sprite, _world(), Vector2.ZERO, DASH_TRAIL_STRENGTH, DASH_TRAIL_COLOR)
	if _dash_time <= 0.0:
		_landing = 1.0
		_land()
	var along := _dash_direction.abs()
	return Vector2(1.0 + 0.26 * along.x - 0.14 * along.y, 1.0 - 0.14 * along.x + 0.2 * along.y)

func _on_frame_changed() -> void:
	if not _is_fallen or not _sprite.is_playing():
		return
	if _sprite.frame == KNEES_FRAME:
		_land()
		HeroVfx.break_vials(_world(), feet_position(), [HeroVfx.WATER_PALETTE, _vial_palette])
	elif _sprite.frame == FALL_FRAME:
		_land()
		HeroVfx.last_breath(_world(), feet_position(), _vial_palette)

func _land() -> void:
	HeroVfx.dust(_world(), feet_position(), Vector2.ZERO, 8)

func _world() -> Node:
	return _sprite.owner.get_parent()
