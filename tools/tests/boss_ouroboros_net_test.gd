extends SceneTree

# Usage : bash tools/tests/boss_ouroboros_net_test.sh  (un hote, un client et trois clients tardifs ENet, un par phase, en pleine attaque)

const BOSS := "res://scenes/enemies/boss_03.tscn"
const FLAGS := "user://boss_ouroboros_net_%s_%s"
const RENDEZVOUS_TIMEOUT := 60.0
const PORT := 47837
const TIMEOUT := 90.0
const REST_ACTIONS: Array[StringName] = [&"recover", &"exposed"]
const HOST_NOTES_AT := 0.35
const CLIENT_READS_AT := 0.6
const JOIN_ACTIONS: Array[StringName] = [&"constrict", &"bite_windup", &"spit"]
const EXPECTED: Array[String] = [
	"entree par la flaque", "anneau referme", "etreinte annoncee", "corps en mur", "degats repliques", "morsure annoncee", "gueule ouverte", "crachat annonce",
	"mercure au sol", "deux serpents", "reunion", "carapace eclatee", "noyau a nu", "mort animee", "aucune zone apres la mort", "corps brise", "boss libere",
	"entree, scission, rupture et mort entendues une fois", "memes sons que l'hote",
]
const EXPECTED_LATE: Array[String] = ["boss visible", "action en cours", "corps en place a l'arrivee", "attaque deja annoncee", "corps en place au repos", "mort animee", "boss libere", "mort entendue une fois"]

var _world: Node2D
var _player: Node2D
var _seen: Dictionary[String, bool] = {}
var _role := ""
var _run_id := ""
var _worst_rest := 0.0
var _rests := 0
var _previous_time := 0.0
var _plays: Dictionary[String, int] = {}
var _played_at := {}

func _initialize() -> void:
	_role = OS.get_cmdline_user_args()[0]
	_run_id = OS.get_cmdline_user_args()[-1]
	_run.call_deferred()
	process_frame.connect(_count_plays)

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
	var is_late := _role.begins_with("late")
	if is_late:
		load("res://scenes/player.tscn")
		load(BOSS)
		_raise("ready" + _role)
		await _wait_for("join" + _role)
	var peer := ENetMultiplayerPeer.new()
	if _role == "host":
		peer.create_server(PORT)
	else:
		peer.create_client("127.0.0.1", PORT)
	root.multiplayer.multiplayer_peer = peer
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	_player.name = "1"
	_player.position = Vector2(672, 430)
	_world.add_child(_player)
	if _role == "host":
		var is_ready := await _host(enemies)
		for flag: String in ["body", "rest", "plays"] + ["late1", "late2", "late3"].map(func(late: String) -> String: return "ready" + late) + ["late1", "late2", "late3"].map(func(late: String) -> String: return "join" + late) + ["late1", "late2", "late3"].map(func(late: String) -> String: return "received" + late):
			DirAccess.remove_absolute(FLAGS % [flag, _run_id])
		quit(0 if is_ready else 1)
		return
	var expected := EXPECTED_LATE if is_late else EXPECTED
	await _watch(enemies, is_late)
	if _plays.get("boss_ouroboros_death") == 1:
		_mark("mort entendue une fois")
	if ["intro", "split", "phase", "death"].all(func(key: String) -> bool: return _plays.get("boss_ouroboros_" + key) == 1):
		_mark("entree, scission, rupture et mort entendues une fois")
	if _plays == _read("plays"):
		_mark("memes sons que l'hote")
	print("%s sons : %s" % [_role, _plays])
	for event in expected:
		if not _seen.has(event):
			print("%s manque : %s" % [_role, event])
	var is_ok := expected.all(func(event: String) -> bool: return _seen.has(event)) and _worst_rest < 12.0
	print("%s %s (%d/%d), %d repos compares, ecart le plus grand %.1f unites" % [_role, "OK" if is_ok else "ECHEC", expected.filter(func(event: String) -> bool: return _seen.has(event)).size(), expected.size(), _rests, _worst_rest])
	quit(0 if is_ok else 1)

