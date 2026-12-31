extends BossBase

const MOUTH: JSON = preload("res://assets/enemies/ouroboros/gueule.json")
const COMMITTED_ACTIONS: Array[StringName] = [&"constrict", &"bite", &"spit"]
const SKINS: Array[String] = ["idle", "fissure", "a_nu"]
const PATTERNS: Array[Array] = [[&"constrict", &"bite", &"spit"], [&"bite", &"spit"], [&"bite", &"constrict", &"spit"]]
const SEGMENTS := OuroborosBody.SEGMENTS
const HALF := 6
const CORE_SLOT := 5
const FRAME_RATE := 6.0
const CORE_FRAME_RATE := 8.0
const BIRTH_DURATION := 2.0
const INTRO_DURATION := 2.45
const SPLIT_TIME := 0.6
const GATHER_DURATION := 1.1
const PHASE_DURATIONS: Array[float] = [1.0, 1.7]
const CONSTRICT_HOLD := 0.15
const BITE_POSE_DURATION := 0.36
const SPIT_DURATION := 0.35
# Instants des fichiers : fermeture de l'anneau dans "constrict", machoire fermee dans "bite".
const CONSTRICT_SFX_CLOSE := 1.6
const BITE_SFX_CONTACT := 0.72
const SFX_LATE := 0.05
const DEATH_STAGGER := 0.075
const BURST_FRAME_RATE := 12.0
const BURST_FRAMES := 8
const BARE_BURST_FRAME := 3
const PUDDLE_FRAME_RATE := 10.0
const MOUTH_REACH := OuroborosPilot.MOUTH_REACH
const FLOOR_MARGIN := 64.0
const SOLID_RADIUS := 40.0
const SOLID_FREE_DISTANCE := 60.0
const SHELL_FLASH := 0.4
const PLAYER_SPEED := 330.0
const REACTION_TIME := 0.3
const SHELL_PARAMETERS: Array[StringName] = [&"flash", &"stretch", &"recoil", &"feet"]
const ORBIT_RADIUS := 300.0
const PULL_ORBIT_RADIUS := 170.0
const LUNGE_TIME := OuroborosPilot.LUNGE_TIME
const CORE_CLEARANCE := 320.0
const HEAD_VISUAL_RADIUS := 78.0
const PIECE_VISUAL_RADIUS := 54.0

@export var glide_speed_by_phase: Array[float] = [330.0, 330.0, 420.0]

@export_group("Etreinte")
@export var constrict_damage := 14.0
@export var constrict_radius := 148.0
@export var coil_radius := 265.0
@export var coil_speed := 1050.0
@export var constrict_by_phase: Array[float] = [1.6, 1.6, 1.45]

@export_group("Morsure")
@export var bite_damage := 12.0
@export var bite_radius := 72.0
@export var bite_reach := 460.0
@export var bite_windup_by_phase: Array[float] = [0.6, 0.6, 0.5]
@export var hunt_speed := 640.0
@export var hunt_distance := 330.0
@export var cross_stagger := 0.35

@export_group("Crachat")
@export var pool_damage := 6.0
@export var pool_radius := 70.0
@export var pool_flight := 0.7
@export var pool_duration := 3.0
@export var pool_count_by_phase: Array[int] = [3, 4, 5]
@export var spit_windup := 0.4

@export_group("Trainee")
@export var trail_radius := 34.0
@export var trail_step := 90.0
@export var trail_warning := 0.4
@export var trail_duration := 1.2

@export_group("Repos")
@export var recover_duration := 0.9
@export var exposed_duration := 2.0
@export var core_multiplier := 2.0

var _pool: Array[OuroborosPiece] = []
var _bodies: Array[OuroborosBody] = []
var _second_motion: SpriteMotion
var _shells: Array[ShaderMaterial] = [SpriteMotion.flat_material(Color.TRANSPARENT), SpriteMotion.flat_material(Color.TRANSPARENT)]
var _puddle: OuroborosPiece
var _core: OuroborosPiece
var _solids: Array[CollisionShape2D] = []
var _hurts: Array[CollisionShape2D] = []
var _ring_zone: GroundZone = null
var _target: Node2D = null
var _pilot: OuroborosPilot = null
var _spitter := 0
var _has_moved_away := false
var _pattern_index := 0
var _bites_left := 0
var _has_exposure := false
var _trail_from := Vector2.INF
var _planned_speed := 1.0
var _was_pulled := false
var _voices: Dictionary[AudioStreamPlayer2D, AudioStream] = {}
var _announced_bites: Array[OuroborosBody] = []
var _hit_frame := Vector2i.ZERO
var _hit_amount := 0.0
var _hit_parts := 0
var _hit_weight := 0.0

func _ready() -> void:
	super()
	y_sort_enabled = true
	motion.ground_line = GROUND_OFFSET.y / OuroborosPiece.PIXEL_SCALE
	_build_pieces()
	var body := OuroborosBody.new()
	body.path.start_at(ground_position(), Vector2.RIGHT)
	body.head_arc = body.path.end_arc()
	body.birth_arc = INF
	body.set_pieces(_chain([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, SEGMENTS + 2]))
	_bodies = [body]
	_share_materials()
	body.layout()
	_place_puddle(ground_position())

