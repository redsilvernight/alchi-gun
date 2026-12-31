extends "res://scripts/debug/mixture_test_room_controller.gd"

# Scenario de capture : godot --write-movie ... -- enemy=melee_brute [from=est|ouest|nord|sud] [distance=200] [hit=0.1] [shift=0] | mixture=braise,huile_enflammee target=melee zoom=2 | mixture=bille_rebondissante target=none shift=300 aim=-45 (degres)

const CENTER := Vector2(672, 520)
const IMPACT_OFFSET: float = 110.0
const EXTINCTION_MARGIN: float = 1.6
const PLAYER_OFFSET: float = -90.0
const SIDES := {"est": Vector2.RIGHT, "ouest": Vector2.LEFT, "nord": Vector2.UP, "sud": Vector2.DOWN}

func _ready() -> void:
	super()
	var options := {}
	for argument in OS.get_cmdline_user_args():
		var parts := argument.split("=")
		if parts.size() == 2:
			options[parts[0]] = parts[1]
	await get_tree().create_timer(0.5).timeout
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)
	_player.global_position = CENTER + Vector2(float(options.get("shift", "0")), 0.0)
	if options.get("enemy", "") == "boss_01":
		await _play_boss(options["enemy"])
	elif options.has("enemy"):
		await _play_enemy(options["enemy"], SIDES[options.get("from", "est")] * float(options.get("distance", "200")), float(options.get("hit", "0.1")))
	elif options.has("mixture"):
		await _play_mixture(options["mixture"].split(","), options.get("target", "melee"), float(options.get("zoom", "1")), float(options.get("shift", "0")), deg_to_rad(float(options.get("aim", "0"))))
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

func request_enemy_split(scene_path: String, origin_position: Vector2, count: int, spawn_radius: float, _room: Room) -> void:
	for i in count:
		_spawn.call_deferred(scene_path.get_file().get_basename(), origin_position - CENTER + Vector2.RIGHT.rotated(TAU * i / count) * spawn_radius, true)

func _play_enemy(enemy_name: String, offset: Vector2, hit_ratio: float) -> void:
	var scene_name := enemy_name if enemy_name.begins_with("boss") else "enemy_" + enemy_name
	var shift: Vector2 = _player.global_position - CENTER
	var enemy := _spawn(scene_name, offset + shift, false)
	if enemy_name == "healer":
		var ally := _spawn("enemy_melee_brute", offset + Vector2(-190, 0), false)
		ally.lifepoint = ally.max_lifepoint * 0.3
	await get_tree().create_timer(1.0).timeout
	if is_instance_valid(enemy):
		enemy.active = true
	await get_tree().create_timer(4.0).timeout
	for i in 2:
		if is_instance_valid(enemy):
			enemy.take_damage(enemy.max_lifepoint * hit_ratio)
		await get_tree().create_timer(0.8).timeout
	if is_instance_valid(enemy):
		enemy.take_damage(enemy.lifepoint)
	await get_tree().create_timer(1.8).timeout

func _play_boss(boss_name: String) -> void:
	_player.global_position = Vector2(480, 500)
	for prop in ["HazardPuddle", "AlchemyStation", "WeaponStation"]:
		room.get_node(prop).queue_free()
	for hud in hud_container.get_children():
		hud.visible = false
	var boss: BossBase = _spawn(boss_name, Vector2(210, -60), false)
	var healthbar: CanvasLayer = (load("res://scenes/ui/boss_healthbar.tscn") as PackedScene).instantiate()
	hud_container.add_child(healthbar)
	healthbar.bind_boss(boss)
	healthbar.visible = true
	_frame_room()
	await get_tree().create_timer(1.6).timeout
	boss.active = true
	for lifepoint_ratio: float in [0.5, 0.2, 0.0]:
		await _dodge_round(boss)
		boss.take_damage(boss.lifepoint - boss.max_lifepoint * lifepoint_ratio)
	await get_tree().create_timer(2.4).timeout

func _dodge_round(boss: BossBase) -> void:
	await _boss_starts(boss, [&"charge_windup"])
	var dodge := "move_down" if _player.global_position.y < 480.0 else "move_up"
	if absf(boss.facing.y) > absf(boss.facing.x):
		dodge = "move_left" if _player.global_position.x > 672.0 else "move_right"
	await _walk_player(dodge, 0.55)
	await _boss_starts(boss, [&"stunned", &"charge_recover"])
	for i in 3:
		await get_tree().create_timer(0.3).timeout
		boss.take_damage(boss.max_lifepoint * 0.03)
	await _boss_starts(boss, [&"spit"])
	await get_tree().create_timer(0.15).timeout
	await _walk_player("move_left" if _player.global_position.x > 672.0 else "move_right", 0.4)
	await get_tree().create_timer(0.6).timeout

func _boss_starts(boss: BossBase, actions: Array[StringName]) -> void:
	while boss.action not in actions:
		await get_tree().process_frame

func _walk_player(input_action: String, duration: float) -> void:
	Input.action_press(input_action)
	await get_tree().create_timer(duration).timeout
	Input.action_release(input_action)

func _frame_room() -> void:
	var camera := Camera2D.new()
	camera.position = Vector2(672, 510)
	camera.zoom = Vector2.ONE * 0.75
	add_child(camera)
	camera.make_current()
	while is_inside_tree():
		camera.offset = _player.get_node("Camera2D").offset
		await get_tree().process_frame

func _play_mixture(names: PackedStringArray, target_name: String, zoom: float, shift: float, aim: float) -> void:
	var target_offsets: Array = [] if target_name == "none" else [Vector2(180, 0), Vector2(165, -100), Vector2(175, 95)]
	for offset in target_offsets:
		var target := _spawn("enemy_" + target_name, offset, false)
		target.max_lifepoint = 500.0
		target.lifepoint = 500.0
	$"../HazardPuddle".queue_free()
	_player.global_position = CENTER + Vector2(PLAYER_OFFSET + shift, 0)
	var camera: Camera2D = get_viewport().get_camera_2d()
	camera.global_position = CENTER + Vector2(IMPACT_OFFSET, 0)
	camera.zoom *= zoom
	await get_tree().create_timer(1.0).timeout
	var ingredients: Array[Ingredient] = []
	var longest: float = 0.0 if target_name != "none" else 1.0
	for ingredient_name in names:
		ingredients.append(load(INGREDIENTS_DIR + ingredient_name + ".tres"))
		longest = maxf(longest, ingredients[-1].duree_base)
	var mixture := AlchemyResolver.resoudre(ingredients)
	_spawn_bullet_from_data({
		"scene_path": Weapon.MIXTURE_BULLET_SCENE, "damage": 1.0, "speed": 420.0, "lifetime": 2.0,
		"trajectory": Bullet.TrajectoryType.LINEAR, "shooter_id": 1,
		"bounce_count": MixtureToEffect.extraire_bounce_count(mixture),
		"impact_effect_data": MixtureToEffect.convertir(mixture).to_dict(),
		"from_position": _player.global_position + Vector2.from_angle(aim) * 40.0, "direction": Vector2.from_angle(aim),
	})
	await get_tree().create_timer(EXTINCTION_MARGIN + longest).timeout
