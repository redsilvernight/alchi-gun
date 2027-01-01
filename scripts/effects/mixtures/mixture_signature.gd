class_name MixtureSignature
extends RefCounted

const WARMUP_LAYER: int = -100
const WARMUP_TIME: float = 0.5
const MASSIVE_ZONE: float = 1.5
const LONG_DURATION: float = 4.0

const PITCH_SPAN: float = 12.0
const MAX_PITCH_STEP: float = 2.0
const MATERIAL_HUE_SPAN: float = 0.3

static var _cache: Dictionary = {}
static var _families: Dictionary[int, Array] = {}

var type: int = -1
var style: MixtureFamilyStyle
var motifs: Array[int] = [Ingredient.Motif.ECLATS]
var particles: Array[StringName] = [&"particle_1"]
var body: StringName = &"body_1"
var variant: int = 1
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

func particle_at(index: int) -> StringName:
	return particles[index % particles.size()]

static func preload_all(world: Node, visible_at: Vector2) -> void:
	var warmup := Node2D.new()
	warmup.z_index = WARMUP_LAYER
	warmup.position = visible_at
	world.add_child(warmup)
	world.get_tree().create_timer(WARMUP_TIME).timeout.connect(warmup.queue_free)
	for type in MixtureFamilyStyle.PATHS.size():
		for ingredient in _family(type):
			of(type, PackedStringArray([ingredient.get_id()]))
		var style: MixtureFamilyStyle = MixtureFamilyStyle.of(type)
		for key in [style.fire_sfx, style.impact_sfx, style.status_loop_sfx, style.zone_sfx, style.zone_loop_sfx]:
			if key != "":
				AudioManager.preload_sfx(key)
		_draw_once(warmup, of(type, PackedStringArray([])))

# Compile les shaders derriere l'ecran de chargement plutot qu'au premier tir ; dans le monde, car l'eclairage change la variante.
static func _draw_once(warmup: Node2D, signature: MixtureSignature) -> void:
	if not signature.is_styled():
		return
	var ground := MixtureGround.new()
	ground.setup(signature, PixelSprites.PIXEL, false)
	ground.update(0.0, 1.0, 1.0)
	warmup.add_child(ground)
	var sprites := PixelSprites.new()
	sprites.setup(signature)
	sprites.add(&"particle_1", 0, Vector2.ZERO)
	warmup.add_child(sprites)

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
		signature.particles.clear()
		var pitch_sum: float = 0.0
		for ingredient in ingredients:
			signature.motifs.append(motif_of(ingredient))
			signature.particles.append(StringName("particle_%d" % particle_of(ingredient)))
			pitch_sum += pitch_of(ingredient)
		signature.pitch = pitch_sum / ingredients.size()
		signature.variant = particle_of(ingredients[0])
		signature.body = StringName("body_%d" % signature.variant)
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

static func particle_of(ingredient: Ingredient) -> int:
	if ingredient.particule != Ingredient.Particule.AUTO:
		return ingredient.particule
	return _rank(ingredient) % (Ingredient.Particule.size() - 1) + 1

static func pitch_of(ingredient: Ingredient) -> float:
	if ingredient.hauteur_son > 0.0:
		return ingredient.hauteur_son
	var last: int = maxi(_family(ingredient.type_alchimie).size() - 1, 1)
	return pow(2.0, (last * 0.5 - _rank(ingredient)) * minf(PITCH_SPAN / last, MAX_PITCH_STEP) / 12.0)

static func _material_color(ingredient: Ingredient, p_style: MixtureFamilyStyle) -> Color:
	if ingredient.couleur_matiere.a > 0.0:
		return ingredient.couleur_matiere
	var color: Color = p_style.palette[2]
	var rank: int = _rank(ingredient)
	color.h = fposmod(color.h + (float(rank) / _family(ingredient.type_alchimie).size() - 0.5) * MATERIAL_HUE_SPAN, 1.0)
	return color.lightened(0.18 * (rank % 3))

# Du plus leger (aigu) au plus lourd (grave) : chaque ingredient d'une famille a un rang unique.
static func _rank(ingredient: Ingredient) -> int:
	return maxi(_family(ingredient.type_alchimie).find(ingredient), 0)

static func _family(type: int) -> Array:
	if _families.is_empty():
		for i in MixtureFamilyStyle.PATHS.size():
			_families[i] = []
		for file in ResourceLoader.list_directory(Ingredient.DIR):
			var ingredient: Ingredient = Ingredient.from_id(file.get_basename())
			if ingredient != null:
				_families[ingredient.type_alchimie].append(ingredient)
		for family in _families.values():
			family.sort_custom(func(a: Ingredient, b: Ingredient) -> bool: return [_weight(a), a.get_id()] < [_weight(b), b.get_id()])
	return _families[type]

static func _weight(ingredient: Ingredient) -> float:
	return absf(ingredient.degats_base) + ingredient.zone_base * 4.0
