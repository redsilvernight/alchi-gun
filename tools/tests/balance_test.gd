extends Node

# Simulation d'equilibrage (R.4) : tirs de mixture pour tuer aux etages 1/5/10, a partir des vraies ressources.
# Usage : bash tools/tests/balance_test.sh
# Hypotheses : 3 ingredients charges par etage (un craft par etage), cible neutre, tous les degats d'un tir
# (balle + effet complet, duree comprise) portent sur la cible. « avant » = formule et PV d'avant la passe.

const INGREDIENTS := "res://resources/Ingredients/"
const PARTS := "res://resources/GunParts/"
const ENEMY_TABLE := "res://resources/spawn_tables/enemies_normal.tres"
const FLOORS: Array[int] = [1, 5, 10]
# canon a mixture, noyau, ingredients par etage
const BUILDS: Dictionary = {
	"faible": ["mixture_barrel_basic", "core_basic", 2],
	"median": ["mixture_barrel_precision", "core_apollo", 3],
	"tri": ["mixture_barrel_precision", "core_apollo", 3],
	"quatre": ["mixture_barrel_precision", "core_apollo", 3],
	"fort": ["mixture_barrel_heavy", "core_vanguard", 3],
	"extreme": ["mixture_barrel_overload", "core_glass_cannon", 3],
}
const PORT := 47826
const SCALED_ENEMY := "res://scenes/enemies/enemy_melee_brute.tscn"
const BOSS := "res://scenes/enemies/boss_01.tscn"

var _failures: int = 0

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_run()
	else:
		_run_network(args[0] == "host")

func _check(condition: bool, label: String) -> void:
	print("%s %s" % ["OK   " if condition else "ECHEC", label])
	if not condition:
		_failures += 1

func _ingredient(name: String) -> Ingredient:
	return load(INGREDIENTS + name + ".tres")

# Ingredients d'un type, du plus fort au plus faible en degats.
func _of_type(type: int) -> Array[Ingredient]:
	var found: Array[Ingredient] = []
	for file in DirAccess.get_files_at(INGREDIENTS):
		if file.ends_with(".tres") and _ingredient(file.get_basename()).type_alchimie == type:
			found.append(_ingredient(file.get_basename()))
	found.sort_custom(func(a: Ingredient, b: Ingredient) -> bool: return a.degats_base > b.degats_base)
	return found

# tri / quatre : 3 ou 4 elements a parts egales, tous leurs ingredients a tour de role. faible : trois elements melanges, les moins forts ; median : deux elements (2/3 - 1/3), tous les
# ingredients de chaque element a tour de role ; fort/extreme : les trois meilleurs explosifs.
func _recipe(build: String, count: int) -> Array[Ingredient]:
	var recipe: Array[Ingredient] = []
	var fire := _of_type(Ingredient.TypeAlchimie.FEU)
	var ice := _of_type(Ingredient.TypeAlchimie.GLACE)
	var shock := _of_type(Ingredient.TypeAlchimie.ELECTRIQUE)
	var blast := _of_type(Ingredient.TypeAlchimie.EXPLOSIF)
	for i in count:
		match build:
			"faible":
				var pool: Array[Ingredient] = [fire, ice, shock][i % 3]
				recipe.append(pool[pool.size() - 1 - (i / 3) % pool.size()])
			"tri", "quatre":
				var pools: Array = [fire, ice, shock, _of_type(Ingredient.TypeAlchimie.POISON)]
				var types: int = 3 if build == "tri" else 4
				var chosen: Array[Ingredient] = pools[i % types]
				recipe.append(chosen[(i / types) % chosen.size()])
			"median":
				var pool: Array[Ingredient] = shock if i % 3 == 2 else fire
				recipe.append(pool[(i - i / 3) % pool.size()] if i % 3 != 2 else pool[(i / 3) % pool.size()])
			_:
				recipe.append(blast[i % 3])
	return recipe

# Ancienne formule (avant la passe) : moyenne ponderee sans rendement decroissant ni plafond.
func _old_effect_damage(recipe: Array[Ingredient]) -> float:
	var sums: Dictionary = {}
	var counts: Dictionary = {}
	for ingredient in recipe:
		sums[ingredient.type_alchimie] = sums.get(ingredient.type_alchimie, 0.0) + ingredient.degats_base
		counts[ingredient.type_alchimie] = counts.get(ingredient.type_alchimie, 0) + 1
	var total: float = 0.0
	for type: int in sums:
		total += sums[type] * counts[type] / recipe.size()
	return total

func _new_effect_damage(recipe: Array[Ingredient]) -> float:
	var mixture: Mixture = AlchemyResolver.resoudre(recipe)
	var total: float = 0.0
	for effet: Dictionary in MixtureToEffect.convertir(mixture).to_dict()["effects"]:
		total += effet.get("damage", 0.0)
	return total

