extends SceneTree

# Usage : bash tools/tests/boss_ouroboros_test.sh [attaques|issues|corps|phases|salle|sons]

const BOSS := "res://scenes/enemies/boss_03.tscn"
const TIMEOUT := 14.0
const FEET := Vector2(0, 52)
const CENTER := Vector2(672, 480)
const FLOOR := Rect2(84, 84, 1176, 792)
const SIDES: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
const INPUTS: Dictionary[String, Vector2] = {"move_left": Vector2.LEFT, "move_right": Vector2.RIGHT, "move_up": Vector2.UP, "move_down": Vector2.DOWN}
const REACTION := 0.25
const EFFECTS := "res://scripts/effects/"

var _failures := 0
var _world: Node2D
var _player: Node2D
var _boss: Node2D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	seed(11)
	_world = Node2D.new()
	root.add_child(_world)
	current_scene = _world
	for rect: Rect2 in [Rect2(24, 0, 40, 960), Rect2(1280, 0, 40, 960), Rect2(0, 24, 1344, 40), Rect2(0, 896, 1344, 40)]:
		_add_wall(rect)
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	_player.name = "1"
	_world.add_child(_player)
	var groups := OS.get_cmdline_user_args()
	if groups.is_empty() or groups.has("attaques"):
		await _test_constrict()
		await _test_bite()
		await _test_pools()
		await _test_trail()
		for boss_phase in [1, 2, 3]:
			await _test_always_announced(boss_phase)
	if groups.is_empty() or groups.has("issues"):
		await _test_ring_escape()
		await _test_still_player_is_pushed_inside()
		for boss_phase in [1, 2, 3]:
			await _test_way_out(boss_phase)
	if groups.is_empty() or groups.has("corps"):
		await _test_bullets()
		await _test_mixtures()
		await _test_core()
		await _test_one_impact()
		await _test_silhouette()
		await _test_cost()
	if groups.is_empty() or groups.has("phases"):
		await _test_intro()
		await _test_phases()
		await _test_big_hit()
		await _test_patterns()
		for boss_phase in [1, 2, 3]:
			await _test_death(boss_phase)
	if groups.is_empty() or groups.has("salle"):
		await _test_stays_in_room()
		await _test_two_halves()
	if groups.is_empty() or groups.has("sons"):
		await _test_sounds()
	print("RESULTAT : %s" % ("OK" if _failures == 0 else "%d echec(s)" % _failures))
	quit(_failures)

func _add_wall(rect: Rect2) -> void:
	var wall := StaticBody2D.new()
	wall.collision_layer = 16 + 64
	wall.collision_layer |= 8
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

# Le boss sort de terre au centre et referme son anneau, puis passe aux phases demandees.
func _spawn(feet: Vector2, boss_phase := 1) -> void:
	_release()
	if is_instance_valid(_boss):
		_boss.free()
	_boss = (load(BOSS) as PackedScene).instantiate()
	_boss.position = CENTER - FEET
	_world.add_child(_boss)
	_player.position = feet - FEET
	_boss.exposed_duration = 1.0
	_boss._rpc_reveal()
	while _boss.phase < boss_phase or _boss.action != &"walk":
		_boss._action_time = maxf(_boss._action_time, 0.0)
		if _boss.action == &"walk":
			_boss.take_damage(_boss.lifepoint - _boss.max_lifepoint * _boss.phase_thresholds[_boss.phase - 1])
		await physics_frame
	_boss.active = true
	_player.position = feet - FEET
	_boss._start_walk()
	_heal()

func _heal() -> void:
	_player.lifepoint = _player.max_lifepoint
	_player.can_take_damage = true

func _lost() -> float:
	return _player.max_lifepoint - _player.lifepoint

func _feet() -> Vector2:
	return _player.position + FEET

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

func _frames(count: int) -> void:
	for i in count:
		await physics_frame

func _release() -> void:
	for input in INPUTS:
		Input.action_release(input)

func _steer(goal: Vector2) -> void:
	var way: Vector2 = goal - _feet()
	for input in INPUTS:
		if way.length() > 12.0 and way.normalized().dot(INPUTS[input]) > 0.38:
			Input.action_press(input)
		else:
			Input.action_release(input)

func _alerts() -> Array:
	return get_nodes_in_group(&"Alerts").filter(func(node: Node) -> bool: return not node.is_queued_for_deletion())

func _test_constrict() -> void:
	var radius: float = 148.0
	var mask: int = _player.collision_mask
	_player.collision_mask = 0
	for case: Array in [[Vector2.ZERO, true], [Vector2(radius - 4.0, 0), true], [Vector2(0, radius - 4.0), true], [Vector2(0, 4.0 - radius), true], [Vector2(radius + 4.0, 0), false], [Vector2(0, radius + 4.0), false], [Vector2(-330, 0), false]]:
		await _spawn(CENTER)
		_check(_boss._try_coil(), "etreinte : possible au centre")
		await _until_action(&"constrict")
		await _frames(3)
		var center: Vector2 = _boss._bodies[0].ring.center
		var is_early := false
		_heal()
		while _boss.action == &"constrict":
			_player.position = center + case[0] - FEET
			if _boss._action_time < 1.55:
				is_early = is_early or _lost() > 0.0
				if _boss._action_time > 0.2 and _boss._action_time < 0.25:
					_check(_boss._ring_zone.warns_at(_feet()) == case[1], "etreinte : zone affichee en %s" % case[0])
			await physics_frame
		_check(not is_early and is_equal_approx(_lost(), _boss.constrict_damage if case[1] else 0.0), "etreinte en %s : %s" % [case[0], "touche" if case[1] else "epargne"])
	_player.collision_mask = mask

