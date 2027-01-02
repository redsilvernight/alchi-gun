extends SceneTree

# Usage : godot --headless --path . --script res://tools/tests/melee_strike_test.gd

const BRUTE := "res://scenes/enemies/enemy_melee_brute.tscn"
const MELEE := "res://scenes/enemies/enemy_melee.tscn"
const STRIKERS: Array[String] = ["melee", "melee_brute", "melee_juggernaut", "melee_swarm", "erratic", "erratic_bomber", "erratic_phantom", "erratic_swift", "shield", "splitter", "splitter_shard"]
const ENEMIES: Array[String] = ["melee", "melee_brute", "melee_juggernaut", "melee_swarm", "charger", "erratic", "erratic_bomber", "erratic_phantom", "erratic_swift", "healer", "ranged", "ranged_turret", "shield", "splitter", "splitter_shard"]

var _failures := 0
var _world: Node2D
var _player: Node2D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_world = Node2D.new()
	root.add_child(_world)
	current_scene = _world
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	_player.name = "1"
	_world.add_child(_player)
	await _test_target_stays()
	await _test_melee_reaches()
	await _test_target_leaves()
	for enemy_name in STRIKERS:
		await _test_announced_and_dodgeable(enemy_name)
	await _test_hit_does_not_interrupt()
	await _test_pull_cancels()
	await _test_alert_survives_hit()
	for enemy_name in ENEMIES:
		await _test_death(enemy_name)
	await _test_chest_trap_is_revealed()
	print("RESULTAT : %s" % ("OK" if _failures == 0 else "%d echec(s)" % _failures))
	quit(_failures)

func _check(condition: bool, label: String) -> void:
	print("%s %s" % ["OK   " if condition else "ECHEC", label])
	if not condition:
		_failures += 1

func _spawn(path: String, offset: Vector2) -> Node2D:
	_player.position = Vector2.ZERO
	_player.lifepoint = _player.max_lifepoint
	_player.can_take_damage = true
	var enemy: Node2D = (load(path) as PackedScene).instantiate()
	enemy.position = offset
	_world.add_child(enemy)
	enemy._rpc_reveal()
	return enemy

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _start_strike(brute: Node2D) -> Node:
	var strike: Node = brute.get_node("MeleeStrike")
	brute.active = true
	while not strike.is_striking():
		await physics_frame
	return strike

func _test_target_stays() -> void:
	var brute := _spawn(BRUTE, Vector2(110, 0))
	var strike := await _start_strike(brute)
	while strike._time < strike.windup:
		if _player.lifepoint < _player.max_lifepoint:
			break
		await physics_frame
	_check(_player.lifepoint == _player.max_lifepoint, "aucun degat pendant l'elan")
	await _wait(strike.lunge + 0.15)
	_check(is_equal_approx(_player.lifepoint, _player.max_lifepoint - brute.damage), "degats si la cible reste dans la zone")
	brute.free()

func _test_melee_reaches() -> void:
	for side: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(0.7, 0.7)]:
		var melee := _spawn(MELEE, side * 95.0)
		var strike := await _start_strike(melee)
		await _wait(strike.windup + strike.lunge + 0.15)
		_check(is_equal_approx(_player.lifepoint, _player.max_lifepoint - melee.damage), "la melee de base touche une cible immobile depuis %s, a %d px" % [side, melee.position.length()])
		melee.free()

func _test_target_leaves() -> void:
	var brute := _spawn(BRUTE, Vector2(110, 0))
	var strike := await _start_strike(brute)
	_player.position = Vector2(0, 120)
	await _wait(strike.windup + strike.lunge + 0.15)
	_check(_player.lifepoint == _player.max_lifepoint, "aucun degat si la cible sort de la zone")
	brute.free()

