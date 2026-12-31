extends "res://scripts/debug/mixture_test_room_controller.gd"

# Scenario de capture : godot --write-movie ... -- enemy=melee_brute [from=est|ouest|nord|sud|sud-est|sud-ouest] [distance=200] [hit=0.1] [shift=0] [zoom=1.6] | mixture=braise,huile_enflammee target=melee zoom=2 | mixture=bille_rebondissante target=none shift=300 aim=-45 (degres) | hero=marche|tir|coup|mort|resume [zoom=1.6]

const CENTER := Vector2(672, 520)
const IMPACT_OFFSET: float = 110.0
const EXTINCTION_MARGIN: float = 1.6
const PLAYER_OFFSET: float = -90.0
const SIDES := {"est": Vector2.RIGHT, "ouest": Vector2.LEFT, "nord": Vector2.UP, "sud": Vector2.DOWN, "sud-est": Vector2(0.71, 0.71), "sud-ouest": Vector2(-0.71, 0.71)}

var _is_mortal := false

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
	if options.get("enemy", "").begins_with("boss"):
		await _play_boss(options["enemy"])
	elif options.has("enemy"):
		await _play_enemy(options["enemy"], SIDES[options.get("from", "est")] * float(options.get("distance", "200")), float(options.get("hit", "0.1")), float(options.get("zoom", "0")))
	elif options.has("hero"):
		await _play_hero(options["hero"], float(options.get("zoom", "1.6")))
	elif options.has("mixture"):
		await _play_mixture(options["mixture"].split(","), options.get("target", "melee"), float(options.get("zoom", "1")), float(options.get("shift", "0")), deg_to_rad(float(options.get("aim", "0"))))
	get_tree().quit()

func _process(delta: float) -> void:
	super(delta)
	if is_instance_valid(_player) and not _is_mortal:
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

func _play_enemy(enemy_name: String, offset: Vector2, hit_ratio: float, zoom: float) -> void:
	room.get_node("HazardPuddle").queue_free()
	if zoom > 0.0:
		for hud in hud_container.get_children():
			hud.visible = false
		_frame_room(_player.global_position + offset * 0.4, zoom)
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
	_frame_room(Vector2(672, 510), 0.75)
	await get_tree().create_timer(1.6).timeout
	boss.active = true
	for lifepoint_ratio: float in boss.phase_thresholds + [0.0]:
		if boss_name == "boss_02":
			await _cornue_round(boss)
		elif boss_name == "boss_03":
			await _ouroboros_round(boss)
		else:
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

func _cornue_round(boss: BossBase) -> void:
	if boss.phase == 3:
		await _boss_starts(boss, [&"burst_windup"])
		await _dodge(0.2)
		await _boss_starts(boss, [&"exposed"])
		await _hit_boss(boss, 3)
		await _boss_starts(boss, [&"walk"])
		await get_tree().create_timer(0.5).timeout
		return
	await _boss_starts(boss, [&"spray_windup", &"spray_windup_back"])
	await get_tree().create_timer(0.25).timeout
	await _dodge(0.8)
	await _hit_boss(boss, 3)
	await _boss_starts(boss, [&"slam_windup"])
	await get_tree().create_timer(0.1).timeout
	await _dodge(0.5)
	await _hit_boss(boss, 3)
	if boss.phase == 2:
		await _boss_starts(boss, [&"lob"])
		await get_tree().create_timer(0.15).timeout
		await _dodge(0.45)
		await get_tree().create_timer(0.7).timeout