func _test_bite() -> void:
	for side: Vector2 in SIDES:
		for is_inside: bool in [true, false]:
			await _spawn(CENTER + side * 300.0)
			var tries := 0
			while _boss.action != &"bite_windup" and tries < 30:
				tries += 1
				if not _boss._try_hunt():
					_boss._start_walk()
					await _frames(20)
					continue
				await _until(func() -> bool: return _boss.action != &"hunt")
			if _boss.action != &"bite_windup":
				_check(false, "morsure vers %s : jamais lancee" % side)
				continue
			var zone: Node2D = _boss._zones[-1]
			_check(zone.warns_at(_feet()), "morsure : la zone vise le joueur (%s)" % side)
			var end: Vector2 = zone.global_position + zone._reach
			var out: Vector2 = Vector2(zone._reach.y, -zone._reach.x).normalized()
			while zone.warns_at(end + out):
				out *= 1.01
			_player.position = end + out * (0.95 if is_inside else 1.06) - FEET
			var is_early := false
			while is_instance_valid(zone) and not zone._has_landed:
				is_early = is_early or _lost() > 0.0
				await physics_frame
			await _frames(3)
			var jaw: Vector2 = _boss._bodies[0].pieces[0].ground + _boss._bodies[0].heading() * _boss.MOUTH_REACH
			_check(jaw.distance_to(end) < 30.0, "morsure : la gueule arrive au bout de la zone (%.0f)" % jaw.distance_to(end))
			_check(not is_early and is_equal_approx(_lost(), _boss.bite_damage if is_inside else 0.0), "morsure vers %s : %s" % [side, "touche dedans" if is_inside else "epargne juste dehors"])

func _test_pools() -> void:
	for is_inside: bool in [true, false]:
		await _spawn(CENTER + Vector2(300, 0))
		_boss._start_spit()
		await _until_action(&"spit")
		var head: RefCounted = _boss._bodies[0]
		_check(absf(head.heading().angle_to(_feet() - head.head_ground())) < PI * 0.25, "crachat : la tete fait face au joueur")
		await _until(func() -> bool: return _boss._zones.any(is_instance_valid))
		_check(_boss._zones.size() == 3, "crachat : trois flaques")
		var zone: Node2D = _boss._zones[0]
		_check(zone.warns_at(_feet()), "crachat : une flaque sur le joueur")
		for i in range(1, 3):
			_boss._zones[i]._damage = 0.0
		_player.position = zone.global_position - FEET + Vector2(_boss.pool_radius + (-4.0 if is_inside else 4.0), 0)
		var warned := 0
		var early := 0.0
		while not zone._has_landed:
			early = _lost()
			warned += 1
			await physics_frame
		_check(early == 0.0 and warned >= 21 and warned <= 48, "crachat : annonce %.2f s sans degat" % (warned / 60.0))
		await _frames(4)
		_check(is_equal_approx(_lost(), _boss.pool_damage if is_inside else 0.0), "crachat : %s" % ("touche dedans" if is_inside else "epargne a 4 unites"))
		_check(zone.is_burning() and zone._material.get_shader_parameter("mercury"), "crachat : la flaque reste, en mercure")

func _test_trail() -> void:
	for boss_phase: int in [1, 3]:
		await _spawn(CENTER, boss_phase)
		_boss._start(&"walk", 2.0)
		_boss._plan_glides(2.0)
		await _frames(100)
		var count: int = _boss._zones.filter(is_instance_valid).size()
		_check(count >= 2 if boss_phase == 3 else count == 0, "trainee : phase %d, %d flaques" % [boss_phase, count])