# 0 : premiere tete ; 1 a 12 : tonneaux ; 13, 14 : queues ; 15 : seconde tete ; 16 : noyau.
func _build_pieces() -> void:
	var kinds: Array[OuroborosPiece.Kind] = [OuroborosPiece.Kind.HEAD]
	for i in SEGMENTS:
		kinds.append(OuroborosPiece.Kind.SEGMENT)
	kinds.append_array([OuroborosPiece.Kind.TAIL, OuroborosPiece.Kind.TAIL, OuroborosPiece.Kind.HEAD, OuroborosPiece.Kind.CORE])
	for i in kinds.size():
		var piece: OuroborosPiece = _sprite if i == 0 else OuroborosPiece.new()
		piece.setup(self, kinds[i], i, 78.0 if kinds[i] == OuroborosPiece.Kind.HEAD else 56.0)
		if i > 0:
			add_child(piece)
			piece.owner = self
		_pool.append(piece)
	_core = _pool[-1]
	_core.add_child(_core_hurtbox())
	_second_motion = SpriteMotion.new(_pool[SEGMENTS + 3])
	_second_motion.ground_line = motion.ground_line
	add_child(_second_motion)
	_puddle = OuroborosPiece.new()
	_puddle.setup(self, OuroborosPiece.Kind.PUDDLE, 0, 0.0)
	_puddle.z_index = PixelEffect.BELOW
	add_child(_puddle)
	for i in SEGMENTS + 4:
		_hurts.append(_add_circle($Hurtbox, PIECE_VISUAL_RADIUS) if i > 0 else $Hurtbox/CollisionShape2D)
		_solids.append(_add_circle(self, SOLID_RADIUS) if i > 0 else $CollisionShape2D)

func _add_circle(parent: Node, radius: float) -> CollisionShape2D:
	var collision := CollisionShape2D.new()
	collision.shape = CircleShape2D.new()
	collision.shape.radius = radius
	collision.disabled = true
	parent.add_child(collision)
	return collision

func _core_hurtbox() -> Area2D:
	var area := Area2D.new()
	area.name = "Hurtbox"
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	var collision := _add_circle(area, 64.0 / OuroborosPiece.PIXEL_SCALE)
	collision.name = "CollisionShape2D"
	collision.disabled = false
	area.position = Vector2(0.0, (GROUND_OFFSET.y - 57.0) / OuroborosPiece.PIXEL_SCALE)
	return area

func _chain(indexes: Array) -> Array[OuroborosPiece]:
	var chain: Array[OuroborosPiece] = []
	for index: int in indexes:
		chain.append(_pool[index])
	return chain

func _share_materials() -> void:
	for i in _bodies.size():
		for piece in _bodies[i].pieces.slice(1):
			piece.material = _shells[i]
	_core.material = _shells[0]

func _send_state(peer_id: int) -> void:
	super(peer_id)
	_rpc_bodies.rpc_id(peer_id, _bodies.map(func(body: OuroborosBody) -> Array: return body.pack()), _puddle.ground)

@rpc("authority", "call_remote", "reliable")
func _rpc_bodies(states: Array, puddle: Vector2) -> void:
	_place_puddle(puddle)
	_bodies.clear()
	for state: Array in states:
		var body := OuroborosBody.new()
		body.unpack(state, _pool)
		_bodies.append(body)
	_show_bodies()

func _share_bodies() -> void:
	_rpc_bodies.rpc(_bodies.map(func(body: OuroborosBody) -> Array: return body.pack()), _puddle.ground)
	_show_bodies()

func _show_bodies() -> void:
	for piece in _pool:
		piece.set_present(false)
	_share_materials()
	for body in _bodies:
		body.layout()

@rpc("authority", "call_local", "reliable")
func _rpc_plans(plans: Array) -> void:
	for i in mini(plans.size(), _bodies.size()):
		if not plans[i].is_empty():
			_bodies[i].follow(plans[i])

@rpc("authority", "call_local", "reliable")
func _rpc_ring(center: Vector2, turn: float, duration: float) -> void:
	var closed_radius := OuroborosBody.full_length(SEGMENTS) / TAU
	_bodies[0].start_ring(center, turn, coil_radius, closed_radius, duration)

func _home(index: int) -> Rect2:
	return _pilot.sector(_bodies, index)

func _next_action() -> void:
	match action:
		&"dormant":
			_start_intro()
		&"walk":
			_attack()
		&"coil":
			_start_constrict()
		&"constrict":
			_rest()
		&"hunt":
			_start_bite()
		&"bite_windup":
			_start(&"bite", _bite_duration())
		&"bite":
			_bites_left -= 1
			if _bites_left > 0:
				_start_bite()
			else:
				_rest()
		&"aim":
			if _has_moved_away or _pilot.faces(_bodies[_spitter], _target_ground()):
				_start_spit_windup()
			else:
				_has_moved_away = true
				var away := []
				away.resize(_bodies.size())
				away[_spitter] = _pilot.move_away(_bodies[_spitter], _home(_spitter), _target_ground(), hunt_speed)
				var duration: float = away[_spitter].delay + away[_spitter].travel
				_plan_glides(duration, [_spitter], away)
				_start(&"back_off", duration)
		&"back_off":
			_start_spit(false)
		&"spit_windup":
			_start(&"spit", SPIT_DURATION)
		&"spit":
			_rest()
		_:
			_start_walk()

