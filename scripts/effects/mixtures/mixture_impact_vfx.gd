class_name MixtureImpactVfx
extends PixelSprites

const DIRECT_HIT_RADIUS: float = 66.0
const BURST_FRAME_TIME: float = 0.055
const SHOCK_TIME: float = 0.2
const PARTICLE_COUNT: int = 12
const ACCENT_COUNT: int = 6
const MUZZLE_COUNT: int = 7
const LIFETIME: float = 0.85
# Sous les creatures et les alertes : l'eclair entoure la cible sans la cacher.
const BURST_LAYER: int = -2
const CLEAR_RADIUS: float = 57.0
const GRAVITY: float = 620.0

class Particle:
	var velocity: Vector2
	var lift: float
	var life: float
	var motif: int
	var sprite: StringName

var _particles: Array[Particle] = []
var _age: float = 0.0
var _drawn_step: int = -1
var _burst_visible: bool = false
var _is_muzzle: bool = false
var _shock: MixtureGround
var _burst: PixelSprites

static func play_impact(parent: Node, at: Vector2, p_signature: MixtureSignature, shock_radius: float) -> void:
	var vfx := _spawn(parent, at, p_signature)
	vfx._burst_visible = true
	vfx._burst = PixelSprites.new()
	vfx._burst.setup(p_signature)
	vfx._burst.z_as_relative = false
	vfx._burst.z_index = BURST_LAYER
	vfx.add_child(vfx._burst)
	if shock_radius > 0.0:
		vfx._shock = MixtureGround.new()
		vfx._shock.setup(p_signature, shock_radius, true)
		vfx.add_child(vfx._shock)
	var count: int = PARTICLE_COUNT / 2 if p_signature.main_motif() == Ingredient.Motif.DANSANT else PARTICLE_COUNT
	for i in count:
		vfx._throw(Vector2.from_angle(TAU * (i + randf() * 0.7) / count), randf_range(150.0, 360.0), i)
	vfx._refresh()

static func play_accent(parent: Node, at: Vector2, p_signature: MixtureSignature) -> void:
	var vfx := _spawn(parent, at, p_signature)
	for i in ACCENT_COUNT:
		vfx._throw(Vector2.from_angle(TAU * (i + randf() * 0.5) / ACCENT_COUNT), randf_range(130.0, 230.0), 0)
	vfx._refresh()

static func play_muzzle(parent: Node, at: Vector2, direction: Vector2, p_signature: MixtureSignature) -> void:
	var vfx := _spawn(parent, at, p_signature)
	vfx._is_muzzle = true
	for i in MUZZLE_COUNT:
		vfx._throw(direction.rotated(randf_range(-0.45, 0.45)), randf_range(80.0, 330.0), 0)
	vfx._refresh()

static func _spawn(parent: Node, at: Vector2, p_signature: MixtureSignature) -> MixtureImpactVfx:
	var vfx := MixtureImpactVfx.new()
	vfx.setup(p_signature)
	vfx.z_index = 1
	parent.add_child(vfx)
	vfx.global_position = at.snappedf(PIXEL)
	return vfx

func _throw(direction: Vector2, speed: float, index: int) -> void:
	var motif: int = signature.motif_at(index)
	var particle := Particle.new()
	particle.sprite = signature.particle_at(index)
	particle.motif = motif
	particle.velocity = direction * speed
	particle.lift = randf_range(90.0, 190.0)
	particle.life = randf_range(0.35, 0.6)
	if motif == Ingredient.Motif.MASSIF:
		particle.life = randf_range(0.4, 0.65)
	elif motif == Ingredient.Motif.DANSANT:
		particle.velocity *= 0.5
		particle.life = randf_range(0.5, LIFETIME)
	if _is_muzzle:
		particle.lift = 0.0
		particle.life = randf_range(0.12, 0.24)
	_particles.append(particle)

func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	_refresh()

