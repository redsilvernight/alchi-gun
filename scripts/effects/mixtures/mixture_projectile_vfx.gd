class_name MixtureProjectileVfx
extends PixelSprites

const PUFF_SPACING: float = 13.0
const PUFF_LIFE: float = 0.3
const MAX_PUFFS: int = 20
const MUZZLE_DISTANCE: float = 30.0
const SWAY: float = 15.0

class Puff:
	var at: Vector2
	var age: float = 0.0
	var index: int

var _bullet: Bullet
var _puffs: Array[Puff] = []
var _accents: Array[PixelSprites] = []
var _age: float = 0.0
var _emitted: int = 0
var _last_emission: Vector2

static func attach(bullet: Bullet, p_signature: MixtureSignature, accents: Array[MixtureSignature]) -> void:
	if not p_signature.is_styled():
		return
	bullet.impact_sfx_pitch = p_signature.pitch
	var impact_sfx: String = bullet.impact_effect.get_impact_sfx()
	if impact_sfx != "":
		bullet.impact_sfx_key = impact_sfx
	var sprite: CanvasItem = bullet.get_node_or_null("Sprite2D")
	if sprite != null:
		sprite.visible = false
	var parent: Node = bullet.get_tree().current_scene
	var vfx := MixtureProjectileVfx.new()
	vfx.setup(p_signature)
	vfx.z_index = 1
	vfx._bullet = bullet
	vfx._last_emission = bullet.global_position
	for accent in accents:
		if accent.style != null:
			var layer := PixelSprites.new()
			layer.setup(accent)
			vfx.add_child(layer)
			vfx._accents.append(layer)
	parent.add_child(vfx)
	bullet.tree_exiting.connect(vfx._release)
	var direction: Vector2 = Vector2.from_angle(bullet.rotation)
	MixtureImpactVfx.play_muzzle(parent, bullet.global_position + direction * MUZZLE_DISTANCE, direction, p_signature)

func _release() -> void:
	_bullet = null

func _process(delta: float) -> void:
	_age += delta
	for puff in _puffs:
		puff.age += delta
	_puffs = _puffs.filter(func(puff: Puff) -> bool: return puff.age < PUFF_LIFE)
	if _bullet == null and _puffs.is_empty():
		queue_free()
		return
	clear()
	for layer in _accents:
		layer.clear()
	var head: Vector2 = _head_position() if _bullet != null else Vector2.ZERO
	if _bullet != null:
		_emit(head)
	for puff in _puffs:
		_draw_puff(puff)
	if _bullet != null:
		var frame: int = int(_age / STEP)
		add(StringName("body_%d" % signature.main_motif()), frame, head)
		for i in _accents.size():
			_accents[i].add_accent(head + Vector2.from_angle(_age * 9.0 + TAU * i / _accents.size()) * 27.0)

func _head_position() -> Vector2:
	if signature.main_motif() != Ingredient.Motif.DANSANT:
		return _bullet.global_position
	return _bullet.global_position + Vector2.from_angle(_bullet.rotation).orthogonal() * sin(_age * 17.0) * SWAY

func _emit(head: Vector2) -> void:
	var distance: float = _last_emission.distance_to(head)
	while distance >= PUFF_SPACING and _puffs.size() < MAX_PUFFS:
		_last_emission = _last_emission.move_toward(head, PUFF_SPACING)
		distance -= PUFF_SPACING
		var puff := Puff.new()
		puff.index = _emitted
		puff.at = _last_emission + Vector2(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0))
		_puffs.append(puff)
		_emitted += 1

func _draw_puff(puff: Puff) -> void:
	var ratio: float = puff.age / PUFF_LIFE
	var at: Vector2 = puff.at - Vector2(0.0, ratio * 12.0)
	if puff.index % 4 == 1 and not _accents.is_empty():
		_accents[(puff.index / 4) % _accents.size()].add_accent(at, 1.6 - ratio * 1.6)
	var motif: int = signature.motif_at(puff.index / 3)
	if puff.index % 3 == 0 and motif != Ingredient.Motif.ECLATS:
		var fall: float = 42.0 * ratio * ratio if motif != Ingredient.Motif.DANSANT else -18.0 * ratio
		add(StringName("particle_%d" % motif), int(ratio * 4.0), puff.at + Vector2(0.0, fall))
		return
	add(&"puff", int(ratio * 6.0), at)