func _ouroboros_round(boss: BossBase) -> void:
	if boss.phase == 1:
		await _leave_ring(boss)
		await _boss_starts(boss, [&"recover"])
		await _hit_boss(boss, 2)
	await _walk_to(Vector2(672, 480), 50)
	await _boss_starts(boss, [&"bite_windup"])
	await get_tree().create_timer(0.1).timeout
	await _dodge(0.45)
	if boss.phase < 3:
		await _boss_starts(boss, [&"spit"])
		await get_tree().create_timer(0.15).timeout
		await _dodge(0.45)
		await get_tree().create_timer(0.9).timeout
		return
	await _boss_starts(boss, [&"bite"])
	await get_tree().create_timer(0.45).timeout
	await _dodge(0.4)
	await _boss_starts(boss, [&"exposed"])
	await _hit_boss(boss, 3)
	await _walk_to(Vector2(672, 480))
	await _leave_ring(boss)
	await _boss_starts(boss, [&"exposed"])
	await get_tree().create_timer(0.8).timeout

func _leave_ring(boss: BossBase) -> void:
	await _boss_starts(boss, [&"constrict"])
	await get_tree().create_timer(0.2).timeout
	var ring: Dictionary = boss._bodies[0].ring
	await _walk_to(ring.center + Vector2.from_angle(ring.middle + PI) * 400.0 - BossBase.GROUND_OFFSET)

func _walk_to(goal: Vector2, frames := 90) -> void:
	var inputs := {"move_left": Vector2.LEFT, "move_right": Vector2.RIGHT, "move_up": Vector2.UP, "move_down": Vector2.DOWN}
	for frame in frames:
		var way: Vector2 = goal - _player.global_position
		for input: String in inputs:
			if way.dot(inputs[input]) > maxf(12.0, way.length() * 0.35):
				Input.action_press(input)
			else:
				Input.action_release(input)
		await get_tree().physics_frame
	for input: String in inputs:
		Input.action_release(input)

func _dodge(duration: float) -> void:
	var inputs := {"move_left": Vector2.LEFT, "move_right": Vector2.RIGHT, "move_up": Vector2.UP, "move_down": Vector2.DOWN}
	var best := "move_left"
	var least := INF
	for input: String in inputs:
		var danger := 0.0
		for step in range(1, 11):
			var point: Vector2 = _player.global_position + inputs[input] * _player.speed * duration * step / 10.0
			var is_alerted := get_tree().get_nodes_in_group(PixelEffect.ALERTS).any(func(alert: Node) -> bool: return alert.warns_at(point + BossBase.GROUND_OFFSET))
			if is_alerted or not Rect2(150, 150, 1044, 640).has_point(point):
				danger += 10.0 if step == 10 else 1.0
		if danger < least:
			least = danger
			best = input
	await _walk_player(best, duration)

func _hit_boss(boss: BossBase, count: int) -> void:
	for i in count:
		await get_tree().create_timer(0.3).timeout
		boss.take_damage(boss.max_lifepoint * 0.03)

func _boss_starts(boss: BossBase, actions: Array[StringName]) -> void:
	while boss.action not in actions:
		await get_tree().process_frame

func _walk_player(input_action: String, duration: float) -> void:
	Input.action_press(input_action)
	await get_tree().create_timer(duration).timeout
	Input.action_release(input_action)

func _frame_room(center: Vector2, zoom: float) -> void:
	var camera := Camera2D.new()
	camera.position = center
	camera.zoom = Vector2.ONE * zoom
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
		"from_position": _player.global_position, "direction": Vector2.from_angle(aim),
	})
	await get_tree().create_timer(EXTINCTION_MARGIN + longest).timeout

func _play_hero(scene: String, zoom: float) -> void:
	for prop in ["HazardPuddle", "AlchemyStation", "WeaponStation"]:
		room.get_node(prop).queue_free()
	for hud in hud_container.get_children():
		hud.visible = false
	_frame_room(CENTER, zoom)
	_aim_player(0.0)
	await get_tree().create_timer(0.4).timeout
	match scene:
		"marche":
			await _hero_walks()
		"tir":
			await _hero_shoots()
		"coup":
			await _hero_is_hit()
		"mort":
			await _hero_dies()
		"resume":
			_player.global_position.x -= 60.0
			await _walk_player("move_right", 0.4)
			Input.action_press("dash")
			await _walk_player("move_left", 0.2)
			Input.action_release("dash")
			await get_tree().create_timer(0.4).timeout
			await _shoot_once("fire_water", 0.0)
			await _shoot_once("fire_mixture", PI * 0.5)
			_aim_player(0.0)
			_player.take_damage(4.0)
			await get_tree().create_timer(0.7).timeout
			await _hero_dies()

