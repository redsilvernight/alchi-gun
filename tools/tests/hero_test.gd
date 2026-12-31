extends Node

# Usage : bash tools/tests/hero_test.sh
# Chaque pair joue son heros ; l'hote inflige les degats, chacun observe le heros de l'autre.

const PORT := 47831
const TIMEOUT := 25.0
const ATTACK_DURATION := 0.375
const EXPECTED: Array[String] = ["arrivee", "dash", "trainee", "mise en joue", "recul", "eclair", "coup", "commandes libres", "mort", "corps au sol", "corps reste sur place", "paquet de marche en retard ignore", "tir entendu", "tir en marchant"]

var _role: String
var _world: Node2D
var _players: Node2D
var _seen: Dictionary[String, bool] = {}
var _failures: Array[String] = []

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	_role = OS.get_cmdline_user_args()[0]
	_world = Node2D.new()
	_world.name = "World"
	get_tree().root.add_child(_world)
	get_tree().current_scene = _world
	_players = Node2D.new()
	_players.name = "Players"
	_world.add_child(_players)
	var spawner := MultiplayerSpawner.new()
	spawner.name = "Spawner"
	_world.add_child(spawner)
	spawner.spawn_path = spawner.get_path_to(_players)
	spawner.spawn_function = _spawn_player
	var peer := ENetMultiplayerPeer.new()
	if _role == "host":
		peer.create_server(PORT)
		multiplayer.multiplayer_peer = peer
		await _host(spawner)
	else:
		if _role == "late":
			await _wait(20.0)
		peer.create_client("127.0.0.1", PORT)
		multiplayer.multiplayer_peer = peer
		await multiplayer.connected_to_server
		if _role == "client":
			await _client()
		else:
			await _late_client()
	var label: String = {"host": "HOTE", "client": "CLIENT", "late": "TARDIF"}[_role]
	print("%s %s : %s" % [label, "OK" if _failures.is_empty() else "ECHEC", "tout est vu" if _failures.is_empty() else ", ".join(_failures)])
	get_tree().quit(0 if _failures.is_empty() else 1)

func _spawn_player(id: int) -> Node:
	var player: Node2D = PlayerManager.spawn_player(id)
	player.position = Vector2(400 if id == 1 else 900, 300)
	return player

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _expect(is_ok: bool, message: String) -> void:
	if not is_ok:
		_failures.append(message)

func _heroes() -> Array[Node]:
	return get_tree().get_nodes_in_group("Players")

func _other() -> Node2D:
	for player: Node2D in _heroes():
		if not player.is_multiplayer_authority():
			return player
	return null

func _host(spawner: MultiplayerSpawner) -> void:
	spawner.spawn(1)
	var client_id: int = await multiplayer.peer_connected
	var client_hero: Node2D = spawner.spawn(client_id)
	var hero: Node2D = _players.get_node("1")
	_observe(client_hero)
	await _wait(1.5)
	await _act(hero)
	await _wait(4.5)
	for target: Node2D in [hero, client_hero]:
		target.can_take_damage = true
		target.take_damage(2.0)
	_expect(hero.lifepoint == hero.max_lifepoint - 2.0, "degats modifies")
	Input.action_press("move_left")
	await _wait(0.1)
	var before := hero.global_position
	await _wait(0.1)
	_expect(hero.global_position.x < before.x, "commandes bloquees par le coup")
	Input.action_release("move_left")
	await _wait(1.2)
	for target: Node2D in [hero, client_hero]:
		target.can_take_damage = true
		target.take_damage(100.0)
	_expect(hero.is_dead and hero.collision_shape != null, "mort non decidee par l'hote")
	await _wait(1.6)
	_expect(hero._death_animation_done and hero.sprite.visible, "passage en spectateur")
	var at: Vector2 = hero.sprite.global_position
	hero.position += Vector2(1500, 0)
	client_hero.teleport.rpc_id(client_id, client_hero.position + Vector2(1500, 0))
	await _wait(0.5)
	_expect(hero.sprite.global_position.is_equal_approx(at), "le corps suit la camera")
	_check_seen()
	var late_id: int = await multiplayer.peer_connected
	spawner.spawn(late_id)
	await _wait(3.0)

func _client() -> void:
	while _other() == null or _heroes().size() < 2:
		await get_tree().process_frame
	_observe(_other())
	var hero: Node2D = _players.get_node(str(multiplayer.get_unique_id()))
	await _wait(4.5)
	await _act(hero)
	var give_up := Time.get_ticks_msec() + TIMEOUT * 1000.0
	while Time.get_ticks_msec() < give_up and not hero.is_dead:
		await get_tree().process_frame
	await _wait(3.0)
	_expect(hero._death_animation_done, "passage en spectateur")
	_check_seen()
	await _wait(5.0)