func _advance() -> void:
	if _has_pending_phase():
		_start(StringName("phase%d" % (phase + 1)), PHASE_DURATIONS[phase - 1])
	else:
		_next_action()

func _is_committed() -> bool:
	return action in COMMITTED_ACTIONS

func _is_passable() -> bool:
	return action != &"constrict"

func _rest() -> void:
	if phase == 3:
		_start(&"exposed", exposed_duration)
	else:
		_start(&"recover", recover_duration)

func _start_intro() -> void:
	_pilot = OuroborosPilot.new(_room_area(0.0))
	var body := _bodies[0]
	var radius := OuroborosBody.full_length(SEGMENTS) / TAU
	var heading := Vector2.from_angle(randf() * TAU)
	body.path.start_at(ground_position(), heading)
	body.birth_arc = body.head_arc
	var plan := body.new_plan(ground_position(), radius, 1.0 if randf() < 0.5 else -1.0, OuroborosBody.full_length(SEGMENTS) + radius * 1.8, BIRTH_DURATION, OuroborosPilot.LUNGE_BEND, _pilot.room)
	_share_bodies()
	_start(&"intro", INTRO_DURATION)
	_rpc_plans.rpc([plan])

func _start_walk() -> void:
	_target = _pick_target()
	var duration := pause_by_phase[phase - 1] * _pause_multiplier
	_plan_glides(duration)
	_start(&"walk", duration)

func _pick_target() -> Node2D:
	var living := get_tree().get_nodes_in_group("Players").filter(func(player: Node2D) -> bool: return not player.is_dead)
	return living.pick_random() if not living.is_empty() else null

func _target_ground() -> Vector2:
	return _target.global_position + GROUND_OFFSET if is_instance_valid(_target) and active else _room_area(0.0).get_center()

func _plan_glides(duration: float, busy: Array[int] = [], plans := []) -> void:
	_planned_speed = speed_multiplier
	_was_pulled = is_being_pulled()
	var goal := _pull_target_position + GROUND_OFFSET if _was_pulled else _target_ground()
	var radius := PULL_ORBIT_RADIUS if _was_pulled else ORBIT_RADIUS
	var bend := OuroborosPilot.BENDS[1 if _was_pulled else 0]
	var pace := maxf(glide_speed_by_phase[phase - 1], _pull_strength if _was_pulled else 0.0) * speed_multiplier
	plans.resize(_bodies.size())
	for i in _bodies.size():
		if i not in busy:
			plans[i] = _pilot.glide(_bodies[i], _home(i), goal, radius, pace, duration, bend)
	_rpc_plans.rpc(plans.map(func(plan: Variant) -> Dictionary: return plan if plan != null else {}))

func _attack() -> void:
	if _pick_target() == null or not active:
		_start_walk()
		return
	if not is_instance_valid(_target) or _target.is_dead:
		_target = _pick_target()
	var pattern: Array = PATTERNS[phase - 1]
	for i in pattern.size():
		var attack: StringName = pattern[_pattern_index % pattern.size()]
		_pattern_index += 1
		if (attack == &"constrict" and _try_coil()) or (attack == &"bite" and _try_hunt()) or (attack == &"spit" and _start_spit()):
			return

func _try_coil() -> bool:
	var plan := _pilot.coil(_bodies[0], _target_ground(), coil_radius, coil_speed)
	if plan.is_empty():
		return false
	_rpc_plans.rpc([plan])
	_start(&"coil", plan.delay + plan.travel)
	return true

func _start_constrict() -> void:
	var plan := _bodies[0].plan
	var duration := constrict_by_phase[phase - 1]
	_rpc_ring.rpc(plan.goal, plan.turn, duration)
	_start(&"constrict", duration + CONSTRICT_HOLD)

func _try_hunt() -> bool:
	_bites_left = 2 if phase == 3 else 1
	var plans := []
	var hunters: Array[int] = []
	var duration := 0.0
	for i in _bodies.size():
		var plan := _pilot.hunt(_bodies[i], _home(i), _target_ground(), hunt_distance, bite_reach - 30.0, hunt_speed)
		plans.append(plan)
		if not plan.is_empty():
			hunters.append(i)
			duration = maxf(duration, plan.delay + plan.travel)
	if hunters.is_empty():
		return false
	for i in hunters:
		plans[i].travel = duration - plans[i].delay
	_plan_glides(duration, hunters, plans)
	_start(&"hunt", duration)
	return true

