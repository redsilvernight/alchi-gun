extends SceneTree

# Usage : bash tools/tests/boss_cornue_test.sh [attaques|zones|phases|sorties]

const BOSS := "res://scenes/enemies/boss_02.tscn"
const TIMEOUT := 14.0
const FEET := Vector2(0, 52)
const CENTER := Vector2(672, 480)
const SIDES: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]

var _failures := 0
var _world: Node2D
var _player: Node2D
var _boss: Node2D
var _walls: Array[StaticBody2D] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_world = Node2D.new()
	root.add_child(_world)
	current_scene = _world
	_build_walls(64.0)
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	_player.name = "1"
	_world.add_child(_player)
	var groups := OS.get_cmdline_user_args()
	if groups.is_empty() or groups.has("attaques"):
		for is_mirrored: bool in [false, true]:
			for side: Vector2 in SIDES:
				await _test_spray(is_mirrored, side)
		await _test_spray_gaps()
		await _test_slam()
		await _test_drops()
		await _test_leak()
		await _test_burst()
	if groups.is_empty() or groups.has("zones"):
		await _test_puddles_are_announced()
		await _test_glued_player()
		_build_walls(20.0)
		await _test_spray_at_walls()
		_build_walls(64.0)
	if groups.is_empty() or groups.has("phases"):
		await _test_intro()
		await _test_shatter_margins()
		await _test_phases()
		await _test_big_hit()
		await _test_attack_order()
		await _test_far_player()
		await _test_death()
	if groups.is_empty() or groups.has("sorties"):
		for side: Vector2 in SIDES:
			await _test_escape(side)
		await _test_solid_again()
	print("RESULTAT : %s" % ("OK" if _failures == 0 else "%d echec(s)" % _failures))
	quit(_failures)

# 20 : face interieure des murs de boss_room.tscn.
func _build_walls(inset: float) -> void:
	for wall in _walls:
		wall.free()
	_walls.clear()
	for rect: Rect2 in [Rect2(inset - 40, 0, 40, 960), Rect2(1344 - inset, 0, 40, 960), Rect2(0, inset - 40, 1344, 40), Rect2(0, 960 - inset, 1344, 40)]:
		_add_wall(rect)

func _add_wall(rect: Rect2) -> void:
	var wall := StaticBody2D.new()
	wall.collision_layer = 16 + 64
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = rect.size
	wall.add_child(shape)
	wall.position = rect.get_center()
	_world.add_child(wall)
	_walls.append(wall)

func _check(condition: bool, label: String) -> void:
	print("%s %s" % ["OK   " if condition else "ECHEC", label])
	if not condition:
		_failures += 1

func _spawn(player_offset: Vector2, boss_phase := 1, boss_position := CENTER, skip_intro := true) -> void:
	if is_instance_valid(_boss):
		_boss.free()
	_heal_player()
	_boss = (load(BOSS) as PackedScene).instantiate()
	_boss.position = boss_position
	_world.add_child(_boss)
	_player.position = boss_position + player_offset
	_boss.visible = true
	_boss.phase = boss_phase
	if skip_intro:
		_boss.active = true
		_boss._level = 1.0
		_boss._start_walk()
	else:
		_boss._rpc_reveal()

func _heal_player() -> void:
	_player.lifepoint = _player.max_lifepoint
	_player.can_take_damage = true

func _is_hurt() -> bool:
	return _player.lifepoint < _player.max_lifepoint

func _lost() -> float:
	return _player.max_lifepoint - _player.lifepoint

func _until(condition: Callable) -> bool:
	var frames := 0
	while not condition.call():
		await physics_frame
		frames += 1
		if frames > TIMEOUT * 60.0:
			_check(false, "attente trop longue, action %s" % (_boss.action if is_instance_valid(_boss) else &"-"))
			return false
	return true

func _until_action(action: StringName) -> bool:
	return await _until(func() -> bool: return _boss.action == action)

func _until_frames(count: int) -> void:
	for i in count:
		await physics_frame

func _ground(angle: float, reach: float) -> Vector2:
	return Vector2.from_angle(angle) * reach * Vector2(1.0, 0.6)

