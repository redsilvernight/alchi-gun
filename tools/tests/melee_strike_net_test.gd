extends SceneTree

# Usage : bash tools/tests/melee_strike_net_test.sh  (un hote et un client ENet, sans interface)

const BRUTE := "res://scenes/enemies/enemy_melee_brute.tscn"
const PORT := 47811
const TIMEOUT := 20.0
const EXPECTED := 7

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
	spawner.add_spawnable_scene(BRUTE)
	var peer := ENetMultiplayerPeer.new()
	if _is_host:
		peer.create_server(PORT)
	else:
		peer.create_client("127.0.0.1", PORT)
	root.multiplayer.multiplayer_peer = peer
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	_player.name = "1"
	_world.add_child(_player)
	if _is_host:
		await _host(enemies)
	else:
		await _client(enemies)
	quit(0 if _seen.size() >= (0 if _is_host else EXPECTED) else 1)

func _host(enemies: Node2D) -> void:
	await root.multiplayer.peer_connected
	await create_timer(0.5).timeout
	var brute: Node2D = (load(BRUTE) as PackedScene).instantiate()
	brute.position = Vector2(110, 0)
	enemies.add_child(brute, true)
	brute._rpc_reveal.rpc()
	# Le client charge la creature a son apparition : sans ce delai, il manque l'elan et son annulation.
	await create_timer(2.0).timeout
	brute.active = true
	var strike: Node = brute.get_node("MeleeStrike")
	while not strike.is_striking():
		await process_frame
	await create_timer(0.3).timeout
	brute.apply_pull(Vector2(125, 0), 50.0, 0.3)
	await create_timer(3.6).timeout
	brute.take_damage(1.0)
	await create_timer(0.5).timeout
	brute.take_damage(brute.lifepoint)
	await create_timer(1.5).timeout
	print("HOTE vie du joueur %s / %s" % [_player.lifepoint, _player.max_lifepoint])

func _client(enemies: Node2D) -> void:
	var was_winding_up := false
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < TIMEOUT * 1000.0 and not _seen.has("creature liberee"):
		await process_frame
		var brute: Node2D = enemies.get_node_or_null("EnemyMeleeBrute")
		if brute == null:
			if _seen.has("mort"):
				_mark("creature liberee")
			continue
		var strike: Node = brute.get_node("MeleeStrike")
		if was_winding_up and not strike.is_striking() and not is_instance_valid(strike._warning) and not brute.is_dead:
			_mark("frappe annulee par l'attraction")
		if strike.is_striking():
			was_winding_up = strike._time < strike.windup
			_mark("elan annonce" if strike._time < strike.windup else "frappe")
			if is_instance_valid(strike._warning):
				_mark("zone au sol")
		if _player.lifepoint < _player.max_lifepoint:
			_mark("degats repliques")
		if brute.is_dead and not brute.get_node("Sprite2D").visible and enemies.get_children().any(func(node: Node) -> bool: return node is SpriteShatter):
			_mark("mort")
	print("CLIENT %s (%d/%d)" % ["OK" if _seen.size() == EXPECTED else "ECHEC", _seen.size(), EXPECTED])

func _mark(event: String) -> void:
	if not _seen.has(event):
		_seen[event] = true
		print("CLIENT voit : %s" % event)
