extends SceneTree

# Usage : godot --headless --path . --script res://tools/tests/hazard_test.gd  (solo)
# Reseau : bash tools/tests/hazard_test.sh  (un hote et un client ENet, sans interface)

const BULLET := "res://scenes/projectiles/bullet_water.tscn"
const ENEMY := "res://scenes/enemies/enemy_melee_brute.tscn"
const HAZARDS: Dictionary[String, int] = {
	"res://scenes/props/hazard_puddle.tscn": Ingredient.TypeAlchimie.FEU,
	"res://scenes/props/hazard_crystal.tscn": Ingredient.TypeAlchimie.ELECTRIQUE,
	"res://scenes/props/hazard_barrel.tscn": Ingredient.TypeAlchimie.POISON,
}
const PORT := 47823
# Charges a l'execution : les nommer ferait compiler ces scripts avant l'enregistrement des autoloads.
const DAMAGE_EFFECT := "res://scripts/effects/impact_damage.gd"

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
		_test_pools()
		for path: String in HAZARDS:
			await _test_reaction(path)
			await _test_bullet(path)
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

func _impact(type: int) -> Resource:
	var effect: Resource = load(DAMAGE_EFFECT).new()
	effect.damage = 1.0
	effect.type_alchimie = type
	return effect

func _test_pools() -> void:
	var pools: Dictionary = {}
	for letter in ["a", "b", "c"]:
		var table: Resource = load("res://resources/spawn_tables/props_pool_%s.tres" % letter)
		for entry in table.entries:
			if HAZARDS.has(entry.item_path):
				pools[entry.item_path] = pools.get(entry.item_path, 0) + 1
	for path: String in HAZARDS:
		_check(pools.get(path, 0) >= 2, "%s present dans %d pools" % [path.get_file(), pools.get(path, 0)])

func _spawn_enemy(at: Vector2) -> Node2D:
	var enemy: Node2D = (load(ENEMY) as PackedScene).instantiate()
	enemy.position = at
	_world.add_child(enemy)
	enemy._rpc_reveal()
	enemy.active = false
	enemy.lifepoint = 1000.0
	return enemy

func _test_reaction(path: String) -> void:
	var label := path.get_file()
	var hazard: Node2D = (load(path) as PackedScene).instantiate()
	_world.add_child(hazard)
	var enemy := _spawn_enemy(Vector2(60, 0))
	await physics_frame
	for type in Ingredient.TypeAlchimie.values():
		if type != HAZARDS[path]:
			_impact(type).apply(hazard, Vector2.ZERO)
	_check(hazard.get_node("WholeSprite").visible and enemy.lifepoint == 1000.0, "%s ignore les autres elements" % label)
	_impact(HAZARDS[path]).apply(hazard, Vector2.ZERO)
	_check(hazard.get_node("TriggeredSprite").visible, "%s declenche par son element" % label)
	await _wait(hazard.blast_duration + 0.7)
	var lost: float = 1000.0 - enemy.lifepoint
	_check(is_equal_approx(lost, hazard.explosion_damage), "%s inflige %.1f (attendu %.1f)" % [label, lost, hazard.explosion_damage])
	_impact(HAZARDS[path]).apply(hazard, Vector2.ZERO)
	await _wait(0.6)
	_check(is_equal_approx(1000.0 - enemy.lifepoint, lost), "%s ne se declenche qu'une fois" % label)
	hazard.queue_free()
	enemy.queue_free()
	await process_frame

# Vraie balle : couvre le signal de collision et la desactivation differee de la Hurtbox.
func _test_bullet(path: String) -> void:
	var hazard: Node2D = (load(path) as PackedScene).instantiate()
	hazard.position = Vector2(200, 0)
	_world.add_child(hazard)
	var bullet: Node2D = (load(BULLET) as PackedScene).instantiate()
	bullet.setup(1.0, 600.0)
	bullet.set_impact_effect(_impact(HAZARDS[path]))
	_world.add_child(bullet)
	bullet.launch(Vector2.ZERO, Vector2.RIGHT)
	await _wait(0.6)
	_check(hazard.get_node("TriggeredSprite").visible and not hazard.get_node("Hurtbox").monitorable, "%s declenche par une balle" % path.get_file())
	hazard.queue_free()
	await process_frame

func _test_network(is_host: bool) -> void:
	var props := Node2D.new()
	props.name = "Props"
	_world.add_child(props)
	var spawner := MultiplayerSpawner.new()
	spawner.name = "Spawner"
	_world.add_child(spawner)
	spawner.spawn_path = spawner.get_path_to(props)
	spawner.spawn_function = func(path: String) -> Node:
		var node: Node = (load(path) as PackedScene).instantiate()
		node.name = path.get_file().get_basename()
		return node
	var peer := ENetMultiplayerPeer.new()
	if is_host:
		peer.create_server(PORT)
	else:
		peer.create_client("127.0.0.1", PORT)
	root.multiplayer.multiplayer_peer = peer
	if is_host:
		await root.multiplayer.peer_connected
		await _wait(0.5)
		for path: String in HAZARDS:
			spawner.spawn(path)
		await _wait(2.0)
		for path: String in HAZARDS:
			var hazard: Node = props.get_node(path.get_file().get_basename())
			_impact(HAZARDS[path]).apply(hazard, Vector2.ZERO)
			_check(hazard.get_node("TriggeredSprite").visible, "%s declenche" % hazard.name)
		await _wait(2.0)
		return
	await _wait(1.5)
	_check(props.get_child_count() == HAZARDS.size(), "hazards repliques (%d)" % props.get_child_count())
	for path: String in HAZARDS:
		var hazard: Node = props.get_node_or_null(path.get_file().get_basename())
		if hazard != null:
			hazard.react_to_alchimie(HAZARDS[path])
			_check(not hazard.get_node("TriggeredSprite").visible, "%s : un client ne declenche pas seul" % hazard.name)
	await _wait(2.0)
	for hazard in props.get_children():
		_check(hazard.get_node("TriggeredSprite").visible, "%s declenchement recu" % hazard.name)