func _count_plays() -> void:
	var played: Dictionary = root.get_node("AudioManager")._last_played_at
	for key: String in played:
		if key.begins_with("boss_") and played[key] != _played_at.get(key):
			_played_at[key] = played[key]
			_plays[key] = _plays.get(key, 0) + 1

func _raise(flag: String, content: Variant = null) -> void:
	var file := FileAccess.open(FLAGS % [flag, _run_id], FileAccess.WRITE)
	file.store_var(content)
	file.close()

func _read(flag: String) -> Variant:
	var file := FileAccess.open(FLAGS % [flag, _run_id], FileAccess.READ)
	return file.get_var() if file != null else null

func _wait_for(flag: String) -> bool:
	var start := Time.get_ticks_msec()
	while not FileAccess.file_exists(FLAGS % [flag, _run_id]):
		if Time.get_ticks_msec() - start > RENDEZVOUS_TIMEOUT * 1000.0:
			print("%s attend en vain : %s" % [_role, flag])
			return false
		await process_frame
	return true

func _grounds(boss: Node2D, bodies: int) -> PackedVector2Array:
	var grounds := PackedVector2Array()
	for body: RefCounted in boss._bodies.slice(0, bodies):
		for piece: Node2D in body.pieces:
			grounds.append(piece.ground)
	return grounds

# Le jeu de l'hote est fige jusqu'a ce que le client tardif ait recu le boss.
func _welcome(boss: Node2D, late: String) -> bool:
	paused = true
	_raise("body", _grounds(boss, 2))
	_raise("join" + late)
	var has_received := await _wait_for("received" + late)
	print("host : %s arrive en phase %d, action %s, %d zones" % [late, boss.phase, boss.action, get_nodes_in_group(&"Alerts").size()])
	paused = false
	return has_received

func _host(enemies: Node2D) -> bool:
	await root.multiplayer.peer_connected
	var is_ready := true
	for late: String in ["late1", "late2", "late3"]:
		is_ready = await _wait_for("ready" + late) and is_ready
	await create_timer(0.5).timeout
	var boss: Node2D = (load(BOSS) as PackedScene).instantiate()
	boss.position = Vector2(672, 428)
	enemies.add_child(boss, true)
	boss._rpc_reveal.rpc()
	physics_frame.connect(_note_rest.bind(boss))
	await create_timer(1.0).timeout
	boss.active = true
	for step in 3:
		await _until(func() -> bool: return boss.action == JOIN_ACTIONS[step] and boss._action_time > 0.3)
		is_ready = await _welcome(boss, "late%d" % (step + 1)) and is_ready
		await _until(func() -> bool: return boss.action in REST_ACTIONS and boss._action_time > 0.75)
		if step == 0:
			await _until(func() -> bool: return boss.action == &"spit")
			await _until(func() -> bool: return boss.action == &"walk")
		_player.lifepoint = _player.max_lifepoint
		if step < 2:
			boss.take_damage(boss.lifepoint - boss.max_lifepoint * boss.phase_thresholds[step])
	await _until(func() -> bool: return boss.action == &"bite_windup" and boss._action_time > 0.2)
	boss.take_damage(boss.lifepoint)
	await create_timer(0.5).timeout
	_raise("plays", _plays)
	await create_timer(3.0).timeout
	print("host fini")
	return is_ready

func _until(condition: Callable) -> void:
	while not condition.call():
		_player.lifepoint = maxf(_player.lifepoint, 15.0)
		await physics_frame

# Au repos la premiere moitie est immobile : sa forme doit etre la meme chez tous.
func _note_rest(boss: Variant) -> void:
	if is_instance_valid(boss) and boss.action in REST_ACTIONS and boss._action_time >= HOST_NOTES_AT and boss._action_time < HOST_NOTES_AT + 0.02 and boss._bodies.size() == 1:
		_raise("rest", [boss.phase, _grounds(boss, 1)])

