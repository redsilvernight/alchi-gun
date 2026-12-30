extends "res://scripts/debug/mixture_test_room_controller.gd"

# Scenario de capture : godot --write-movie ... -- enemy=melee_brute | mixture=braise,huile_enflammee target=melee zoom=2

const CENTER := Vector2(672, 520)
const IMPACT_OFFSET: float = 110.0
const EXTINCTION_MARGIN: float = 1.6
const PLAYER_OFFSET: float = -90.0

func _ready() -> void:
	super()
	var options := {}
	for argument in OS.get_cmdline_user_args():
		var parts := argument.split("=")
		if parts.size() == 2:
			options[parts[0]] = parts[1]
	await get_tree().create_timer(0.5).timeout
	_player.global_position = CENTER
	if options.has("enemy"):
		await _play_enemy(options["enemy"])
	elif options.has("mixture"):
		await _play_mixture(options["mixture"].split(","), options.get("target", "melee"), float(options.get("zoom", "1")))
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

func _play_mixture(names: PackedStringArray, target_name: String, zoom: float) -> void:
	for offset in [Vector2(180, 0), Vector2(165, -100), Vector2(175, 95)]:
		var target := _spawn("enemy_" + target_name, offset, false)
		target.max_lifepoint = 500.0
		target.lifepoint = 500.0
	$"../HazardPuddle".queue_free()
	_player.global_position = CENTER + Vector2(PLAYER_OFFSET, 0)
	var camera: Camera2D = get_viewport().get_camera_2d()
	camera.global_position = CENTER + Vector2(IMPACT_OFFSET, 0)
	camera.zoom *= zoom
	await get_tree().create_timer(1.0).timeout
	var ingredients: Array[Ingredient] = []
	var longest: float = 0.0
	for ingredient_name in names:
		ingredients.append(load(INGREDIENTS_DIR + ingredient_name + ".tres"))
		longest = maxf(longest, ingredients[-1].duree_base)
	var mixture := AlchemyResolver.resoudre(ingredients)
	_spawn_bullet_from_data({
		"scene_path": Weapon.MIXTURE_BULLET_SCENE, "damage": 1.0, "speed": 420.0, "lifetime": 2.0,
		"trajectory": Bullet.TrajectoryType.LINEAR, "shooter_id": 1,
		"bounce_count": MixtureToEffect.extraire_bounce_count(mixture),
		"impact_effect_data": MixtureToEffect.convertir(mixture).to_dict(),
		"from_position": CENTER + Vector2(PLAYER_OFFSET + 40.0, 0), "direction": Vector2.RIGHT,
	})
	await get_tree().create_timer(EXTINCTION_MARGIN + longest).timeout
