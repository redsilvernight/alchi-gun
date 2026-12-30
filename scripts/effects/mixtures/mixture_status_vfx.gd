class_name MixtureStatusVfx
extends PixelSprites

const FADE_TIME: float = 0.45
const WIDE_BODY: float = 60.0
const DEFAULT_BODY: Vector2 = Vector2(48.0, 96.0)
const EDGE_GAP: float = 10.0
const WISP_GAP: float = 27.0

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
		add_accent(_edge_spot(i), 1.0 + _remaining / FADE_TIME)

# Autour du corps, jamais dessus : pieds, au-dessus de la tete, puis bords.
func _edge_spot(index: int) -> Vector2:
	var side: float = _body.x * 0.5 + EDGE_GAP
	match index:
		0:
			return Vector2(-side, _body.y * 0.5)
		1:
			return Vector2(side, _body.y * 0.5)
		2:
			return Vector2(0.0, -_body.y * 0.5)
		3:
			return Vector2(-side, _body.y * 0.05)
		_:
			return Vector2(side, -_body.y * 0.05)

func _draw_tongues(step: int) -> void:
	var is_massive: bool = signature.main_motif() == Ingredient.Motif.MASSIF
	for i in 5:
		var spot: Vector2 = _edge_spot(i)
		if _is_fading():
			var fade: float = -_remaining / FADE_TIME
			add(&"puff", 2 + int(fade * 4.0), spot - Vector2(0.0, 12.0 + fade * 40.0))
		elif _age < i * 0.05:
			continue
		elif i < 2 and is_massive and _body.x >= WIDE_BODY:
			add_standing(&"tongue_m", step + i * 3, spot)
		elif i < 2 or _body.x >= WIDE_BODY:
			add_standing(&"tongue_s", step + i * 3, spot)
		else:
			add_standing(&"particle_3", step + i, spot)

func _draw_wisps(step: int) -> void:
	for i in 2:
		var side: float = (_body.x * 0.5 + WISP_GAP) * (1.0 if i == 0 else -1.0)
		var at := Vector2(side, sin(_age * 4.2 + PI * i) * _body.y * 0.35)
		add(&"puff", 3, at + Vector2(0.0, -cos(_age * 4.2 + PI * i) * 21.0))
		add(&"particle_3" if _is_fading() else &"body_3", step + i, at)

func _draw_loose_particles() -> void:
	if _is_fading():
		return
	for i in 3:
		var ratio: float = fmod(_age * 1.3 + i * 0.37, 1.0)
		var at := Vector2((i - 1) * (_body.x * 0.5 + EDGE_GAP), _body.y * (0.2 - 0.6 * ratio))
		if i == 1:
			at.y = -_body.y * 0.5 - EDGE_GAP - 40.0 * ratio
		elif signature.main_motif() == Ingredient.Motif.COULANT:
			at.y = _body.y * (-0.3 + 0.8 * ratio * ratio)
		add(signature.particle_at(i), 1 + int(ratio * 3.0), at)