func _compare_rest(boss: Node2D) -> void:
	var time: float = boss._action_time
	if boss.action in REST_ACTIONS and _previous_time < CLIENT_READS_AT and time >= CLIENT_READS_AT and boss._bodies.size() == 1:
		var noted: Variant = _read("rest")
		if noted != null and noted[0] == boss.phase:
			var mine := _grounds(boss, 1)
			for i in mine.size():
				_worst_rest = maxf(_worst_rest, mine[i].distance_to(noted[1][i]))
			_rests += 1
			_mark("corps en place au repos")
	_previous_time = time

func _watch(enemies: Node2D, is_late: bool) -> void:
	var start := Time.get_ticks_msec()
	var has_joined := false
	while Time.get_ticks_msec() - start < TIMEOUT * 1000.0 and not _seen.has("boss libere"):
		await process_frame
		var boss: Node2D = enemies.get_node_or_null("Boss03")
		if boss == null:
			if _seen.has("mort animee"):
				_mark("boss libere")
			continue
		var alerts := get_nodes_in_group(&"Alerts").filter(func(node: Node) -> bool: return not node.is_queued_for_deletion())
		if is_late and not has_joined:
			if boss.phase >= 1 and boss._bodies[0].path.points.size() > 10:
				has_joined = true
				var expected: PackedVector2Array = _read("body")
				var mine := _grounds(boss, 2)
				var gap := 0.0
				for i in mini(mine.size(), expected.size()):
					gap = maxf(gap, mine[i].distance_to(expected[i]))
				print("%s : corps recu a %.0f unites pres, action %s" % [_role, gap, boss.action])
				if mine.size() == expected.size() and gap < 60.0:
					_mark("corps en place a l'arrivee")
			continue
		if is_late and not _seen.has("attaque deja annoncee") and not alerts.is_empty():
			_mark("attaque deja annoncee")
			_raise("received" + _role)
		if boss.visible:
			_mark("boss visible")
		if is_finite(boss._action_duration):
			_mark("action en cours")
		_compare_rest(boss)
		_watch_events(boss, enemies, alerts)

func _watch_events(boss: Node2D, enemies: Node2D, alerts: Array) -> void:
	var head := String(boss._pool[0].animation)
	if boss.action == &"intro" and boss._puddle.visible and not boss._pool[8].visible:
		_mark("entree par la flaque")
	if boss.action == &"intro" and head.begins_with("mord") and boss._pool[0].ground.distance_to(boss._bodies[0].pieces[-1].ground) < 280.0:
		_mark("anneau referme")
	if boss.action == &"constrict" and is_instance_valid(boss._ring_zone):
		_mark("etreinte annoncee")
	if boss.collision_layer != 0 and boss._solids.any(func(shape: CollisionShape2D) -> bool: return not shape.disabled):
		_mark("corps en mur")
	if _player.lifepoint < _player.max_lifepoint:
		_mark("degats repliques")
	if boss.action == &"bite_windup" and not alerts.is_empty():
		_mark("morsure annoncee")
	if boss.action == &"bite_windup" and boss._pool.any(func(piece: AnimatedSprite2D) -> bool: return String(piece.animation).begins_with("ouvre")):
		_mark("gueule ouverte")
	if boss.action == &"spit" and alerts.size() >= 2:
		_mark("crachat annonce")
	if alerts.any(func(zone: Node2D) -> bool: return zone.is_burning() and zone._material.get_shader_parameter("mercury")):
		_mark("mercure au sol")
	if boss.phase == 2 and boss._bodies.size() == 2 and boss._pool[15].visible:
		_mark("deux serpents")
	if boss.phase == 3 and boss._bodies.size() == 1 and not boss._pool[15].visible:
		_mark("reunion")
	if boss.phase == 3 and head.begins_with("brisee") and String(boss._pool[3].animation).begins_with("a_nu"):
		_mark("carapace eclatee")
	if boss.action == &"exposed" and boss._core.visible:
		_mark("noyau a nu")
	if boss.is_dead and boss._pool.any(func(piece: AnimatedSprite2D) -> bool: return String(piece.animation).begins_with("eclate")):
		_mark("mort animee")
		if alerts.is_empty():
			_mark("aucune zone apres la mort")
	if enemies.get_children().any(func(node: Node) -> bool: return node is SpriteShatter):
		_mark("corps brise")

func _mark(event: String) -> void:
	_seen[event] = true
