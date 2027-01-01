extends SceneTree

# Usage : godot --headless --path . --script res://tools/tests/boss_athanor_test.gd

const BOSS := "res://scenes/enemies/boss_01.tscn"
const TIMEOUT := 12.0
const FEET := Vector2(0, 52)

var _failures := 0
var _world: Node2D
var _player: Node2D
var _boss: Node2D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_world = Node2D.new()
	root.add_child(_world)
	current_scene = _world
	for rect: Rect2 in [Rect2(24, 0, 40, 960), Rect2(1280, 0, 40, 960), Rect2(0, 24, 1344, 40), Rect2(0, 896, 1344, 40)]:
		_add_wall(rect)
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	_player.name = "1"
	_world.add_child(_player)
	await _test_intro()
	for inside: bool in [true, false]:
		await _test_charge(inside)
		await _test_embers(inside)
	await _test_wall()
	for boss_phase: int in [1, 3]:
		for wall: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			await _test_escape(wall, boss_phase)
	await _test_solid_again()
	await _test_healthbar()
	await _test_phases()
	await _test_big_hit()
	await _test_trail()
	await _test_death()
	print("RESULTAT : %s" % ("OK" if _failures == 0 else "%d echec(s)" % _failures))
	quit(_failures)

func _add_wall(rect: Rect2) -> void:
	var wall := StaticBody2D.new()
	wall.collision_layer = 16 + 64
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = rect.size
	wall.add_child(shape)
	wall.position = rect.get_center()
	_world.add_child(wall)

func _check(condition: bool, label: String) -> void:
	print("%s %s" % ["OK   " if condition else "ECHEC", label])
	if not condition:
		_failures += 1

func _spawn(player_offset: Vector2, skip_intro := true, boss_position := Vector2(300, 480)) -> void:
	if is_instance_valid(_boss):
		_boss.free()
	_heal_player()
	_boss = (load(BOSS) as PackedScene).instantiate()
	_boss.position = boss_position
	_world.add_child(_boss)
	_player.position = boss_position + player_offset
	_boss.visible = true
	if skip_intro:
		_boss.active = true
		_boss._start_walk()
	else:
		_boss._rpc_reveal()

func _heal_player() -> void:
	_player.lifepoint = _player.max_lifepoint
	_player.can_take_damage = true

func _is_hurt() -> bool:
	return _player.lifepoint < _player.max_lifepoint

func _until(condition: Callable) -> bool:
	var frames := 0
	while not condition.call():
		await physics_frame
		frames += 1
		if frames > TIMEOUT * 60.0:
			return false
	return true

func _until_action(action: StringName) -> bool:
	return await _until(func() -> bool: return _boss.action == action)

func _test_intro() -> void:
	_spawn(Vector2(60, 0), false)
	_boss.active = true
	var hurt := false
	var invulnerable := true
	while _boss.action != &"walk":
		_boss.take_damage(50.0)
		invulnerable = invulnerable and _boss.lifepoint == _boss.max_lifepoint
		hurt = hurt or _is_hurt()
		await physics_frame
	_check(not hurt, "entree : aucun degat au joueur colle au boss")
	_check(invulnerable, "entree : boss invulnerable")
	_boss.take_damage(5.0)
	_check(_boss.lifepoint == _boss.max_lifepoint - 5.0, "apres l'entree : boss vulnerable")

func _test_charge(inside: bool) -> void:
	_spawn(Vector2(420, 0))
	await _until_action(&"charge_windup")
	var axis := Vector2.RIGHT * 420.0
	var edge: float = _boss.charge_radius * 0.6
	_player.position = _boss.position + axis + Vector2(0, edge - 6.0 if inside else edge + 6.0)
	var hurt_early := false
	while _boss.action == &"charge_windup":
		hurt_early = hurt_early or _is_hurt()
		await physics_frame
	await _until(func() -> bool: return _boss.action != &"charge")
	_check(not hurt_early, "charge : aucun degat pendant l'annonce")
	if inside:
		_check(is_equal_approx(_player.lifepoint, _player.max_lifepoint - _boss.charge_damage), "charge : un coup de %s dans le couloir" % _boss.charge_damage)
		_check(_boss.action == &"charge_recover", "charge : pas d'etourdissement sans mur")
	else:
		_check(not _is_hurt(), "charge : aucun degat a 6 unites du couloir")