func _start_bite() -> void:
	var plans := []
	var zones := []
	var biters: Array[int] = []
	var windup := bite_windup_by_phase[phase - 1]
	for i in _bodies.size():
		var bite := _pilot.bite(_bodies[i], _home(i), _target_ground(), bite_reach, bite_radius)
		if bite.is_empty() or not _leaves_way_out(bite.from, bite.to, bite_radius, windup + LUNGE_TIME, zones):
			plans.append(null)
			continue
		bite.plan.delay = windup + cross_stagger * biters.size()
		biters.append(i)
		plans.append(bite.plan)
		zones.append(bite)
	if biters.is_empty():
		if _bites_left == 2 or phase != 3:
			_start_spit()
		else:
			_rest()
		return
	_plan_glides(_bite_time(biters.size()) + recover_duration, biters, plans)
	_start(&"bite_windup", windup, zones[0].plan.heading)
	for i in zones.size():
		_warn_bite(zones[i], cross_stagger * i, windup + LUNGE_TIME)

func _bite_time(count: int) -> float:
	return bite_windup_by_phase[phase - 1] + cross_stagger * (count - 1) + BITE_POSE_DURATION

func _bite_duration() -> float:
	return cross_stagger * (_bodies.filter(func(body: OuroborosBody) -> bool: return body.acts()).size() - 1) + BITE_POSE_DURATION

func _warn_bite(bite: Dictionary, delay: float, warning: float) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay, false, true).timeout
		if is_dead or action not in [&"bite_windup", &"bite"]:
			return
	_rpc_zone.rpc(bite.from, bite.to, bite_radius, warning, 0.0, 0.0, bite_damage * _damage_multiplier)

func _open_points(points: PackedVector2Array) -> PackedVector2Array:
	var kept := PackedVector2Array()
	var planned := []
	for point in points:
		if _leaves_way_out(point, point, pool_radius, pool_flight, planned):
			kept.append(point)
			planned.append({"from": point, "to": point, "radius": pool_radius})
	return kept

# Chaque joueur vise doit garder, a pied et apres un temps de reaction, un point libre de toute zone posee ou prevue.
func _leaves_way_out(from: Vector2, to: Vector2, radius: float, warning: float, planned: Array) -> bool:
	var lanes := planned + [{"from": from, "to": to, "radius": radius}]
	var placed := _zones.filter(is_instance_valid)
	var is_blocked := func(point: Vector2) -> bool:
		return lanes.any(func(lane: Dictionary) -> bool: return GroundZone.covers(point, lane.from, lane.to, lane.get("radius", bite_radius) + 6.0)) or placed.any(func(zone: GroundZone) -> bool: return zone.warns_at(point))
	var area := _room_area(FLOOR_MARGIN + 26.0)
	var reach := PLAYER_SPEED * maxf(0.0, warning - REACTION_TIME)
	for player: Node2D in get_tree().get_nodes_in_group("Players"):
		var feet := player.global_position + GROUND_OFFSET
		if player.is_dead or not is_blocked.call(feet):
			continue
		var is_open := false
		for i in 96:
			var point := feet + Vector2.from_angle(TAU * i / 24.0) * reach * (i / 24 + 1) / 4.0
			if area.has_point(point) and not is_blocked.call(point):
				is_open = true
				break
		if not is_open:
			return false
	return true

# La tete se tourne d'abord vers la cible ; de deux serpents, celui qui y arrive le plus vite crache.
func _start_spit(is_first_try := true) -> bool:
	if is_first_try:
		_has_moved_away = false
	var plans := []
	var best := INF
	var least := 0.0
	for i in _bodies.size():
		var plan := _pilot.turn_to(_bodies[i], _home(i), _target_ground(), hunt_speed)
		var duration: float = 0.0 if plan.is_empty() else plan.delay + plan.travel
		var rank := duration if _pilot.is_home(_bodies[i], _home(i)) else duration + 10.0
		if rank < best:
			best = rank
			least = duration
			_spitter = i
			plans.clear()
			plans.resize(_bodies.size())
			plans[i] = plan
	if least == 0.0:
		_start_spit_windup()
		return true
	_plan_glides(least, [_spitter], plans)
	_start(&"aim", least)
	return true

func _start_spit_windup() -> void:
	var plans := []
	plans.resize(_bodies.size())
	_spitter = mini(_spitter, _bodies.size() - 1)
	plans[_spitter] = _pilot.spit(_bodies[_spitter], _home(_spitter), _target_ground(), spit_windup)
	_plan_glides(spit_windup + SPIT_DURATION + recover_duration, [_spitter], plans)
	_start(&"spit_windup", spit_windup)

@rpc("authority", "call_local", "reliable")
func _rpc_pools(points: PackedVector2Array, damage: float) -> void:
	var from := _mouth_position()
	for i in points.size():
		var zone := _add_zone(points[i], points[i], pool_radius, pool_flight, pool_duration, 0.0, damage)
		var arc := OuroborosVfx.arc(get_parent(), from, points[i], 0.0, pool_flight, false)
		zone.tree_exiting.connect(arc.queue_free)
		zone.landed.connect(OuroborosVfx.splash.bind(get_parent(), points[i], pool_radius))

func _add_zone(from: Vector2, to: Vector2, radius: float, warning: float, linger := 0.0, grow := 0.0, damage := 0.0) -> GroundZone:
	var zone := super(from, to, radius, warning, linger, grow, damage)
	zone.set_mercury()
	zone.show_contour()
	return zone

