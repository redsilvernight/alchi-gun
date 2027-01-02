class_name AlchemyResolver
extends RefCounted

# Equilibrage (R.4) : seules les plus fortes charges comptent vraiment. La meilleure compte en entier,
# les deux suivantes moins, toutes les autres a peine : ajouter un ingredient n'affaiblit jamais.
# Degats : classement commun a tous les elements (pas de dilution ni de cumul entre types).
# Duree et zone : classement propre a chaque element.
const RANK_WEIGHTS: Array[float] = [1.0, 0.5, 0.3]
const EXTRA_WEIGHT: float = 0.02
# En unites d'ingredient : 6.0 = 600 px de rayon, soit moins d'une demi-largeur de salle.
const MAX_ZONE: float = 6.0
# Soin, rebonds et attraction restent la moyenne ponderee par la part de l'element dans la mixture.
const SHARED_TYPES: Array[Ingredient.TypeAlchimie] = [Ingredient.TypeAlchimie.SOIN, Ingredient.TypeAlchimie.REBOND, Ingredient.TypeAlchimie.ATTRACTION]


static func resoudre(ingredients: Array[Ingredient]) -> Mixture:
	if ingredients.is_empty():
		return null

	var occurrences: Dictionary = {}
	var par_type: Dictionary = {}

	for ingredient in ingredients:
		var type: Ingredient.TypeAlchimie = ingredient.type_alchimie

		if not occurrences.has(type):
			occurrences[type] = 0
			par_type[type] = []
		occurrences[type] += 1
		par_type[type].append(ingredient)

	var effets_par_type: Dictionary = {}
	var offensifs: Array[Ingredient] = []
	for type in occurrences.keys():
		var effet := Mixture.EffetParType.new()
		effets_par_type[type] = effet
		for ingredient: Ingredient in par_type[type]:
			var id: String = ingredient.get_id()
			if id != "" and not effet.ingredients.has(id):
				effet.ingredients.append(id)
		var durees: Array = par_type[type].map(func(i: Ingredient) -> float: return i.duree_base)
		var zones: Array = par_type[type].map(func(i: Ingredient) -> float: return i.zone_base)
		if type in SHARED_TYPES:
			var part: float = float(occurrences[type]) / float(ingredients.size())
			for ingredient: Ingredient in par_type[type]:
				effet.degats += ingredient.degats_base * part
				effet.duree += ingredient.duree_base * part
				effet.zone += ingredient.zone_base * part
		else:
			effet.duree = _cumul_classe(durees)
			effet.zone = minf(_cumul_classe(zones), MAX_ZONE)
			offensifs.append_array(par_type[type])

	# A degats egaux, l'ordre par type puis nom donne le meme partage chez l'hote et dans l'apercu.
	offensifs.sort_custom(func(a: Ingredient, b: Ingredient) -> bool:
		if a.degats_base != b.degats_base:
			return a.degats_base > b.degats_base
		if a.type_alchimie != b.type_alchimie:
			return a.type_alchimie < b.type_alchimie
		return a.get_id() < b.get_id())
	for rang in offensifs.size():
		effets_par_type[offensifs[rang].type_alchimie].degats += offensifs[rang].degats_base * _poids(rang)

	var mixture := Mixture.new()
	mixture.type_dominant = _determiner_type_dominant(occurrences)
	mixture.effets_par_type = effets_par_type

	return mixture


static func _poids(rang: int) -> float:
	return RANK_WEIGHTS[rang] if rang < RANK_WEIGHTS.size() else EXTRA_WEIGHT


static func _cumul_classe(valeurs: Array) -> float:
	valeurs.sort()
	valeurs.reverse()
	var total: float = 0.0
	for rang in valeurs.size():
		total += valeurs[rang] * _poids(rang)
	return total


# Egalite : le premier type verse l'emporte, pour que l'hote et les clients trouvent le meme.
static func _determiner_type_dominant(occurrences: Dictionary) -> Ingredient.TypeAlchimie:
	var dominant: Ingredient.TypeAlchimie = occurrences.keys()[0]
	for type in occurrences.keys():
		if occurrences[type] > occurrences[dominant]:
			dominant = type
	return dominant
