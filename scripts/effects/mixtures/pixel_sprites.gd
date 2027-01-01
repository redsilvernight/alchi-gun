class_name PixelSprites
extends Node2D

const PIXEL: float = 3.0
const STEP: float = 1.0 / 16.0
const ACCENT_SHEET: Texture2D = preload("res://assets/effects/mixtures/accents.png")
const ACCENT_SIZE: int = 10
const SPRITES: Dictionary = {
	&"tongue_s": [0, 12, 18, 8],
	&"tongue_m": [18, 18, 28, 8],
	&"tongue_l": [46, 28, 42, 8],
	&"puff": [88, 12, 12, 6],
	&"star": [100, 28, 28, 4],
	&"burst": [128, 64, 64, 8],
	&"body_1": [192, 22, 22, 4],
	&"body_2": [214, 22, 22, 4],
	&"body_3": [236, 22, 22, 4],
	&"body_4": [258, 22, 22, 4],
	&"body_5": [280, 22, 22, 4],
	&"body_6": [302, 22, 22, 4],
	&"body_7": [324, 22, 22, 4],
	&"body_8": [346, 22, 22, 4],
	&"body_9": [368, 22, 22, 4],
	&"particle_1": [390, 10, 10, 4],
	&"particle_2": [400, 10, 10, 4],
	&"particle_3": [410, 10, 10, 4],
	&"particle_4": [420, 10, 10, 4],
	&"particle_5": [430, 10, 10, 4],
	&"particle_6": [440, 10, 10, 4],
	&"particle_7": [450, 10, 10, 4],
	&"particle_8": [460, 10, 10, 4],
	&"particle_9": [470, 10, 10, 4],
}
const TONGUES: Array[StringName] = [&"tongue_s", &"tongue_m", &"tongue_l"]

var signature: MixtureSignature

var _targets: Array[Rect2] = []
var _sources: Array[Rect2] = []
var _opacities: PackedFloat32Array = []
var _transpositions: Array[bool] = []

func setup(p_signature: MixtureSignature) -> void:
	signature = p_signature
	material = p_signature.sprite_material
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func clear() -> void:
	_targets.clear()
	_sources.clear()
	_opacities.clear()
	_transpositions.clear()
	queue_redraw()

# is_transposed echange largeur et hauteur : les blocs restent sur la grille, au contraire d'une rotation.
func add(sprite: StringName, frame: int, center: Vector2, opacity: float = 1.0, is_transposed: bool = false) -> void:
	var data: Array = SPRITES[sprite]
	var size := Vector2(data[1], data[2])
	_push(Rect2(Vector2(posmod(frame, data[3]) * data[1], data[0]), size), center - size * PIXEL * 0.5, opacity, is_transposed)

func add_standing(sprite: StringName, frame: int, foot: Vector2, opacity: float = 1.0) -> void:
	add(sprite, frame, foot - Vector2(0.0, SPRITES[sprite][2] * PIXEL * 0.5), opacity)

func add_accent(center: Vector2, opacity: float = 1.0) -> void:
	var size := Vector2.ONE * ACCENT_SIZE
	_push(Rect2(Vector2(0, signature.type * ACCENT_SIZE), size), center - size * PIXEL * 0.5, opacity)

func _push(source: Rect2, corner: Vector2, opacity: float, is_transposed: bool = false) -> void:
	_targets.append(Rect2(corner.snappedf(PIXEL), source.size * PIXEL))
	_sources.append(source)
	_opacities.append(opacity)
	_transpositions.append(is_transposed)

func _draw() -> void:
	if signature == null:
		return
	var sheet: Texture2D = signature.style.sheet if signature.is_styled() else ACCENT_SHEET
	for i in _targets.size():
		draw_texture_rect_region(sheet, _targets[i], _sources[i], Color(1.0, 1.0, 1.0, _opacities[i]), _transpositions[i])
