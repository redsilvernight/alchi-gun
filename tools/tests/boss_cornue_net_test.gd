extends SceneTree

# Usage : bash tools/tests/boss_cornue_net_test.sh  (un hote, un client et un client tardif ENet, sans interface)

const BOSS := "res://scenes/enemies/boss_02.tscn"
# Rendez-vous entre processus, un jeu de fichiers par passage : client tardif charge, hote pret, boss recu par le client tardif.
const FLAGS := "user://boss_cornue_net_%s_%s"
const RENDEZVOUS_TIMEOUT := 60.0
const EXPECTED_LATE: Array[String] = ["boss visible", "action en cours", "arrosage deja annonce", "niveau de liquide", "acide deja au sol", "mort animee", "boss libere"]
const PORT := 47816
const TIMEOUT := 60.0
const EXPECTED: Array[String] = [
	"entree", "panse qui se remplit", "elan d'arrosage", "secteur annonce", "jet", "secteur referme", "elan du bec", "zone du bec", "bond du bec", "gouttes annoncees",
	"degats repliques", "phase 2", "acide au sol", "niveau suit la vie", "phase 3", "rafale annoncee", "eclats plantes", "mort animee", "aucune zone apres la mort", "corps brise", "boss libere",
]

var _world: Node2D
var _player: Node2D
var _seen: Dictionary[String, bool] = {}
var _is_host := false
var _run_id := ""

func _initialize() -> void:
	_is_host = OS.get_cmdline_user_args().has("host")
	_run_id = OS.get_cmdline_user_args()[-1]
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
	var is_late := OS.get_cmdline_user_args().has("late")
	if is_late:
		load("res://scenes/player.tscn")
		_raise("ready")
		await _wait_for("join")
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
		var is_ready := await _host(enemies)
		for flag: String in ["ready", "join", "received"]:
			DirAccess.remove_absolute(FLAGS % [flag, _run_id])
		quit(0 if is_ready else 1)
	elif is_late:
		await _late_client(enemies)
		quit(0 if _seen.size() == EXPECTED_LATE.size() else 1)
	else:
		await _client(enemies)
		quit(0 if _seen.size() == EXPECTED.size() else 1)

func _raise(flag: String) -> void:
	FileAccess.open(FLAGS % [flag, _run_id], FileAccess.WRITE).close()

func _wait_for(flag: String) -> bool:
	var start := Time.get_ticks_msec()
	while not FileAccess.file_exists(FLAGS % [flag, _run_id]):
		if Time.get_ticks_msec() - start > RENDEZVOUS_TIMEOUT * 1000.0:
			print("%s attend en vain : %s" % ["HOTE" if _is_host else "CLIENT TARDIF", flag])
			return false
		await process_frame
	return true

# Le jeu de l'hote est fige jusqu'a ce que le client tardif ait recu le boss : les zones ne peuvent pas refroidir entre-temps.
func _welcome_late_client(boss: Node2D) -> bool:
	while _burning(boss) == 0:
		await physics_frame
	paused = true
	_raise("join")
	var has_received := await _wait_for("received")
	print("HOTE : %d zones brulantes a l'arrivee du client tardif" % _burning(boss))
	paused = false
	return has_received

func _burning(boss: Node2D) -> int:
	return boss._zones.filter(func(zone: Variant) -> bool: return is_instance_valid(zone) and zone.is_burning()).size()

func _host(enemies: Node2D) -> bool:
	await root.multiplayer.peer_connected
	var is_ready := await _wait_for("ready")
	await create_timer(0.5).timeout
	var boss: Node2D = (load(BOSS) as PackedScene).instantiate()
	boss.position = Vector2(250, 480)
	enemies.add_child(boss, true)
	boss._rpc_reveal.rpc()
	await create_timer(1.0).timeout
	boss.active = true
	await _until_action(boss, &"slam")
	await _until_action(boss, &"walk")
	boss.take_damage(boss.max_lifepoint * 0.6)
	await _until_action(boss, &"phase2")
	await _until_action(boss, &"walk")
	boss._start(&"lob_windup", 0.5)
	await _until_action(boss, &"walk")
	_heal()
	boss._start(&"spray_windup_back", 0.7, Vector2.RIGHT)
	await _until_action(boss, &"spray_back")
	is_ready = await _welcome_late_client(boss) and is_ready
	await _until_action(boss, &"walk")
	await create_timer(0.7).timeout
	_heal()
	boss.take_damage(boss.max_lifepoint * 0.25)
	await _until_action(boss, &"phase3")
	await _until_action(boss, &"exposed")
	await _until_action(boss, &"burst_windup")
	await create_timer(0.2).timeout
	boss.take_damage(boss.lifepoint)
	await create_timer(3.0).timeout
	print("HOTE fini")
	return is_ready

func _heal() -> void:
	_player.lifepoint = _player.max_lifepoint

