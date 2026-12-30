extends SceneTree

# Usage : godot --headless --path . --script res://tools/tests/melee_strike_test.gd

const BRUTE := "res://scenes/enemies/enemy_melee_brute.tscn"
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
	await _test_target_leaves()
	await _test_hit_does_not_interrupt()
	for enemy_name in ENEMIES + ["boss_01", "boss_02"]:
		await _test_death(enemy_name)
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

func _test_target_leaves() -> void:
	var brute := _spawn(BRUTE, Vector2(110, 0))
	var strike := await _start_strike(brute)
	_player.position = Vector2(0, 120)
	await _wait(strike.windup + strike.lunge + 0.15)
	_check(_player.lifepoint == _player.max_lifepoint, "aucun degat si la cible sort de la zone")
	brute.free()

func _test_hit_does_not_interrupt() -> void:
	var brute := _spawn(BRUTE, Vector2(110, 0))
	var strike := await _start_strike(brute)
	await _wait(0.2)
	brute.take_damage(1.0)
	await _wait(0.1)
	_check(strike.is_striking() and String(brute.sprite.animation).begins_with("attack"), "un coup recu ne coupe pas l'attaque annoncee")
	brute.free()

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