func _test_embers(inside: bool) -> void:
	_spawn(Vector2(300, 0))
	_boss._next_is_spit = true
	await _until_action(&"spit")
	await _until(func() -> bool: return _boss._zones.size() == 3)
	var target: Node2D = _boss._zones[0]
	_player.position = target.global_position - FEET + Vector2(_boss.ember_radius + (-5.0 if inside else 5.0), 0)
	for i in range(1, 3):
		_boss._zones[i]._damage = 0.0
	var hurt_early := false
	while is_instance_valid(target) and not target._has_landed:
		hurt_early = hurt_early or _is_hurt()
		await physics_frame
	await physics_frame
	_check(not hurt_early, "braises : aucun degat avant la chute")
	if inside:
		_check(is_equal_approx(_player.lifepoint, _player.max_lifepoint - _boss.ember_damage), "braises : un coup de %s dans la zone" % _boss.ember_damage)
	else:
		_check(not _is_hurt(), "braises : aucun degat a 5 unites de la zone")

func _test_wall() -> void:
	_spawn(Vector2(300, 0), true, Vector2(850, 480))
	await _until_action(&"charge")
	await _until(func() -> bool: return _boss.action != &"charge")
	_check(_boss.action == &"stunned", "charge : etourdi contre un mur")
	_check(_boss.position.x < 1280.0, "charge : le boss reste devant le mur")

func _crash_on_player(wall: Vector2, boss_phase: int) -> void:
	var center := Vector2(672, 480)
	_spawn(wall * Vector2(500, 330), true, center + wall * Vector2(150, 40))
	_boss.phase = boss_phase
	_player.position = center + wall * Vector2(545, 420 if wall == Vector2.UP else 330)
	await _until_action(&"charge_windup")
	await _until_action(&"stunned")

func _test_escape(wall: Vector2, boss_phase: int) -> void:
	for direction: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		if direction == wall:
			continue
		for moment: StringName in [&"stunned", &"spit"]:
			await _crash_on_player(wall, boss_phase)
			_check(_boss._overlaps_player(), "sortie : joueur sous le boss")
			if moment == &"spit":
				_boss._start_spit()
				await _until_action(&"spit")
			await _until(func() -> bool: return Engine.time_scale == 1.0)
			var start := _player.position
			var input: String = {Vector2.LEFT: "move_left", Vector2.RIGHT: "move_right", Vector2.UP: "move_up", Vector2.DOWN: "move_down"}[direction]
			Input.action_press(input)
			await _until_frames(17)
			Input.action_release(input)
			var travelled := (_player.position - start).dot(direction)
			_check(travelled >= 80.0, "sortie : phase %d, mur %s, vers %s, %s : %.0f unites en 0,28 s" % [boss_phase, wall, direction, moment, travelled])

func _test_solid_again() -> void:
	await _crash_on_player(Vector2.RIGHT, 1)
	var start := _player.position
	await _until_action(&"walk")
	await _until_frames(2)
	_check(_boss.collision_layer == 0 and _player.position.distance_to(start) < 1.0, "collision : joueur superpose ni ejecte ni bloque")
	_player.position = Vector2(300, 300)
	await _until_frames(3)
	_check(_boss.collision_layer == 2, "collision : retablie une fois le joueur sorti")

func _test_healthbar() -> void:
	var healthbar: CanvasLayer = (load("res://scenes/ui/boss_healthbar.tscn") as PackedScene).instantiate()
	_world.add_child(healthbar)
	var boss: Node2D = (load(BOSS) as PackedScene).instantiate()
	healthbar.bind_boss(boss)
	_world.add_child(boss)
	var bar: ProgressBar = healthbar.get_node("Bar")
	_check(bar.max_value == boss.max_lifepoint and bar.value == boss.max_lifepoint, "barre de vie pleine des l'apparition")
	boss.free()