func _walk_to_target() -> void:
	if _planned_speed != speed_multiplier or _was_pulled != is_being_pulled():
		_plan_glides(maxf(_action_duration - _action_time, 0.05))
	if phase == 3:
		_leave_trail()

func _process_pull(_delta: float) -> bool:
	return false

func _leave_trail() -> void:
	var body := _bodies[0]
	var at := body.path.point_at(body.tail_arc() - 40.0)
	if not _trail_from.is_finite():
		_trail_from = at
	elif _trail_from.distance_to(at) >= trail_step:
		_rpc_zone.rpc(_trail_from, at, trail_radius, trail_warning, trail_duration, 0.0, pool_damage * _damage_multiplier)
		_trail_from = at

func _on_action_started() -> void:
	_trail_from = Vector2.INF
	if action != &"constrict":
		_clear_ring_zone()
		for body in _bodies:
			body.finish_ring()
	match action:
		&"intro":
			_play_sfx("boss_ouroboros_intro", global_position)
			OuroborosVfx.splash(get_parent(), _puddle.ground, 70.0)
		&"bite_windup":
			_announced_bites.clear()
		&"constrict":
			_play_sfx("boss_ouroboros_constrict", global_position, CONSTRICT_SFX_CLOSE / constrict_by_phase[phase - 1])
		&"spit":
			_play_sfx("boss_ouroboros_spit", _mouth_position())
			OuroborosVfx.drops(get_parent(), _mouth_position(), Vector2.UP, 14, 360.0, 40.0)
			_shake(4.0, 0.12)
			if multiplayer.is_server():
				_rpc_pools.rpc(_open_points(_landing_points(pool_count_by_phase[phase - 1])), pool_damage * _damage_multiplier)
		&"exposed":
			OuroborosVfx.splash(get_parent(), _bodies[0].pieces[CORE_SLOT].ground, 60.0)
			OuroborosVfx.weak_point(_core, _action_duration)
		&"phase2":
			_play_sfx("boss_ouroboros_split", global_position)
			_shake(3.0, SPLIT_TIME)
		&"phase3":
			_play_sfx("boss_ouroboros_phase", global_position)
			_shake(3.0, GATHER_DURATION)
			if _bodies.size() > 1:
				OuroborosVfx.splash(get_parent(), _bodies[0].pieces[-1].ground, 80.0)
				OuroborosVfx.splash(get_parent(), _bodies[1].pieces[0].ground, 90.0)
			if multiplayer.is_server():
				_gather_halves()

func _play_sfx(key: String, at: Vector2, pitch := 1.0, from := 0.0) -> void:
	var voice := AudioManager.play_sfx_at(key, at, 0.0, pitch, from)
	if voice != null:
		_voices[voice] = voice.stream

# Une voix est partagee : un autre son a pu la reprendre.
func _stop_voices() -> void:
	for voice in _voices:
		if voice.stream == _voices[voice]:
			voice.stop()
	_voices.clear()

# Un client arrive en pleine annonce prend le son en cours de route : la machoire claque toujours au contact.
func _announce_bite(body: OuroborosBody) -> void:
	var windup := bite_windup_by_phase[phase - 1]
	var elapsed: float = body.clock - (body.plan.delay - windup)
	if elapsed <= 0.0 or body in _announced_bites:
		return
	_announced_bites.append(body)
	var pitch := BITE_SFX_CONTACT / (windup + LUNGE_TIME)
	_play_sfx("boss_ouroboros_bite", body.pieces[0].center(), pitch, elapsed * pitch if elapsed > SFX_LATE else 0.0)

func _on_action_tick() -> void:
	var delta := get_physics_process_delta_time()
	for body in _bodies:
		body.advance(delta)
	match action:
		&"intro":
			_intro_tick()
		&"constrict":
			_constrict_tick()
		&"bite_windup", &"bite":
			_bite_tick(delta)
		&"phase2":
			if _passed(SPLIT_TIME):
				_split()
		&"phase3":
			if _passed(GATHER_DURATION):
				_break_shell()
	_layout()

func _layout() -> void:
	for body in _bodies:
		body.layout()
	var lead := _bodies[0].pieces[0]
	var shift := lead.ground - GROUND_OFFSET - global_position
	if shift != Vector2.ZERO:
		global_position += shift
		for body in _bodies:
			body.layout()
		_place_puddle(_puddle.ground)
	facing = lead.direction
	_place_core()
	_place_shapes()

func _place_puddle(at: Vector2) -> void:
	_puddle.place(at, Vector2.RIGHT)

func _place_core() -> void:
	var is_exposed := action == &"exposed" and not is_dead
	var host := _bodies[0].pieces[CORE_SLOT]
	if is_exposed:
		_core.place(host.ground, Vector2.RIGHT)
		host.set_present(false)
	if _core.visible != is_exposed:
		_core.set_present(is_exposed)
		_core.get_node("Hurtbox").set_deferred("collision_layer", 128 if is_exposed else 0)