func _test_spray(is_mirrored: bool, side: Vector2) -> void:
	var turn := -1.0 if is_mirrored else 1.0
	var name_suffix := "_back" if is_mirrored else ""
	var half := deg_to_rad(62.0)
	var reach_inside: Array[Vector2] = [Vector2(0.0, 300.0), Vector2(-half + 0.03, 300.0), Vector2(half - 0.03, 300.0), Vector2(0.0, 131.0), Vector2(0.0, 484.0)]
	var reach_outside: Array[Vector2] = [Vector2(-half - 0.03, 300.0), Vector2(half + 0.03, 300.0), Vector2(0.0, 119.0), Vector2(0.0, 496.0)]
	for case: Vector2 in reach_inside + reach_outside:
		_spawn(side * 200.0, 2 if is_mirrored else 1)
		_boss.puddle_damage = 0.0
		_boss._start(StringName("spray_windup" + name_suffix), 0.6, side)
		var at := _ground(side.angle() + case.x * turn, case.y)
		_player.position = _boss.position + at
		await _until_frames(2)
		var is_warned: bool = _boss._sweep.warns_at(_player.position + FEET)
		var is_early := false
		while String(_boss.action).begins_with("spray_windup"):
			is_early = is_early or _is_hurt()
			await physics_frame
		await _until_action(StringName("spray_recover" + name_suffix))
		var is_inside := case in reach_inside
		_check(not is_early and is_warned == is_inside and is_equal_approx(_lost(), _boss.spray_damage if is_inside else 0.0),
			"arrosage%s vers %s, angle %.0f, distance %.0f : %s" % [name_suffix, side, rad_to_deg(case.x), case.y, "touche" if is_inside else "epargne"])

func _test_spray_gaps() -> void:
	_spawn(Vector2(200, 0))
	_boss.puddle_damage = 0.0
	_boss._start(&"spray_windup", 0.6, Vector2.RIGHT)
	await _until_action(&"spray")
	await _until(func() -> bool: return _boss._sweep.jet > deg_to_rad(20.0))
	_check(not _boss._sweep.warns_at(_boss.ground_position() + _ground(-0.2, 300.0)), "arrosage : la zone se referme derriere le jet")
	_heal_player()
	_player.position = _boss.position + _ground(-0.2, 300.0)
	await _until_action(&"spray_recover")
	_check(not _is_hurt(), "arrosage : on peut passer derriere le jet")
	await _until_action(&"walk")
	await _until_frames(6)
	_check(_boss._zones.filter(func(zone: Variant) -> bool: return is_instance_valid(zone) and zone.is_burning()).size() == 3, "arrosage : trois flaques laissees")

# Chaque point touche par de l'acide doit avoir ete affiche en alerte depuis au moins 0,35 s.
func _test_puddles_are_announced() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var least := INF
	var touched := 0
	for turn_name: String in ["", "_back"]:
		for i in 8:
			_spawn(Vector2(0, 600), 2, CENTER + Vector2(random.randf_range(-350, 350), random.randf_range(-150, 150)))
			_player.can_take_damage = false
			_boss._start(StringName("spray_windup" + turn_name), 0.6, Vector2.from_angle(TAU * i / 8.0))
			var points := PackedVector2Array()
			var warned := PackedFloat32Array()
			for k in 300:
				points.append(_boss.ground_position() + _ground(random.randf() * TAU, 560.0 * sqrt(random.randf())))
				warned.append(0.0)
			while _boss.action != &"walk" or _boss._action_time < 0.7:
				await physics_frame
				var alerts := get_nodes_in_group(&"Alerts").filter(func(node: Node) -> bool: return not node.is_queued_for_deletion())
				for k in points.size():
					var covering := alerts.filter(func(alert: Node) -> bool: return alert.warns_at(points[k]))
					if covering.any(func(alert: Node) -> bool: return alert.has_method("is_burning") and alert.is_burning()):
						touched += 1
						least = minf(least, warned[k])
						warned[k] = 100.0
					elif covering.is_empty():
						warned[k] = 0.0
					else:
						warned[k] += 1.0 / 60.0
	_check(touched > 1000 and least >= 0.35, "flaques : %d points touches, annonce la plus courte %.2f s" % [touched, least])

func _test_glued_player() -> void:
	for side: Vector2 in SIDES:
		for is_dodging: bool in [false, true]:
			_spawn(side * Vector2(60, 30))
			var is_free := false
			var input := "move_up" if side.x != 0.0 else "move_right"
			while _boss.action != &"slam" or _boss._action_time < 0.2:
				if is_dodging and _boss.action == &"slam_windup" and _boss._action_time > 0.2 and not is_free:
					is_free = true
					Input.action_press(input)
				if not is_free:
					_player.position = _boss.position + side * Vector2(60, 30)
				await physics_frame
				if _boss._action_time > 5.0:
					break
			Input.action_release(input)
			_check(is_equal_approx(_lost(), 0.0 if is_dodging else _boss.slam_damage), "colle au corps, cote %s : %s" % [side, "esquive laterale" if is_dodging else "le bec touche"])