# Tout degat recu vient d'une zone affichee sur les pieds du joueur depuis au moins 0,35 s ; le corps seul ne blesse pas.
func _test_always_announced(boss_phase: int) -> void:
	await _spawn(CENTER, boss_phase)
	var hits := 0
	var wrong := 0
	var touched := 0
	var least := INF
	var seen: Dictionary[int, float] = {}
	var goal := CENTER
	for frame in 60 * 45:
		if frame % 50 == 0:
			goal = Vector2(randf_range(120, 1220), randf_range(120, 840))
		_steer(goal)
		_player.can_take_damage = true
		var before := _feet()
		for alert: Node2D in _alerts():
			seen[alert.get_instance_id()] = seen.get(alert.get_instance_id(), 0.0) + 1.0 / 60.0
		if _boss._pool.any(func(piece: Node2D) -> bool: return piece.visible and piece.ground.distance_to(before) < 40.0):
			touched += 1
		var covering: Array = _alerts().filter(func(alert: Node2D) -> bool: return alert.warns_at(before)).map(func(alert: Node2D) -> int: return alert.get_instance_id())
		var shown: Array = _alerts().filter(func(alert: Node2D) -> bool: return "_radius" in alert).map(func(alert: Node2D) -> Array: return [alert.get_instance_id(), alert.global_position, alert.current_end(), alert._radius, alert._ratio])
		await physics_frame
		if _lost() > 0.0:
			hits += 1
			# Une zone qui frappe puis disparait dans l'image ou le joueur y entre compte aussi.
			for zone: Array in shown:
				if load(EFFECTS + "ground_zone.gd").covers(_feet(), zone[1], zone[2], zone[3], zone[4]):
					covering.append(zone[0])
			covering += _alerts().filter(func(alert: Node2D) -> bool: return alert.warns_at(_feet())).map(func(alert: Node2D) -> int: return alert.get_instance_id())
			var longest := 0.0
			for id: int in covering:
				longest = maxf(longest, seen.get(id, 0.0))
			least = minf(least, longest)
			if longest < 0.35:
				wrong += 1
			_heal()
	_release()
	_check(hits > 3 and wrong == 0, "phase %d : %d coups, tous annonces (au moins %.2f s)" % [boss_phase, hits, least])
	_check(touched > 60, "phase %d : %d images au contact du corps, sans degat propre" % [boss_phase, touched])

func _test_ring_escape() -> void:
	for place: Vector2 in [Vector2.ZERO, Vector2(-470, 0), Vector2(470, 0), Vector2(0, -290), Vector2(0, 290), Vector2(-440, -240), Vector2(440, -240), Vector2(-440, 240), Vector2(440, 240), Vector2(-560, -360), Vector2(560, 360)]:
		await _spawn(CENTER)
		_player.position = CENTER + place - FEET
		_boss._target = _player
		if not _boss._try_coil():
			_check(absf(place.x) > 300.0 or absf(place.y) > 200.0, "etreinte refusee au bord, joueur en %s" % place)
			continue
		while _boss.action != &"constrict":
			await physics_frame
		await _frames(1)
		var ring: Dictionary = _boss._bodies[0].ring
		var way: Vector2 = Vector2.from_angle(ring.middle + PI)
		_check(FLOOR.has_point(ring.center + way * (_boss.coil_radius + 60.0)), "ouverture sur la salle, joueur en %s" % place)
		await _frames(int(REACTION * 60.0))
		var is_inside := true
		var exit_time := 0.0
		while _boss.action == &"constrict":
			var offset: Vector2 = _feet() - ring.center
			_steer(ring.center + way * 420.0 if absf(offset.angle_to(way)) < 0.4 or offset.length() < 60.0 else ring.center + way * 90.0)
			if is_inside and offset.length() > _boss.coil_radius:
				is_inside = false
				exit_time = _boss._action_time
			await physics_frame
		_release()
		_check(_lost() == 0.0 and not is_inside, "etreinte : sorti par l'ouverture en %.2f s, joueur en %s" % [exit_time, place])

func _test_still_player_is_pushed_inside() -> void:
	await _spawn(CENTER)
	_boss._try_coil()
	await _until_action(&"constrict")
	var center: Vector2 = _boss._bodies[0].ring.center
	var away := Vector2.from_angle(_boss._bodies[0].ring.middle)
	_player.position = center + away * 195.0 - FEET
	var crossed := false
	while _boss.action == &"constrict" and _boss._action_time < 1.55:
		_steer(center + away * 500.0)
		crossed = crossed or _feet().distance_to(center) > _boss._bodies[0].ring_radius()
		await physics_frame
	_release()
	_check(not crossed and _feet().distance_to(center) < _boss.constrict_radius, "etreinte : le corps fait mur et ramene le joueur (%.0f du centre)" % _feet().distance_to(center))
	await _until_action(&"recover")
	await _frames(2)
	_check(_boss.collision_layer == 0, "recuperation : le corps se traverse")
	_steer(center + away * 500.0)
	await _frames(50)
	_release()
	_check(_feet().distance_to(center) > 250.0, "recuperation : sorti a travers le corps")

# A chaque nouvelle zone posee sur un joueur, colle ou non a un mur, un point libre reste atteignable a pied avant l'impact.
func _test_way_out(boss_phase: int) -> void:
	for place: Vector2 in [CENTER, FLOOR.position, FLOOR.end, Vector2(FLOOR.end.x, FLOOR.position.y), Vector2(CENTER.x, FLOOR.end.y)]:
		await _spawn(place, boss_phase)
		var checked := 0
		var trapped := 0
		var solid_outside := 0
		var known: Dictionary[int, bool] = {}
		for frame in 60 * 16:
			_player.position = place - FEET
			_player.can_take_damage = false
			if _boss.collision_layer != 0 and _boss.action != &"constrict" and _boss._action_time > 0.05:
				solid_outside += 1
			for alert: Node2D in _alerts():
				if known.has(alert.get_instance_id()) or alert == _boss._ring_zone:
					continue
				known[alert.get_instance_id()] = true
				if alert.warns_at(place):
					checked += 1
					var reach: float = 330.0 * (alert._warning - alert._time - REACTION)
					if not _has_free_point(place, reach):
						trapped += 1
			await physics_frame
		_check(checked > 0 and trapped == 0 and solid_outside == 0, "issue : phase %d, joueur en %s, %d annonces sur lui, %d sans issue" % [boss_phase, place, checked, trapped])

