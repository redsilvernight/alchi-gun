class_name MixtureAccentRingVfx
extends PixelSprites

const MAX_COUNT: int = 12
const MIN_DURATION: float = 0.5
const GROW_TIME: float = 0.25
const FADE_TIME: float = 0.35

var _radius: float = 0.0
var _duration: float = 0.0
var _age: float = 0.0
var _drawn_step: int = -1
var _sort_offset: float = 0.0

static func play(parent: Node, at: Vector2, p_signature: MixtureSignature, radius: float, duration: float) -> void:
	var ring := MixtureAccentRingVfx.new()
	ring.setup(p_signature)
	ring._radius = radius
	ring._duration = maxf(duration, MIN_DURATION)
	parent.add_child(ring)
	ring._sort_offset = snappedf(MixtureZoneVfx.floor_sort_offset(at, radius), PIXEL) + PIXEL
	ring.global_position = at.snappedf(PIXEL) + Vector2(0.0, ring._sort_offset)

func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration + FADE_TIME:
		queue_free()
		return
	var step: int = int(_age / STEP)
	if step == _drawn_step:
		return
	_drawn_step = step
	clear()
	var reach: float = _radius * clampf(_age / GROW_TIME, 0.2, 1.0) - ACCENT_SIZE * PIXEL * 0.5
	var opacity: float = 1.0 - clampf((_age - _duration) / FADE_TIME, 0.0, 1.0)
	var count: int = clampi(roundi(TAU * _radius / 60.0), 6, MAX_COUNT)
	for i in count:
		add_accent(Vector2.from_angle(TAU * i / count) * reach - Vector2(0.0, _sort_offset), opacity)
