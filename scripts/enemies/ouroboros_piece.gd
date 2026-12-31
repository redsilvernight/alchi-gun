class_name OuroborosPiece
extends AnimatedSprite2D

# Une piece du corps. Les zones des mixtures mesurent la distance a chaque ennemi : chaque piece en est un, et rend ses degats au boss.

const PIXEL_SCALE := 2.6
const FEET := MeleeStrike.GROUND_OFFSET
const HEAD_LEAD := 10.0
const SHADOW_COLOR := BossBase.SHADOW_COLOR
const DIRECTIONS := 16

enum Kind { HEAD, SEGMENT, TAIL, CORE, PUDDLE }

const GROUND_LINES: Dictionary[Kind, float] = {Kind.HEAD: -20.0, Kind.SEGMENT: -14.0, Kind.TAIL: -10.0, Kind.CORE: -22.0, Kind.PUDDLE: -14.0}
const FRAMES: Dictionary[Kind, SpriteFrames] = {
	Kind.HEAD: preload("res://resources/sprite_frames/ouroboros_tete.tres"),
	Kind.SEGMENT: preload("res://resources/sprite_frames/ouroboros_segment.tres"),
	Kind.TAIL: preload("res://resources/sprite_frames/ouroboros_queue.tres"),
	Kind.CORE: preload("res://resources/sprite_frames/ouroboros_noyau.tres"),
	Kind.PUDDLE: preload("res://resources/sprite_frames/ouroboros_flaque.tres"),
}

var boss: BossBase
var kind := Kind.SEGMENT
var index := 0
var ground := Vector2.ZERO
var direction := Vector2.RIGHT
var is_dead: bool:
	get:
		return not visible or boss.is_dead
var max_lifepoint: float:
	get:
		return boss.max_lifepoint
var lifepoint: float:
	get:
		return boss.lifepoint

var _shadow := Node2D.new()

func setup(p_boss: BossBase, p_kind: Kind, p_index: int, shadow_radius: float) -> void:
	boss = p_boss
	kind = p_kind
	index = p_index
	sprite_frames = FRAMES[kind]
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	light_mask = 2
	scale = Vector2.ONE * PIXEL_SCALE
	offset = Vector2(0.0, GROUND_LINES[kind] + FEET.y / PIXEL_SCALE - _lead())
	_shadow.z_index = PixelEffect.BELOW
	_shadow.scale = Vector2.ONE / PIXEL_SCALE
	_shadow.position.y = FEET.y / PIXEL_SCALE - _lead()
	_shadow.draw.connect(_draw_shadow.bind(shadow_radius))
	add_child(_shadow)
	set_present(false)

func _lead() -> float:
	return HEAD_LEAD if kind == Kind.HEAD else 0.0

func set_present(is_present: bool) -> void:
	visible = is_present
	if kind == Kind.PUDDLE or index == 0:
		return
	if is_present and not is_in_group("Enemies"):
		add_to_group("Enemies")
	elif not is_present and is_in_group("Enemies"):
		remove_from_group("Enemies")

func place(at: Vector2, facing: Vector2) -> void:
	ground = at
	direction = facing
	global_position = at - FEET + Vector2(0.0, _lead() * PIXEL_SCALE)

func center() -> Vector2:
	return ground + Vector2(0.0, (GROUND_LINES[kind] + (0.0 if kind != Kind.TAIL else -4.0)) * PIXEL_SCALE)

func show_frame(base: String, frame: int) -> void:
	var animated := StringName("%s-%02d" % [base, posmod(roundi(direction.angle() / (TAU / DIRECTIONS)), DIRECTIONS)])
	if not sprite_frames.has_animation(animated):
		animated = StringName(base + "-00")
	animation = animated
	self.frame = clampi(frame, 0, sprite_frames.get_frame_count(animated) - 1)

func set_shadow(is_shown: bool) -> void:
	_shadow.visible = is_shown

func take_damage(amount: float) -> void:
	boss.take_part_damage(amount, index)

func apply_slow(multiplier: float, duration: float) -> void:
	boss.apply_slow(multiplier, duration)

func apply_pull(target_position: Vector2, strength: float, duration: float) -> void:
	boss.apply_pull(target_position, strength, duration)

func _draw_shadow(radius: float) -> void:
	var step := PixelEffect.BLOCK
	var height := radius * 0.5
	for row in range(-floori(height / step), floori(height / step) + 1):
		var half := floorf(radius * sqrt(maxf(0.0, 1.0 - pow(row * step / height, 2.0))) / step) * step
		_shadow.draw_rect(Rect2(-half, row * step, half * 2.0, step), SHADOW_COLOR)