func _has_free_point(from: Vector2, reach: float) -> bool:
	for step in range(1, 7):
		for turn in 24:
			var point := from + Vector2.from_angle(TAU * turn / 24.0) * reach * step / 6.0
			if FLOOR.grow(1.0).has_point(point) and not _alerts().any(func(alert: Node2D) -> bool: return alert.warns_at(point)):
				return true
	return false

func _shoot(from: Vector2, direction: Vector2, damage := 1.0, bounces := 0) -> Area2D:
	var bullet: Area2D = (load("res://scenes/projectiles/bullet_water.tscn") as PackedScene).instantiate()
	_world.add_child(bullet)
	bullet.setup(damage, 600.0, 2.0)
	bullet.shooter_id = 1
	bullet.set_bounce(bounces)
	bullet.launch(from, direction)
	return bullet

func _test_bullets() -> void:
	await _spawn(Vector2(120, 120))
	_boss._start(&"recover", 60.0)
	_boss._bodies[0].stop()
	await _frames(3)
	var life: float = _boss.lifepoint
	for slot in [0, 3, 6, 9, 13]:
		for side: Vector2 in SIDES:
			life = _boss.lifepoint
			var piece: Node2D = _boss._bodies[0].pieces[slot]
			_shoot(piece.center() - side * 130.0, side)
			await _frames(45)
			_check(is_equal_approx(life - _boss.lifepoint, 1.0), "balle : piece %d vers %s, %.0f degat" % [slot, side, life - _boss.lifepoint])
	var middle: Node2D = _boss._bodies[0].pieces[6]
	life = _boss.lifepoint
	_shoot(middle.center(), middle.direction)
	await _frames(45)
	_check(is_equal_approx(life - _boss.lifepoint, 1.0), "balle : tiree dans l'axe du corps, une touche")
	life = _boss.lifepoint
	var bouncing := _shoot(middle.center() + Vector2(0, 130), Vector2.UP, 1.0, 2)
	await _frames(10)
	_check(is_instance_valid(bouncing) and bouncing.bounces_remaining < 2, "rebond : la balle repart du corps")
	await _frames(120)
	_check(life - _boss.lifepoint >= 1.0 and life - _boss.lifepoint <= 3.0, "rebond : %.0f touche(s) pour 2 rebonds" % (life - _boss.lifepoint))

func _test_mixtures() -> void:
	await _spawn(Vector2(120, 120))
	_boss._start(&"recover", 60.0)
	_boss._bodies[0].stop()
	await _frames(3)
	var far: Node2D = _boss._bodies[0].pieces[7]
	_check(far.global_position.distance_to(_boss.global_position) > 200.0, "zones : le tonneau vise est loin de la tete")
	for type in [Ingredient.TypeAlchimie.FEU, Ingredient.TypeAlchimie.GLACE, Ingredient.TypeAlchimie.POISON, Ingredient.TypeAlchimie.ELECTRIQUE, Ingredient.TypeAlchimie.EXPLOSIF]:
		var zone: Resource = load(EFFECTS + "impact_area.gd").new()
		zone.type_alchimie = type
		zone.damage = 6.0
		zone.radius = 150.0
		zone.duration = 1.5
		var life: float = _boss.lifepoint
		zone.apply(_boss, far.global_position, 1)
		await _frames(110)
		_check(is_equal_approx(life - _boss.lifepoint, 6.0), "zone %s sur un tonneau : %.1f degats sur 6" % [Ingredient.TypeAlchimie.find_key(type), life - _boss.lifepoint])
		if type == Ingredient.TypeAlchimie.GLACE:
			_check(_boss.speed_multiplier < 1.0, "givre : le serpent ralentit")
	var burn: Resource = load(EFFECTS + "impact_damage.gd").new()
	burn.damage = 4.0
	burn.duration = 2.0
	_boss.lifepoint = _boss.max_lifepoint
	var before: float = _boss.lifepoint
	burn.apply(_boss, far.global_position, 1)
	load(EFFECTS + "mixtures/mixture_status_vfx.gd").attach(_boss, burn.get_signature(), 2.0)
	await _frames(140)
	_check(is_equal_approx(before - _boss.lifepoint, 4.0), "statut : brulure complete")
	_player.lifepoint = _player.max_lifepoint - 5.0
	var cure: Resource = load(EFFECTS + "impact_heal.gd").new()
	cure.amount = 3.0
	cure.apply(_boss, far.global_position, 1)
	_check(is_equal_approx(_lost(), 2.0), "soin : le tireur est soigne")
	_boss.active = true
	for source: Vector2 in [Vector2(300, 480), Vector2(1040, 480)]:
		_boss.lifepoint = _boss.max_lifepoint
		_boss._start(&"walk", 3.0)
		_boss._plan_glides(3.0)
		var pull: Resource = load(EFFECTS + "impact_pull.gd").new()
		pull.radius = 2000.0
		pull.duration = 1.6
		pull.pull_strength = 400.0
		pull.apply(_boss, source, 1)
		var start: float = _boss.global_position.distance_to(source)
		await _frames(94)
		var distance: float = _boss.global_position.distance_to(source)
		_check(distance < 300.0 or distance < start - 200.0, "attraction : la tete passe de %.0f a %.0f de la source" % [start, distance])
		await _frames(20)
		_check(not _boss._was_pulled, "attraction : prend fin")

