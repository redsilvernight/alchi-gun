extends Node

# Usage : bash tools/tests/mixture_data_test.sh  (« reference » recalcule les valeurs a partir de la branche main)

const REFERENCE: String = "res://tools/tests/mixture_values_main.json"
const INGREDIENTS_DIR: String = "res://resources/Ingredients/"
const MIXES: Array = [
	["huile_enflammee", "braise"], ["huile_enflammee", "cristal_givre"], ["coulee_de_lave", "coulee_de_lave", "bave_toxique"],
	["flamme_follette", "essence_vitale", "bille_rebondissante"], ["noyau_gravitationnel", "baril_poudre", "arc_voltaique"],
	["tison_ardent", "gel_eternel", "sang_hydre", "eclair_zeus", "seve_de_vie"],
]
const MALFORMED: Array = [
	null, 3, "x", [], {}, {"type": 4}, {"type": "inconnu"},
	{"type": "damage", "damage": "mille", "duration": [], "type_alchimie": "feu", "ingredients": 5},
	{"type": "area", "radius": NAN, "duration": INF, "damage": null, "type_alchimie": 99, "ingredients": [1, null, "../../project", "inconnu", "braise"]},
	{"type": "area", "radius": 0.0, "duration": 0.3}, {"type": "area", "radius": -50.0, "duration": 0.3},
	{"type": "heal", "amount": {}}, {"type": "pull", "radius": "a"},
	{"type": "composite", "effects": 7, "type_dominant": "x"},
	{"type": "composite", "effects": [null, 1, {}, {"type": "damage"}, {"type": "composite", "effects": []}], "type_dominant": 42},
]

class Dummy extends Node2D:
	var max_lifepoint: float = 1.0
	var is_dead: bool = false
	func take_damage(_amount: float) -> void:
		pass

var _failures: int = 0

func _ready() -> void:
	var values: Dictionary = _compute_values()
	if OS.get_cmdline_user_args().has("reference"):
		print("JSON:" + JSON.stringify(values, "", true, true))
		get_tree().quit()
		return
	_check_values(values)
	_check_round_trip()
	_check_old_data()
	_check(await _check_malformed() == MALFORMED.size(), "donnees malformees jouees jusqu'au bout")
	_check_sound_keys()
	await _check_sounds()
	print("DONNEES %s" % ("OK" if _failures == 0 else "ECHEC (%d)" % _failures))
	get_tree().quit(mini(_failures, 1))

func _resolve(names: Array) -> Mixture:
	var ingredients: Array[Ingredient] = []
	for ingredient_name in names:
		ingredients.append(load(INGREDIENTS_DIR + ingredient_name + ".tres"))
	return AlchemyResolver.resoudre(ingredients)

func _all_mixes() -> Array:
	var mixes: Array = []
	for file in DirAccess.get_files_at(INGREDIENTS_DIR):
		if file.ends_with(".tres"):
			mixes.append([file.get_basename()])
	return mixes + MIXES

func _compute_values() -> Dictionary:
	var values: Dictionary = {}
	for names in _all_mixes():
		var mixture: Mixture = _resolve(names)
		var effects: Array = []
		for effect in MixtureToEffect.convertir(mixture).to_dict()["effects"]:
			effect.erase("ingredients")
			effects.append(effect)
		values["+".join(names)] = {"effects": effects, "bounce": MixtureToEffect.extraire_bounce_count(mixture)}
	return values

func _check_values(values: Dictionary) -> void:
	var reference: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REFERENCE))
	var current: Dictionary = JSON.parse_string(JSON.stringify(values, "", true, true))
	_check(current.size() == reference.size(), "meme nombre de melanges que main")
	for key in reference:
		_check(current.get(key) == reference[key], "valeurs de main : %s" % key)
	print("%d melanges compares a main" % reference.size())

func _check_round_trip() -> void:
	for names in _all_mixes():
		var data: Dictionary = MixtureToEffect.convertir(_resolve(names)).to_dict()
		var received: Dictionary = bytes_to_var(var_to_bytes(data))
		var copy: ImpactEffect = ImpactEffect.from_dict(received)
		_check(copy.to_dict() == data, "aller-retour : %s" % "+".join(names))
		_check(copy.get_signature() == ImpactEffect.from_dict(data).get_signature(), "signature : %s" % "+".join(names))