func _until_action(boss: Node2D, action: StringName) -> void:
	while boss.action != action:
		await physics_frame

func _shown_level(boss: Node2D) -> float:
	return boss.get_node("Sprite2D/Liquide").material.get_shader_parameter("niveau")

func _client(enemies: Node2D) -> void:
	var start := Time.get_ticks_msec()
	var slam_from := Vector2.INF
	while Time.get_ticks_msec() - start < TIMEOUT * 1000.0 and not _seen.has("boss libere"):
		await process_frame
		var boss: Node2D = enemies.get_node_or_null("Boss02")
		if boss == null:
			if _seen.has("mort animee"):
				_mark("boss libere")
			continue
		var animation := String(boss.get_node("Sprite2D").animation)
		var zones := get_nodes_in_group(&"Alerts").filter(func(node: Node) -> bool: return node.has_method("is_burning") and not node.is_queued_for_deletion())
		var sweep: Variant = boss._sweep if is_instance_valid(boss._sweep) else null
		if animation.begins_with("intro") and boss.visible:
			_mark("entree")
			if _shown_level(boss) > 0.3 and _shown_level(boss) < 0.9:
				_mark("panse qui se remplit")
		if animation.begins_with("spray_windup"):
			_mark("elan d'arrosage")
			if sweep != null and sweep.warns_at(boss.ground_position() + boss.facing * Vector2(300, 180)):
				_mark("secteur annonce")
		if boss.action in [&"spray", &"spray_back"] and is_instance_valid(boss._jet):
			_mark("jet")
			if sweep != null and sweep.jet > 0.3 and not sweep.warns_at(boss.ground_position() + boss.facing * Vector2(300, 180)):
				_mark("secteur referme")
		if animation.begins_with("slam_windup"):
			_mark("elan du bec")
			if slam_from == Vector2.INF:
				slam_from = boss.position
			if boss.position.distance_to(slam_from) > 40.0:
				_mark("bond du bec")
			if not zones.is_empty():
				_mark("zone du bec")
		if boss.action == &"lob" and zones.size() >= 6:
			_mark("gouttes annoncees")
		if zones.any(func(zone: Node2D) -> bool: return zone.is_burning()):
			_mark("acide au sol")
		if _player.lifepoint < _player.max_lifepoint:
			_mark("degats repliques")
		if boss.phase == 2 and animation.contains("_p2"):
			_mark("phase 2")
			if absf(_shown_level(boss) - 0.4) < 0.01:
				_mark("niveau suit la vie")
		if boss.phase == 3 and animation.contains("_p3"):
			_mark("phase 3")
		if boss.action == &"burst_windup" and zones.size() >= 10:
			_mark("rafale annoncee")
		if boss.action == &"exposed" and is_instance_valid(boss._shards):
			_mark("eclats plantes")
		if boss.is_dead and animation.begins_with("death") and boss.get_node("Sprite2D").visible:
			_mark("mort animee")
			if get_nodes_in_group(&"Alerts").is_empty():
				_mark("aucune zone apres la mort")
		if enemies.get_children().any(func(node: Node) -> bool: return node is SpriteShatter):
			_mark("corps brise")
	for event in EXPECTED:
		if not _seen.has(event):
			print("CLIENT manque : %s" % event)
	print("CLIENT %s (%d/%d)" % ["OK" if _seen.size() == EXPECTED.size() else "ECHEC", _seen.size(), EXPECTED.size()])

func _late_client(enemies: Node2D) -> void:
	var first_action := &""
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < TIMEOUT * 1000.0 and not _seen.has("boss libere"):
		await process_frame
		var boss: Node2D = enemies.get_node_or_null("Boss02")
		if boss == null:
			if _seen.has("mort animee"):
				_mark("boss libere")
			continue
		if first_action == &"":
			first_action = boss.action
			_raise("received")
		if boss.visible:
			_mark("boss visible")
		if boss.phase == 2 and is_finite(boss._action_duration):
			_mark("action en cours")
			if absf(_shown_level(boss) - 0.4) < 0.01 and is_equal_approx(boss.lifepoint, boss.max_lifepoint * 0.4):
				_mark("niveau de liquide")
		if boss.phase == 2 and is_instance_valid(boss._sweep) and boss._sweep.turn == -1.0:
			_mark("arrosage deja annonce")
		if boss.phase == 2 and boss.action == first_action and _burning(boss) > 0:
			_mark("acide deja au sol")
		if boss.is_dead and String(boss.get_node("Sprite2D").animation).begins_with("death"):
			_mark("mort animee")
	for event in EXPECTED_LATE:
		if not _seen.has(event):
			print("CLIENT TARDIF manque : %s" % event)
	print("CLIENT TARDIF %s %s" % ["OK" if _seen.size() == EXPECTED_LATE.size() else "ECHEC", _seen.keys()])

func _mark(event: String) -> void:
	if not _seen.has(event):
		_seen[event] = true
		print("CLIENT voit : %s" % event)
