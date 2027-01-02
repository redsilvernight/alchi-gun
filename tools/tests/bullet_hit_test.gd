extends Node

var _failures: int = 0

func _ready() -> void:
	var enemy = (load("res://scenes/enemies/enemy_melee.tscn") as PackedScene).instantiate()
	enemy.position = Vector2(200, 0)
	add_child(enemy)
	enemy.set_physics_process(false)
	enemy.max_lifepoint = 100.0
	enemy.lifepoint = 100.0
	await get_tree().create_timer(0.3).timeout

	var bullet: Bullet = (load("res://scenes/projectiles/bullet_mixture.tscn") as PackedScene).instantiate()
	bullet.setup(10.0, 300.0)
	add_child(bullet)
	bullet.launch(Vector2.ZERO, Vector2.RIGHT)
	await get_tree().create_timer(1.5).timeout

	_check(is_equal_approx(enemy.lifepoint, 90.0), "un tir, un impact : vie a %s" % enemy.lifepoint)
	print("bullet_hit_test : %d echec(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)

func _check(condition: bool, label: String) -> void:
	print(("OK    " if condition else "ECHEC ") + label)
	if not condition:
		_failures += 1
