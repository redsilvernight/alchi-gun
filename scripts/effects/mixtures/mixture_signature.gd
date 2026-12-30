class_name MixtureSignature
extends RefCounted

const MASSIVE_ZONE: float = 1.5
const LONG_DURATION: float = 4.0

static var _cache: Dictionary = {}

var type: int = -1
var style: MixtureFamilyStyle
var motifs: Array[int] = [Ingredient.Motif.ECLATS]
var pitch: float = 1.0
var palette: PackedColorArray
var sprite_material: ShaderMaterial

static func of(p_type: int, ingredient_ids: PackedStringArray) -> MixtureSignature:
	var key: String = "%d:%s" % [p_type, ",".join(ingredient_ids)]
	if not _cache.has(key):
		_cache[key] = _build(p_type, ingredient_ids)
	return _cache[key]

func is_styled() -> bool:
	return style != null and style.sheet != null

func main_motif() -> int:
	return motifs[0]

func motif_at(index: int) -> int:
	return motifs[index % motifs.size()]

static func _build(p_type: int, ingredient_ids: PackedStringArray) -> MixtureSignature:
	var signature := MixtureSignature.new()
	signature.type = p_type
	signature.style = MixtureFamilyStyle.of(p_type)
	if signature.style == null:
		return signature
	var ingredients: Array[Ingredient] = []
	for id in ingredient_ids:
		var ingredient: Ingredient = Ingredient.from_id(id)
		if ingredient != null:
			ingredients.append(ingredient)
	var material_color: Color = signature.style.palette[7]
	if not ingredients.is_empty():
		material_color = _material_color(ingredients[0], signature.style)
		signature.motifs.clear()
		var pitch_sum: float = 0.0
		for ingredient in ingredients:
			signature.motifs.append(motif_of(ingredient))
			pitch_sum += pitch_of(ingredient)
		signature.pitch = pitch_sum / ingredients.size()
	signature.palette = signature.style.palette.duplicate()
	signature.palette.append(material_color)
	signature.palette.append(material_color.lightened(0.28))
	signature.sprite_material = ShaderMaterial.new()
	signature.sprite_material.shader = preload("res://scripts/effects/mixtures/palette_index.gdshader")
	signature.sprite_material.set_shader_parameter("palette", signature.palette)
	return signature

static func motif_of(ingredient: Ingredient) -> int:
	if ingredient.motif != Ingredient.Motif.AUTO:
		return ingredient.motif
	if ingredient.zone_base >= MASSIVE_ZONE:
		return Ingredient.Motif.MASSIF
	if ingredient.duree_base >= LONG_DURATION:
		return Ingredient.Motif.DANSANT
	return Ingredient.Motif.COULANT if ingredient.zone_base > 0.0 else Ingredient.Motif.ECLATS

static func pitch_of(ingredient: Ingredient) -> float:
	if ingredient.hauteur_son > 0.0:
		return ingredient.hauteur_son
	var variation: float = float(ingredient.get_id().hash() % 100) / 100.0 * 0.16 - 0.08
	return clampf(1.25 - absf(ingredient.degats_base) * 0.04, 0.75, 1.25) + variation

static func _material_color(ingredient: Ingredient, p_style: MixtureFamilyStyle) -> Color:
	if ingredient.couleur_matiere.a > 0.0:
		return ingredient.couleur_matiere
	var color: Color = p_style.palette[2]
	color.h = fposmod(color.h + float(ingredient.get_id().hash() % 100) / 100.0 * 0.2 - 0.1, 1.0)
	return color