# PV de base des ennemis presents a l'etage (un exemplaire par scene de la table).
func _lifepoints(floor_level: int) -> Array[float]:
	var values: Array[float] = []
	for entry: SpawnTableEntry in (load(ENEMY_TABLE) as SpawnTable).available_entries(floor_level):
		var enemy: Node = (load(entry.item_path) as PackedScene).instantiate()
		if "max_lifepoint" in enemy:
			values.append(enemy.max_lifepoint)
		enemy.free()
	values.sort()
	return values

# [tirs pour tuer l'ennemi median, part tuee en 1 tir, part tuee en 2 tirs au plus]
func _shots(lifepoints: Array[float], multiplier: float, per_shot: float) -> Array:
	var shots: Array = lifepoints.map(func(hp: float) -> int: return ceili(hp * multiplier / per_shot - 0.001))
	var size: float = shots.size()
	return [shots[shots.size() / 2], shots.count(1) / size, shots.filter(func(s: int) -> bool: return s <= 2).size() / size]

func _run() -> void:
	var results: Dictionary = {}
	print("etage build   ingr. degats/tir avant>apres | tirs (median) | 1 tir | <=2 tirs | PV x")
	for floor_level in FLOORS:
		var lifepoints := _lifepoints(floor_level)
		var multiplier: float = EnemyBase.lifepoint_multiplier_for_floor(floor_level)
		for build: String in BUILDS:
			var spec: Array = BUILDS[build]
			var direct: float = load(PARTS + spec[0] + ".tres").damage_multiplier + load(PARTS + spec[1] + ".tres").base_damage
			var recipe := _recipe(build, spec[2] * floor_level)
			var before: float = direct + _old_effect_damage(recipe)
			var after: float = direct + _new_effect_damage(recipe)
			var old := _shots(lifepoints, 1.0, before)
			var new := _shots(lifepoints, multiplier, after)
			results["%s%d" % [build, floor_level]] = {"before": before, "after": after, "old": old, "new": new}
			print("%5d %-7s %5d   %5.1f > %5.1f        | %d > %d         | %3.0f%% > %3.0f%% | %3.0f%% > %3.0f%% | %.2f" % [
				floor_level, build, recipe.size(), before, after, old[0], new[0], old[1] * 100.0, new[1] * 100.0, old[2] * 100.0, new[2] * 100.0, multiplier])

	for build: String in BUILDS:
		var first: Dictionary = results[build + "1"]
		_check(first["new"][0] <= first["old"][0], "%s : etage 1, pas plus de tirs qu'avant (%d > %d)" % [build, first["old"][0], first["new"][0]])
	_check(EnemyBase.lifepoint_multiplier_for_floor(2) == 1.0, "etage 2 : PV inchanges")
	for floor_level: int in [5, 10]:
		var weak: Array = results["faible%d" % floor_level]["new"]
		var mid: Array = results["median%d" % floor_level]["new"]
		var strong: Array = results["fort%d" % floor_level]["new"]
		var extreme: Array = results["extreme%d" % floor_level]["new"]
		_check(mid[0] >= 3 and mid[0] <= 4, "etage %d median : %d tirs sur l'ennemi median (3 a 4)" % [floor_level, mid[0]])
		_check(mid[1] <= 0.15 and mid[2] <= 0.5, "etage %d median : ni one-shot ni two-shot systematique" % floor_level)
		_check(strong[0] >= 2 and strong[0] <= 3 and strong[1] < 0.5, "etage %d fort : %d tirs, one-shot minoritaire" % [floor_level, strong[0]])
		_check(extreme[1] <= 0.6, "etage %d extreme (reglages maximaux) : one-shot sur %.0f%% des ennemis, au plus 60%%" % [floor_level, extreme[1] * 100.0])
		for build: String in ["tri", "quatre"]:
			var spread: Array = results["%s%d" % [build, floor_level]]["new"]
			_check(spread[0] >= 3 and spread[0] <= 5 and spread[1] <= 0.15, "etage %d %s elements : %d tirs (3 a 5), one-shot rare" % [floor_level, build, spread[0]])
		_check(weak[0] <= 6, "etage %d faible : %d tirs, au plus 6" % [floor_level, weak[0]])

	_check_never_weaker()
	_check_caps()
	await _check_spawned_lifepoints()

	print("RESULTAT : %s" % ("OK" if _failures == 0 else "%d echec(s)" % _failures))
	get_tree().quit(_failures)

func _total_damage(recipe: Array[Ingredient]) -> float:
	return _new_effect_damage(recipe)

