class_name AlchemyResolver
extends RefCounted

# Equilibrage (R.4) : au-dela de FULL_EFFECT_INGREDIENTS charges, degats, duree et zone
# croissent de moins en moins ; SOIN, REBOND et ATTRACTION ne sont pas touches.
const FULL_EFFECT_INGREDIENTS: int = 3
const DECAY_EXPONENT: float = 1.0
# En unites d'ingredient : 6.0 = 600 px de rayon, soit moins d'une demi-largeur de salle.
const MAX_ZONE: float = 6.0
const UNDECAYED_TYPES: Array[Ingredient.TypeAlchimie] = [Ingredient.TypeAlchimie.SOIN, Ingredient.TypeAlchimie.REBOND, Ingredient.TypeAlchimie.ATTRACTION]

static func resoudre(ingredients: Array[Ingredient]) -> Mixture:
	if ingredients.is_empty():
		return null

	var occurrences: Dictionary = {}
	var effets_par_type: Dictionary = {}

	for ingredient in ingredients:
		var type: Ingredient.TypeAlchimie = ingredient.type_alchimie

		if not occurrences.has(type):
			occurrences[type] = 0
		occurrences[type] += 1

		if not effets_par_type.has(type):
			effets_par_type[type] = Mixture.EffetParType.new()

		var effet: Mixture.EffetParType = effets_par_type[type]
		effet.degats += ingredient.degats_base
		effet.duree += ingredient.duree_base
		effet.zone += ingredient.zone_base
		var id: String = ingredient.get_id()
		if id != "" and not effet.ingredients.has(id):
			effet.ingredients.append(id)

	var total: int = ingredients.size()
	var decay: float = minf(1.0, pow(float(FULL_EFFECT_INGREDIENTS) / float(total), DECAY_EXPONENT))
	for type in effets_par_type.keys():
		var part: float = float(occurrences[type]) / float(total)
		if type not in UNDECAYED_TYPES:
			part *= decay
		var effet: Mixture.EffetParType = effets_par_type[type]
		effet.degats *= part
		effet.duree *= part
		effet.zone *= part
		if type not in UNDECAYED_TYPES:
			effet.zone = minf(effet.zone, MAX_ZONE)

	var type_dominant: Ingredient.TypeAlchimie = _determiner_type_dominant(occurrences)

	var mixture := Mixture.new()
	mixture.type_dominant = type_dominant
	mixture.effets_par_type = effets_par_type

	return mixture


# Egalite : le premier type verse l'emporte, pour que l'hote et les clients trouvent le meme.
static func _determiner_type_dominant(occurrences: Dictionary) -> Ingredient.TypeAlchimie:
	var dominant: Ingredient.TypeAlchimie = occurrences.keys()[0]
	for type in occurrences.keys():
		if occurrences[type] > occurrences[dominant]:
			dominant = type
	return dominant
