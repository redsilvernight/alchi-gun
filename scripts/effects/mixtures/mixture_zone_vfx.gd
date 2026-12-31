class_name MixtureZoneVfx
extends Node2D

const GROW_TIME: float = 0.22
const FADE_TIME: float = 0.5
const TONGUE_GROW_TIME: float = 0.09
const MIN_BANDS: int = 3
const MAX_BANDS: int = 6
const BAND_HEIGHT: float = 60.0
const CHARACTER_FOOT: float = 45.0
const MAX_RIM: int = 18
const MAX_INNER: int = 18
const MAX_EMBERS: int = 12
const MAX_HEAVY_EMBERS: int = 5
const STATUS_INTERVAL: float = 0.25
const ALERT_CLEARANCE: float = 40.0
const BODY_CLEARANCE: Vector2 = Vector2(52.0, 135.0)
const DAMAGE_REFERENCE: float = 30.0
const SFX_INTENSITY_RANGE_DB: float = 6.0
const EMPTY_ATTENUATION_DB: float = 6.0

class Tongue:
	var foot: Vector2
	var size: int
	var phase: int
	var delay: float
	var orbit_speed: float = 0.0

var _signature: MixtureSignature
var _radius: float = 0.0
var _duration: float = 0.0
var _volume_db: float = 0.0
var _age: float = 0.0
var _drawn_step: int = -1
var _status_elapsed: float = STATUS_INTERVAL
var _loop_elapsed: float = 0.0
var _ground: MixtureGround
var _alerts: Array[Node] = []
var _covered_bodies: Array[Node] = []
var _bands: Array[PixelSprites] = []
var _tongues: Array[Tongue] = []

static func play_zone(parent: Node, at: Vector2, signature: MixtureSignature, radius: float, duration: float, damage: float) -> void:
	var intensity: float = clampf(damage / DAMAGE_REFERENCE, 0.25, 1.0)
	var volume_db: float = -SFX_INTENSITY_RANGE_DB * (1.0 - intensity)
	if signature.style.zone_sfx != "":
		AudioManager.play_sfx_at(signature.style.zone_sfx, at, volume_db, signature.pitch)
	if duration <= 0.0:
		return
	var zone := MixtureZoneVfx.new()
	zone._signature = signature
	zone._radius = radius
	zone._duration = duration
	zone._volume_db = volume_db
	parent.add_child(zone)
	zone.global_position = at.snappedf(PixelSprites.PIXEL)
	zone._build()

func _build() -> void:
	y_sort_enabled = true
	_ground = MixtureGround.new()
	_ground.setup(_signature, _radius, false)
	_ground.z_index = MixtureGround.LAYER
	add_child(_ground)
	for i in clampi(roundi(_radius * 2.0 / BAND_HEIGHT), MIN_BANDS, MAX_BANDS):
		var band := PixelSprites.new()
		band.setup(_signature)
		add_child(band)
		_bands.append(band)
	for i in _bands.size():
		var band_floor: float = -_radius + 2.0 * _radius * (i + 1) / _bands.size()
		_bands[i].position.y = snappedf(band_floor - CHARACTER_FOOT, PixelSprites.PIXEL)
	_place_tongues()
	_refresh()

func _place_tongues() -> void:
	var density: float = MixtureFamilyStyle.DENSITIES[_signature.style.motion]
	match _signature.main_motif():
		Ingredient.Motif.COULANT:
			for i in range(0, _ground.blobs.size(), 2 if density == 1.0 else 3):
				var blob: Vector3 = _ground.blobs[i]
				_add_tongue(Vector2(blob.x, blob.y + blob.z * 0.4), 1 if i % 4 == 0 else 0)
			for i in 2:
				_add_tongue(Vector2.from_angle(randf() * TAU) * _radius * 0.22, 0)
		Ingredient.Motif.DANSANT:
			var orbit_count: int = roundi(6.0 * density)
			for i in orbit_count:
				var tongue := _add_tongue(Vector2.from_angle(TAU * i / orbit_count) * _radius * (0.8 if i % 2 == 0 else 0.42), 1 if i % 2 == 0 else 0)
				tongue.orbit_speed = 1.5 if i % 2 == 0 else -2.3
		Ingredient.Motif.MASSIF:
			_place_rim(0.3)
			var count: int = roundi(7.0 * density)
			for i in count:
				_add_tongue(Vector2.from_angle(i * 2.4) * _radius * sqrt((i + 0.6) / count) * 0.78, 1)
		_:
			_place_rim(0.5)
			for i in mini(roundi(_radius / 13.0 * density), MAX_INNER):
				_add_tongue(Vector2.from_angle(randf() * TAU) * _radius * sqrt(randf()) * 0.75, 1 if i % 4 == 0 else 0)