# Un joueur ne tire ni depuis un mur, ni depuis l'interieur d'une piece encore touchable.
func _can_shoot_from(at: Vector2) -> bool:
	if not Rect2(92, 92, 1160, 740).has_point(at):
		return false
	for i in _boss._hurts.size():
		if not _boss._hurts[i].disabled and _boss._hurts[i].global_position.distance_to(at) < 90.0:
			return false
	return true

func _test_core() -> void:
	await _spawn(Vector2(120, 120), 3)
	_boss._bodies[0].stop()
	_boss._start(&"exposed", 60.0)
	await _frames(3)
	var core: Node2D = _boss._core
	_check(core.visible and not _boss._bodies[0].pieces[5].visible, "noyau : visible a la place d'un tonneau")
	for side: Vector2 in [Vector2.UP, Vector2.DOWN]:
		var life: float = _boss.lifepoint
		var along: Vector2 = _boss._bodies[0].pieces[5].direction.orthogonal() * (1.0 if side == Vector2.UP else -1.0)
		_shoot(core.global_position - along * 130.0, along)
		await _frames(45)
		_check(is_equal_approx(life - _boss.lifepoint, _boss.core_multiplier), "noyau : balle a %.0f degats pour 1" % (life - _boss.lifepoint))
	var doubled := 0
	for turn in 16:
		_boss.lifepoint = _boss.max_lifepoint
		var aim := Vector2.from_angle(TAU * turn / 16.0)
		var life: float = _boss.lifepoint
		var distance := 260.0
		while distance > 100.0 and not _can_shoot_from(core.global_position - aim * distance):
			distance -= 20.0
		_shoot(core.global_position - aim * distance, aim)
		await _frames(45)
		doubled += int(is_equal_approx(life - _boss.lifepoint, _boss.core_multiplier))
	_check(doubled >= 14, "noyau : %d tirs vises sur 16 comptent double" % doubled)
	var zone: Resource = load(EFFECTS + "impact_area.gd").new()
	zone.damage = 2.0
	zone.radius = 150.0
	zone.duration = 1.0
	var before: float = _boss.lifepoint
	zone.apply(core, core.global_position, 1)
	await _frames(80)
	_check(is_equal_approx(before - _boss.lifepoint, 2.0 * _boss.core_multiplier), "noyau : zone comptee une fois, doublee (%.1f)" % (before - _boss.lifepoint))
	_boss._start_walk()
	await _frames(3)
	_check(not core.visible and core.get_node("Hurtbox").collision_layer == 0, "noyau : cache hors repos")

# Balle a zone qui touche le noyau et le corps dans la meme image : une seule zone posee.
func _test_one_impact() -> void:
	await _spawn(Vector2(120, 120), 3)
	_boss._start(&"exposed", 60.0)
	_boss._bodies[0].stop()
	await _frames(3)
	var bullet := _shoot(Vector2(120, 700), Vector2.RIGHT, 1.0)
	var life: float = _boss.lifepoint
	bullet._on_area_entered(_boss._core.get_node("Hurtbox"))
	bullet._on_area_entered(_boss.get_node("Hurtbox"))
	_check(is_equal_approx(life - _boss.lifepoint, _boss.core_multiplier), "balle : consommee par la premiere piece touchee")
	await _frames(2)

# Joueur immobile dans chaque angle et contre chaque mur : ni la tete ni le corps ne quittent la salle, il est touche, et le combat finit.
func _test_stays_in_room() -> void:
	for place: Vector2 in [FLOOR.position, FLOOR.end, Vector2(FLOOR.end.x, FLOOR.position.y), Vector2(FLOOR.position.x, FLOOR.end.y), Vector2(CENTER.x, FLOOR.position.y), Vector2(CENTER.x, FLOOR.end.y), Vector2(FLOOR.position.x, CENTER.y), Vector2(FLOOR.end.x, CENTER.y)]:
		for run in 3:
			seed(100 + run)
			await _spawn(place)
			var worst := 0.0
			var hits := 0
			var frames := 0
			var last_hit := 0
			var longest := 0
			while is_instance_valid(_boss) and not _boss.is_dead and frames < 60 * 90:
				_player.position = place - FEET
				_player.can_take_damage = true
				for piece: Node2D in _boss._pool:
					if piece.visible:
						worst = maxf(worst, piece.ground.distance_to(piece.ground.clamp(Vector2(92, 92), Vector2(1252, 868))))
				if frames % 15 == 0:
					_boss.take_damage(_boss.max_lifepoint / 100.0)
				frames += 1
				await physics_frame
				if _lost() > 0.0:
					hits += 1
					last_hit = frames
					_heal()
				longest = maxi(longest, frames - last_hit)
			_check(worst < 6.0 and hits >= 3 and longest < 60 * 11 and frames < 60 * 90, "salle : joueur en %s, graine %d, corps hors des bords de %.0f, %d coups, %.1f s de repit au plus, fini en %.0f s" % [place, run, worst, hits, longest / 60.0, frames / 60.0])

