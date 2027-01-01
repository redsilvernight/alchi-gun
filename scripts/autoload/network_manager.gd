extends Node

signal session_code_ready(code: String)
signal session_error(message: String)


const GAME_ID := 2
const HOST_PORT := 31000
const MAX_PLAYERS := 4
# ENet abandonne par defaut un pair muet depuis 5 s : un joueur fige par un chargement etait deconnecte.
const PEER_TIMEOUT_MIN_MS := 20000
const PEER_TIMEOUT_MAX_MS := 30000
const ENEMY_SCENES_DIR := "res://scenes/enemies/"
const CONNECT_TIMEOUT_SEC := 10.0

signal _connect_attempt_done
signal _auth_done(success: bool)
signal _session_create_done(result: Dictionary)
signal _session_resolve_done(result: Dictionary)

var peer: ENetMultiplayerPeer
var session_code: String = ""
# Garde les scenes en memoire : sinon le client les charge a la premiere apparition, en pleine partie.
var _enemy_scenes: Array[Resource] = []
var joining_in_progress := false
var lan_discovery: LanDiscovery


func _ready() -> void:
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.peer_connected.connect(_extend_peer_timeout)
	multiplayer.server_disconnected.connect(func() -> void: RunManager._rpc_return_to_menu(), CONNECT_DEFERRED)
	lan_discovery = LanDiscovery.new()
	add_child(lan_discovery)


func hosting() -> void:
	peer = ENetMultiplayerPeer.new()
	peer.create_server(HOST_PORT, MAX_PLAYERS)
	multiplayer.multiplayer_peer = peer
	MetaProgression.apply_local_save_as_host()
	RunManager.reset_floor()
	RunManager.request_start_run.rpc_id(1)
	_register_session()


func play_solo() -> void:
	MetaProgression.apply_local_save_as_host()
	RunManager.reset_floor()
	RunManager.request_start_run.rpc_id(1)


func joining(code: String) -> bool:
	await _load_enemy_scenes()
	if not await _authenticate():
		session_error.emit("Authentification GameBoarder impossible.")
		return false

	GameBoarder.session.resolve(code, func(status: int, response: Dictionary):
		if status == 200 and response.has("ip") and response.has("port"):
			_session_resolve_done.emit({"ip": response.ip, "port": int(response.port)})
		else:
			_session_resolve_done.emit({})
	)
	var resolved: Dictionary = await _session_resolve_done
	if resolved.is_empty():
		session_error.emit("Code de session introuvable ou expiré.")
		return false

	var connected := false
	var lan_ip := await LanDiscovery.find_host(get_tree(), code)
	if lan_ip != "":
		connected = await _try_connect(lan_ip, resolved.port)
	if not connected:
		connected = await _try_connect(resolved.ip, resolved.port)
	if not connected:
		session_error.emit("Hôte injoignable (%s:%d). Port UDP %d ouvert sur sa box ?" % [resolved.ip, resolved.port, HOST_PORT])
		return false
	var save: Dictionary = SaveManager.load_progression()
	MetaProgression.submit_saved_progression.rpc_id(1, save["unlocked"])
	_switch_to_game()
	return true


func get_peers() -> PackedInt32Array:
	return multiplayer.get_peers()

func get_unique_id() -> int:
	return multiplayer.get_unique_id()


func leave_to_main_menu() -> void:
	RunManager._rpc_set_floor(1, false)
	_close_session()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if peer != null:
		# Previent les autres tout de suite, sans attendre l'expiration du delai.
		peer.close()
		peer = null
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")

func _try_connect(ip: String, port: int) -> bool:
	peer = ENetMultiplayerPeer.new()
	if peer.create_client(ip, port) != OK:
		return false
	multiplayer.multiplayer_peer = peer
	joining_in_progress = true
	var connected := await _wait_connected()
	joining_in_progress = false
	if not connected:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		peer.close()
	return connected


func _wait_connected() -> bool:
	var state := {"done": false, "ok": false}
	var finish := func(ok: bool):
		if state.done:
			return
		state.done = true
		state.ok = ok
		_connect_attempt_done.emit()
	var on_ok := func(): finish.call(true)
	var on_fail := func(): finish.call(false)
	multiplayer.connected_to_server.connect(on_ok, CONNECT_ONE_SHOT)
	multiplayer.connection_failed.connect(on_fail, CONNECT_ONE_SHOT)
	get_tree().create_timer(CONNECT_TIMEOUT_SEC).timeout.connect(on_fail)
	await _connect_attempt_done
	if multiplayer.connected_to_server.is_connected(on_ok):
		multiplayer.connected_to_server.disconnect(on_ok)
	if multiplayer.connection_failed.is_connected(on_fail):
		multiplayer.connection_failed.disconnect(on_fail)
	return state.ok


func _on_connection_failed() -> void:
	if joining_in_progress:
		return
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _switch_to_game() -> void:
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func _extend_peer_timeout(peer_id: int) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	# Un client n'a de liaison directe qu'avec l'hote (1).
	if enet == null or not (multiplayer.is_server() or peer_id == 1):
		return
	enet.get_peer(peer_id).set_timeout(0, PEER_TIMEOUT_MIN_MS, PEER_TIMEOUT_MAX_MS)


func _load_enemy_scenes() -> void:
	if not _enemy_scenes.is_empty():
		return
	var scenes: Array[Resource] = []
	for file: String in ResourceLoader.list_directory(ENEMY_SCENES_DIR):
		var path := ENEMY_SCENES_DIR + file
		if ResourceLoader.load_threaded_request(path) != OK:
			continue
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		scenes.append(ResourceLoader.load_threaded_get(path))
	_enemy_scenes = scenes


func _authenticate() -> bool:
	if GameBoarder.player_token != "":
		return true
	GameBoarder.auth.guestLogin(GAME_ID, func(status: int, _response: Dictionary):
		_auth_done.emit(status == 200)
	)
	return await _auth_done


func _fetch_public_ipv4() -> String:
	var http := HTTPRequest.new()
	add_child(http)
	var err := http.request("https://api.ipify.org")
	if err != OK:
		http.queue_free()
		return ""
	var result: Array = await http.request_completed
	http.queue_free()
	var response_code: int = result[1]
	var body: PackedByteArray = result[3]
	if response_code != 200:
		return ""
	return body.get_string_from_utf8().strip_edges()


func _register_session() -> void:
	var hosting_peer := peer
	if not await _authenticate():
		session_error.emit("Authentification GameBoarder impossible.")
		return
	var public_ipv4 := await _fetch_public_ipv4()
	GameBoarder.session.create(HOST_PORT, MAX_PLAYERS, public_ipv4, func(status: int, response: Dictionary):
		if (status == 200 or status == 201) and response.has("code"):
			_session_create_done.emit({"code": response.code})
		else:
			_session_create_done.emit({})
	)
	var created: Dictionary = await _session_create_done
	if created.is_empty():
		printerr("[GameBoarder] Échec de création de session.")
		session_error.emit("Impossible de créer la session en ligne.")
		return
	if peer != hosting_peer:
		# L'hote est parti pendant l'enregistrement.
		GameBoarder.session.close(created.code)
		return
	session_code = created.code
	lan_discovery.start_answering(session_code)
	session_code_ready.emit(session_code)


func _close_session() -> void:
	if session_code == "":
		return
	lan_discovery.stop_answering()
	GameBoarder.session.close(session_code)
	session_code = ""
