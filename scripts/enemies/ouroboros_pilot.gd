class_name OuroborosPilot
extends RefCounted

# Choisit les traces de L'Ouroboros (serveur seulement). Chaque trace reste dans son aire par construction (OuroborosPath.trace) ;
# seule une morsure peut finir trop pres d'un mur pour repartir : l'elan suivant commence alors par reculer sur la trace.

const BENDS: Array[float] = [156.0, 110.0]
const LUNGE_BEND := 110.0
const LUNGE_TIME := 0.12
const MOUTH_REACH := Vector2(125.0, 75.0)
const HEAD_MARGIN := 94.0
const SECTOR_GAP := 100.0
const HALF_WIDTH := 60.0
const RETREAT_LIMIT := 390.0
const RETREAT_SPEED := 900.0
const RETREAT_TIMES := Vector2(0.12, 0.35)
const RETURN_SPEED := 640.0
const COIL_LENGTH := 3400.0
const COIL_PRECISION := 14.0
const HUNT_LENGTH := 1200.0
const HUNT_ANGLE := 0.35
const AIM_LENGTH := 700.0
const AIM_ANGLE := 0.5
const AIM_DISTANCE := 130.0
const AWAY_LENGTH := 300.0
const ZONE_BACK := 40.0

var room := Rect2()
var _is_first_left := true

func _init(p_room: Rect2) -> void:
	room = p_room.grow(-HEAD_MARGIN)

# Deux serpents : chacun garde sa moitie de salle, et n'en sort que le temps d'une morsure.
func share_room(first: Vector2, second: Vector2) -> void:
	_is_first_left = first.x < second.x

func sector(bodies: Array[OuroborosBody], index: int) -> Rect2:
	if bodies.size() < 2:
		return room
	var half := Rect2(room.position, Vector2((room.size.x - SECTOR_GAP) * 0.5, room.size.y))
	if (index == 0) != _is_first_left:
		half.position.x = room.end.x - half.size.x
	return half

func fit_circle(center: Vector2, radius: float, area: Rect2) -> Vector2:
	var free := area.grow(-radius)
	var middle := area.get_center()
	return center.clamp(free.position.min(middle), free.end.max(middle))

# Un serpent qui vient de se separer rejoint sa moitie, plus vite et sans mordre, avant d'y rester.
func is_home(body: OuroborosBody, home: Rect2) -> bool:
	return home == room or body.retreat_to(home, RETREAT_LIMIT if body.acts() else 0.0) >= 0

func _area_for(body: OuroborosBody, home: Rect2) -> Rect2:
	return home if is_home(body, home) else room

func _plan(body: OuroborosBody, area: Rect2, goal: Vector2, radius: float, turn: float, length: float, travel: float, bend: float) -> Dictionary:
	var plan := body.new_plan(goal, radius, turn, length, travel, bend, area, RETREAT_LIMIT)
	if plan.arc < body.head_arc - OuroborosPath.STEP:
		plan.retreat = clampf((body.head_arc - plan.arc) / RETREAT_SPEED, RETREAT_TIMES.x, RETREAT_TIMES.y)
		plan.delay = plan.retreat
	return plan

# Des deux sens de rotation, garde celui qui demande le moins de demi-tour.
func glide(body: OuroborosBody, home: Rect2, goal: Vector2, radius: float, pace: float, duration: float, bend := BENDS[0]) -> Dictionary:
	var area := _area_for(body, home)
	radius = minf(radius, minf(home.size.x, home.size.y) * 0.5 - 20.0)
	var center := fit_circle(goal, radius, home) if area == home else home.get_center()
	var best := {}
	var least := INF
	for turn: float in [1.0, -1.0]:
		var plan := _plan(body, area, center, radius, turn, 0.0, duration, bend)
		var cost := absf(plan.heading.angle_to((plan.point - center).orthogonal() * -turn))
		if cost < least:
			least = cost
			best = plan
	best.travel = maxf(duration - best.retreat, 0.05)
	best.length = (pace if area == home else maxf(pace, RETURN_SPEED)) * best.travel
	return best

func coil(body: OuroborosBody, target: Vector2, radius: float, speed: float) -> Dictionary:
	var center := fit_circle(target, radius + HALF_WIDTH, room)
	if target.distance_to(center) > radius - HALF_WIDTH - 40.0:
		return {}
	var best := {}
	for turn: float in [1.0, -1.0]:
		var plan := _plan(body, room, center, radius, turn, COIL_LENGTH, 1.0, BENDS[0])
		var steps := _coil_steps(body.trace_plan(plan), center, radius, turn)
		if steps > 0 and (best.is_empty() or steps * OuroborosPath.STEP < best.length):
			best = plan
			best.length = steps * OuroborosPath.STEP
			best.travel = best.length / speed
	return best

