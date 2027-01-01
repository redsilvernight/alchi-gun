extends SceneTree

# Usage : bash tools/tests/boss_athanor_net_test.sh  (un hote, un client et un client tardif ENet, sans interface)

const BOSS := "res://scenes/enemies/boss_01.tscn"
const BRUTE := "res://scenes/enemies/enemy_melee_brute.tscn"
# Rendez-vous entre processus, un jeu de fichiers par passage : client tardif charge, hote pret, boss recu par le client tardif.
const FLAGS := "user://boss_athanor_net_%s_%s"
const RENDEZVOUS_TIMEOUT := 60.0
const EXPECTED_LATE: Array[String] = ["boss visible", "action en cours", "metal deja au sol", "embuscade cachee", "embuscade revelee", "mort animee", "boss libere"]
const PORT := 47813
const TIMEOUT := 60.0
const EXPECTED: Array[String] = [
	"entree", "elan de charge", "couloir annonce", "charge", "deplacement en charge", "elan de crachat", "braises annoncees",
	"degats repliques", "phase 2", "metal en fusion", "phase 3", "mort animee", "corps brise", "boss libere",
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
	spawner.add_spawnable_scene(BRUTE)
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
	boss.position = Vector2(300, 480)
	enemies.add_child(boss, true)
	var ambush: Node2D = (load(BRUTE) as PackedScene).instantiate()
	ambush.position = Vector2(1200, 900)
	enemies.add_child(ambush, true)
	boss._rpc_reveal.rpc()
	await create_timer(1.0).timeout
	boss.active = true
	await _until_action(boss, &"spit")
	await create_timer(1.0).timeout
	boss.take_damage(boss.max_lifepoint * 0.5)
	await _until_action(boss, &"charge")
	is_ready = await _welcome_late_client(boss) and is_ready
	await create_timer(0.5).timeout
	ambush._rpc_reveal.rpc()
	_player.lifepoint = _player.max_lifepoint
	boss.take_damage(boss.max_lifepoint * 0.31)
	await _until_action(boss, &"phase3")
	await _until_action(boss, &"walk")
	await create_timer(0.5).timeout
	boss.take_damage(boss.lifepoint)
	await create_timer(3.0).timeout
	print("HOTE fini")
	return is_ready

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

func _late_client(enemies: Node2D) -> void:
	var first_action := &""
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < TIMEOUT * 1000.0 and not _seen.has("boss libere"):
		await process_frame
		var boss: Node2D = enemies.get_node_or_null("Boss01")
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
		if boss.phase == 2 and boss.action == first_action and _burning(boss) > 0:
			_mark("metal deja au sol")
		var ambush: Node2D = enemies.get_node_or_null("EnemyMeleeBrute")
		if ambush != null and not _seen.has("embuscade revelee"):
			_mark("embuscade revelee" if ambush.visible and _seen.has("embuscade cachee") else "embuscade cachee" if not ambush.visible else "embuscade visible trop tot")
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