func _aim_player(angle: float) -> void:
	for action: String in ["aim_left", "aim_right", "aim_up", "aim_down"]:
		Input.action_release(action)
	var way := Vector2.from_angle(angle)
	Input.action_press("aim_right" if way.x > 0.0 else "aim_left", absf(way.x))
	Input.action_press("aim_down" if way.y > 0.0 else "aim_up", absf(way.y))

func _hero_walks() -> void:
	_player.global_position.x -= 100.0
	if _player.has_method("_play_arrival"):
		_player._play_arrival()
	await get_tree().create_timer(1.4).timeout
	for walk: Array in [["move_right", 0.6], ["move_left", 0.6], ["move_down", 0.25], ["move_up", 0.5], ["move_down", 0.25]]:
		await _walk_player(walk[0], walk[1])
		await get_tree().create_timer(0.45).timeout
	for direction: String in ["move_right", "move_left", "move_up", "move_down"]:
		Input.action_press(direction)
		Input.action_press("dash")
		await get_tree().create_timer(0.2).timeout
		Input.action_release("dash")
		Input.action_release(direction)
		await get_tree().create_timer(0.65).timeout

func _shoot_once(fire_action: String, angle: float) -> void:
	_aim_player(angle)
	var weapon: Weapon = _player.weapon
	while not (weapon.is_water_fire_rate_ready() if fire_action == "fire_water" else weapon.is_mixture_fire_rate_ready()):
		await get_tree().process_frame
	Input.action_press(fire_action)
	await get_tree().create_timer(0.3).timeout
	Input.action_release(fire_action)
	await get_tree().create_timer(0.35).timeout

func _hero_shoots() -> void:
	for i in 8:
		await _shoot_once("fire_water", TAU * i / 8.0)
	for shot: Array in [["braise", 0.0], ["bile_de_vitriol", PI], ["eclat_cryogene", PI * 0.5], ["orage_captif", -PI * 0.25], ["essence_vitale", PI * 0.75]]:
		var ingredients: Array[Ingredient] = [load(INGREDIENTS_DIR + shot[0] + ".tres")]
		_player.weapon.mixture_impact_effect = MixtureToEffect.convertir(AlchemyResolver.resoudre(ingredients))
		await _shoot_once("fire_mixture", shot[1])
	_player.global_position = CENTER + Vector2(-150, 0)
	_aim_player(0.0)
	await get_tree().create_timer(0.3).timeout
	Input.action_press("move_right")
	Input.action_press("fire_water")
	await get_tree().create_timer(0.8).timeout
	Input.action_release("move_right")
	Input.action_release("fire_water")
	await get_tree().create_timer(0.5).timeout

func _hero_is_hit() -> void:
	var enemy := _spawn("enemy_melee_brute", Vector2(120, 0), false)
	await get_tree().create_timer(0.8).timeout
	for i in 2:
		_player.take_damage(4.0)
		await get_tree().create_timer(0.8).timeout
	_player.global_position = CENTER + Vector2(-100, -50)
	_player.take_damage(4.0)
	Input.action_press("move_down")
	await get_tree().create_timer(0.3).timeout
	Input.action_release("move_down")
	await get_tree().create_timer(0.6).timeout
	enemy.queue_free()

func _hero_dies() -> void:
	_spawn("enemy_melee_brute", Vector2(150, 0), false)
	_is_mortal = true
	await get_tree().create_timer(0.8).timeout
	_player.can_take_damage = true
	_player.take_damage(_player.max_lifepoint)
	await get_tree().create_timer(3.6).timeout
