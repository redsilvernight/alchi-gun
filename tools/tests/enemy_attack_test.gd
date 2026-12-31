extends Node

# Usage : bash tools/tests/enemy_attack_test.sh  (sept groupes en parallele, sans interface)

const GROUPS: Dictionary[String, Array] = {
	"melee": ["melee_swarm", "melee_juggernaut"],
	"chaser": ["shield", "splitter", "splitter_shard"],
	"erratic": ["erratic", "erratic_phantom", "erratic_swift"],
	"zone": ["erratic_bomber", "charger"],
	"ranged": ["ranged", "ranged_gunner", "ranged_turret"],
	"far": ["ranged_sniper", "ranged_artillery"],
	"other": ["healer", "mine", "split", "parry", "wall", "low_fps"],
}
const OFFSETS: Dictionary[String, float] = {
	"melee_swarm": 70.0, "melee_juggernaut": 140.0, "shield": 100.0, "splitter": 100.0, "splitter_shard": 74.0,
	"erratic": 100.0, "erratic_bomber": 65.0, "erratic_phantom": 110.0, "erratic_swift": 130.0, "charger": 200.0,
	"ranged": 260.0, "ranged_gunner": 160.0, "ranged_sniper": 450.0, "ranged_turret": 260.0, "ranged_artillery": 420.0,
}
const EDGE := 0.96
const TIMEOUT := 6.0

class FakeGame:
	extends Node2D
	var shots: Array[Dictionary] = []
	var splits := 0
	func _ready() -> void:
		add_to_group("Game")
	func request_enemy_projectile(data: Dictionary) -> void:
		shots.append(data)
		var bullet: Bullet = (load(data["scene_path"]) as PackedScene).instantiate()
		bullet.setup(data["damage"], data["speed"], data["lifetime"], data["trajectory"])
		add_child(bullet)
		bullet.launch(data["from_position"], data["direction"])
	func request_currency_drop(_at: Vector2, _amount: int) -> void:
		pass
	func request_enemy_split(_path: String, _at: Vector2, count: int, _radius: float, _room: Room) -> void:
		splits += count

var _failures := 0
var _world: FakeGame
var _player: Node2D

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	_world = FakeGame.new()
	get_tree().root.add_child(_world)
	get_tree().current_scene = _world
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	_player.name = "1"
	_world.add_child(_player)
	var group: String = OS.get_cmdline_user_args()[0]
	for enemy_name: String in GROUPS[group]:
		if has_method("_test_" + enemy_name):
			await call("_test_" + enemy_name)
		else:
			await _test_announced(enemy_name)
			await _test_cancel(enemy_name)
			await _test_death_and_removal(enemy_name)
	print("RESULTAT %s : %s" % [group, "OK" if _failures == 0 else "%d echec(s)" % _failures])
	get_tree().quit(_failures)

func _check(condition: bool, label: String) -> void:
	print("%s %s" % ["OK   " if condition else "ECHEC", label])
	if not condition:
		_failures += 1

func _reset_player() -> void:
	_player.position = Vector2.ZERO
	_player.damage_timer.stop()
	_player.lifepoint = _player.max_lifepoint
	_player.can_take_damage = true

func _spawn(enemy_name: String, offset: Vector2) -> Node2D:
	_reset_player()
	_world.shots.clear()
	for node in _world.get_children():
		if node is Bullet:
			node.free()
	var enemy: Node2D = (load("res://scenes/enemies/enemy_%s.tscn" % enemy_name) as PackedScene).instantiate()
	enemy.position = offset
	_world.add_child(enemy)
	enemy._rpc_reveal()
	return enemy

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout

func _until(condition: Callable, timeout := TIMEOUT) -> bool:
	for tick in roundi(timeout * Engine.physics_ticks_per_second):
		if condition.call():
			return true
		await get_tree().physics_frame
	return false

func _lost() -> float:
	return _player.max_lifepoint - _player.lifepoint

func _alerts() -> int:
	return get_tree().get_nodes_in_group(PixelEffect.ALERTS).filter(func(node: Node) -> bool: return not node.is_queued_for_deletion()).size()

