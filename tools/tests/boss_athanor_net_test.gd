extends SceneTree

# Usage : bash tools/tests/boss_athanor_net_test.sh  (un hote et un client ENet, sans interface)

const BOSS := "res://scenes/enemies/boss_01.tscn"
const PORT := 47813
const TIMEOUT := 35.0
const EXPECTED: Array[String] = [
	"entree", "elan de charge", "couloir annonce", "charge", "deplacement en charge", "elan de crachat", "braises annoncees",
	"degats repliques", "phase 2", "metal en fusion", "phase 3", "mort animee", "corps brise", "boss libere",
]

var _world: Node2D
var _player: Node2D
var _seen: Dictionary[String, bool] = {}
var _is_host := false

func _initialize() -> void:
	_is_host = OS.get_cmdline_user_args().has("host")
	_run.call_deferred()

func _run() -> void:
	_world = Node2D.new()
	_world.name = "World"
	root.add_child(_world)
	current_scene = _world
	var enemies := Node2D.new()
	enemies.name = "Enemies"
	_world.add_child(enemies)
	var spawner := MultiplayerSpawner.new()
	spawner.name = "Spawner"
	_world.add_child(spawner)
	spawner.spawn_path = spawner.get_path_to(enemies)
	spawner.add_spawnable_scene(BOSS)
	var peer := ENetMultiplayerPeer.new()
	if _is_host:
		peer.create_server(PORT)
	else:
		peer.create_client("127.0.0.1", PORT)
	root.multiplayer.multiplayer_peer = peer
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	_player.name = "1"
	_player.position = Vector2(700, 480)
	_world.add_child(_player)
	if _is_host:
		await _host(enemies)
		quit(0)
	else:
		await _client(enemies)
		quit(0 if _seen.size() == EXPECTED.size() else 1)

func _host(enemies: Node2D) -> void:
	await root.multiplayer.peer_connected
	await create_timer(0.5).timeout
	var boss: Node2D = (load(BOSS) as PackedScene).instantiate()
	boss.position = Vector2(300, 480)
	enemies.add_child(boss, true)
	boss._rpc_reveal.rpc()
	await create_timer(1.0).timeout
	boss.active = true
	await _until_action(boss, &"spit")
	await create_timer(1.0).timeout
	boss.take_damage(boss.max_lifepoint * 0.5)
	await _until_action(boss, &"charge")
	await create_timer(1.0).timeout
	_player.lifepoint = _player.max_lifepoint
	boss.take_damage(boss.max_lifepoint * 0.3)
	await _until_action(boss, &"walk")
	await create_timer(0.5).timeout
	boss.take_damage(boss.lifepoint)
	await create_timer(3.0).timeout
	print("HOTE fini")

func _until_action(boss: Node2D, action: StringName) -> void:
	while boss.action != action:
		await physics_frame

func _client(enemies: Node2D) -> void:
	var start := Time.get_ticks_msec()
	var charge_from := Vector2.INF
	while Time.get_ticks_msec() - start < TIMEOUT * 1000.0 and not _seen.has("boss libere"):
		await process_frame
		var boss: Node2D = enemies.get_node_or_null("Boss01")
		if boss == null:
			if _seen.has("mort animee"):
				_mark("boss libere")
			continue
		var animation := String(boss.get_node("Sprite2D").animation)
		var zones := enemies.get_children().filter(func(node: Node) -> bool: return node.has_method("is_burning") and not node.is_queued_for_deletion())
		if animation.begins_with("intro") and boss.visible:
			_mark("entree")
		if animation.begins_with("charge_windup"):
			_mark("elan de charge")
			charge_from = boss.position
			if zones.any(func(zone: Node2D) -> bool: return zone._reach.length() > 100.0 and not zone.is_burning()):
				_mark("couloir annonce")
		if boss.action == &"charge" and animation.begins_with("charge"):
			_mark("charge")
			if boss.position.distance_to(charge_from) > 200.0:
				_mark("deplacement en charge")
		if animation.begins_with("spit_windup"):
			_mark("elan de crachat")
		if boss.action == &"spit" and zones.size() >= 3:
			_mark("braises annoncees")
		if zones.any(func(zone: Node2D) -> bool: return zone.is_burning()):
			_mark("metal en fusion")
		if _player.lifepoint < _player.max_lifepoint:
			_mark("degats repliques")
		if boss.phase == 2 and animation.contains("_p2"):
			_mark("phase 2")
		if boss.phase == 3 and animation.contains("_p3"):
			_mark("phase 3")
		if boss.is_dead and animation.begins_with("death") and boss.get_node("Sprite2D").visible and zones.is_empty():
			_mark("mort animee")
		if enemies.get_children().any(func(node: Node) -> bool: return node is SpriteShatter):
			_mark("corps brise")
	for event in EXPECTED:
		if not _seen.has(event):
			print("CLIENT manque : %s" % event)
	print("CLIENT %s (%d/%d)" % ["OK" if _seen.size() == EXPECTED.size() else "ECHEC", _seen.size(), EXPECTED.size()])

func _mark(event: String) -> void:
	if not _seen.has(event):
		_seen[event] = true
		print("CLIENT voit : %s" % event)