func _test_two_halves() -> void:
	await _spawn(CENTER, 2)
	var mixed := 0
	for frame in 60 * 40:
		_player.can_take_damage = false
		_player.position = CENTER + Vector2(330 * sin(frame * 0.013), 200 * cos(frame * 0.009)) - FEET
		if _boss._bodies[0].pieces.any(func(piece: Node2D) -> bool: return _boss._bodies[1].pieces.any(func(other: Node2D) -> bool: return piece.ground.distance_to(other.ground) < 80.0)):
			mixed += 1
		await physics_frame
	_check(mixed < 60 * 40 * 0.08, "phase 2 : serpents superposes %.0f %% du temps" % (mixed / 24.0))

func _test_silhouette() -> void:
	await _spawn(Vector2(120, 120))
	_boss._start(&"recover", 60.0)
	_boss._bodies[0].stop()
	await _frames(3)
	for slot in [0, 4, 8, 12]:
		var piece: Node2D = _boss._bodies[0].pieces[slot]
		_player.position = piece.global_position + Vector2(0, -25)
		await _frames(25)
		_check(_boss._silhouettes.has(_player) and _boss._silhouettes[_player].modulate.a > 0.7, "silhouette : heros derriere la piece %d" % slot)
	_player.position = Vector2(120, 120)
	await _frames(25)
	_check(_boss._silhouettes[_player].modulate.a == 0.0, "silhouette : cachee loin du corps")

func _test_cost() -> void:
	await _spawn(CENTER + Vector2(200, 0), 2)
	for i in 10:
		_boss._rpc_zone(CENTER, CENTER + Vector2(60, 0), 70.0, 0.5, 30.0, 0.0, 0.0)
	await _frames(10)
	var physics := 0
	var drawing := 0
	for i in 240:
		var start := Time.get_ticks_usec()
		_boss._physics_process(1.0 / 60.0)
		for zone: Variant in _boss._zones:
			if is_instance_valid(zone):
				zone._physics_process(1.0 / 60.0)
		physics += Time.get_ticks_usec() - start
		start = Time.get_ticks_usec()
		_boss._process(1.0 / 60.0)
		drawing += Time.get_ticks_usec() - start
		await physics_frame
	_check(_boss._bodies.size() == 2 and (physics + drawing) / 240.0 < 3000.0, "cout : 2 serpents et 10 zones, %.2f ms de calcul et %.2f ms d'affichage par image" % [physics / 240000.0, drawing / 240000.0])

func _test_intro() -> void:
	_release()
	if is_instance_valid(_boss):
		_boss.free()
	_boss = (load(BOSS) as PackedScene).instantiate()
	_boss.position = CENTER - FEET
	_world.add_child(_boss)
	_player.position = CENTER + Vector2(200, 0) - FEET
	_heal()
	_boss._rpc_reveal()
	_boss.active = true
	var is_safe := true
	var counts: Array[int] = []
	while _boss.action != &"walk":
		_boss.take_damage(50.0)
		is_safe = is_safe and _boss.lifepoint == _boss.max_lifepoint and _lost() == 0.0 and _boss.collision_layer == 0
		if _boss._puddle.visible and _boss.action == &"intro":
			counts.append(_boss._pool.filter(func(piece: Node2D) -> bool: return piece.visible).size())
		await physics_frame
	var sorted := counts.duplicate()
	sorted.sort()
	_check(is_safe, "entree : boss invulnerable, joueur indemne")
	_check(counts[0] <= 1 and counts[-1] == 14 and counts == sorted, "entree : les pieces sortent une a une de la flaque")
	var chain: Array = _boss._bodies[0].pieces
	var gap: float = chain[0].ground.distance_to(chain[-1].ground)
	_check(gap < 260.0, "entree : l'anneau se referme (%.0f entre tete et queue)" % gap)