func _refresh() -> void:
	var step: int = int(_age / BURST_FRAME_TIME)
	if step == _drawn_step:
		return
	_drawn_step = step
	clear()
	if _burst != null:
		_burst.clear()
	if _shock != null:
		var ratio: float = clampf((_age + BURST_FRAME_TIME) / SHOCK_TIME, 0.0, 1.0)
		var reach: float = 1.0 - pow(1.0 - ratio, 2.0)
		_shock.update(_age, 1.1 - reach if _pulls_in() else reach, clampf(2.0 - _age / SHOCK_TIME, 0.0, 1.0))
	if _burst_visible:
		_draw_burst(step)
	for i in _particles.size() if step > 0 or not _burst_visible else 0:
		_draw_particle(_particles[i], i)
	if _is_muzzle and step < 4:
		add(&"star", step, Vector2.ZERO)

func _pulls_in() -> bool:
	return signature.is_styled() and signature.style.motion == MixtureFamilyStyle.Motion.SPIRAL

func _draw_burst(step: int) -> void:
	match signature.main_motif():
		Ingredient.Motif.DANSANT:
			if step < 4:
				_burst.add(&"star", step, Vector2.ZERO)
		Ingredient.Motif.MASSIF:
			for i in 3:
				var local_step: int = step - i
				if local_step >= 0 and local_step < 8:
					_burst.add(&"burst", local_step, [Vector2.ZERO, Vector2(-54, 30), Vector2(57, -24)][i])
		_:
			if step < 8:
				_burst.add(&"burst", step, Vector2.ZERO)
	if step == 1:
		add(&"star", 1, Vector2.ZERO)

func _layer_at(at: Vector2) -> PixelSprites:
	return _burst if _burst != null and at.length() < CLEAR_RADIUS else self

func _put(sprite: StringName, frame: int, at: Vector2, opacity: float = 1.0) -> void:
	_layer_at(at).add(sprite, frame, at, opacity)

func _draw_particle(particle: Particle, index: int) -> void:
	var ratio: float = _age / particle.life
	if ratio >= 1.0:
		return
	var travel: Vector2 = particle.velocity * particle.life * (1.0 - pow(1.0 - ratio, 2.0)) * 0.7
	var weight: float = signature.style.weight() if signature.is_styled() else 1.0
	var height: float = maxf(particle.lift * _age - GRAVITY * weight * 0.5 * _age * _age, 0.0)
	if _pulls_in() and not _is_muzzle:
		_put(particle.sprite, int(ratio * 4.0), (particle.velocity * particle.life).rotated(ratio * 2.2) * (1.0 - ratio * ratio))
		return
	if not signature.is_styled():
		add_accent(travel - Vector2(0.0, height), 2.0 - ratio * 2.0)
		return
	if _is_muzzle:
		_put(&"puff", int(ratio * 6.0), travel)
		return
	match particle.motif:
		Ingredient.Motif.COULANT:
			if (height > 0.0 and weight > 0.0) or ratio < 0.3:
				_put(particle.sprite, int(ratio * 3.0), travel - Vector2(0.0, height))
			else:
				var frame: int = signature.style.frame_at(_drawn_step + index * 3, 0)
				if frame >= 0:
					_layer_at(travel).add_standing(&"tongue_s", frame, travel)
		Ingredient.Motif.DANSANT:
			var spiral: Vector2 = travel.rotated(ratio * 2.2)
			_put(particle.sprite, _drawn_step + index, spiral - Vector2(0.0, ratio * 55.0), 2.0 - ratio * 1.6)
		Ingredient.Motif.MASSIF:
			var bounce: float = absf(sin(minf(ratio * 1.5, 1.0) * TAU)) * 60.0 * (1.0 - ratio)
			_put(particle.sprite, int(ratio * 4.0), travel - Vector2(0.0, bounce))
		_:
			var at: Vector2 = travel - Vector2(0.0, height)
			_put(particle.sprite, int(ratio * 4.0), at)
			_put(particle.sprite, int(ratio * 4.0) + 1 if ratio < 0.7 else 3, at - particle.velocity * 0.03)