# Joueur pousse contre chaque mur : ses pieds sont dans le secteur dessine et le jet le touche.
func _test_spray_at_walls() -> void:
	for wall: Vector2 in SIDES:
		var along := wall.orthogonal().abs()
		for shift: float in [-320.0, -150.0, 0.0, 150.0, 320.0]:
			_spawn(Vector2.ZERO)
			_player.can_take_damage = false
			_boss.position = Vector2(-2000, -2000)
			_player.position = CENTER + along * shift + wall * Vector2(560, 380)
			var input: String = {Vector2.LEFT: "move_left", Vector2.RIGHT: "move_right", Vector2.UP: "move_up", Vector2.DOWN: "move_down"}[wall]
			Input.action_press(input)
			await _until_frames(30)
			Input.action_release(input)
			var feet := _player.position + FEET
			_boss.position = feet - wall * Vector2(300, 180) - FEET
			_boss.puddle_damage = 0.0
			_heal_player()
			_boss._start(&"spray_windup", 0.6, wall)
			await _until_frames(3)
			var room: Vector4 = _boss._sweep._material.get_shader_parameter("room")
			var is_drawn := feet.x > room.x and feet.y > room.y and feet.x < room.z and feet.y < room.w
			var is_warned: bool = _boss._sweep.warns_at(feet)
			await _until_action(&"spray_recover")
			_check(is_drawn and is_warned and is_equal_approx(_lost(), _boss.spray_damage), "mur %s, pieds en %s : dessine, annonce et touche" % [wall, feet.round()])

func _test_slam() -> void:
	for side: Vector2 in SIDES + ([Vector2(1, 1), Vector2(-1, -1)] as Array[Vector2]):
		for is_inside: bool in [true, false]:
			_spawn(side * Vector2(330, 280))
			await _until_frames(1)
			_boss._try_slam(_player)
			var zone: Node2D = _boss._zones[0]
			_check(zone.warns_at(_player.position + FEET), "bec vers %s : la zone vise le joueur" % side)
			_player.position = zone.global_position - FEET + Vector2(_boss.slam_radius + (-4.0 if is_inside else 4.0), 0)
			var center := zone.global_position
			await _until_action(&"slam")
			_check(not _is_hurt(), "bec : aucun degat pendant l'annonce")
			_check(center.distance_to(_boss.ground_position() + _boss._beak_offset("slam", _boss.facing, 1)) < 2.0, "bec vers %s : le bec tombe au centre de la zone" % side)
			await _until_frames(12)
			_check(is_equal_approx(_lost(), _boss.slam_damage if is_inside else 0.0), "bec : %s" % ("touche dedans" if is_inside else "epargne a 4 unites"))

func _test_drops() -> void:
	for is_inside: bool in [true, false]:
		_spawn(Vector2(300, 0), 2)
		_boss._try_lob(_player)
		await _until(func() -> bool: return _boss._zones.size() == _boss.drop_count)
		var target: Node2D = _boss._zones[0]
		for i in range(1, _boss.drop_count):
			_boss._zones[i]._damage = 0.0
		_check(target.warns_at(_player.position + FEET), "gouttes : une zone sur le joueur")
		_player.position = target.global_position - FEET + Vector2(_boss.drop_radius + (-4.0 if is_inside else 4.0), 0)
		var is_early := false
		while is_instance_valid(target) and not target._has_landed:
			is_early = is_early or _is_hurt()
			await physics_frame
		await physics_frame
		_check(not is_early and is_equal_approx(_lost(), _boss.drop_damage if is_inside else 0.0), "gouttes : %s" % ("touche dedans" if is_inside else "epargne a 4 unites"))

func _test_leak() -> void:
	for boss_phase: int in [1, 2]:
		_spawn(Vector2(280, 0), boss_phase)
		_boss._start(&"walk", 3.0)
		_player.can_take_damage = false
		await _until_frames(100)
		var leaks: Array = _boss._zones.filter(is_instance_valid)
		_check(leaks.size() >= 2 if boss_phase == 2 else leaks.is_empty(), "fuites : phase %d, %d trainees" % [boss_phase, leaks.size()])
		if boss_phase == 2:
			await _until(func() -> bool: return is_instance_valid(leaks[-1]) and leaks[-1].is_burning())
			_heal_player()
			_player.position = leaks[-1].global_position - FEET
			await _until_frames(3)
			_check(is_equal_approx(_lost(), _boss.puddle_damage), "fuites : degats dedans")