# Noyau a nu : les balles passent a travers les pieces qui l'entourent.
func _place_shapes() -> void:
	for i in _hurts.size():
		_hurts[i].global_position = _pool[i].center()
		_solids[i].global_position = _pool[i].ground
		var is_hittable := _pool[i].visible and not (_core.visible and _pool[i].ground.distance_to(_core.ground) < CORE_CLEARANCE)
		if _hurts[i].disabled == is_hittable:
			_hurts[i].set_deferred("disabled", not is_hittable)

# L'anneau ne fait mur que la ou personne n'est deja dessus ; entre le museau et la queue rien ne bloque.
func _update_body() -> void:
	var is_solid := not _is_passable()
	collision_layer = BODY_LAYER if is_solid else 0
	for i in _solids.size():
		if not is_solid or not _pool[i].visible:
			_solids[i].disabled = true
		elif _solids[i].disabled:
			_solids[i].disabled = _is_stepped_on(_solids[i].global_position)

func _is_stepped_on(at: Vector2) -> bool:
	return get_tree().get_nodes_in_group("Players").any(func(player: Node2D) -> bool:
		return not player.is_dead and (player.global_position + GROUND_OFFSET).distance_to(at) < SOLID_FREE_DISTANCE)

func _intro_tick() -> void:
	if floori(_action_time * 8.0) != floori(_previous_time * 8.0) and _action_time < BIRTH_DURATION * 0.8:
		OuroborosVfx.drops(get_parent(), _puddle.ground, Vector2.UP, 6, 260.0, 60.0)
	if _passed(BIRTH_DURATION + 0.1):
		OuroborosVfx.roar(get_parent(), _bodies[0].pieces[0].center())
		_shake(9.0, 0.45)

func _constrict_tick() -> void:
	var body := _bodies[0]
	if body.ring.is_empty():
		return
	_warn_with_tint()
	var duration: float = body.ring.duration
	if not is_instance_valid(_ring_zone) and _action_time < duration - 0.02:
		_ring_zone = GroundZone.spawn(get_parent(), body.ring.center, body.ring.center, constrict_radius, duration, 0.0, 0.0, constrict_damage * _damage_multiplier)
		_ring_zone.set_ratio(1.0)
		_ring_zone._time = _action_time
	if floori(_action_time * 5.0) != floori(_previous_time * 5.0):
		MeleeStrikeVfx.dust(get_parent(), body.pieces[randi_range(1, SEGMENTS)].ground)
	if _passed(duration):
		_play_sfx("boss_ouroboros_bite", body.pieces[0].center(), 1.0, BITE_SFX_CONTACT)
		OuroborosVfx.drops(get_parent(), body.pieces[0].center(), Vector2.UP, 16, 380.0, 70.0)
		_shake(11.0, 0.3)

func _bite_tick(delta: float) -> void:
	for body in _bodies:
		if not body.acts():
			continue
		_announce_bite(body)
		var before := body.clock - delta
		var contact: float = body.plan.delay + LUNGE_TIME
		if body.clock > body.plan.delay and before < contact:
			MeleeStrikeVfx.trail(body.pieces[0], get_parent(), Vector2.ZERO, 0.6, OuroborosVfx.TRAIL)
		if before < contact and body.clock >= contact:
			var mouth := body.head_ground() + body.heading() * MOUTH_REACH
			MeleeStrikeVfx.ground_slam(get_parent(), mouth, bite_radius)
			OuroborosVfx.drops(get_parent(), mouth, Vector2.UP, 12, 320.0, 70.0)
			_shake(8.0, 0.2)

func _split() -> void:
	var whole := _bodies[0]
	var middle := whole.pieces[HALF].center()
	for spot: Vector2 in [middle, whole.pieces[-1].center()]:
		OuroborosVfx.splash(get_parent(), spot, 80.0)
		OuroborosVfx.shell(get_parent(), spot)
	OuroborosVfx.roar(get_parent(), middle)
	for piece in whole.pieces:
		OuroborosVfx.shell(get_parent(), piece.center())
	_shake(11.0, 0.45)
	HitStop.trigger_for_damage(1.0, 1.0)
	if not multiplayer.is_server():
		return
	whole.stop()
	var second := OuroborosBody.new()
	second.path = whole.path.reversed_path()
	second.head_arc = whole.path.end_arc() - whole.tail_arc()
	second.path.cut_after(second.head_arc)
	second.set_pieces(_chain([SEGMENTS + 3, 12, 11, 10, 9, 8, 7, SEGMENTS + 1]))
	whole.set_pieces(_chain([0, 1, 2, 3, 4, 5, 6, SEGMENTS + 2]))
	_bodies = [whole, second]
	_pilot.share_room(whole.pieces[HALF / 2].ground, second.path.point_at(second.head_arc - second.length() * 0.5))
	_share_bodies()

