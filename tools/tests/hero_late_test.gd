extends SceneTree

# Usage : lance par tools/tests/hero_test.sh. Vraie game.tscn : un client meurt, le groupe change de salle, un pair arrive.

const PORT := 47833

var _failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _expect(is_ok: bool, message: String) -> void:
	if not is_ok:
		_failures.append(message)

func _heroes() -> Array[Node]:
	return get_nodes_in_group("Players")

func _dead() -> Node2D:
	for hero: Node2D in _heroes():
		if hero.is_dead:
			return hero
	return null

func _run() -> void:
	await process_frame
	var role: String = OS.get_cmdline_user_args()[0]
	var peer := ENetMultiplayerPeer.new()
	if role == "host":
		peer.create_server(PORT)
		root.multiplayer.multiplayer_peer = peer
		await _host()
	else:
		if role == "late":
			await _wait(float(OS.get_cmdline_user_args()[1]))
		peer.create_client("127.0.0.1", PORT)
		root.multiplayer.multiplayer_peer = peer
		await root.multiplayer.connected_to_server
		if role == "late":
			change_scene_to_file("res://scenes/game.tscn")
			await _late()
		else:
			await _wait(38.0)
	print("%s %s %s" % [role.to_upper(), "OK" if _failures.is_empty() else "ECHEC", ", ".join(_failures)])
	quit(0 if _failures.is_empty() else 1)

func _host() -> void:
	await root.multiplayer.peer_connected
	var run_manager := root.get_node("RunManager")
	run_manager.reset_floor()
	run_manager.request_start_run.rpc_id(1)
	while _heroes().size() < 2:
		await process_frame
	await _wait(3.0)
	var hero: Node2D = current_scene.players.get_node("1")
	for other: Node2D in _heroes():
		if other != hero:
			other.can_take_damage = true
			other.take_damage(1000.0)
	await _wait(1.5)
	print("CORPS %s" % _dead().sprite.global_position.round())
	_change_room(hero)
	await _wait(1.0)
	hero.can_take_damage = false
	hero.lifepoint = 9999.0
	await root.multiplayer.peer_connected
	await _wait(16.0)

func _change_room(hero: Node2D) -> void:
	var cell: Vector2 = current_scene.ROOM_CELL_SIZE
	var start := Vector2i((hero.position / cell).floor())
	for room: Vector2i in current_scene.dungeon_map:
		if room != start and (room - start).length() == 1.0:
			hero.position = (Vector2(room) + Vector2(0.5, 0.5)) * cell
			return

func _late() -> void:
	var give_up := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < give_up and _dead() == null:
		await process_frame
	await _wait(1.0)
	_expect(_heroes().size() == 3, "%d heros au lieu de 3" % _heroes().size())
	var dead := _dead()
	if dead == null:
		_failures.append("aucun heros mort")
		return
	_expect(dead.sprite.animation.begins_with("death") and not dead.sprite.is_playing(), "le mort n'est pas couche (%s)" % dead.sprite.animation)
	_expect(dead.collision_shape.disabled, "collision du mort active")
	print("CORPS %s" % dead.sprite.global_position.round())
