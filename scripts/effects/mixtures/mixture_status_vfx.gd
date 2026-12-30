class_name MixtureStatusVfx
extends PixelSprites

const FADE_TIME: float = 0.45
const WIDE_BODY: float = 60.0
const DEFAULT_BODY: Vector2 = Vector2(48.0, 96.0)
const TONGUE_SPOTS: Array[Vector2] = [
	Vector2(-0.42, 0.42), Vector2(0.44, 0.4), Vector2(0.05, 0.5), Vector2(-0.36, -0.02), Vector2(0.38, -0.08),
]

var _target: Node2D
var _body: Vector2 = DEFAULT_BODY
var _remaining: float = 0.0
var _age: float = 0.0
var _drawn_step: int = -1
var _loop: AudioStreamPlayer2D

static func attach(target: Node, p_signature: MixtureSignature, duration: float) -> void:
	if duration <= 0.0 or not (target is Node2D) or not target.has_method("take_damage"):
		return
	var status_name := StringName("MixtureStatus%d" % p_signature.type)
	var status: MixtureStatusVfx = target.get_node_or_null(NodePath(status_name)) as MixtureStatusVfx
	if status == null:
		status = MixtureStatusVfx.new()
		status.name = status_name
		status._target = target
		status._measure_body()
		target.add_child(status)
	if status.signature != p_signature:
		status.setup(p_signature)
	status._remaining = maxf(status._remaining, duration)
	status._start_loop()

func _start_loop() -> void:
	if _loop == null and signature.style != null and signature.style.status_loop_sfx != "":
		_loop = AudioManager.attach_loop(signature.style.status_loop_sfx, self, 0.0, signature.pitch)

func _stop_loop() -> void:
	if _loop != null:
		_loop.queue_free()
		_loop = null

func _measure_body() -> void:
	z_index = 1
	scale = Vector2.ONE / _target.global_scale
	var shape: CollisionShape2D = _target.get_node_or_null("Hurtbox/CollisionShape2D")
	if shape != null and shape.shape != null:
		_body = shape.shape.get_rect().size * shape.global_scale.abs()

func _process(delta: float) -> void:
	_age += delta
	_remaining -= delta
	if _remaining <= -FADE_TIME or _target.get("is_dead"):
		queue_free()
		return
	if _is_fading():
		_stop_loop()
	var step: int = int(_age / STEP)
	if step == _drawn_step:
		return
	_drawn_step = step
	clear()
	if not signature.is_styled():
		_draw_accents()
		return
	match signature.main_motif():
		Ingredient.Motif.DANSANT:
			_draw_wisps(step)
		_:
			_draw_tongues(step)
	_draw_loose_particles()

func _is_fading() -> bool:
	return _remaining <= 0.0

func _draw_accents() -> void:
	for i in 4:
		add_accent(TONGUE_SPOTS[i] * _body, 1.0 + _remaining / FADE_TIME)

func _draw_tongues(step: int) -> void:
	var is_massive: bool = signature.main_motif() == Ingredient.Motif.MASSIF
	for i in TONGUE_SPOTS.size():
		var size: int = 1 if _body.x >= WIDE_BODY and (i < 3 or is_massive) else 0
		if _is_fading() or _age < i * 0.05:
			size -= 1
		if size >= 0:
			add_standing(TONGUES[size], step + i * 3, TONGUE_SPOTS[i] * _body)
		elif _is_fading():
			var fade: float = -_remaining / FADE_TIME
			add(&"puff", 2 + int(fade * 4.0), TONGUE_SPOTS[i] * _body - Vector2(0.0, 12.0 + fade * 40.0))

func _draw_wisps(step: int) -> void:
	for i in 2:
		var turn: float = _age * 4.2 + PI * i
		var at := Vector2(cos(turn) * (_body.x * 0.5 + 12.0), sin(turn) * 12.0 - _body.y * (0.12 + 0.2 * i))
		add(&"puff", 3, at - Vector2(-sin(turn), 0.0) * 21.0)
		add(&"particle_3" if _is_fading() else &"body_3", step + i, at)

func _draw_loose_particles() -> void:
	if _is_fading():
		return
	for i in 3:
		var ratio: float = fmod(_age * 1.3 + i * 0.37, 1.0)
		var at := Vector2((i - 1) * _body.x * 0.36, -_body.y * (0.1 + 0.5 * ratio))
		if signature.main_motif() == Ingredient.Motif.COULANT:
			at.y = _body.y * (-0.2 + 0.7 * ratio * ratio)
		add(StringName("particle_%d" % signature.motif_at(i)), 1 + int(ratio * 3.0), at)