# Assez long pour que tout le corps soit sur le cercle, puis jusqu'a ce que l'ouverture donne sur la salle.
func _coil_steps(points: PackedVector2Array, center: Vector2, radius: float, turn: float) -> int:
	var on_circle := 0
	var chain := OuroborosBody.chain_length(OuroborosBody.SEGMENTS)
	var needed := ceili((chain + OuroborosPath.TANGENT_REACH) / OuroborosPath.STEP)
	var gap := TAU - chain / radius
	for i in points.size():
		on_circle = on_circle + 1 if absf(points[i].distance_to(center) - radius) < COIL_PRECISION else 0
		var way_out := (points[i] - center).angle() + turn * gap * 0.5
		if on_circle >= needed and room.has_point(center + Vector2.from_angle(way_out) * (radius + 90.0)):
			return i + 1
	return 0

func hunt(body: OuroborosBody, home: Rect2, target: Vector2, near: float, far: float, speed: float) -> Dictionary:
	if not is_home(body, home):
		return {}
	var best := {}
	var least := far
	for bend in BENDS:
		var plan := _plan(body, home, target, 0.0, 0.0, HUNT_LENGTH, 1.0, bend)
		var last: Vector2 = plan.point - plan.heading * OuroborosPath.STEP
		var steps := 0
		for point in body.trace_plan(plan):
			steps += 1
			var to_target := target - point
			if to_target.length() < least and to_target.length() > MOUTH_REACH.x and absf(last.direction_to(point).angle_to(to_target)) < HUNT_ANGLE:
				least = to_target.length()
				best = plan
				best.length = steps * OuroborosPath.STEP
				if least < near:
					break
			last = point
		if least < near:
			break
	if not best.is_empty():
		best.travel = maxf(best.length / speed, 0.25)
	return best

# Trace qui amene la tete face a la cible, avant de cracher ; {} : elle y est deja.
func turn_to(body: OuroborosBody, home: Rect2, target: Vector2, speed: float) -> Dictionary:
	var plan := _plan(body, _area_for(body, home), target, 0.0, 0.0, AIM_LENGTH, 1.0, LUNGE_BEND)
	var least := _aim_error(plan.point, plan.heading, target)
	if least < AIM_ANGLE and plan.retreat == 0.0:
		return {}
	var last: Vector2 = plan.point
	var steps := 0
	var best := 1
	for point in body.trace_plan(plan):
		steps += 1
		var error := _aim_error(point, last.direction_to(point), target)
		last = point
		if error < least:
			least = error
			best = steps
			if error < AIM_ANGLE:
				break
	plan.length = best * OuroborosPath.STEP
	plan.travel = plan.length / speed
	return plan

# Cible a l'interieur du virage : la tete tournerait autour sans lui faire face, elle s'en eloigne d'abord.
func move_away(body: OuroborosBody, home: Rect2, target: Vector2, speed: float) -> Dictionary:
	var head := body.head_ground()
	return _plan(body, _area_for(body, home), head + target.direction_to(head) * AWAY_LENGTH * 2.0, 0.0, 0.0, AWAY_LENGTH, AWAY_LENGTH / speed, LUNGE_BEND)

func faces(body: OuroborosBody, target: Vector2) -> bool:
	return _aim_error(body.head_ground(), body.heading(), target) < AIM_ANGLE

func _aim_error(at: Vector2, heading: Vector2, target: Vector2) -> float:
	return absf(heading.angle_to(target - at)) + (1.0 if at.distance_to(target) < AIM_DISTANCE else 0.0)

func spit(body: OuroborosBody, home: Rect2, target: Vector2, windup: float) -> Dictionary:
	var plan := _plan(body, _area_for(body, home), target, 0.0, 0.0, OuroborosPath.STEP * 2.0, 0.15, BENDS[0])
	plan.recoil = OuroborosPath.STEP * 2.0
	plan.delay = windup
	plan.acts = true
	return plan

func bite(body: OuroborosBody, home: Rect2, target: Vector2, reach: float, radius: float) -> Dictionary:
	if not is_home(body, home):
		return {}
	var plan := _plan(body, home, target, 0.0, 0.0, 0.0, LUNGE_TIME, LUNGE_BEND)
	var from: Vector2 = plan.point
	var to_target := target - from
	if to_target.length() > reach or absf(plan.heading.angle_to(to_target)) > 0.9:
		return {}
	plan.area = Rect2()
	plan.length = maxf(to_target.length() - MOUTH_REACH.x * 0.8, 60.0)
	var last := from
	var end := from
	var steps := 0
	for point in body.trace_plan(plan):
		if not room.has_point(point):
			break
		steps += 1
		last = end
		end = point
	if steps == 0:
		return {}
	plan.length = minf(plan.length, steps * OuroborosPath.STEP)
	var mouth := end + last.direction_to(end) * MOUTH_REACH
	var start := from + from.direction_to(mouth) * ZONE_BACK
	if not GroundZone.covers(target, start, mouth, radius * 0.8):
		return {}
	plan.recoil = 30.0
	plan.acts = true
	return {"plan": plan, "from": start, "to": mouth}
