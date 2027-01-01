extends Node

# Usage : bash tools/tests/enemy_attack_net_test.sh  (un hote, un client et un client tardif ENet, sans interface)

const PORT := 47823
const TIMEOUT := 45.0
const LATE_ENEMIES: Array[String] = ["ranged_sniper", "charger", "melee_juggernaut", "ranged_artillery", "mine", "splitter"]
const ENEMIES: Dictionary[String, Vector2] = {
	"ranged_sniper": Vector2(450, 0), "ranged_gunner": Vector2(160, 0), "ranged_artillery": Vector2(400, 0), "charger": Vector2(200, 0),
	"erratic_phantom": Vector2(100, 0), "erratic_bomber": Vector2(65, 0), "erratic_swift": Vector2(120, 0), "melee_swarm": Vector2(65, 0),
	"healer": Vector2(700, 0), "splitter": Vector2(300, 0), "mine": Vector2(60, 40), "shield": Vector2(95, 0),
}
const EXPECTED: Array[String] = [
	"ranged_sniper ligne", "ranged_sniper ligne figee", "ranged_sniper annulee", "ranged_gunner ligne", "ranged_gunner 3 eclairs", "ranged_artillery zone avant la chute",
	"ranged_artillery degats", "charger couloir", "charger degats", "erratic_phantom fondu", "erratic_phantom reapparu", "erratic_phantom degats",
	"erratic_bomber zone", "erratic_bomber degats", "erratic_swift tasse", "erratic_swift degats", "melee_swarm elan", "melee_swarm degats",
	"healer flux", "healer soin", "splitter gonfle", "mine rayon", "mine degats", "shield elan", "shield degats",
]

class FakeGame:
	extends Node
	func request_enemy_projectile(_data: Dictionary) -> void:
		pass
	func request_currency_drop(_at: Vector2, _amount: int) -> void:
		pass
	func request_enemy_split(_path: String, _at: Vector2, _count: int, _radius: float, _room: Room) -> void:
		pass

var _scenes: Array[PackedScene] = []
var _enemies: Node2D
var _player: Node2D
var _seen: Dictionary[String, bool] = {}

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var role: String = OS.get_cmdline_user_args()[0]
	var world := Node2D.new()
	world.name = "World"
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	var game := FakeGame.new()
	game.add_to_group("Game")
	world.add_child(game)
	_enemies = Node2D.new()
	_enemies.name = "Enemies"
	world.add_child(_enemies)
	var spawner := MultiplayerSpawner.new()
	spawner.name = "Spawner"
	world.add_child(spawner)
	spawner.spawn_path = spawner.get_path_to(_enemies)
	for enemy_name: String in ENEMIES.keys() + ["melee", "melee_juggernaut"]:
		_scenes.append(load(_path(enemy_name)))
		spawner.add_spawnable_scene(_path(enemy_name))
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	_player.name = "1"
	var peer := ENetMultiplayerPeer.new()
	if role == "host":
		peer.create_server(PORT)
	else:
		peer.create_client("127.0.0.1", PORT)
	multiplayer.multiplayer_peer = peer
	world.add_child(_player)
	var is_ok := true
	match role:
		"host":
			await _host()
		"client":
			is_ok = await _client()
		"late":
			is_ok = await _late_client()
	get_tree().quit(0 if is_ok else 1)

func _path(enemy_name: String) -> String:
	return "res://scenes/enemies/enemy_%s.tscn" % enemy_name

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _spawn(enemy_name: String, at: Vector2) -> Node2D:
	var enemy: Node2D = (load(_path(enemy_name)) as PackedScene).instantiate()
	enemy.position = at
	_enemies.add_child(enemy, true)
	enemy._rpc_reveal.rpc()
	return enemy

func _heal_player() -> void:
	_player.damage_timer.stop()
	_player.can_take_damage = true
	_player._update_health.rpc(_player.max_lifepoint, _player.max_lifepoint)

func _host() -> void:
	await multiplayer.peer_connected
	await _wait(0.5)
	for enemy_name: String in ENEMIES:
		_heal_player()
		await _wait(0.1)
		var enemy := _spawn(enemy_name, ENEMIES[enemy_name])
		await _wait(0.3)
		enemy.active = true
		match enemy_name:
			"healer":
				var ally := _spawn("melee", Vector2(850, 0))
				ally._update_health.rpc(ally.max_lifepoint, 1.0)
				await _wait(4.2)
				ally.queue_free()
			"splitter":
				enemy.take_damage(enemy.max_lifepoint * 0.6)
				await _wait(1.0)
			"ranged_sniper":
				while not enemy._strike._is_locked:
					await get_tree().process_frame
				await _wait(0.12)
				enemy.apply_pull(Vector2(900, 0), 100.0, 0.4)
				await _wait(0.4)
			_:
				var give_up := Time.get_ticks_msec() + 5000
				while Time.get_ticks_msec() < give_up and _player.lifepoint == _player.max_lifepoint and not (enemy_name == "ranged_gunner" and enemy._strike._flash_count == 3):
					await get_tree().process_frame
				await _wait(0.4)
		if is_instance_valid(enemy):
			enemy.queue_free()
		await _wait(0.1)
	_player.position = Vector2(-3000, 0)
	var attackers: Array[Node2D] = []
	multiplayer.peer_connected.connect(_start_locally.bind(attackers))
	for i in LATE_ENEMIES.size():
		attackers.append(_spawn(LATE_ENEMIES[i], Vector2(i * 500, 600)))
	await multiplayer.peer_connected
	await _wait(4.0)