# Ajouter n'importe quel ingredient a une recette de 1 a 4 elements ne baisse pas les degats d'un tir.
func _check_never_weaker() -> void:
	var all: Array[Ingredient] = []
	for file in DirAccess.get_files_at(INGREDIENTS):
		if file.ends_with(".tres"):
			all.append(_ingredient(file.get_basename()))
	var random := RandomNumberGenerator.new()
	random.seed = 4
	var damaging: Array[int] = [Ingredient.TypeAlchimie.FEU, Ingredient.TypeAlchimie.GLACE, Ingredient.TypeAlchimie.POISON, Ingredient.TypeAlchimie.ELECTRIQUE, Ingredient.TypeAlchimie.EXPLOSIF]
	var cases: int = 0
	var broken: Array[String] = []
	for round_index in 200:
		var types: Array[int] = []
		while types.size() < 1 + round_index % 4:
			var type: int = damaging[random.randi() % damaging.size()]
			if type not in types:
				types.append(type)
		var recipe: Array[Ingredient] = []
		for i in 1 + random.randi() % 20:
			var pool := _of_type(types[i % types.size()])
			recipe.append(pool[random.randi() % pool.size()])
		var before: Mixture = AlchemyResolver.resoudre(recipe)
		var damage: float = _total_damage(recipe)
		for added in all:
			var longer: Array[Ingredient] = recipe.duplicate()
			longer.append(added)
			cases += 1
			if _total_damage(longer) < damage - 0.0001:
				broken.append("degats +%s" % added.get_id())
			var after: Mixture = AlchemyResolver.resoudre(longer)
			for type: int in types:
				var old_effect: Mixture.EffetParType = before.get_effet(type)
				if old_effect != null and (after.get_effet(type).duree < old_effect.duree - 0.0001 or after.get_effet(type).zone < old_effect.zone - 0.0001):
					broken.append("duree/zone +%s" % added.get_id())
	_check(broken.is_empty(), "ajouter un ingredient n'affaiblit jamais (%d ajouts) %s" % [cases, broken.slice(0, 5)])

func _check_caps() -> void:
	var seismic: Array[Ingredient] = []
	for i in 30:
		seismic.append(_ingredient("charge_sismique"))
	for count: int in [3, 30]:
		_check(AlchemyResolver.resoudre(seismic.slice(0, count)).get_effet(Ingredient.TypeAlchimie.EXPLOSIF).zone <= AlchemyResolver.MAX_ZONE, "zone plafonnee a %d ingredients" % count)
	for name: String in ["seve_de_vie", "bille_rebondissante", "noyau_gravitationnel"]:
		var stack: Array[Ingredient] = []
		for i in 15:
			stack.append(_ingredient(name))
		var effet: Mixture.EffetParType = AlchemyResolver.resoudre(stack).get_effet(stack[0].type_alchimie)
		_check(is_equal_approx(effet.degats, 15.0 * stack[0].degats_base), "%s : non attenue" % name)

# Les vraies instances a l'etage 5 : ennemi mis a l'echelle, boss sur sa seule progression.
func _check_spawned_lifepoints() -> void:
	RunManager.current_floor = 5
	for path: String in [SCALED_ENEMY, BOSS]:
		var enemy: EnemyBase = (load(path) as PackedScene).instantiate()
		var expected: float = enemy.boss_max_lifepoint * (1.0 + BossBase.LIFEPOINT_GROWTH_PER_FLOOR * 4) if path == BOSS else enemy.max_lifepoint * EnemyBase.lifepoint_multiplier_for_floor(5)
		add_child(enemy)
		await get_tree().process_frame
		_check(is_equal_approx(enemy.max_lifepoint, expected) and is_equal_approx(enemy.lifepoint, expected), "%s etage 5 : %.1f PV (attendu %.1f)" % [path.get_file(), enemy.max_lifepoint, expected])
		enemy.free()
	RunManager.current_floor = 1

# Arrivee en cours de partie : l'ennemi existe deja chez l'hote quand le client se connecte.
func _run_network(is_host: bool) -> void:
	var spawner := MultiplayerSpawner.new()
	spawner.name = "Spawner"
	add_child(spawner)
	var enemies := Node2D.new()
	enemies.name = "Enemies"
	add_child(enemies)
	spawner.spawn_path = spawner.get_path_to(enemies)
	spawner.spawn_function = func(path: String) -> Node:
		var node: Node = (load(path) as PackedScene).instantiate()
		node.name = "Target"
		node.set_physics_process(false)
		return node
	var peer := ENetMultiplayerPeer.new()
	var base: float = (load(SCALED_ENEMY) as PackedScene).instantiate().max_lifepoint
	if is_host:
		peer.create_server(PORT)
		multiplayer.multiplayer_peer = peer
		RunManager.current_floor = 5
		spawner.spawn(SCALED_ENEMY)
		multiplayer.peer_connected.connect(RunManager.send_floor_to)
		await multiplayer.peer_connected
		await get_tree().create_timer(3.0).timeout
	else:
		peer.create_client("127.0.0.1", PORT)
		multiplayer.multiplayer_peer = peer
		await get_tree().create_timer(2.0).timeout
		_check(RunManager.current_floor == 5, "arrivee en cours de partie : etage %d recu" % RunManager.current_floor)
		var target: Node = enemies.get_node_or_null("Target")
		var expected: float = base * EnemyBase.lifepoint_multiplier_for_floor(5)
		_check(target != null and is_equal_approx(target.max_lifepoint, expected), "arrivee en cours de partie : maximum de l'ennemi deja present %s (attendu %.1f)" % [target.max_lifepoint if target else -1.0, expected])
	print("%s RESULTAT : %s" % ["HOST" if is_host else "CLIENT", "OK" if _failures == 0 else "%d echec(s)" % _failures])
	get_tree().quit(_failures)