# Dash, puis tir d'eau vers l'ouest ; verifie que la balle part toujours a la fin de la mise en joue.
func _act(hero: Node2D) -> void:
	for action: String in ["move_right", "dash"]:
		Input.action_press(action)
	await _wait(0.25)
	for action: String in ["move_right", "dash"]:
		Input.action_release(action)
	await _wait(0.5)
	var shots: Array[int] = []
	if multiplayer.is_server():
		hero.instance_projectile.connect(func(_data: Dictionary) -> void: shots.append(Time.get_ticks_msec()))
	Input.action_press("aim_left")
	Input.action_press("fire_water")
	var start := 0
	while not hero.sprite.animation.begins_with("attack"):
		await get_tree().process_frame
	start = Time.get_ticks_msec()
	await _wait(0.2)
	Input.action_release("fire_water")
	await _wait(0.4)
	if multiplayer.is_server():
		_expect(shots.size() == 1 and absf((shots[0] - start) / 1000.0 - ATTACK_DURATION) < 0.06, "instant de tir modifie : %s ms" % [shots.map(func(shot: int) -> int: return shot - start)])
	Input.action_press("move_right")
	while not hero.weapon.is_water_fire_rate_ready():
		await get_tree().process_frame
	Input.action_press("fire_water")
	await _wait(0.2)
	Input.action_release("fire_water")
	await _wait(0.3)
	Input.action_release("move_right")
	Input.action_release("aim_left")

func _observe(hero: Node2D) -> void:
	var motion: HeroMotion = hero._motion
	var body: ShaderMaterial = hero.sprite.material
	var corpse := Vector2.INF
	var arrival_position := hero.position
	while is_instance_valid(hero) and is_inside_tree():
		var animation := String(hero.sprite.animation)
		if _parameter(body, "stretch", Vector2.ONE).y < 0.5:
			_seen["arrivee"] = true
		if motion._dash_time > 0.0:
			_seen["dash"] = true
			if _world.get_children().any(func(node: Node) -> bool: return node is Sprite2D) or _players.get_children().any(func(node: Node) -> bool: return node is Sprite2D):
				_seen["trainee"] = true
		if animation == "attack-west":
			_seen["mise en joue"] = true
		if motion._kick > 0.0 and AudioManager.find_children("*", "AudioStreamPlayer2D", true, false).any(func(voice: AudioStreamPlayer2D) -> bool: return voice.playing):
			_seen["tir entendu"] = true
		if motion._kick > 0.0 and animation.begins_with("walk"):
			_seen["tir en marchant"] = true
		if animation == "recoil-west" and motion._kick > 0.0:
			_seen["recul"] = true
			if hero.get_children().any(func(node: Node) -> bool: return node is PixelEffect):
				_seen["eclair"] = true
		if hero.lifepoint < hero.max_lifepoint and not hero.is_dead and _parameter(body, "flash", Color.TRANSPARENT).a > 0.0:
			_seen["coup"] = true
			if animation.begins_with("idle") or animation.begins_with("walk"):
				_seen["commandes libres"] = true
		if hero.is_dead and animation.begins_with("death"):
			_seen["mort"] = true
			hero.shown_animation = &"walk-east"
			_seen["paquet de marche en retard ignore"] = hero.sprite.animation.begins_with("death")
			if not corpse.is_finite():
				corpse = hero.sprite.global_position
			if hero.sprite.frame == hero.sprite.sprite_frames.get_frame_count(animation) - 1 and hero.sprite.visible:
				_seen["corps au sol"] = true
				if hero.position.distance_to(arrival_position) > 1000.0 and hero.sprite.global_position.is_equal_approx(corpse):
					_seen["corps reste sur place"] = true
		await get_tree().process_frame

func _parameter(body: ShaderMaterial, parameter: StringName, default: Variant) -> Variant:
	var value: Variant = body.get_shader_parameter(parameter)
	return default if value == null else value

func _check_seen() -> void:
	for event in EXPECTED:
		_expect(_seen.has(event), "jamais vu chez l'autre : " + event)

func _late_client() -> void:
	await _wait(1.0)
	_expect(_heroes().size() == 3, "%d heros au lieu de 3" % _heroes().size())
	for hero: Node2D in _heroes():
		if hero.is_multiplayer_authority():
			_expect(not hero.is_dead and hero.sprite.animation.begins_with("idle"), "son propre heros n'est pas debout")
			continue
		var last: int = hero.sprite.sprite_frames.get_frame_count(hero.sprite.animation) - 1
		_expect(hero.is_dead and hero.sprite.animation.begins_with("death") and hero.sprite.frame == last, "heros %s debout (%s)" % [hero.name, hero.sprite.animation])
		_expect(hero.collision_shape.disabled, "collision du mort active")
