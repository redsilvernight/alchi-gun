extends "res://scripts/debug/mixture_test_room_controller.gd"

# Scenario de capture : godot --write-movie ... -- enemy=melee_brute | mixture=braise,huile_enflammee

const CENTER := Vector2(672, 520)

func _ready() -> void:
	super()
	var options := {}
	for argument in OS.get_cmdline_user_args():
		var parts := argument.split("=")
		if parts.size() == 2:
			options[parts[0]] = parts[1]
	await get_tree().create_timer(0.5).timeout
	_player.global_position = CENTER
	if options.get("enemy", "") == "boss_01":
		await _play_boss(options["enemy"])
	elif options.has("enemy"):
		await _play_enemy(options["enemy"])
	elif options.has("mixture"):
		await _play_mixture(options["mixture"].split(","))
	get_tree().quit()

func _process(delta: float) -> void:
	super(delta)
	if is_instance_valid(_player):
		_player.can_take_damage = true
		_player.lifepoint = _player.max_lifepoint

func _spawn(scene_name: String, offset: Vector2, active: bool) -> EnemyBase:
	var enemy: EnemyBase = (load("res://scenes/enemies/%s.tscn" % scene_name) as PackedScene).instantiate()
	enemy.position = CENTER + offset
	enemies_container.add_child(enemy)
	enemy.rpc("_rpc_reveal")
	enemy.active = active
	return enemy

func _play_enemy(enemy_name: String) -> void:
	var scene_name := enemy_name if enemy_name.begins_with("boss") else "enemy_" + enemy_name
	var enemy := _spawn(scene_name, Vector2(200, 0), false)
	await get_tree().create_timer(1.0).timeout
	enemy.active = true
	await get_tree().create_timer(4.0).timeout
	for i in 2:
		if is_instance_valid(enemy):
			enemy.take_damage(enemy.max_lifepoint * 0.1)
		await get_tree().create_timer(0.8).timeout
	if is_instance_valid(enemy):
		enemy.take_damage(enemy.lifepoint)
	await get_tree().create_timer(1.8).timeout

func _play_boss(boss_name: String) -> void:
	_player.global_position = Vector2(480, 540)
	var boss: BossBase = _spawn(boss_name, Vector2(170, -60), false)
	var healthbar: CanvasLayer = (load("res://scenes/ui/boss_healthbar.tscn") as PackedScene).instantiate()
	hud_container.add_child(healthbar)
	healthbar.bind_boss(boss)
	healthbar.visible = true
	var camera := Camera2D.new()
	add_child(camera)
	camera.make_current()
	_follow(camera, boss)
	await get_tree().create_timer(1.6).timeout
	boss.active = true
	for lifepoint_ratio: float in [0.5, 0.2, 0.0]:
		await _dodge_round(boss)
		boss.take_damage(boss.lifepoint - boss.max_lifepoint * lifepoint_ratio)
	await get_tree().create_timer(2.6).timeout

func _dodge_round(boss: BossBase) -> void:
	await _boss_starts(boss, [&"charge_windup"])
	var dodge := "move_down" if _player.global_position.y < 520.0 else "move_up"
	await _walk_player(dodge, 0.55)
	await _boss_starts(boss, [&"stunned", &"charge_recover"])
	for i in 3:
		await get_tree().create_timer(0.3).timeout
		boss.take_damage(boss.max_lifepoint * 0.03)
	await _boss_starts(boss, [&"spit"])
	await get_tree().create_timer(0.15).timeout
	await _walk_player("move_left" if _player.global_position.x > 672.0 else "move_right", 0.4)
	await get_tree().create_timer(0.7).timeout

func _boss_starts(boss: BossBase, actions: Array[StringName]) -> void:
	while boss.action not in actions:
		await get_tree().process_frame

func _walk_player(input_action: String, duration: float) -> void:
	Input.action_press(input_action)
	await get_tree().create_timer(duration).timeout
	Input.action_release(input_action)

func _follow(camera: Camera2D, boss: BossBase) -> void:
	var focus := _player.global_position.lerp(boss.global_position, 0.5)
	while is_inside_tree():
		if is_instance_valid(boss):
			focus = focus.lerp(_player.global_position.lerp(boss.global_position, 0.6), 0.06)
		camera.global_position = focus.clamp(Vector2(560, 330), Vector2(784, 610)).round()
		camera.offset = _player.get_node("Camera2D").offset
		await get_tree().process_frame

func _play_mixture(names: PackedStringArray) -> void:
	for offset in [Vector2(260, 0), Vector2(320, -70), Vector2(320, 70)]:
		var target := _spawn("enemy_melee_juggernaut", offset, false)
		target.max_lifepoint = 500.0
		target.lifepoint = 500.0
	await get_tree().create_timer(1.0).timeout
	var ingredients: Array[Ingredient] = []
	for ingredient_name in names:
		ingredients.append(load(INGREDIENTS_DIR + ingredient_name + ".tres"))
	var mixture := AlchemyResolver.resoudre(ingredients)
	_spawn_bullet_from_data({
		"scene_path": Weapon.MIXTURE_BULLET_SCENE, "damage": 1.0, "speed": 420.0, "lifetime": 2.0,
		"trajectory": Bullet.TrajectoryType.LINEAR, "shooter_id": 1,
		"bounce_count": MixtureToEffect.extraire_bounce_count(mixture),
		"impact_effect_data": MixtureToEffect.convertir(mixture).to_dict(),
		"from_position": CENTER + Vector2(40, 0), "direction": Vector2.RIGHT,
	})
	await get_tree().create_timer(4.0).timeout
