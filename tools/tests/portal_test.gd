extends SceneTree

# Usage : bash tools/tests/portal_test.sh  (solo, puis un hote et un client ENet, sans interface)

const GAME := "res://scenes/game.tscn"
const HUB := "res://scenes/world/hub.tscn"
const PORT := 47831
const TIMEOUT := 25.0

var _failures := 0
var _side := ""
var _run_manager: Node

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_side = args[0] if args else ""
	_run_manager = root.get_node("RunManager")
	# Le test ne doit pas ecrire dans la sauvegarde du joueur.
	var meta: Node = root.get_node("MetaProgression")
	for connection in meta.currency_changed.get_connections() + meta.unlocks_changed.get_connections():
		connection["signal"].disconnect(connection["callable"])
	if _side == "":
		await _solo()
	elif _side == "host":
		await _host()
	else:
		await _client()
	print("%s RESULTAT : %s" % [_side.to_upper(), "OK" if _failures == 0 else "%d echec(s)" % _failures])
	quit(_failures)

func _check(condition: bool, label: String) -> void:
	print("%s %s %s" % [_side.to_upper(), "OK   " if condition else "ECHEC", label])
	if not condition:
		_failures += 1

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _until(condition: Callable, label: String) -> void:
	var start := Time.get_ticks_msec()
	while not condition.call():
		if Time.get_ticks_msec() - start > TIMEOUT * 1000.0:
			_check(false, "delai depasse : " + label)
			quit(_failures)
			await _wait(100.0)
		await process_frame

func _in_scene(path: String, players: int) -> bool:
	return current_scene != null and current_scene.scene_file_path == path \
		and current_scene.has_node("Players") and current_scene.get_node("Players").get_child_count() == players

func _player(id: int) -> Node:
	return current_scene.get_node("Players/%d" % id)

func _me() -> Node:
	return _player(root.multiplayer.get_unique_id())

func _portal() -> Node:
	return get_first_node_in_group("ExitPortals")

func _floor_ready(floor_level: int, players: int) -> void:
	await _until(func() -> bool: return _run_manager.current_floor == floor_level and _in_scene(GAME, players) \
		and not _run_manager.is_loading(), "donjon %d" % floor_level)
	await _wait(0.5)

func _hub_ready(players: int) -> void:
	await _until(func() -> bool: return _in_scene(HUB, players) and not _run_manager.is_loading(), "boutique")
	await _wait(0.8)

func _bar_matches() -> bool:
	var bar: Range = current_scene.get_node("HUD").find_child("LifeBar", true, false)
	return bar.max_value == _me().max_lifepoint and bar.value == _me().lifepoint

func _check_bar(label: String) -> void:
	var bar: Range = current_scene.get_node("HUD").find_child("LifeBar", true, false)
	_check(_bar_matches(), "%s : barre %s/%s" % [label, bar.value, bar.max_value])

func _hurt(player: Node, life: float) -> void:
	player._update_health.rpc(player.max_lifepoint, life)

func _kill_boss() -> void:
	var boss: Node = current_scene.current_boss
	boss.can_take_damage = true
	boss.take_damage(100000.0)

func _approach_portal() -> void:
	_me().global_position = _portal().global_position + Vector2(0, 40)
	await _wait(0.6)

func _press_interact() -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = "interact"
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await _wait(0.3)

func _open(screen: Node) -> void:
	if screen.has_method("open"):
		screen.open()
	else:
		screen.root.visible = true
	_check(_me()._is_ui_open(), "%s ouvert" % screen.name)

func _close(screen: Node) -> void:
	if screen.has_method("close"):
		screen.close()
	else:
		screen.root.visible = false

func _solo() -> void:
	_run_manager.reset_floor()
	_run_manager.request_start_run()
	await _floor_ready(1, 1)
	_hurt(_me(), 12.0)
	_kill_boss()
	await _wait(4.0)
	_check(_portal() != null, "portail apparu a la mort du boss")
	_check(current_scene.scene_file_path == GAME and _run_manager.current_floor == 1, "aucun changement de scene sans interaction")
	await _approach_portal()
	await _wait(1.0)
	_check(current_scene.scene_file_path == GAME, "marcher sur le portail ne fait pas partir")
	_check(current_scene.get_node("Pickups").z_index > _portal().z_index, "le butin reste dessine au-dessus du portail")
	var visual: Node2D = _portal().get_node("PortalVisual")
	_me().global_position = _portal().global_position + Vector2(98, -20)
	await _wait(0.6)
	_check(visual.modulate.a == 1.0, "heros a cote de l'arche : pas d'estompage")
	_me().global_position = _portal().global_position + Vector2(0, -60)
	await _wait(0.6)
	_check(visual.modulate.a < 1.0, "heros derriere l'arche : arche estompee")
	await _approach_portal()
	_hurt(_me(), 9.0)
	for screen in [_me().inventory_screen, _me().alchemy_crafting_screen, _me().weapon_crafting_screen]:
		_open(screen)
		await _press_interact()
		await _wait(1.0)
		_check(current_scene.scene_file_path == GAME and _portal().ready_count == 0, "E ignore avec %s ouvert" % screen.name)
		_close(screen)
	await _press_interact()
	await _hub_ready(1)
	_check(_me().lifepoint == 9.0, "boutique : vie conservee (%s)" % _me().lifepoint)
	_check_bar("boutique : vie conservee")
	var arrival: Node2D = current_scene.get_node("ArrivalPortal")
	_check(_me().global_position.y > arrival.global_position.y + 8.0 and arrival.get_node("PortalVisual").modulate.a == 1.0, "boutique : heros devant le portail d'arrivee")
	var station: Node2D = current_scene.get_node("RunStartStation")
	_me().global_position = station.global_position + Vector2(0, 95)
	await _wait(0.6)
	_check(station.get_node("Interactable/PromptLabel").visible, "boutique : invite affichee juste devant l'arche")
	_run_manager.request_start_run()
	await _floor_ready(2, 1)
	_check(_me().lifepoint == 9.0, "etage 2 : vie conservee (%s)" % _me().lifepoint)
	_check_bar("etage 2 : vie conservee")
	_run_manager.request_return_to_hub()
	await _hub_ready(1)
	_check(_me().lifepoint == _me().max_lifepoint, "nouvelle run, boutique : vie pleine")
	_check_bar("nouvelle run, boutique")
	_run_manager.request_start_run()
	await _floor_ready(1, 1)
	_check(_me().lifepoint == _me().max_lifepoint, "nouvelle run, etage 1 : vie pleine")
	_check_bar("nouvelle run, etage 1")

