extends Node

var _failures: int = 0

func _ready() -> void:
	for scene in ["bullet_mixture", "bullet_water"]:
		await _shoot(scene, [Vector2(200, 0)])
		await _shoot(scene, [Vector2(200, 0), Vector2(200, 0)])
		await _shoot(scene, [Vector2(200, 0), Vector2(200, 8)])
	print("bullet_hit_test : %d echec(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)

func _shoot(scene: String, positions: Array) -> void:
	var enemies: Array[Node] = []
	for at in positions:
		var enemy = (load("res://scenes/enemies/enemy_melee.tscn") as PackedScene).instantiate()
		enemy.position = at
		add_child(enemy)
		enemy.set_physics_process(false)
		enemy.max_lifepoint = 100.0
		enemy.lifepoint = 100.0
		enemies.append(enemy)
	await get_tree().create_timer(0.3).timeout

	var bullet: Bullet = (load("res://scenes/projectiles/%s.tscn" % scene) as PackedScene).instantiate()
	bullet.setup(10.0, 300.0)
	add_child(bullet)
	bullet.launch(Vector2.ZERO, Vector2.RIGHT)
	await get_tree().create_timer(1.2).timeout

	var lives: Array = enemies.map(func(enemy: Node) -> float: return enemy.lifepoint)
	_check(lives.all(func(life: float) -> bool: return life >= 89.9) and lives.any(func(life: float) -> bool: return life < 99.0), "%s %s : vies %s" % [scene, positions, lives])
	for enemy in enemies:
		enemy.free()

func _check(condition: bool, label: String) -> void:
	print(("OK    " if condition else "ECHEC ") + label)
	if not condition:
		_failures += 1
