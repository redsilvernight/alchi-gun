extends SceneTree

# Usage : godot --headless --path . --script res://tools/tests/affinity_test.gd  (solo)
# Reseau : bash tools/tests/affinity_test.sh  (un hote et un client ENet, sans interface)

const ENEMIES: Dictionary[String, Array] = {
	"enemy_melee_swarm": [Ingredient.TypeAlchimie.FEU, -1],
	"enemy_ranged_turret": [Ingredient.TypeAlchimie.ELECTRIQUE, Ingredient.TypeAlchimie.POISON],
	"enemy_melee_juggernaut": [Ingredient.TypeAlchimie.POISON, Ingredient.TypeAlchimie.FEU],
}
const NEUTRAL := "enemy_melee_brute"
const PORT := 47824
# Charges a l'execution : les nommer ferait compiler ces scripts avant l'enregistrement des autoloads.
const DAMAGE_EFFECT := "res://scripts/effects/impact_damage.gd"
const AREA_EFFECT := "res://scripts/effects/impact_area.gd"

var _failures := 0
var _world: Node2D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_world = Node2D.new()
	_world.name = "World"
	root.add_child(_world)
	current_scene = _world
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		await _test_solo()
	else:
		await _test_network(args[0] == "host")
	print("%sRESULTAT : %s" % [(args[0].to_upper() + " ") if args else "", "OK" if _failures == 0 else "%d echec(s)" % _failures])
	quit(_failures)

func _check(condition: bool, label: String) -> void:
	var side := OS.get_cmdline_user_args()
	print("%s%s %s" % [(side[0].to_upper() + " ") if side else "", "OK   " if condition else "ECHEC", label])
	if not condition:
		_failures += 1

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _effect(script: String, type: int, duration: float) -> Resource:
	var effect: Resource = load(script).new()
	effect.damage = 2.0
	effect.duration = duration
	effect.type_alchimie = type
	return effect

func _spawn_enemy(scene: String) -> Node2D:
	var enemy: Node2D = (load("res://scenes/enemies/%s.tscn" % scene) as PackedScene).instantiate()
	_world.add_child(enemy)
	enemy._rpc_reveal()
	enemy.active = false
	enemy.set_physics_process(false)
	enemy.lifepoint = 1000.0
	return enemy

# Degats perdus pour 2.0 de mixture, par chacun des quatre chemins.
func _losses(enemy: Node2D, type: int) -> Array[float]:
	var losses: Array[float] = []
	for path: Array in [[DAMAGE_EFFECT, 0.0], [DAMAGE_EFFECT, 1.0], [AREA_EFFECT, 0.0], [AREA_EFFECT, 1.0]]:
		var before: float = enemy.lifepoint
		_effect(path[0], type, path[1]).apply(enemy, enemy.global_position)
		await _wait(path[1] + 0.3)
		losses.append(before - enemy.lifepoint)
	return losses

func _popups() -> Array:
	return _world.get_children().filter(func(node: Node) -> bool: return node is Label).map(func(label: Label) -> String: return label.text)

func _all_equal(values: Array[float], expected: float) -> bool:
	return values.all(func(value: float) -> bool: return absf(value - expected) < 0.01)

func _test_solo() -> void:
	for scene: String in ENEMIES.keys() + [NEUTRAL]:
		var weak: int = ENEMIES.get(scene, [-1, -1])[0]
		var resist: int = ENEMIES.get(scene, [-1, -1])[1]
		var enemy := _spawn_enemy(scene)
		await physics_frame
		var has_badge: bool = enemy.get_children().any(func(node: Node) -> bool: return node is ElementBadge)
		_check(has_badge == (scene != NEUTRAL), "%s : pastille %s" % [scene, "presente" if has_badge else "absente"])
		for type: int in [Ingredient.TypeAlchimie.FEU, Ingredient.TypeAlchimie.GLACE, Ingredient.TypeAlchimie.POISON, Ingredient.TypeAlchimie.ELECTRIQUE]:
			await _wait(0.9)
			var expected: float = 3.0 if type == weak else (1.2 if type == resist else 2.0)
			var before: float = enemy.lifepoint
			_effect(DAMAGE_EFFECT, type, 0.0).apply(enemy, enemy.global_position)
			var word: Array = ["FAIBLE !"] if type == weak else (["Résiste"] if type == resist else [])
			_check(_popups() == word and absf(before - enemy.lifepoint - expected) < 0.01, "%s type %d : %.1f, retour %s" % [scene, type, before - enemy.lifepoint, word])
			var losses := await _losses(enemy, type)
			_check(_all_equal(losses, expected), "%s type %d direct/duree/zone/zone durable : %s" % [scene, type, losses])
		var before_bullet: float = enemy.lifepoint
		enemy.take_damage(2.0)
		_check(absf(before_bullet - enemy.lifepoint - 2.0) < 0.01, "%s : degats non elementaires inchanges" % scene)
		enemy.free()
		await _wait(0.9)
	await _test_popup_throttle()
	var boss := _spawn_enemy("boss_01")
	_check(boss.vulnerable_to == -1 and boss.resistant_to == -1, "boss sans contre-pick")
	boss.free()

