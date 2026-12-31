extends SceneTree

# Usage : bash tools/tests/network_freeze_test.sh  (un hote et un client ENet ; le client se fige comme pendant un chargement)

const PORT := 47831
const FREEZE_MS := 10000
const WAIT_SEC := 40.0
const LEAVE_LIMIT_MS := 2500

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var is_host := OS.get_cmdline_user_args().has("host")
	var peer := ENetMultiplayerPeer.new()
	if is_host:
		peer.create_server(PORT)
	else:
		peer.create_client("127.0.0.1", PORT)
	root.multiplayer.multiplayer_peer = peer
	root.get_node("NetworkManager").peer = peer
	var is_ok: bool = await _host() if is_host else await _client()
	print("%s %s" % ["HOTE" if is_host else "CLIENT", "OK" if is_ok else "ECHEC"])
	quit(0 if is_ok else 1)

func _host() -> bool:
	var state := {"lost": false, "answered": false}
	root.multiplayer.peer_disconnected.connect(func(_id: int) -> void: state.lost = true)
	root.multiplayer.peer_packet.connect(func(_id: int, _data: PackedByteArray) -> void: state.answered = true)
	var end := Time.get_ticks_msec() + WAIT_SEC * 1000.0
	while not state.lost and not state.answered and Time.get_ticks_msec() < end:
		# Trafic fiable pendant le gel, comme des apparitions d'ennemis : c'est lui qui declenche l'abandon.
		if not root.multiplayer.get_peers().is_empty():
			root.multiplayer.send_bytes(PackedByteArray([1]))
		await create_timer(0.25).timeout
	var is_kept: bool = state.answered and not state.lost
	var answered_at := Time.get_ticks_msec()
	while not state.lost and Time.get_ticks_msec() < answered_at + LEAVE_LIMIT_MS:
		await process_frame
	print("HOTE depart volontaire vu : %s" % state.lost)
	return is_kept and state.lost

func _client() -> bool:
	var network: Node = root.get_node("NetworkManager")
	await network._load_enemy_scenes()
	var missing := 0
	for scene: Resource in network._enemy_scenes:
		if not scene is PackedScene:
			missing += 1
	print("CLIENT %d scenes d'ennemis prechargees, %d invalides" % [network._enemy_scenes.size(), missing])
	if root.multiplayer.get_peers().is_empty():
		await root.multiplayer.connected_to_server
	await create_timer(0.5).timeout
	OS.delay_msec(FREEZE_MS)
	await create_timer(1.0).timeout
	if root.multiplayer.get_peers().is_empty():
		return false
	root.multiplayer.send_bytes(PackedByteArray([2]), 1)
	await create_timer(0.5).timeout
	network.leave_to_main_menu()
	await create_timer(3.0).timeout
	return missing == 0 and network._enemy_scenes.size() > 20