func _start(enemy_name: String, offset: Vector2) -> Node2D:
	var enemy := _spawn(enemy_name, offset)
	enemy.active = true
	if enemy._strike is AimedShot:
		enemy.fire_cooldown = enemy._strike.duration() + 0.3
	_check(await _until(func() -> bool: return enemy._strike.is_striking()), "%s : attaque lancee a %d px" % [enemy_name, offset.length()])
	return enemy

func _reach_windup(strike: AnnouncedAttack, ratio: float) -> void:
	await _until(func() -> bool: return strike._time >= strike.windup * ratio)

func _test_announced(enemy_name: String) -> void:
	for side: Vector2 in [Vector2.RIGHT, Vector2.UP]:
		var flatten := MeleeStrikeVfx.GROUND_RATIO if enemy_name == "erratic_bomber" and side == Vector2.UP else 1.0
		var enemy := await _start(enemy_name, side * OFFSETS[enemy_name] * flatten)
		var strike: AnnouncedAttack = enemy._strike
		_check(strike.windup >= 0.35 and strike.windup <= 0.8, "%s : elan de %.2f s" % [enemy_name, strike.windup])
		var is_zoned := enemy_name in ["melee_juggernaut", "erratic_bomber", "charger"]
		_check(not is_zoned or _alerts() == 1, "%s : zone affichee des l'elan" % enemy_name)
		var early := false
		while strike.is_striking() and strike._time < strike.windup - 0.02:
			early = early or _lost() > 0.0 or not _world.shots.is_empty()
			await get_tree().physics_frame
		_check(not early, "%s : ni degat ni tir pendant l'elan" % enemy_name)
		if enemy_name == "ranged_artillery":
			await _until(func() -> bool: return _alerts() == 1, 0.2)
			_check(_alerts() == 1 and _lost() == 0.0, "%s : zone affichee avant la chute" % enemy_name)
		elif strike is AimedShot:
			await _until(func() -> bool: return _world.shots.size() == strike.shot_count, 1.0)
			_check(_world.shots.size() == strike.shot_count and _world.shots[0]["direction"].dot(enemy.position.direction_to(Vector2.ZERO)) > 0.99, "%s : %d tir(s) dans l'axe vise" % [enemy_name, strike.shot_count])
		await _until(func() -> bool: return _lost() > 0.0, 2.5)
		_check(is_equal_approx(_lost(), enemy.damage), "%s : %.0f degats au joueur immobile (%s)" % [enemy_name, enemy.damage, side])
		enemy.free()
	if enemy_name in ["melee_juggernaut", "erratic_bomber", "ranged_artillery", "charger"]:
		await _test_zone_edges(enemy_name)

func _test_zone_edges(enemy_name: String) -> void:
	var player_mask: int = _player.collision_mask
	_player.collision_mask = 0
	for spot: Array in [[Vector2.UP, EDGE], [Vector2.UP, 2.0 - EDGE], [Vector2.LEFT, EDGE], [Vector2.LEFT, 2.0 - EDGE]]:
		var enemy := await _start(enemy_name, Vector2.RIGHT * OFFSETS[enemy_name])
		if enemy_name == "ranged_artillery":
			await _until(func() -> bool: return _alerts() == 1)
		else:
			await _reach_windup(enemy._strike, 0.8)
		var alert: Node2D = get_tree().get_nodes_in_group(PixelEffect.ALERTS)[0]
		var end: Vector2 = alert.current_end() if alert is GroundZone else alert.global_position
		var radius: float = alert._radius if alert is GroundZone else alert._alert_radius
		_player.position = end - AnnouncedAttack.GROUND_OFFSET + spot[0] * spot[1] * radius * Vector2(1.0, MeleeStrikeVfx.GROUND_RATIO)
		var is_warned: bool = alert.warns_at(_player.position + AnnouncedAttack.GROUND_OFFSET)
		await _until(func() -> bool: return _alerts() == 0, 2.5)
		await _wait(0.1)
		_check(is_warned == (spot[1] < 1.0) and (_lost() > 0.0) == is_warned, "%s : %s de la zone affichee, %s" % [enemy_name, "au bord" if is_warned else "hors", "touche" if is_warned else "indemne"])
		enemy.free()
	_player.collision_mask = player_mask