func _check_old_data() -> void:
	for sub_type in ["damage", "area"]:
		var old: Dictionary = {"type": "composite", "effects": [{"type": sub_type, "damage": 5.0, "duration": 2.0, "radius": 90.0, "type_alchimie": 0}]}
		var effect: ImpactEffect = ImpactEffect.from_dict(old)
		var sub: ImpactEffect = effect.effets[0]
		_check(sub.damage == 5.0 and sub.duration == 2.0 and sub.get("radius") in [null, 90.0], "ancien dictionnaire : %s" % sub_type)
		_check(effect.get_signature().type == 0 and effect.get_signature().is_styled(), "ancien dictionnaire dessine en feu : %s" % sub_type)

func _check_malformed() -> int:
	var played: int = 0
	var target := Dummy.new()
	add_child(target)
	for data in MALFORMED:
		var bullet: Bullet = (load("res://scenes/projectiles/bullet_mixture.tscn") as PackedScene).instantiate()
		bullet.setup(0.0, 0.0, 5.0)
		bullet.set_impact_effect(ImpactEffect.from_dict(data))
		add_child(bullet)
		bullet.launch(Vector2.ZERO, Vector2.RIGHT)
		bullet._trigger_impact_effect(target)
		await get_tree().create_timer(0.1).timeout
		bullet.queue_free()
		played += 1
	await get_tree().create_timer(1.5).timeout
	_check(is_instance_valid(target), "cible intacte")
	print("%d donnees malformees jouees" % played)
	return played

func _check_sound_keys() -> void:
	var count: int = 0
	for path in MixtureFamilyStyle.PATHS:
		var style: MixtureFamilyStyle = load(path)
		for property in style.get_property_list():
			var property_name: String = property["name"]
			if not property_name.ends_with("_sfx") or style.get(property_name) == "":
				continue
			count += 1
			var stream: AudioStream = AudioManager._load_sfx(style.get(property_name))
			_check(stream != null, "son introuvable : %s de %s" % [property_name, path])
			_check(property_name != "status_loop_sfx" or (stream != null and stream.get("loop") == true), "son de statut sans boucle : %s" % path)
	_check(count >= 5, "sons du feu declares")
	print("%d cles sonores verifiees" % count)

func _check_sounds() -> void:
	for names in [["braise"], ["huile_enflammee"], ["gel_eternel"], ["bile_de_vitriol"], ["orage_captif"], ["baril_poudre"], ["noyau_gravitationnel"], ["seve_de_vie"], ["bille_rebondissante"]]:
		var bullet: Bullet = (load("res://scenes/projectiles/bullet_mixture.tscn") as PackedScene).instantiate()
		bullet.setup(0.0, 0.0, 5.0)
		bullet.impact_sfx_key = "impact_mixture"
		bullet.set_impact_effect(MixtureToEffect.convertir(_resolve(names)))
		add_child(bullet)
		bullet.launch(Vector2.ZERO, Vector2.RIGHT)
		_check(bullet.impact_sfx_key == MixtureFamilyStyle.of(Ingredient.from_id(names[0]).type_alchimie).impact_sfx, "son d'impact : %s" % names[0])
		bullet.queue_free()
	await get_tree().create_timer(1.0).timeout
	for type in MixtureFamilyStyle.PATHS.size():
		if MixtureFamilyStyle.of(type).status_loop_sfx != "":
			await _check_loop(MixtureSignature.of(type, PackedStringArray()))
	print("boucles de statut verifiees")

func _check_loop(signature: MixtureSignature) -> void:
	var key: String = signature.style.status_loop_sfx
	_check(_loop_count(key) == 0, "aucune boucle au depart : %s" % key)
	for ending in ["fin du statut", "mort", "cible liberee"]:
		var target := Dummy.new()
		add_child(target)
		MixtureStatusVfx.attach(target, signature, 0.3)
		MixtureStatusVfx.attach(target, signature, 0.3)
		await get_tree().create_timer(0.1).timeout
		_check(_loop_count(key) == 1, "une seule boucle pendant le statut (%s, %s)" % [key, ending])
		if ending == "mort":
			target.is_dead = true
		elif ending == "cible liberee":
			target.queue_free()
		await get_tree().create_timer(0.3 if ending == "fin du statut" else 0.1).timeout
		_check(_loop_count(key) == 0, "boucle liberee : %s, %s" % [key, ending])

func _loop_count(key: String) -> int:
	return get_tree().get_node_count_in_group("sfx_loop_" + key)

func _check(is_valid: bool, label: String) -> void:
	if not is_valid:
		_failures += 1
		print("ECHEC : %s" % label)