# Une seule trace : celle de la seconde moitie, un raccord, puis celle de la premiere.
func _gather_halves() -> void:
	if _bodies.size() < 2:
		return
	var front := _bodies[0]
	var back := _bodies[1]
	front.stop()
	back.stop()
	front.path.forget_before(front.tail_arc())
	var front_arcs := front.pieces.map(func(piece: OuroborosPiece) -> float: return front.path.end_arc() - front.head_arc + front.offset_of(front.pieces.find(piece)))
	var back_arcs := back.pieces.map(func(piece: OuroborosPiece) -> float: return back.head_arc - back.offset_of(back.pieces.find(piece)))
	back.path.join(front.path, _pilot.room)
	var whole := OuroborosBody.new()
	whole.path = back.path
	whole.head_arc = whole.path.end_arc() - front_arcs[0]
	whole.set_pieces(_chain([0, 1, 2, 3, 4, 5, 6, 12, 11, 10, 9, 8, 7, SEGMENTS + 1]))
	var loose := PackedFloat32Array()
	for i in HALF + 1:
		loose.append(front_arcs[i] - front_arcs[0])
	for i in range(1, HALF + 2):
		loose.append(whole.head_arc - back_arcs[i])
	whole.gather(loose, GATHER_DURATION)
	_bodies = [whole]
	_share_bodies()

func _break_shell() -> void:
	for piece in _bodies[0].pieces:
		OuroborosVfx.shell(get_parent(), piece.center())
		OuroborosVfx.drops(get_parent(), piece.center(), Vector2.UP, 4, 300.0, 90.0)
	OuroborosVfx.roar(get_parent(), _bodies[0].pieces[0].center())
	_shake(15.0, 0.45)
	HitStop.trigger_for_damage(1.0, 1.0)

func _on_death_tick() -> void:
	if _has_exploded:
		_animate()
	for i in _pool.size():
		var age := _death_age(i)
		if _pool[i].visible and age >= 0.0 and age - get_physics_process_delta_time() < 0.0:
			OuroborosVfx.shell(get_parent(), _pool[i].center())
			OuroborosVfx.drops(get_parent(), _pool[i].center(), Vector2.UP, 6, 280.0, 80.0)
			_shake(4.0, 0.1)

func _on_explode() -> void:
	for body in _bodies:
		OuroborosVfx.splash(get_parent(), body.pieces[0].ground, 90.0)
	if _bodies.size() > 1:
		_second_motion.die()
	OuroborosVfx.roar(get_parent(), _bodies[0].pieces[0].center())
	_shake(14.0, 0.45)
	HitStop.trigger_for_damage(1.0, 1.0)

# De la queue a la tete ; la tete part avec motion.die().
func _death_age(index: int) -> float:
	for body in _bodies:
		var slot := body.pieces.find(_pool[index])
		if slot > 0:
			return _action_time - (body.pieces.size() - 1 - slot) * DEATH_STAGGER * (SEGMENTS + 1.0) / (body.pieces.size() - 1)
	return -1.0

func _die_and_free() -> void:
	await get_tree().create_timer(death_duration + 0.7, false).timeout
	queue_free()

func _on_died() -> void:
	super()
	_core.set_present(false)
	_core.get_node("Hurtbox").set_deferred("collision_layer", 0)
	_bodies[0].pieces[CORE_SLOT].set_present(true)

func _mouth_position() -> Vector2:
	for body in _bodies:
		if body.acts():
			return _mouth_of(body.pieces[0])
	return _mouth_of(_bodies[0].pieces[0])

func _mouth_of(head: OuroborosPiece) -> Vector2:
	var parts := String(head.animation).split("-")
	var frames: Array = MOUTH.data[parts[0]][parts[1]]
	var pixel: Array = frames[mini(head.frame, frames.size() - 1)]
	return head.ground + Vector2(pixel[0], pixel[1]) * OuroborosPiece.PIXEL_SCALE

func _animate() -> void:
	if _bodies.is_empty():
		return
	var skin := SKINS[_skin()]
	for i in _bodies.size():
		var body := _bodies[i]
		for parameter in SHELL_PARAMETERS:
			var value: Variant = body.pieces[0].material.get_shader_parameter(parameter)
			_shells[i].set_shader_parameter(parameter, value * Color(1.0, 1.0, 1.0, SHELL_FLASH) if value is Color else value)
		for slot in body.pieces.size():
			var piece := body.pieces[slot]
			if slot == 0:
				if not _has_exploded:
					_animate_head(body, piece)
			elif is_dead and _death_age(piece.index) >= 0.0:
				_animate_burst(piece, _death_age(piece.index))
			else:
				piece.show_frame(skin, (int(_action_time * FRAME_RATE) + slot) % 4)
	_core.show_frame("idle", int(_action_time * CORE_FRAME_RATE) % 6)
	_animate_puddle()

func _skin() -> int:
	if (action == &"phase2" and _bodies.size() == 1) or (action == &"phase3" and _action_time < GATHER_DURATION):
		return phase - 2
	return phase - 1

func _animate_head(body: OuroborosBody, head: OuroborosPiece) -> void:
	var pose := _head_pose(body)
	var base: String = pose[0]
	if _skin() == 2:
		base = "brisee" if base == "idle" else base + "_p3"
	var count := head.sprite_frames.get_frame_count(StringName(base + "-00"))
	var progress: float = pose[1]
	head.show_frame(base, int(_action_time * FRAME_RATE) % count if progress < 0.0 else int(progress * count))