func _check_rest(enemy_name: String, enemy: Node2D, reason: String) -> void:
	var strike: AnnouncedAttack = enemy._strike
	_check(not strike.is_striking() and _alerts() == 0 and not (is_instance_valid(strike._warning) and not strike._warning.is_queued_for_deletion()), "%s : %s, attaque et alerte retirees" % [enemy_name, reason])
	_check(strike._warning_voice == null, "%s : %s, son d'annonce coupe" % [enemy_name, reason])
	_check(strike._sprite.position == strike._rest_position and strike._sprite.scale == strike._rest_scale and strike._sprite.self_modulate.a == 1.0 and enemy.sprite.material.get_shader_parameter("tint") == Color.TRANSPARENT, "%s : %s, pose de repos" % [enemy_name, reason])

func _test_cancel(enemy_name: String) -> void:
	var offset := Vector2.RIGHT * OFFSETS[enemy_name]
	var enemy := await _start(enemy_name, offset)
	await _reach_windup(enemy._strike, 0.7)
	enemy.apply_pull(offset * 4.0, 600.0, 1.2)
	await _until(func() -> bool: return not enemy._strike.is_striking(), 0.1)
	_check_rest(enemy_name, enemy, "attiree")
	await _wait(1.0)
	_check(_lost() == 0.0 and _world.shots.is_empty(), "%s : attiree, aucun degat" % enemy_name)
	enemy.free()
	enemy = await _start(enemy_name, offset)
	await _reach_windup(enemy._strike, 0.5)
	enemy.active = false
	await _until(func() -> bool: return not enemy._strike.is_striking(), 0.1)
	_check_rest(enemy_name, enemy, "desactivee")
	enemy.free()

func _test_death_and_removal(enemy_name: String) -> void:
	var enemy := await _start(enemy_name, Vector2.RIGHT * OFFSETS[enemy_name])
	await _reach_windup(enemy._strike, 0.6)
	var voice: AudioStreamPlayer2D = enemy._strike._warning_voice
	var stream: AudioStream = enemy._strike._warning_stream
	enemy._update_health(enemy.max_lifepoint, 0.0)
	enemy.kill()
	await get_tree().process_frame
	_check(voice == null or not voice.playing or voice.stream != stream, "%s : morte pendant l'elan, son d'annonce coupe" % enemy_name)
	_check(_alerts() == 0 and not enemy.sprite.visible, "%s : morte pendant l'elan, alerte retiree" % enemy_name)
	await _wait(1.0)
	_check(_lost() == 0.0 and _world.shots.is_empty() and not is_instance_valid(enemy), "%s : morte pendant l'elan, aucun degat" % enemy_name)
	enemy = await _start(enemy_name, Vector2.RIGHT * OFFSETS[enemy_name])
	await _reach_windup(enemy._strike, 0.5)
	enemy.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(_alerts() == 0 and _world.get_children().filter(func(node: Node) -> bool: return node is PixelEffect and node._duration == INF).is_empty(), "%s : retiree de la salle, aucune alerte restante" % enemy_name)

func _test_healer() -> void:
	for ends_early: bool in [false, true]:
		var healer := _spawn("healer", Vector2(700, 0))
		var ally := (load("res://scenes/enemies/enemy_melee.tscn") as PackedScene).instantiate()
		ally.position = Vector2(850, 0)
		_world.add_child(ally)
		ally._rpc_reveal()
		ally.lifepoint = 1.0
		healer.active = true
		_check(await _until(func() -> bool: return healer._strike.is_striking()), "healer : canalisation lancee")
		_check(is_instance_valid(healer._strike._warning), "healer : flux visible")
		await _reach_windup(healer._strike, 0.9)
		_check(ally.lifepoint == 1.0, "healer : aucun soin avant la fin du flux")
		if ends_early:
			ally._update_health(ally.max_lifepoint, 0.0)
			await _wait(0.1)
			_check_rest("healer", healer, "cible morte")
		else:
			await _wait(0.2)
			_check(ally.lifepoint == 1.0 + healer.heal_amount, "healer : %d points rendus" % healer.heal_amount)
			await _until(func() -> bool: return healer._strike.is_striking())
			healer.apply_pull(Vector2(1500, 0), 100.0, 0.3)
			await _until(func() -> bool: return not healer._strike.is_striking(), 0.1)
			_check_rest("healer", healer, "attiree")
		healer.free()
		ally.free()