func _test_burst() -> void:
	var gap := TAU / 20.0
	for case: Array in [[0.0, 300.0, true], [gap, 300.0, false], [gap, 180.0, false], [TAU / 5.0, 300.0, true]]:
		_spawn(Vector2(300, 0), 3)
		_boss._start_burst(_player)
		_player.position = _boss.position + _ground(case[0], case[1])
		await _until_frames(1)
		var is_warned: bool = _boss._zones.any(func(zone: Node2D) -> bool: return zone.warns_at(_player.position + FEET))
		await _until_action(&"burst")
		_check(not _is_hurt(), "rafale : aucun degat pendant l'annonce")
		await _until_action(&"exposed")
		_check(is_warned == _is_hurt() and is_warned == case[2] and (not is_warned or is_equal_approx(_lost(), _boss.shard_damage)), "rafale : angle %.0f, distance %.0f, %s" % [rad_to_deg(case[0]), case[1], "touche" if case[2] else "epargne"])
	_heal_player()
	_player.position = _boss.position + Vector2(100, 0)
	var life: float = _boss.lifepoint
	_boss.take_damage(5.0)
	var frames := 0
	while _boss.action in [&"exposed", &"regroup"]:
		frames += 1
		await physics_frame
	_check(frames >= 90 and not _is_hurt() and _boss.lifepoint < life, "rafale : %.1f s de fenetre au contact, boss vulnerable" % (frames / 60.0))

func _test_intro() -> void:
	_spawn(Vector2(60, 0), 1, CENTER, false)
	_boss.active = true
	var levels: Array[float] = []
	var is_safe := true
	while _boss.action != &"walk":
		_boss.take_damage(50.0)
		is_safe = is_safe and _boss.lifepoint == _boss.max_lifepoint and not _is_hurt()
		levels.append(_boss._level)
		await physics_frame
	var sorted := levels.duplicate()
	sorted.sort()
	_check(is_safe, "entree : boss invulnerable, joueur indemne")
	_check(levels[0] == 0.0 and levels[-1] == 1.0 and levels == sorted, "entree : la panse se remplit de 0 a 1")

func _test_shatter_margins() -> void:
	var texture: AtlasTexture = _boss.get_node("Sprite2D").sprite_frames.get_frame_texture(&"idle-south", 0)
	var used := SpriteMotion.used_rect(texture)
	_check(texture.margin.position != Vector2.ZERO and absf(used.get_center().x - 144.0) < 12.0 and absf(used.end.y - 212.0) < 24.0, "bris : cadre utile %s decale de la marge d'atlas" % used)

func _test_phases() -> void:
	_spawn(Vector2(300, 0))
	_boss.take_damage(_boss.max_lifepoint * 0.25)
	await _until_frames(40)
	var shown: float = _boss._liquid.material.get_shader_parameter("niveau")
	_check(is_equal_approx(shown, 0.75), "liquide : niveau %.2f a 75 %% de vie" % shown)
	_boss.take_damage(_boss.max_lifepoint * 0.24)
	_check(_boss.phase == 1, "51 % : phase 1")
	_boss.take_damage(_boss.max_lifepoint * 0.01)
	await _until_action(&"phase2")
	_check(_boss.phase == 2, "50 % : phase 2")
	_boss.take_damage(10.0)
	_check(is_equal_approx(_boss.lifepoint, _boss.max_lifepoint * 0.5), "rupture : invulnerable")
	await _until_action(&"walk")
	await _until_frames(2)
	_check(String(_boss.get_node("Sprite2D").animation).contains("_p2") and _boss._liquid.visible, "phase 2 : verre fissure, liquide visible")
	_boss.take_damage(_boss.max_lifepoint * 0.301)
	await _until_action(&"phase3")
	_check(_boss.phase == 3 and _boss._zones.is_empty(), "20 % : phase 3, zones retirees")
	await _until_action(&"walk")
	await _until_frames(2)
	_check(not _boss._liquid.visible, "phase 3 : plus de calque de liquide")
	for action: StringName in [&"burst_windup", &"burst", &"exposed", &"regroup", &"walk"]:
		await _until_action(action)
	_check(true, "phase 3 : rafale, fenetre puis regroupement")

