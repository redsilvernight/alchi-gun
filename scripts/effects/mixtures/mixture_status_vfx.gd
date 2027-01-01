class_name MixtureStatusVfx
extends PixelSprites

const FADE_TIME: float = 0.45
const WIDE_BODY: float = 60.0
const DEFAULT_BODY: Vector2 = Vector2(48.0, 96.0)
const EDGE_GAP: float = 13.0
const SOLID_GAP: float = 9.0
const WISP_GAP: float = 33.0
const HALO_RADIUS: float = 81.0
const HALO_TIME: float = 0.6

var _target: Node2D
var _body: Vector2 = DEFAULT_BODY
var _remaining: float = 0.0
var _age: float = 0.0
var _drawn_step: int = -1
var _loop: AudioStreamPlayer2D
var _halo: MixtureGround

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
		status._add_halo()
	status._remaining = maxf(status._remaining, duration)
	status._start_loop()

func _start_loop() -> void:
	if _loop == null and signature.style != null and signature.style.status_loop_sfx != "":
		_loop = AudioManager.attach_loop(signature.style.status_loop_sfx, self, 0.0, signature.pitch)

func _stop_loop() -> void:
	if _loop != null:
		_loop.queue_free()
		_loop = null

# Anneau au sol qui se referme sur la cible soignee, sous son corps.
func _add_halo() -> void:
	if _halo != null or not signature.is_styled() or signature.style.motion != MixtureFamilyStyle.Motion.BLOOM:
		return
	_halo = MixtureGround.new()
	_halo.setup(signature, HALO_RADIUS, true)
	_halo.z_index = MixtureGround.LAYER
	_halo.position.y = _body.y * 0.3
	add_child(_halo)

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
	if _halo != null:
		var closing: float = fmod(_age, HALO_TIME) / HALO_TIME
		_halo.visible = not _is_fading()
		_halo.update(_age, 1.0 - 0.62 * closing, 1.0 - closing * closing * 0.7)
	if not signature.is_styled():
		_draw_accents()
		return
	if signature.style.motion == MixtureFamilyStyle.Motion.BLOOM and not _is_fading():
		_draw_care(step)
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
			_add_tongue(&"tongue_m", step, i, spot)
		elif i < 2 or _body.x >= WIDE_BODY:
			_add_tongue(&"tongue_s", step, i, spot)
		elif signature.style.motion == MixtureFamilyStyle.Motion.RISE:
			add_standing(&"particle_3", step + i, spot)
		else:
			add_standing(signature.particle_at(i), (step + i) / 4 % 2, spot)

func _add_tongue(sprite: StringName, step: int, index: int, spot: Vector2) -> void:
	var frame: int = signature.style.frame_at(step + index * 3, index)
	if frame < 0:
		return
	# Les volumes pleins des autres familles s'ecartent davantage que les langues ajourees du feu.
	if signature.style.motion != MixtureFamilyStyle.Motion.RISE and spot.x != 0.0:
		spot.x = signf(spot.x) * (_body.x * 0.5 + SPRITES[sprite][1] * PIXEL * 0.5 + SOLID_GAP)
	add_standing(sprite, frame, spot)

func _draw_wisps(step: int) -> void:
	var age: float = signature.style.paced(_age)
	for i in 2:
		var side: float = (_body.x * 0.5 + WISP_GAP) * (1.0 if i == 0 else -1.0)
		var at := Vector2(side, sin(age * 4.2 + PI * i) * _body.y * 0.35)
		add(&"puff", 3, at + Vector2(0.0, -cos(age * 4.2 + PI * i) * 21.0))
		add(&"particle_3" if _is_fading() else signature.body, step + i, at)

# Un soin par ingredient : la forme et le trajet different, pas seulement la couleur.
func _draw_care(step: int) -> void:
	var side: float = _body.x * 0.5 + WISP_GAP
	var foot: float = _body.y * 0.5
	match signature.variant:
		1:
			_care_rain(side, foot)
		2:
			_care_beads(step, side, foot)
		3:
			_care_wings(step, side, foot)
		4:
			_care_whirl(step, side, foot)
		5:
			_care_fan(step, side, foot)
		7:
			_care_roots(step)
		8:
			_care_crosses(side, foot)
		_:
			_draw_wisps(step)
			_draw_loose_particles()

# Rosee : grosses gouttes qui tombent et s'ecrasent au sol.
func _care_rain(side: float, foot: float) -> void:
	for i in 4:
		var ratio: float = fmod(_age * 1.7 + i * 0.27, 1.0)
		var x: float = (side + 27.0 * (i / 2)) * (1.0 if i % 2 == 0 else -1.0)
		if ratio < 0.75:
			add(signature.body, 0, Vector2(x, lerpf(-foot * 1.7, foot - 15.0, pow(ratio / 0.75, 2.0))))
			continue
		var splash: float = (ratio - 0.75) / 0.25
		for way: float in [-1.0, 1.0]:
			add(signature.particle_at(0), 1 + int(splash * 3.0), Vector2(x + way * 24.0 * splash, foot - 30.0 * sin(splash * PI)))