func _test_phases() -> void:
	await _spawn(CENTER + Vector2(300, 0))
	_boss.take_damage(_boss.max_lifepoint * 0.33)
	_check(_boss.phase == 1, "67 % : phase 1")
	_boss.take_damage(_boss.max_lifepoint * 0.02)
	await _until_action(&"phase2")
	_check(_boss.phase == 2, "66 % : phase 2")
	var life: float = _boss.lifepoint
	_boss.take_damage(10.0)
	_check(_boss.lifepoint == life, "scission : invulnerable")
	await _until_action(&"walk")
	await _frames(2)
	_check(_boss._bodies.size() == 2 and _boss._bodies.all(func(body: RefCounted) -> bool: return body.pieces.size() == 8), "scission : deux serpents de six tonneaux")
	_check(String(_boss._bodies[1].pieces[3].animation).begins_with("fissure"), "phase 2 : carapace fissuree")
	_boss.take_damage(_boss.max_lifepoint * 0.33)
	await _until_action(&"phase3")
	_check(_boss.phase == 3 and _alerts().is_empty(), "33 % : phase 3, zones retirees")
	var jump := 0.0
	var last: Array = _boss._bodies[0].pieces.map(func(piece: Node2D) -> Vector2: return piece.ground)
	while _boss.action == &"phase3":
		await physics_frame
		var now: Array = _boss._bodies[0].pieces.map(func(piece: Node2D) -> Vector2: return piece.ground)
		for i in now.size():
			jump = maxf(jump, now[i].distance_to(last[i]))
		last = now
	_check(jump < 60.0, "reunion : les pieces glissent sans saut (%.0f unites par image au plus)" % jump)
	await _frames(2)
	_check(_boss._bodies.size() == 1 and _boss._bodies[0].pieces.size() == 14, "reunion : un seul serpent de douze tonneaux")
	_check(String(_boss._bodies[0].pieces[3].animation).begins_with("a_nu") and String(_boss._pool[0].animation).begins_with("brisee"), "phase 3 : mercure a nu, tete brisee")

func _test_big_hit() -> void:
	await _spawn(CENTER)
	_boss._try_coil()
	await _until_action(&"constrict")
	_boss.take_damage(_boss.max_lifepoint * 0.9)
	_check(_boss.action == &"constrict" and _boss.phase == 1, "gros coup : l'etreinte en cours se termine")
	var seen: Array[int] = []
	await _until(func() -> bool:
		if not seen.has(_boss.phase):
			seen.append(_boss.phase)
		return _boss.phase == 3)
	_check(seen == [1, 2, 3], "gros coup : les deux ruptures sont jouees")

func _test_patterns() -> void:
	var expected: Array[Array] = [[&"constrict", &"bite", &"spit", &"recover"], [&"bite", &"spit", &"recover"], [&"constrict", &"bite", &"spit", &"exposed"]]
	for boss_phase in [1, 2, 3]:
		await _spawn(CENTER + Vector2(0, 120), boss_phase)
		var seen: Dictionary[StringName, bool] = {}
		var overflow := 0.0
		var two_bites := false
		for frame in 60 * 45:
			_player.can_take_damage = false
			_player.position = CENTER + Vector2((150 if boss_phase == 2 else 330) * sin(frame * 0.013), 200 * cos(frame * 0.009)) - FEET
			seen[_boss.action] = true
			two_bites = two_bites or (_boss.action == &"bite" and _boss._bite_duration() > 0.5)
			for piece: Node2D in _boss._pool:
				if piece.visible:
					overflow = maxf(overflow, piece.ground.distance_to(piece.ground.clamp(Vector2(94, 94), Vector2(1250, 866))))
			await physics_frame
		for action: StringName in expected[boss_phase - 1]:
			_check(seen.has(action), "phase %d : %s joue" % [boss_phase, action])
		_check(overflow <= 30.0, "phase %d : le corps reste dans la salle (%.0f au plus dans la marge)" % [boss_phase, overflow])
		if boss_phase == 2:
			_check(two_bites, "phase 2 : morsures croisees")

# Rend, a chaque depart de voix du boss : cle, temps de l'action, hauteur, position dans le fichier.
func _heard(until: Callable) -> Array:
	var audio: Node = root.get_node("AudioManager")
	var known := {}
	var heard := []
	while true:
		audio._last_played_at.clear()
		for voice: AudioStreamPlayer2D in _boss._voices:
			if not known.has(voice):
				known[voice] = true
				heard.append([voice.stream.resource_path.get_file().get_basename(), _boss._action_time, voice.pitch_scale, voice.bus, voice.get_playback_position()])
		if until.call():
			return heard
		await physics_frame
	return heard

func _is_silent() -> bool:
	return root.get_node("AudioManager")._sfx_2d_pool.all(func(player: AudioStreamPlayer2D) -> bool:
		return not player.playing or not player.stream.resource_path.contains("boss_ouroboros") or player.stream.resource_path.contains("_death"))

# Relance l'elan jusqu'a ce que tous les serpents mordent ; rend leur nombre.
func _launch_bite() -> int:
	for attempt in 30:
		_boss._stop_voices()
		if _boss._try_hunt():
			await _until(func() -> bool: return _boss.action != &"hunt")
		var biters: int = _boss._bodies.filter(func(body: RefCounted) -> bool: return body.acts()).size()
		if _boss.action == &"bite_windup" and biters == _boss._bodies.size():
			return biters
		_boss._start_walk()
		await _frames(20)
	return 0