func _test_phases() -> void:
	_spawn(Vector2(300, 0))
	_boss.take_damage(_boss.max_lifepoint * 0.49)
	_check(_boss.phase == 1, "51 % : phase 1")
	_boss.take_damage(_boss.max_lifepoint * 0.01)
	_check(_boss.phase == 2 and _boss.action == &"phase2", "50 % : phase 2")
	_boss.take_damage(10.0)
	_check(is_equal_approx(_boss.lifepoint, _boss.max_lifepoint * 0.5), "rupture : invulnerable")
	await _until_action(&"walk")
	_boss.take_damage(_boss.max_lifepoint * 0.29)
	_check(_boss.phase == 2, "21 % : phase 2")
	_boss.take_damage(_boss.max_lifepoint * 0.0101)
	_check(_boss.phase == 3 and _boss.action == &"phase3", "20 % : phase 3")
	await _until_action(&"walk")
	_check(_boss._zones.size() == _boss.drip_count, "phase 3 : coulures annoncees au sol")
	await _until_action(&"charge")
	await _until(func() -> bool: return _boss.action != &"charge")
	await _until(func() -> bool: return _boss.action not in [&"stunned", &"charge_recover"])
	_check(_boss.action == &"spit_windup", "phase 3 : la charge enchaine sur le crachat")

func _test_big_hit() -> void:
	_spawn(Vector2(420, 0))
	await _until_action(&"charge")
	_boss.take_damage(_boss.max_lifepoint * 0.9)
	_check(_boss.action == &"charge" and _boss.phase == 1, "gros coup : la frappe en cours se termine")
	var seen: Array[int] = []
	await _until(func() -> bool:
		if not seen.has(_boss.phase):
			seen.append(_boss.phase)
		return _boss.phase == 3)
	_check(seen == [1, 2, 3], "gros coup : les deux ruptures sont jouees")

func _test_trail() -> void:
	_spawn(Vector2(420, 0))
	_boss.take_damage(_boss.max_lifepoint * 0.5)
	await _until_action(&"charge_windup")
	_player.position += Vector2(0, 200)
	var start := _boss.position
	await _until_action(&"charge")
	await _until(func() -> bool: return _boss.action != &"charge")
	var trail: Node2D = _boss._zones.filter(func(zone: Variant) -> bool: return is_instance_valid(zone) and zone.is_burning())[0]
	_heal_player()
	_player.position = start + Vector2(200, _boss.trail_radius * 0.6 + 5.0)
	await _until_frames(5)
	_check(not _is_hurt(), "trainee : aucun degat a cote")
	_player.position = start + Vector2(200, _boss.trail_radius * 0.6 - 5.0)
	await _until_frames(5)
	_check(is_equal_approx(_player.lifepoint, _player.max_lifepoint - _boss.trail_damage), "trainee : degats dedans")
	await _until(func() -> bool: return not is_instance_valid(trail) or not trail.is_burning())
	_heal_player()
	await _until_frames(5)
	_check(not _is_hurt(), "trainee : plus aucun degat une fois refroidie")

func _until_frames(count: int) -> void:
	for i in count:
		await physics_frame

func _test_death() -> void:
	_spawn(Vector2(420, 0))
	await _until_action(&"charge_windup")
	_boss.take_damage(_boss.max_lifepoint)
	var sprite: AnimatedSprite2D = _boss.get_node("Sprite2D")
	await _until_frames(30)
	_check(sprite.visible and String(sprite.animation).begins_with("death"), "mort : animation visible")
	_check(_boss._zones.is_empty() and not _is_hurt(), "mort : annonces retirees, aucun degat")
	await _until(func() -> bool: return not is_instance_valid(_boss) or not sprite.visible)
	_check(is_instance_valid(_boss) and sprite.frame == 11, "mort : animation jouee jusqu'au bout")
	_check(_world.get_children().any(func(node: Node) -> bool: return node is SpriteShatter), "mort : corps brise")
	_check(await _until(func() -> bool: return not is_instance_valid(_boss)), "mort : boss libere")