func _test_mine() -> void:
	for spot: Array in [[Vector2(135, 0), true], [Vector2(150, 0), false], [Vector2(0, 80), true], [Vector2(0, -90), false]]:
		var mine := _spawn("mine", Vector2(900, 0))
		mine.take_damage(1.0)
		await _wait(mine.arming_duration * 0.6)
		_check(_alerts() == 1 and _lost() == 0.0 and is_instance_valid(mine), "mine : rayon affiche pendant l'armement")
		_player.position = mine.position + mine.GROUND_POINT - AnnouncedAttack.GROUND_OFFSET + spot[0]
		await _wait(mine.arming_duration * 0.4 + 0.1)
		_check((_lost() > 0.0) == spot[1] and not is_instance_valid(mine), "mine : %s du rayon, %s" % ["dans" if spot[1] else "hors", "touche" if spot[1] else "indemne"])
	var trap := _spawn("mine", Vector2(60, 40))
	_check(await _until(func() -> bool: return trap._is_armed, 0.5), "mine : armee a l'approche")
	trap.free()
	await get_tree().process_frame
	_check(_alerts() == 0, "mine : retiree de la salle, aucune alerte restante")

func _test_split() -> void:
	var splitter := await _start("splitter", Vector2(100, 0))
	splitter.take_damage(splitter.max_lifepoint * 0.6)
	_check(not splitter._strike.is_striking() and splitter._has_split and _world.splits == 0, "splitter : gonfle avant de se scinder, frappe annulee")
	await _wait(0.4)
	_check(splitter.sprite.scale.x > splitter._strike._rest_scale.x * 1.15 and _lost() == 0.0, "splitter : corps gonfle")
	await _wait(0.6)
	_check(_world.splits == 2 and not is_instance_valid(splitter), "splitter : scinde en %d" % _world.splits)

func _test_parry() -> void:
	var shield := await _start("shield", Vector2(100, 0))
	await _until(func() -> bool: return not shield._strike.is_striking())
	_reset_player()
	var life: float = shield.lifepoint
	shield.take_damage(5.0)
	_check(shield.lifepoint == life and _world.get_children().any(func(node: Node) -> bool: return node is PixelEffect), "shield : coup de face pare, arc visible")
	_check(await _until(func() -> bool: return shield._strike.is_striking(), 0.1), "shield : la parade declenche le contre")
	_player.position = Vector2(200, 0)
	shield.take_damage(5.0)
	_check(shield.lifepoint < life, "shield : vulnerable de dos pendant le contre")
	shield.free()

func _test_wall() -> void:
	var wall := StaticBody2D.new()
	var collision := CollisionShape2D.new()
	collision.shape = RectangleShape2D.new()
	collision.shape.size = Vector2(40, 600)
	wall.collision_layer = 8
	wall.add_child(collision)
	wall.position = Vector2(-120, 0)
	_world.add_child(wall)
	var charger := await _start("charger", Vector2(120, 0))
	var strike: ChargeDash = charger._strike
	_check(strike._hits_wall and strike._to.x > -100.0, "charger : couloir arrete au mur")
	await _until(func() -> bool: return strike._has_stopped)
	_check(charger.position.x > -100.0 and is_equal_approx(_lost(), charger.damage), "charger : choc au mur, sans le traverser")
	charger.free()
	charger = await _start("charger", Vector2(-85, 0))
	await _until(func() -> bool: return strike == null or _lost() > 0.0, 2.0)
	charger.free()
	wall.free()

func _test_low_fps() -> void:
	var reached: Array[float] = []
	for fps: int in [0, 12]:
		Engine.max_fps = fps
		var charger := await _start("charger", Vector2(250, 0))
		var start := Engine.get_physics_frames()
		await _until(func() -> bool: return charger._strike._has_arrived)
		reached.append(charger.position.x)
		reached.append(float(Engine.get_physics_frames() - start) / Engine.physics_ticks_per_second)
		_check(is_equal_approx(_lost(), charger.damage), "charger : meme degat a %s images/s" % ("60" if fps == 0 else str(fps)))
		charger.free()
	Engine.max_fps = 0
	_check(is_equal_approx(reached[0], reached[2]) and absf(reached[1] - reached[3]) < 0.1, "charger : meme distance et meme duree a 12 images/s (%.2f s et %.2f s)" % [reached[1], reached[3]])