func _hit(enemy: Node2D, type: int) -> void:
	_effect(DAMAGE_EFFECT, type, 0.0).apply(enemy, enemy.global_position)

func _test_popup_throttle() -> void:
	var enemy := _spawn_enemy("enemy_ranged_turret")
	await physics_frame
	_hit(enemy, Ingredient.TypeAlchimie.POISON)
	_hit(enemy, Ingredient.TypeAlchimie.ELECTRIQUE)
	_check(_popups() == ["Résiste", "FAIBLE !"], "deux elements dans la meme frame : %s" % [_popups()])
	var labels: Array = _world.get_children().filter(func(node: Node) -> bool: return node is Label)
	_check(labels.size() == 2 and labels[0].position.y - labels[1].position.y >= 30.0, "mots decales verticalement")
	await _wait(0.9)
	_hit(enemy, Ingredient.TypeAlchimie.ELECTRIQUE)
	_check(_popups().is_empty(), "meme element avant 1 s : pas de nouveau mot")
	await _wait(0.3)
	_hit(enemy, Ingredient.TypeAlchimie.ELECTRIQUE)
	_check(_popups() == ["FAIBLE !"], "meme element apres 1 s : nouveau mot")
	await _wait(1.1)
	enemy.visible = false
	var before: float = enemy.lifepoint
	_hit(enemy, Ingredient.TypeAlchimie.ELECTRIQUE)
	_check(_popups().is_empty() and enemy.lifepoint < before, "ennemi non revele : degats sans mot")
	enemy.free()

func _test_network(is_host: bool) -> void:
	var enemies := Node2D.new()
	enemies.name = "Enemies"
	_world.add_child(enemies)
	var spawner := MultiplayerSpawner.new()
	spawner.name = "Spawner"
	_world.add_child(spawner)
	spawner.spawn_path = spawner.get_path_to(enemies)
	spawner.spawn_function = func(scene: String) -> Node:
		var node: Node = (load("res://scenes/enemies/%s.tscn" % scene) as PackedScene).instantiate()
		node.name = scene
		node.set_physics_process(false)
		return node
	var peer := ENetMultiplayerPeer.new()
	if is_host:
		peer.create_server(PORT)
	else:
		peer.create_client("127.0.0.1", PORT)
	root.multiplayer.multiplayer_peer = peer
	const TARGET := "enemy_ranged_turret"
	if is_host:
		await root.multiplayer.peer_connected
		await _wait(0.5)
		var enemy: Node = spawner.spawn(TARGET)
		enemy.rpc("_rpc_reveal")
		await _wait(1.0)
		# Le RPC du mot est « unreliable » : trois essais, au-dela de l'intervalle de 1 s.
		for attempt in 3:
			_effect(DAMAGE_EFFECT, Ingredient.TypeAlchimie.ELECTRIQUE, 0.0).apply(enemy, Vector2.ZERO)
			await _wait(0.6)
			_effect(DAMAGE_EFFECT, Ingredient.TypeAlchimie.POISON, 0.0).apply(enemy, Vector2.ZERO)
			await _wait(0.6)
		await _wait(2.0)
		return
	var seen: Dictionary = {}
	var badge := false
	for i in 55: # finit avant la deconnexion de l'hote, qui ferait changer de scene
		if badge and seen.has("FAIBLE !") and seen.has("Résiste"):
			break
		await _wait(0.1)
		for node in enemies.get_children():
			if node is Label:
				seen[node.text] = true
			elif node.name == TARGET:
				badge = badge or node.get_children().any(func(child: Node) -> bool: return child is ElementBadge)
	_check(badge, "pastille presente chez le client")
	_check(seen.has("FAIBLE !") and seen.has("Résiste"), "retours d'impact recus : %s" % [seen.keys()])