# [animation, avancement de 0 a 1 ; negatif : boucle]
func _head_pose(body: OuroborosBody) -> Array:
	match action:
		&"intro":
			if _action_time > BIRTH_DURATION:
				return ["mord", (_action_time - BIRTH_DURATION) / BITE_POSE_DURATION]
			if _action_time > BIRTH_DURATION - 0.5:
				return ["ouvre", (_action_time - BIRTH_DURATION + 0.5) / 0.5]
		&"constrict":
			var closing: float = _action_time / constrict_by_phase[phase - 1]
			return ["ouvre", closing * 1.3] if closing < 1.0 else ["mord", 0.3]
		&"bite_windup", &"bite":
			if body.acts():
				var windup := bite_windup_by_phase[phase - 1]
				if body.clock >= body.plan.delay:
					return ["mord", (body.clock - body.plan.delay) / BITE_POSE_DURATION]
				if body.clock > body.plan.delay - windup:
					return ["ouvre", (body.clock - body.plan.delay + windup) / windup * 1.4]
		&"spit_windup":
			if body.acts():
				return ["crache", _action_time / _action_duration * 0.5]
		&"spit":
			if body.acts():
				return ["crache", 0.5 + _action_time / SPIT_DURATION * 0.5]
	return ["hit", _hit_pose_age / HIT_POSE_DURATION] if _hit_pose_age < HIT_POSE_DURATION and not is_dead else ["idle", -1.0]

func _animate_burst(piece: OuroborosPiece, age: float) -> void:
	piece.set_shadow(false)
	var skipped := BARE_BURST_FRAME if phase == 3 else 0
	var frame := int(age * BURST_FRAME_RATE) + skipped
	piece.sprite_frames = OuroborosPiece.FRAMES[OuroborosPiece.Kind.SEGMENT if frame < BURST_FRAMES else OuroborosPiece.Kind.PUDDLE]
	if frame < BURST_FRAMES:
		piece.show_frame("eclate", frame)
		return
	var fade := int((age - (BURST_FRAMES - skipped) / BURST_FRAME_RATE) * PUDDLE_FRAME_RATE)
	piece.show_frame("disparition", fade)
	piece.modulate.a = 0.0 if fade >= 5 else 1.0

func _animate_puddle() -> void:
	var is_open := action == &"dormant" or (action == &"intro" and not is_dead)
	_puddle.visible = is_open
	if action == &"dormant":
		_puddle.show_frame("apparition", int(_action_time * BURST_FRAME_RATE) if is_finite(_action_duration) else 0)
	elif _bodies[0].tail_arc() < _bodies[0].birth_arc:
		_puddle.show_frame("boucle", int(_action_time * FRAME_RATE) % 4)
	else:
		_puddle.show_frame("disparition", int((_action_time - BIRTH_DURATION) * PUDDLE_FRAME_RATE))

func _flash_hit() -> void:
	super()
	if _bodies.size() > 1:
		_second_motion.hit(Vector2.ZERO, SpriteMotion.RECOIL_DISTANCE, HIT_STRENGTH)

func take_damage(amount: float) -> void:
	take_part_damage(amount, 0)

# Une zone touche plusieurs pieces dans la meme image : un seul coup, au plus fort des poids.
func take_part_damage(amount: float, index: int) -> void:
	var weight := core_multiplier if index == _core.index and action == &"exposed" else 1.0
	var frame := Vector2i(Engine.get_process_frames(), Engine.get_physics_frames())
	var is_same_hit := frame == _hit_frame and amount == _hit_amount and _hit_parts & (1 << index) == 0
	if not is_same_hit:
		_hit_frame = frame
		_hit_amount = amount
		_hit_parts = 0
		_hit_weight = 0.0
	_hit_parts |= 1 << index
	if weight > _hit_weight:
		var added := amount * (weight - _hit_weight)
		_hit_weight = weight
		super.take_damage(added)

# Seules les tetes doivent rester lisibles sous la barre de vie : le corps couvre presque toute la salle.
func screen_rect() -> Rect2:
	var highest := _pool[0]
	for body in _bodies:
		if body.pieces[0].global_position.y < highest.global_position.y:
			highest = body.pieces[0]
	var texture := SpriteMotion.current_texture(highest)
	var used := SpriteMotion.used_rect(texture)
	return highest.get_global_transform_with_canvas() * Rect2(used.position - texture.get_size() * 0.5 + highest.offset, used.size)

func _hides(player: Node2D, is_shown: bool) -> bool:
	if is_dead or not visible or player.is_dead:
		return false
	var margin := SILHOUETTE_MARGIN if is_shown else -SILHOUETTE_MARGIN
	return _pool.any(func(piece: OuroborosPiece) -> bool:
		return piece.visible and player.global_position.y < piece.global_position.y and player.global_position.distance_to(piece.center()) < margin + (HEAD_VISUAL_RADIUS if piece.kind == OuroborosPiece.Kind.HEAD else PIECE_VISUAL_RADIUS))

func _clear_ring_zone() -> void:
	if is_instance_valid(_ring_zone):
		_ring_zone.set_physics_process(false)
		_ring_zone.queue_free()
	_ring_zone = null

func _clear_zones() -> void:
	super()
	_clear_ring_zone()
	_stop_voices()

func _draw() -> void:
	pass

func _get_death_sfx_key() -> String:
	return "boss_ouroboros_death"