func _place_rim(density: float) -> void:
	var count: int = mini(roundi(TAU * _radius / 36.0 * density * MixtureFamilyStyle.DENSITIES[_signature.style.motion]), MAX_RIM)
	for i in count:
		_add_tongue(Vector2.from_angle(TAU * (i + randf() * 0.5) / count) * (_radius - 7.0), 0)

func _add_tongue(foot: Vector2, size: int) -> Tongue:
	var tongue := Tongue.new()
	tongue.foot = foot
	tongue.size = size
	tongue.phase = randi() % 8
	tongue.delay = foot.length() / _radius * GROW_TIME + randf() * 0.12
	_tongues.append(tongue)
	return tongue

func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration + FADE_TIME:
		queue_free()
		return
	_refresh()
	if _age >= _duration:
		return
	_update_loop_sfx(delta)
	_status_elapsed += delta
	if _status_elapsed >= STATUS_INTERVAL:
		_status_elapsed = 0.0
		for enemy in _bodies_near("Enemies", _radius):
			MixtureStatusVfx.attach(enemy, _signature, STATUS_INTERVAL * 1.6)

func _bodies_near(group: String, reach: float) -> Array[Node]:
	return get_tree().get_nodes_in_group(group).filter(func(body: Node) -> bool:
		return body is Node2D and (body as Node2D).global_position.distance_to(global_position) <= reach)

func _update_loop_sfx(delta: float) -> void:
	_loop_elapsed += delta
	if _signature.style.zone_loop_sfx == "" or _loop_elapsed < _signature.style.zone_loop_interval:
		return
	_loop_elapsed = 0.0
	var attenuation_db: float = EMPTY_ATTENUATION_DB if _bodies_near("Enemies", _radius).is_empty() else 0.0
	AudioManager.play_sfx_at(_signature.style.zone_loop_sfx, global_position, _volume_db - attenuation_db, _signature.pitch)

func _refresh() -> void:
	var step: int = int(_age / PixelSprites.STEP)
	if step == _drawn_step:
		return
	_drawn_step = step
	var fade: float = clampf((_age - _duration) / FADE_TIME, 0.0, 1.0)
	_ground.update(_age, clampf((_age + PixelSprites.STEP) / GROW_TIME, 0.0, 1.0), 1.0 - fade)
	_alerts = get_tree().get_nodes_in_group(PixelEffect.ALERTS)
	# Un corps juste derriere le bord est encore masque par ce qui se dresse devant lui.
	var reach: float = _radius + BODY_CLEARANCE.y
	_covered_bodies = _bodies_near("Enemies", reach) + _bodies_near("Players", reach)
	_ground.set_dimmed(_ground_is_under_alert())
	for band in _bands:
		band.clear()
	for tongue in _tongues:
		_draw_tongue(tongue, step, fade)
	if fade < 0.6:
		_draw_embers()

func _ground_is_under_alert() -> bool:
	return _is_under_alert(Vector2.ZERO) or _tongues.any(func(tongue: Tongue) -> bool: return _is_under_alert(tongue.foot))

# Les flammes s'effacent la ou un ennemi annonce une attaque, meme si leur pied est juste devant.
func _is_under_alert(foot: Vector2) -> bool:
	var at: Vector2 = global_position + foot
	return _alerts.any(func(alert: Node) -> bool: return alert.warns_at(at) or alert.warns_at(at - Vector2(0.0, ALERT_CLEARANCE)))

# Aucun volume ne se dresse juste devant un ennemi ou un heros.
func _hides_body(foot: Vector2) -> bool:
	var at: Vector2 = global_position + foot
	var band_y: float = _band_at(foot.y).global_position.y
	return _covered_bodies.any(func(body: Node2D) -> bool:
		var offset: Vector2 = at - body.global_position
		return band_y >= body.global_position.y and absf(offset.x) < BODY_CLEARANCE.x and offset.y > -CHARACTER_FOOT and offset.y < BODY_CLEARANCE.y)

