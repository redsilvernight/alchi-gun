extends Node

# Usage : bash tools/tests/mixture_net_test.sh  (un hote, un client et un client tardif ENet dans scenes/game.tscn, sans interface)

const PORT: int = 47829
const TIMEOUT: float = 75.0
const GOODBYE_TIMEOUT: float = 15.0
const READY_TIMEOUT: float = 30.0
const SHOTS_PER_MIXTURE: int = 4
const MIXTURES: Array = [["huile_enflammee"], ["braise"], ["coulee_de_lave", "coulee_de_lave", "coulee_de_lave", "brume_polaire", "brume_polaire"], ["gel_eternel"], ["bile_de_vitriol"], ["etincelle_vive"], ["eclat_meteore"], ["seve_de_vie"], ["bille_rebondissante"], ["noyau_gravitationnel"]]
const RECIPE: Array[String] = ["res://resources/Ingredients/braise.tres"]
const ENEMY: Dictionary = {"scene_path": "res://scenes/enemies/enemy_melee.tscn", "position": Vector2(930, 480)}

var _game: Node
var _enemy: EnemyBase
var _has_heard_loop: bool = false
var _known_statuses: Dictionary[MixtureSignature, bool] = {}
var _seen: Dictionary[String, int] = {}
var _failures: PackedStringArray = []
var _announced_health: float = 0.0
var _announced_events: Dictionary = {}
var _is_client_ready: bool = false

func _ready() -> void:
	var is_host: bool = OS.get_cmdline_user_args().has("host")
	_game = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	var is_late: bool = OS.get_cmdline_user_args().has("late")
	if is_late:
		await get_tree().create_timer(12.0).timeout
	var peer := ENetMultiplayerPeer.new()
	if is_host:
		peer.create_server(PORT)
	else:
		peer.create_client("127.0.0.1", PORT)
	multiplayer.multiplayer_peer = peer
	await (multiplayer.peer_connected if is_host else multiplayer.connected_to_server)
	if is_late:
		get_tree().root.add_child(_game)
	else:
		if not is_host:
			await get_tree().create_timer(0.5).timeout
		get_tree().root.add_child.call_deferred(_game)
		await _game.ready
	get_tree().current_scene = _game
	_game.child_entered_tree.connect(_on_effect_added.bind(is_host))
	if is_host:
		await _host()
	elif is_late:
		await _late()
	else:
		await _client()
	get_tree().quit(mini(_failures.size(), 1))

func _effect(names: Array) -> ImpactEffect:
	var ingredients: Array[Ingredient] = []
	for ingredient_name in names:
		ingredients.append(load(Ingredient.DIR + ingredient_name + ".tres"))
	return MixtureToEffect.convertir(AlchemyResolver.resoudre(ingredients))

func _host() -> void:
	while not _game.players.has_node("1"):
		await get_tree().process_frame
	_enemy = _game.enemy_spawner.spawn(ENEMY)
	_enemy.max_lifepoint = 1000.0
	_enemy.lifepoint = 1000.0
	_enemy._rpc_reveal.rpc()
	var ready_limit: int = Time.get_ticks_msec() + int(READY_TIMEOUT * 1000.0)
	while not _is_client_ready and Time.get_ticks_msec() < ready_limit:
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	var damage_of: Dictionary[String, float] = {}
	var weapon: Weapon = _game.players.get_node("1").weapon
	weapon.mixture_impact_effect = _effect(["braise"])
	weapon.set_mixture_ingredients_networked(RECIPE)
	for names in MIXTURES:
		for i in SHOTS_PER_MIXTURE:
			var effect: ImpactEffect = _effect(names)
			weapon._fire_bullet(1.0, 420.0, weapon.global_position.direction_to(_enemy.global_position), Bullet.TrajectoryType.LINEAR, effect, Weapon.MIXTURE_BULLET_SCENE)
			damage_of[names[0]] = effect.effets.reduce(func(sum: float, sub: ImpactEffect) -> float: return sum + (sub.damage if "damage" in sub else 0.0), 1.0)
			await get_tree().create_timer(1.0).timeout
	await get_tree().create_timer(8.0).timeout
	# Un tir touche deux fois un ennemi (CollisionArea et Hurtbox), comme sur main : on compte les impacts.
	var expected: float = 1000.0
	for id in damage_of:
		expected -= damage_of[id] * _seen.get("impact " + id, 0)
	print("HOTE vie de l'ennemi %.2f, attendue %.2f" % [_enemy.lifepoint, expected])
	if not is_equal_approx(_enemy.lifepoint, expected):
		_failures.append("degats de l'hote")
	if weapon.mixture_ingredient_paths != RECIPE:
		_failures.append("recette imposee par un client")
		print("HOTE ECHEC : recette imposee par un client")
	_announce_result.rpc(_enemy.lifepoint, _seen)
	# Chaque client part apres son verdict : partir avant lui detruirait les noeuds qu'il controle.
	var give_up: int = Time.get_ticks_msec() + int(GOODBYE_TIMEOUT * 1000.0)
	while not multiplayer.get_peers().is_empty() and Time.get_ticks_msec() < give_up:
		await get_tree().process_frame
	if not multiplayer.get_peers().is_empty():
		_failures.append("client encore present")
	print("HOTE %s %s" % ["OK" if _failures.is_empty() else "ECHEC", _failures])

@rpc("any_peer", "reliable")
func _report_ready() -> void:
	_is_client_ready = true

@rpc("authority", "reliable")
func _announce_result(p_lifepoint: float, events: Dictionary) -> void:
	_announced_events = events
	_announced_health = p_lifepoint