func _test_announced_and_dodgeable(enemy_name: String) -> void:
	for is_dodging: bool in [false, true]:
		var enemy := _spawn("res://scenes/enemies/enemy_%s.tscn" % enemy_name, Vector2(600, 0))
		enemy.position = Vector2(enemy.get_node("MeleeStrike").trigger_range - 5.0, 0)
		var strike := await _start_strike(enemy)
		while strike._time < strike.windup and _player.lifepoint == _player.max_lifepoint:
			await physics_frame
		_check(_player.lifepoint == _player.max_lifepoint, "%s : aucun degat pendant l'elan" % enemy_name)
		if is_dodging:
			_player.position = Vector2(0, 300)
		await _wait(strike.lunge + 0.15)
		var expected: float = _player.max_lifepoint if is_dodging else _player.max_lifepoint - enemy.damage
		_check(is_equal_approx(_player.lifepoint, expected), "%s : %s" % [enemy_name, "esquive sans degat" if is_dodging else "degats a la fin du bond"])
		enemy.free()

func _test_hit_does_not_interrupt() -> void:
	var brute := _spawn(BRUTE, Vector2(110, 0))
	var strike := await _start_strike(brute)
	await _wait(0.2)
	brute.take_damage(1.0)
	await _wait(0.1)
	_check(strike.is_striking() and String(brute.sprite.animation).begins_with("attack"), "un coup recu ne coupe pas l'attaque annoncee")
	brute.free()

func _test_pull_cancels() -> void:
	var brute := _spawn(BRUTE, Vector2(110, 0))
	var strike := await _start_strike(brute)
	await _wait(0.1)
	var warning: Node = strike._warning
	brute.apply_pull(Vector2(900, 0), 700.0, 0.9)
	await _wait(0.1)
	_check(not strike.is_striking() and not is_instance_valid(warning), "attiree pendant l'elan : frappe et zone annulees")
	_check(strike._sprite.position == strike._rest_position and strike._sprite.scale == strike._rest_scale, "attiree pendant l'elan : pose de repos")
	await _wait(0.75)
	_check(_player.lifepoint == _player.max_lifepoint, "attiree pendant l'elan : aucun degat a %d px" % brute.position.distance_to(_player.position))
	brute.free()

func _test_alert_survives_hit() -> void:
	var brute := _spawn(BRUTE, Vector2(110, 0))
	var strike := await _start_strike(brute)
	while strike._time < strike.windup * 0.65:
		await process_frame
	brute.take_damage(1.0)
	var material: ShaderMaterial = brute.sprite.material
	_check(material.get_shader_parameter("tint") == strike.WARNING_TINT, "l'alerte reste visible si la creature est touchee")
	var is_red := false
	while strike.is_striking():
		var flash: Color = material.get_shader_parameter("flash")
		is_red = is_red or (flash.a > 0.0 and flash.r > flash.g)
		await process_frame
	_check(not is_red, "coup recu d'un ennemi sans rouge")
	var code := material.shader.code
	_check(code.find("flash.a)") < code.find("tint.a)"), "l'alerte est peinte par-dessus le flash")
	brute.free()

func _test_chest_trap_is_revealed() -> void:
	var game: Node = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await _wait(1.0)
	game.request_open_chest({"is_trap": true, "enemy_scene_path": BRUTE, "position": Vector2(-3000, 0)})
	var traps := game.get_node("Ennemis").get_children().filter(func(node: Node) -> bool: return node is CharacterBody2D and node.position == Vector2(-3000, 0))
	_check(traps.size() == 1 and traps[0].active and traps[0].visible, "l'ennemi d'un coffre piege est visible")
	await _wait(1.0)
	game.free()

func _test_death(enemy_name: String) -> void:
	var scene_name := enemy_name if enemy_name.begins_with("boss") else "enemy_" + enemy_name
	var enemy := _spawn("res://scenes/enemies/%s.tscn" % scene_name, Vector2(600, 0))
	await _wait(0.1)
	if "_last_facing_direction" in enemy:
		enemy._last_facing_direction = Vector2.LEFT
	enemy.can_take_damage = true
	enemy._update_health(enemy.max_lifepoint, 0.0)
	enemy.kill()
	var hidden: bool = not enemy.get_node("Sprite2D").visible
	await _wait(2.0)
	_check(hidden and not is_instance_valid(enemy), "%s : corps brise puis libere" % enemy_name)