func _draw_tongue(tongue: Tongue, step: int, fade: float) -> void:
	var size: int = mini(tongue.size, floori((_age - tongue.delay) / TONGUE_GROW_TIME))
	size = mini(size, floori(tongue.size - fade * (tongue.size + 1.5)))
	if fade > 0.0 and size == -1 and fade < 0.9:
		_draw_at(&"puff", 4 + int(fade * 2.0), tongue.foot - Vector2(0.0, 12.0 + fade * 40.0), tongue.foot.y)
	if size < 0:
		return
	var foot: Vector2 = tongue.foot
	var style: MixtureFamilyStyle = _signature.style
	if tongue.orbit_speed != 0.0:
		var orbit_age: float = style.paced(_age)
		foot = foot.rotated(orbit_age * tongue.orbit_speed)
		for i in 2:
			var ghost: Vector2 = tongue.foot.rotated((orbit_age - 0.09 * (i + 1)) * tongue.orbit_speed)
			if not _hides_body(ghost):
				_draw_at(&"puff", 3 + i, ghost - Vector2(0.0, 12.0 + _hop(tongue, orbit_age - 0.09 * (i + 1))), ghost.y)
		if _hides_body(foot):
			return
		_draw_at(_signature.body if size == 1 else &"particle_3", step + tongue.phase, foot - Vector2(0.0, 24.0 + _hop(tongue, orbit_age)), foot.y)
		return
	var own_step: int = step if style.motion == MixtureFamilyStyle.Motion.RISE else int((_age - tongue.delay) / PixelSprites.STEP)
	foot = foot.rotated(style.cycle_at(own_step, tongue.phase) * MixtureFamilyStyle.RELOCATION_ANGLE)
	var frame: int = style.frame_at(own_step, tongue.phase)
	if fade > 0.0 and style.motion != MixtureFamilyStyle.Motion.RISE:
		frame = style.closing_frame(fade)
	if frame < 0 or _is_under_alert(foot) or _hides_body(foot):
		return
	var band: PixelSprites = _band_at(foot.y)
	band.add_standing(PixelSprites.TONGUES[size], frame, foot - band.position)

func _hop(tongue: Tongue, at_age: float) -> float:
	return absf(sin(at_age * 6.0 + tongue.phase)) * 15.0

func _draw_embers() -> void:
	var count: int = clampi(roundi(_radius / 12.0), 5, MAX_EMBERS)
	if _signature.main_motif() != Ingredient.Motif.ECLATS:
		count = mini(count, MAX_HEAVY_EMBERS)
	for i in count:
		var cycle: float = 0.9 + 0.13 * (i % 4)
		var local_time: float = _age - i * 0.11
		if local_time < 0.0:
			continue
		var ratio: float = fmod(local_time, cycle) / cycle
		var turn: int = int(local_time / cycle)
		var foot: Vector2 = Vector2.from_angle(i * 2.4 + turn * 1.7) * _radius * (0.25 + 0.6 * fmod(i * 0.37 + turn * 0.23, 1.0))
		var motif: int = _signature.motif_at(i)
		var at: Vector2 = foot + _signature.style.drift(ratio, i)
		if motif == Ingredient.Motif.MASSIF:
			at = foot + Vector2((i % 3 - 1) * 26.0 * ratio, -sin(ratio * PI) * 48.0)
		elif motif == Ingredient.Motif.COULANT:
			at = foot + Vector2((i % 3 - 1) * 14.0 * ratio, -sin(ratio * PI) * 26.0)
		_draw_at(_signature.particle_at(i), int(ratio * 4.0), at, foot.y)

func _draw_at(sprite: StringName, frame: int, at: Vector2, foot_y: float) -> void:
	if _is_under_alert(Vector2(at.x, foot_y)):
		return
	var band: PixelSprites = _band_at(foot_y)
	band.add(sprite, frame, at - band.position)

func _band_at(foot_y: float) -> PixelSprites:
	return _bands[clampi(floori((foot_y + _radius) / (2.0 * _radius) * _bands.size()), 0, _bands.size() - 1)]