func _test_sounds() -> void:
	for boss_phase: int in [1, 3]:
		await _spawn(CENTER, boss_phase)
		var closing: float = _boss.constrict_by_phase[boss_phase - 1]
		_boss._stop_voices()
		_boss._try_coil()
		await _until_action(&"constrict")
		var heard := await _heard(func() -> bool: return _boss.action != &"constrict")
		var keys := heard.map(func(entry: Array) -> String: return entry[0])
		_check(keys == ["boss_ouroboros_constrict", "boss_ouroboros_bite"], "son de l'etreinte : une annonce, une fermeture, phase %d %s" % [boss_phase, keys])
		_check(absf(_boss.CONSTRICT_SFX_CLOSE / heard[0][2] - closing) < 0.01 and heard[0][1] < 0.03, "son de l'etreinte : fermeture a %.2f s, zone a %.2f s" % [_boss.CONSTRICT_SFX_CLOSE / heard[0][2], closing])
		_check(absf(heard[1][1] - closing) < 0.03 and heard[1][4] >= _boss.BITE_SFX_CONTACT - 0.01, "son de l'etreinte : claquement a %.2f s, pris a %.2f s du fichier" % [heard[1][1], heard[1][4]])
	for boss_phase: int in [1, 2, 3]:
		await _spawn(CENTER + Vector2(300, 0), boss_phase)
		var biters := await _launch_bite()
		_check(_boss.action == &"bite_windup" and biters == _boss._bodies.size(), "son de la morsure : %d gueules, phase %d" % [biters, boss_phase])
		var warning: float = _boss.bite_windup_by_phase[boss_phase - 1] + _boss.LUNGE_TIME
		var heard := await _heard(func() -> bool: return _boss.action not in [&"bite_windup", &"bite"] or _boss._bites_left == 1 and boss_phase == 3)
		_check(heard.size() == biters and heard.all(func(entry: Array) -> bool: return entry[0] == "boss_ouroboros_bite" and entry[3] == AudioMix.ALERTS_BUS), "son de la morsure : une annonce par gueule, phase %d (%d)" % [boss_phase, heard.size()])
		for i in heard.size():
			_check(absf(heard[i][1] - 0.35 * i) < 0.04 and absf(_boss.BITE_SFX_CONTACT / heard[i][2] - warning) < 0.03, "son de la morsure : depart a %.2f s, machoire %.2f s apres pour %.2f s d'annonce" % [heard[i][1], _boss.BITE_SFX_CONTACT / heard[i][2], warning])
	for is_killed: bool in [false, true]:
		for attack: StringName in [&"bite_windup", &"spit"]:
			await _spawn(CENTER + Vector2(300, 0))
			if attack == &"bite_windup":
				await _launch_bite()
			else:
				_boss._start_spit()
				await _until_action(attack)
			await _until(func() -> bool: return not _is_silent())
			if attack == &"spit":
				await _until_action(&"recover")
			_check(not _is_silent(), "son coupe : %s sonne" % attack)
			_boss.take_damage(_boss.lifepoint if is_killed else _boss.max_lifepoint * 0.4)
			var left: Array = _boss._voices.values().map(func(stream: AudioStream) -> String: return stream.resource_path.get_file())
			_check(_is_silent() if is_killed else left == ["boss_ouroboros_split.ogg"], "son coupe : %s, %s" % [attack, "mort du boss" if is_killed else "changement de phase %s" % [left]])
	await _spawn(CENTER)
	_boss._try_coil()
	await _until_action(&"constrict")
	await _frames(20)
	_check(not _is_silent(), "son coupe : l'etreinte sonne")
	_boss.take_damage(_boss.lifepoint)
	_check(_is_silent(), "son coupe : etreinte, mort du boss")

func _test_death(boss_phase: int) -> void:
	await _spawn(CENTER, boss_phase)
	_boss._start_spit()
	await _until(func() -> bool: return _boss._zones.any(func(zone: Variant) -> bool: return is_instance_valid(zone) and zone.is_burning()))
	_heal()
	_boss.take_damage(_boss.lifepoint)
	await _frames(2)
	_check(_alerts().is_empty() and _boss.collision_layer == 0, "mort en phase %d : plus aucune zone ni mur" % boss_phase)
	var order: Array[int] = []
	var frames := 0
	var is_broken := false
	var chain: Array = _boss._bodies[0].pieces.duplicate()
	while is_instance_valid(_boss) and frames < 240:
		for slot in chain.size():
			if String(chain[slot].animation).begins_with("eclate") and slot not in order:
				order.append(slot)
		is_broken = is_broken or _world.get_children().any(func(node: Node) -> bool: return node is SpriteShatter)
		frames += 1
		await physics_frame
	var expected := range(chain.size() - 1, 0, -1)
	_check(order == Array(expected, TYPE_INT, "", null) and is_broken, "mort en phase %d : eclate de la queue a la tete, puis la tete se brise" % boss_phase)
	_check(frames < 160 and _lost() == 0.0, "mort en phase %d : boss libere en %.1f s, aucun degat" % [boss_phase, frames / 60.0])
