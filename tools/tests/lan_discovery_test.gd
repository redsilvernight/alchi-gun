extends SceneTree

# Usage : bash tools/tests/lan_discovery_test.sh  (decouverte de l'hote et tentative de connexion, un seul PC)

const HOST_PORT := 47871
const DEAD_PORT := 47873

var _failures := 0

func _initialize() -> void:
	_run()

func _check(is_ok: bool, label: String) -> void:
	print(("OK    " if is_ok else "ECHEC ") + label)
	_failures += int(not is_ok)

func _run() -> void:
	await process_frame
	var network := root.get_node("NetworkManager")
	var discovery: GDScript = load("res://scripts/multiplayer/lan_discovery.gd")
	network.lan_discovery.start_answering("ABCD")
	_check(network.lan_discovery.is_processing(), "l'hote ecoute (port UDP libre)")
	_check(await discovery.find_host(self, "ABCD") != "", "le bon code trouve l'hote")
	_check(await discovery.find_host(self, "abcd") != "", "le code en minuscules trouve l'hote")
	paused = true
	_check(await discovery.find_host(self, "ABCD") != "", "un hote en pause repond")
	paused = false
	_check(await discovery.find_host(self, "ZZZZ") == "", "un autre code ne trouve rien")
	network.lan_discovery.stop_answering()
	_check(await discovery.find_host(self, "ABCD") == "", "une session fermee ne repond plus")

	var scene := current_scene
	var started := Time.get_ticks_msec()
	_check(not await network._try_connect("127.0.0.1", DEAD_PORT), "hote absent : la tentative echoue")
	_check(Time.get_ticks_msec() - started < 12000, "hote absent : abandon en moins de 12 s")
	await process_frame
	_check(not network.joining_in_progress and current_scene == scene, "hote absent : le menu reste affiche")

	var host := SceneMultiplayer.new()
	var host_peer := ENetMultiplayerPeer.new()
	_check(host_peer.create_server(HOST_PORT, 2) == OK, "hote de test ouvert")
	host.multiplayer_peer = host_peer
	process_frame.connect(host.poll)
	_check(await network._try_connect("127.0.0.1", HOST_PORT), "nouvel essai apres un echec : connecte")
	_check(network.multiplayer.get_unique_id() != 1, "le client a son propre identifiant")
	await create_timer(network.CONNECT_TIMEOUT_SEC + 0.5).timeout
	_check(network.get_peers().has(1), "l'expiration de la tentative ne coupe pas la partie")
	network.multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	host_peer.close()
	print("RESULTAT : %d echec(s)" % _failures)
	quit(int(_failures > 0))