func _test_big_hit() -> void:
	_spawn(Vector2(300, 0))
	await _until_action(&"spray")
	_boss.take_damage(_boss.max_lifepoint * 0.9)
	_check(_boss.action == &"spray" and _boss.phase == 1, "gros coup : l'arrosage en cours se termine")
	var seen: Array[int] = []
	await _until(func() -> bool:
		if not seen.has(_boss.phase):
			seen.append(_boss.phase)
		return _boss.phase == 3)
	_check(seen == [1, 2, 3], "gros coup : les deux ruptures sont jouees")

func _test_attack_order() -> void:
	_spawn(Vector2(300, 0), 2)
	var seen: Dictionary[StringName, bool] = {}
	for frame in 60 * 40:
		_player.can_take_damage = false
		seen[_boss.action] = true
		await physics_frame
	for action: StringName in [&"spray", &"spray_back", &"slam", &"lob"]:
		_check(seen.has(action), "phase 2 : %s joue" % action)
	_check(Rect2(64, 0, 1216, 960).has_point(_boss.position), "phase 2 : le boss reste dans la salle")

func _test_far_player() -> void:
	_spawn(Vector2(680, 100), 1, Vector2(300, 400))
	await _until_action(&"slam_windup")
	_check(_boss._zones[0].warns_at(_player.position + FEET), "joueur loin : le boss bondit et frappe sur lui")

func _test_death() -> void:
	_spawn(Vector2(300, 0), 2)
	_boss._start(&"spray_windup", 0.6, Vector2.RIGHT)
	await _until_action(&"spray")
	await _until(func() -> bool: return not _boss._zones.is_empty())
	_heal_player()
	_boss.take_damage(_boss.lifepoint)
	var frames := 0
	var sprite: AnimatedSprite2D = _boss.get_node("Sprite2D")
	await _until_frames(2)
	_check(get_nodes_in_group(&"Alerts").is_empty(), "mort : plus aucune zone")
	await _until_frames(28)
	_check(sprite.visible and String(sprite.animation).begins_with("death") and not _is_hurt(), "mort : animation visible, aucun degat")
	await _until(func() -> bool: return not is_instance_valid(_boss) or not sprite.visible)
	_check(is_instance_valid(_boss) and sprite.frame == 13, "mort : animation jouee jusqu'au bout")
	_check(_world.get_children().any(func(node: Node) -> bool: return node is SpriteShatter), "mort : corps brise")
	while is_instance_valid(_boss) and frames < 120:
		frames += 1
		await physics_frame
	_check(frames < 30, "mort : boss libere %.2f s apres le bris" % (frames / 60.0))

# Le boss est pose sur le joueur colle au mur ; il doit sortir en moins de 0,3 s dans toutes les autres directions.
func _test_escape(wall: Vector2) -> void:
	for direction: Vector2 in SIDES:
		if direction == wall:
			continue
		for moment: StringName in [&"spray_windup", &"spray_recover", &"slam", &"lob", &"burst_windup", &"exposed", &"regroup"]:
			_spawn(Vector2.ZERO, 3 if moment in [&"burst_windup", &"exposed", &"regroup"] else 2, CENTER + wall * Vector2(510, 330))
			_player.position = CENTER + wall * Vector2(545, 420 if wall == Vector2.UP else 330)
			_boss._start(moment, 1.0, wall)
			await _until_frames(2)
			var start := _player.position
			var input: String = {Vector2.LEFT: "move_left", Vector2.RIGHT: "move_right", Vector2.UP: "move_up", Vector2.DOWN: "move_down"}[direction]
			Input.action_press(input)
			await _until_frames(17)
			Input.action_release(input)
			var travelled := (_player.position - start).dot(direction)
			_check(travelled >= 80.0, "sortie : mur %s, vers %s, %s : %.0f unites en 0,28 s" % [wall, direction, moment, travelled])

func _test_solid_again() -> void:
	_spawn(Vector2(20, 0), 1)
	_boss._start(&"slam", 0.3, Vector2.UP)
	await _until_frames(3)
	var start := _player.position
	await _until_action(&"walk")
	await _until_frames(2)
	_check(_boss.collision_layer == 0 and _player.position.distance_to(start) < 1.0, "collision : joueur superpose ni ejecte ni bloque")
	_player.position = Vector2(200, 200)
	await _until_frames(3)
	_check(_boss.collision_layer == 2, "collision : retablie une fois le joueur sorti")