func _client() -> void:
	(func() -> void:
		await get_tree().create_timer(6.0).timeout
		_game.players.get_node("1").weapon.set_mixture_ingredients_networked([] as Array[String])).call()
	var start: int = Time.get_ticks_msec()
	var known_health: Array[float] = [0.0]
	while _announced_health == 0.0 and Time.get_ticks_msec() - start < TIMEOUT * 1000.0:
		await get_tree().process_frame
		if _enemy == null:
			for enemy in _game.ennemis.get_children():
				if enemy.global_position.distance_to(ENEMY["position"]) < 5.0:
					_enemy = enemy
					known_health[0] = _enemy.lifepoint
					_report_ready.rpc_id(1)
					_enemy.health_changed.connect(func(_max: float, current: float) -> void: known_health[0] = current)
			continue
		if _enemy.lifepoint != known_health[0]:
			_failures.append("vie changee sans message de l'hote")
		for type in MixtureFamilyStyle.PATHS.size():
			# Le soin se voit sur le tireur, les autres statuts sur la cible.
			var bearer: Node = _game.players.get_node("1") if type == Ingredient.TypeAlchimie.SOIN else _enemy
			var status: MixtureStatusVfx = bearer.get_node_or_null("MixtureStatus%d" % type)
			if status != null:
				_seen_status(status.signature)
				_has_heard_loop = _has_heard_loop or status._loop != null
	for names in MIXTURES:
		var id: String = names[0]
		_expect("tir " + id, SHOTS_PER_MIXTURE)
		_expect("projectile " + id, SHOTS_PER_MIXTURE)
		_expect("statut " + id, 0 if id == "bille_rebondissante" else 1)
		if _effect(names).effets.any(func(sub: ImpactEffect) -> bool: return sub.get_radius() > 0.0):
			_expect("zone " + id, SHOTS_PER_MIXTURE)
		_expect("impact " + id, SHOTS_PER_MIXTURE)
	_expect("anneau de glace", SHOTS_PER_MIXTURE)
	for event in _announced_events:
		if _announced_events[event] != _seen.get(event, 0):
			_failures.append("%s : %d chez l'hote, %d chez le client" % [event, _announced_events[event], _seen.get(event, 0)])
	if not _has_heard_loop or get_tree().get_node_count_in_group("sfx_loop_status_feu_loop") > 0:
		_failures.append("boucle de statut absente ou restee")
	var known_effect: ImpactEffect = _game.players.get_node("1").weapon.mixture_impact_effect
	if known_effect == null or known_effect.get_signature().style.fire_sfx != "fire_mixture_feu":
		_failures.append("son de tir de la mixture inconnu du client")
	if _enemy == null or not is_equal_approx(_enemy.lifepoint, _announced_health):
		_failures.append("vie differente de l'hote")
	_check_intruder()
	print("CLIENT voit : %s" % _seen)
	print("CLIENT %s %s" % ["OK" if _failures.is_empty() else "ECHEC", _failures])

# Un client ne peut pas imposer de recette aux autres : l'hote garde la sienne (verifiee dans _host).
func _check_intruder() -> void:
	var weapon: Weapon = _game.players.get_node("1").weapon
	if weapon.mixture_ingredient_paths != RECIPE:
		_failures.append("recette de l'hote changee")

func _late() -> void:
	var start: int = Time.get_ticks_msec()
	var recipe: Array[String] = []
	while recipe != RECIPE and Time.get_ticks_msec() - start < 8000:
		await get_tree().process_frame
		if _game.players.has_node("1"):
			recipe = _game.players.get_node("1").weapon.mixture_ingredient_paths
	if recipe != RECIPE:
		_failures.append("recette inconnue")
	elif _game.players.get_node("1").weapon.mixture_impact_effect.get_signature() != MixtureSignature.of(0, PackedStringArray(["braise"])):
		_failures.append("signature de la recette inconnue")
	print("CLIENT TARDIF %s %s" % ["OK" if _failures.is_empty() else "ECHEC", _failures])

func _expect(event: String, minimum: int) -> void:
	if _seen.get(event, 0) < minimum:
		_failures.append("%s : %d vus, %d au moins attendus" % [event, _seen.get(event, 0), minimum])

func _on_effect_added(node: Node, is_host: bool) -> void:
	await get_tree().process_frame
	if not is_instance_valid(node):
		return
	if node is Timer:
		if not is_host:
			_failures.append("minuterie de degats chez le client")
	elif node is MixtureProjectileVfx:
		_mark("projectile", node.signature)
	elif node is MixtureZoneVfx:
		_mark("zone", node._signature)
	elif node is MixtureImpactVfx and node._is_muzzle:
		_mark("tir", node.signature)
	elif node is MixtureImpactVfx and node._burst_visible:
		_mark("impact", node.signature)
	elif node is MixtureAccentRingVfx and node.signature.type == Ingredient.TypeAlchimie.GLACE:
		_count("anneau de glace")

func _seen_status(signature: MixtureSignature) -> void:
	if not _known_statuses.has(signature):
		_known_statuses[signature] = true
		_mark("statut", signature)

func _mark(part: String, signature: MixtureSignature) -> void:
	for names in MIXTURES:
		if signature == MixtureSignature.of(Ingredient.from_id(names[0]).type_alchimie, PackedStringArray([names[0]])):
			_count("%s %s" % [part, names[0]])
			return
	_failures.append("%s : signature inconnue (type %d)" % [part, signature.type])

func _count(event: String) -> void:
	_seen[event] = _seen.get(event, 0) + 1