# Lance l'attaque sur l'hote seul : le client tardif ne peut la voir que par l'etat qui lui est envoye.
func _start_locally(_peer_id: int, attackers: Array[Node2D]) -> void:
	for enemy in attackers:
		enemy.active = true
		var strike: AnnouncedAttack = enemy._strike
		if enemy.has_method("_rpc_split"):
			enemy._rpc_split()
		elif strike == null:
			enemy._rpc_arm()
		elif strike is ChargeDash:
			strike._rpc_charge(enemy.position, enemy.position + Vector2(200, 0), Vector2.RIGHT, false)
		elif strike is MeleeStrike:
			strike._rpc_strike(Vector2.RIGHT, enemy.position + Vector2(100, 0))
		elif strike.zone_radius > 0.0:
			strike._rpc_lob(enemy.position + Vector2(200, 0), 1.4)
		else:
			strike._rpc_aim(_player.get_path(), Vector2.LEFT)

func _alerts() -> int:
	return get_tree().get_node_count_in_group(PixelEffect.ALERTS)

func _client() -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < TIMEOUT * 1000.0 and _seen.size() < EXPECTED.size():
		await get_tree().process_frame
		for enemy in _enemies.get_children():
			if enemy is EnemyBase:
				_observe(enemy)
	var missing := EXPECTED.filter(func(event: String) -> bool: return not _seen.has(event))
	print("CLIENT %s (%d/%d) manque : %s" % ["OK" if missing.is_empty() else "ECHEC", _seen.size(), EXPECTED.size(), missing])
	return missing.is_empty()

func _observe(enemy: EnemyBase) -> void:
	var enemy_name := String(enemy.name).to_snake_case().trim_prefix("enemy_")
	if _player.lifepoint < _player.max_lifepoint:
		_mark(enemy_name + " degats")
	var strike := enemy._strike
	if strike == null:
		if enemy_name == "mine" and _alerts() > 0:
			_mark("mine rayon")
		return
	var is_winding_up := strike.is_striking() and strike._time < strike.windup
	if is_winding_up:
		_mark(enemy_name + " elan")
	if is_winding_up and _alerts() > 0:
		_mark(enemy_name + (" couloir" if strike is ChargeDash else " zone"))
	if is_winding_up and enemy_name == "erratic_swift" and strike._sprite.scale.y < strike._rest_scale.y * 0.8:
		_mark("erratic_swift tasse")
	if strike._sprite.self_modulate.a < 0.5:
		_mark("erratic_phantom fondu")
	elif _seen.has("erratic_phantom fondu"):
		_mark("erratic_phantom reapparu")
	if strike is AimedShot:
		if is_instance_valid(strike._warning):
			_mark(enemy_name + (" ligne figee" if strike._is_locked else " ligne"))
		elif _seen.has(enemy_name + " ligne figee") and not strike.is_striking():
			_mark(enemy_name + " annulee")
		if strike._flash_count == 3:
			_mark(enemy_name + " 3 eclairs")
		if is_instance_valid(strike._shell_zone) and _player.lifepoint == _player.max_lifepoint:
			_mark(enemy_name + " zone avant la chute")
	if enemy_name == "healer" and is_instance_valid(strike._warning):
		_mark("healer flux")
	if enemy_name == "melee" and enemy.lifepoint > 1.0 and enemy.lifepoint < enemy.max_lifepoint:
		_mark("healer soin")
	if enemy_name == "splitter" and enemy._has_split and strike._sprite.scale.x > strike._rest_scale.x * 1.1:
		_mark("splitter gonfle")

func _late_client() -> bool:
	await multiplayer.connected_to_server
	var most_alerts := 0
	var is_visible := false
	var is_striking := 0
	var has_swollen := false
	for frame in 90:
		await get_tree().process_frame
		var enemies := _enemies.get_children().filter(func(node: Node) -> bool: return node is EnemyBase)
		is_visible = is_visible or (enemies.size() == LATE_ENEMIES.size() and enemies.all(func(enemy: EnemyBase) -> bool: return enemy.visible))
		most_alerts = maxi(most_alerts, _alerts())
		has_swollen = has_swollen or enemies.any(func(enemy: EnemyBase) -> bool: return enemy.has_method("_rpc_split") and enemy._has_split and enemy._strike._sprite.scale.x > enemy._strike._rest_scale.x * 1.1)
		is_striking = maxi(is_striking, enemies.filter(func(enemy: EnemyBase) -> bool: return enemy._is_striking()).size())
	var is_ok := is_visible and most_alerts == 4 and is_striking == 3 and has_swollen
	print("CLIENT TARDIF %s : ennemis visibles %s, %d alertes sur 4, %d attaques en cours sur 3, diviseur gonfle %s" % ["OK" if is_ok else "ECHEC", is_visible, most_alerts, is_striking, has_swollen])
	return is_ok

func _mark(event: String) -> void:
	if event in EXPECTED and not _seen.has(event):
		_seen[event] = true