# Seve : deux chapelets de perles qui grimpent sans quitter leur ligne.
func _care_beads(step: int, side: float, foot: float) -> void:
	for i in 5:
		var ratio: float = fmod(_age * 0.9 + i / 5.0, 1.0)
		for way: float in [-1.0, 1.0]:
			add(signature.particle_at(0), 0, Vector2(way * (side - 15.0), lerpf(foot, -foot * 1.2, ratio)))
	add(signature.body, step / 2, Vector2(0.0, -foot - 42.0))

# Coeur de phenix : deux ailes de coeurs qui battent, un coeur au-dessus de la tete.
func _care_wings(step: int, side: float, foot: float) -> void:
	var flap: float = sin(_age * 15.0)
	for way: float in [-1.0, 1.0]:
		for i in 4:
			add(signature.particle_at(0), 0 if i < 3 else 1, Vector2(way * (side - 12.0 + i * 21.0), -foot * 0.2 - i * 21.0 * flap))
	add(signature.body, step / 2, Vector2(0.0, -foot - 36.0 - 6.0 * flap))

# Baume : ronde de feuilles autour des pieds, qui se resserre.
func _care_whirl(step: int, side: float, foot: float) -> void:
	var reach: float = 1.5 - 0.5 * minf(_age / 0.6, 1.0)
	for i in 7:
		var turn: float = _age * 7.0 + TAU * i / 7.0
		var at := Vector2(cos(turn) * side * reach, foot + 9.0 + sin(turn) * 30.0)
		if sin(turn) > 0.3 or absf(at.x) >= _body.x * 0.5 + 15.0:
			add(signature.body if i % 3 < 2 else signature.particle_at(0), step / 2, at)

# Pollen : grains souffles en eventail depuis les flancs.
func _care_fan(step: int, side: float, foot: float) -> void:
	for i in 10:
		var ratio: float = fmod(_age * 1.4 + i * 0.3, 1.0)
		var way: float = 1.0 if i % 2 == 0 else -1.0
		var ray: Vector2 = Vector2.from_angle(-1.35 + 0.45 * (i / 2)) * Vector2(way, 1.0)
		add(signature.particle_at(0), int(ratio * 3.0), Vector2(way * (side - 21.0), 0.0) + ray * 84.0 * ratio)
	add(signature.body, step, Vector2(0.0, -foot - 42.0))

# Racine : un plant de chaque cote, qui pousse une fois et reste debout.
func _care_roots(step: int) -> void:
	for i in 2:
		add_standing(&"tongue_l", mini(step / 2, 5), Vector2((_body.x * 0.5 + 48.0) * (1.0 if i == 0 else -1.0), _body.y * 0.5 + 6.0))
		add_standing(signature.body, step / 3, Vector2((_body.x * 0.5 + 45.0) * (1.0 if i == 0 else -1.0), _body.y * 0.5 + 45.0))

# Essence vitale : croix qui montent droit, en escalier, au rythme d'un battement.
func _care_crosses(side: float, foot: float) -> void:
	for i in 6:
		var ratio: float = fmod(_age * 1.1 + (i % 3) / 3.0, 1.0)
		var x: float = (side + 6.0) * (1.0 if i < 3 else -1.0)
		var y: float = foot - floorf(ratio * 5.0) * foot * 0.5
		if ratio < 0.35 or ratio > 0.8:
			add(signature.particle_at(0), 0, Vector2(x, y))
		else:
			add(signature.body, int(_age * 12.0), Vector2(x, y))

func _draw_loose_particles() -> void:
	if _is_fading():
		return
	for i in 3:
		var ratio: float = fmod(signature.style.paced(_age) * 1.3 + i * 0.37, 1.0)
		var height: float = 1.0 - ratio if signature.style.motion == MixtureFamilyStyle.Motion.FREEZE else ratio
		var at := Vector2((i - 1) * (_body.x * 0.5 + EDGE_GAP), _body.y * (0.2 - 0.6 * height))
		if i == 1:
			at.y = -_body.y * 0.5 - EDGE_GAP - 40.0 * height
		elif signature.main_motif() == Ingredient.Motif.COULANT and signature.style.weight() > 0.0:
			at.y = _body.y * (-0.3 + 0.8 * ratio * ratio)
		add(signature.particle_at(i), 1 + int(ratio * 3.0), at)