func _host() -> void:
	var peer := ENetMultiplayerPeer.new()
	peer.create_server(PORT)
	root.multiplayer.multiplayer_peer = peer
	await root.multiplayer.peer_connected
	await _wait(0.5)
	var other: int = root.multiplayer.get_peers()[0]
	_run_manager.reset_floor()
	_run_manager.request_start_run()
	await _floor_ready(1, 2)
	await _wait(1.0)
	_hurt(_me(), 12.0)
	_hurt(_player(other), 7.0)
	_kill_boss()
	await _until(func() -> bool: return _portal() != null, "portail")
	await _approach_portal()
	await _press_interact()
	_check(_portal().ready_count == 1 and _portal().living_count == 2, "1/2 pret apres l'hote seul")
	await _press_interact()
	_check(_portal().ready_count == 0, "un second E annule : 0/2")
	await _press_interact()
	_check(_portal().ready_count == 1, "un troisieme E reconfirme : 1/2")
	await _wait(0.5)
	_check(current_scene.scene_file_path == GAME, "pas de depart tant que le client n'a pas confirme")
	await _hub_ready(2)
	_check(_me().lifepoint == 12.0 and _player(other).lifepoint == 7.0, "boutique : vies conservees")
	_check_bar("boutique : vies conservees")
	await _wait(1.5)
	_run_manager.request_start_run()
	await _floor_ready(2, 2)
	# Le client doit avoir lu sa vie avant d'etre tue.
	await _wait(3.0)
	_check(_me().lifepoint == 12.0 and _player(other).lifepoint == 7.0, "etage 2 : vies conservees")
	_check_bar("etage 2 : vies conservees")
	_kill_boss()
	await _until(func() -> bool: return _portal() != null, "portail 2")
	await _approach_portal()
	await _press_interact()
	await _wait(0.5)
	_check(current_scene.scene_file_path == GAME and _portal().ready_count == 1, "hote pret, on attend l'autre vivant")
	_hurt(_player(other), 0.0)
	await _hub_ready(2)
	_check(_player(other).lifepoint == 1.0 and not _player(other).is_dead, "coequipier mort : revient avec 1 PV")
	await _wait(1.5)
	_run_manager.request_return_to_hub()
	await _wait(1.0)
	await _hub_ready(2)
	_check(_me().lifepoint == _me().max_lifepoint and _player(other).lifepoint == _player(other).max_lifepoint, "nouvelle run : vies pleines")
	_check_bar("nouvelle run : vies pleines")
	await _wait(2.0)

func _client() -> void:
	var peer := ENetMultiplayerPeer.new()
	peer.create_client("127.0.0.1", PORT)
	root.multiplayer.multiplayer_peer = peer
	await _floor_ready(1, 2)
	await _until(func() -> bool: return _portal() != null, "portail")
	await _until(func() -> bool: return _portal().ready_count == 1, "1/2 cote client")
	var status: Label = _portal().get_node("Overlay/Status")
	_check(status.visible and status.text.contains("1/2"), "indication affichee : " + status.text)
	_check(current_scene.scene_file_path == GAME, "portail chez le client, sans depart automatique")
	# Laisse l'hote constater qu'il ne part pas seul.
	await _wait(1.5)
	await _approach_portal()
	await _press_interact()
	await _hub_ready(2)
	_check(_me().lifepoint == 7.0, "boutique : vie du client conservee (%s)" % _me().lifepoint)
	_check_bar("boutique : vie du client")
	await _floor_ready(2, 2)
	await _wait(0.5)
	_check(_me().lifepoint == 7.0, "etage 2 : vie du client conservee (%s)" % _me().lifepoint)
	_check_bar("etage 2 : vie du client")
	await _until(func() -> bool: return _me().is_dead, "mort du client")
	await _hub_ready(2)
	_check(_me().lifepoint == 1.0 and not _me().is_dead, "mort puis boutique : 1 PV (%s)" % _me().lifepoint)
	_check_bar("mort puis boutique")
	await _until(func() -> bool: return _run_manager.current_floor == 1, "nouvelle run")
	await _wait(1.0)
	await _hub_ready(2)
	_check(_me().lifepoint == _me().max_lifepoint, "nouvelle run : vie pleine (%s)" % _me().lifepoint)
	_check_bar("nouvelle run : vie pleine")
