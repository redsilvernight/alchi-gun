class_name OuroborosBody
extends RefCounted

# Un serpent : sa trace, son elan en cours et ses pieces. pack() suffit a le reconstruire chez un client tardif.

const SEGMENTS := 12
const HEAD_GAP := 78.0
const SEGMENT_GAP := 68.0
const HEAD_FRONT := 85.0
const TAIL_TIP := 156.0
const TRACE_MARGIN := 400.0
const RING_BLEND := 0.2
const LAG_BLEND := 0.2
const LAG_LIMIT := 260.0

var path := OuroborosPath.new()
var pieces: Array[OuroborosPiece] = []
var head_arc := 0.0
var birth_arc := -INF
var plan := {}
var clock := 0.0
var ring := {}

var _is_traced := true

var _offsets := PackedFloat32Array()
var _loose_offsets := PackedFloat32Array()
var _gather_time := 0.0
var _gather_duration := 0.0
var _lag := 0.0

static func chain_length(segments: int) -> float:
	return HEAD_GAP + SEGMENT_GAP * segments

# Longueur a l'ecran, du museau a la pointe de la queue.
static func full_length(segments: int) -> float:
	return chain_length(segments) + HEAD_FRONT + TAIL_TIP

func set_pieces(chain: Array[OuroborosPiece]) -> void:
	pieces = chain
	_offsets.resize(chain.size())
	for i in chain.size():
		_offsets[i] = 0.0 if i == 0 else HEAD_GAP + SEGMENT_GAP * (i - 1)

func length() -> float:
	return _offsets[-1]

func head_ground() -> Vector2:
	return path.point_at(head_arc)

func heading() -> Vector2:
	return path.direction_at(head_arc)

func tail_arc() -> float:
	return head_arc - length()

func trace_plan(next: Dictionary) -> PackedVector2Array:
	return OuroborosPath.trace(next.point, next.heading, next.goal, next.radius, next.turn, next.length, next.bend, next.area)

func _head_index() -> int:
	return mini(ceili(head_arc / OuroborosPath.STEP) - path.origin, path.points.size() - 1)

# Point de la trace le plus proche de la tete d'ou un virage serre tient dans l'aire ; -1 : aucun a moins de limit.
func retreat_to(area: Rect2, limit: float) -> int:
	var head := _head_index()
	for index in range(head, maxi(0, head - ceili(limit / OuroborosPath.STEP) - 1), -1):
		var at := path.points[index]
		if OuroborosPath.can_turn_inside(at, path.points[index - 1].direction_to(at).angle(), area.grow(1.0)):
			return index
	return -1

# from : ou est la tete ; arc : ou commence la nouvelle trace, plus loin en arriere s'il faut reculer pendant "retreat".
func new_plan(goal: Vector2, radius: float, turn: float, distance: float, travel: float, bend: float, area: Rect2, retreat_limit := 0.0) -> Dictionary:
	var head := _head_index()
	var kept := retreat_to(area, retreat_limit)
	if kept < 0:
		kept = head
	var last := path.points[kept]
	return {
		"from": head_arc, "arc": head_arc if kept == head else (path.origin + kept) * OuroborosPath.STEP,
		"point": last, "heading": path.points[kept - 1].direction_to(last), "area": area,
		"goal": goal, "radius": radius, "turn": turn, "length": distance, "travel": travel, "bend": bend,
		"recoil": 0.0, "retreat": 0.0, "delay": 0.0, "acts": false,
	}

func follow(next: Dictionary) -> void:
	finish_ring()
	_lag = next.from - head_arc if absf(next.from - head_arc) < LAG_LIMIT else 0.0
	head_arc = next.from
	plan = next
	clock = 0.0
	_is_traced = false
	if plan.retreat == 0.0:
		_trace_ahead()

func _trace_ahead() -> void:
	_is_traced = true
	head_arc = plan.arc
	path.cut_after(plan.arc)
	path.points[-1] = plan.point
	path.points.append_array(trace_plan(plan))

func stop() -> void:
	path.cut_after(head_arc)
	plan = {}
	clock = 0.0

func acts() -> bool:
	return not plan.is_empty() and plan.acts

func start_ring(center: Vector2, turn: float, from_radius: float, to_radius: float, duration: float) -> void:
	path.cut_after(head_arc)
	var middle := (head_ground() - center).angle() - turn * length() * 0.5 / from_radius
	ring = {"center": center, "turn": turn, "middle": middle, "from": from_radius, "to": to_radius, "duration": duration}
	plan = {}
	clock = 0.0

func ring_radius() -> float:
	return lerpf(ring.from, ring.to, clampf(clock / ring.duration, 0.0, 1.0))

func finish_ring() -> void:
	if ring.is_empty():
		return
	path.wrap_on_circle(ring.center, ring.to, ring.middle + ring.turn * length() * 0.5 / ring.to, ring.turn, length())
	head_arc = path.end_arc()
	birth_arc = -INF
	ring = {}

func advance(delta: float) -> void:
	clock += delta
	_lag = move_toward(_lag, 0.0, absf(_lag) * delta / LAG_BLEND + delta)
	_gather_time += delta
	if plan.is_empty():
		return
	var start: float = plan.arc
	if clock < plan.retreat:
		head_arc = lerpf(plan.from, start, smoothstep(0.0, plan.retreat, clock))
		return
	if not _is_traced:
		_trace_ahead()
	if clock < plan.delay:
		head_arc = start - plan.recoil * smoothstep(0.0, (plan.delay - plan.retreat) * 0.7, clock - plan.retreat)
		return
	var progress := clampf((clock - plan.delay) / plan.travel, 0.0, 1.0)
	head_arc = lerpf(start - plan.recoil, start + plan.length, progress)
	path.forget_before(tail_arc() - TRACE_MARGIN)

# Rassemble derriere la tete les pieces encore dispersees sur la trace.
func gather(loose_offsets: PackedFloat32Array, duration: float) -> void:
	_loose_offsets = loose_offsets
	_gather_time = 0.0
	_gather_duration = duration

func offset_of(slot: int) -> float:
	if _gather_time >= _gather_duration:
		return _offsets[slot]
	return lerpf(_loose_offsets[slot], _offsets[slot], smoothstep(0.0, 1.0, _gather_time / _gather_duration))

func layout() -> void:
	for slot in pieces.size():
		var arc := head_arc - _lag - offset_of(slot)
		var at := path.point_at(arc)
		var facing := path.direction_at(arc)
		if not ring.is_empty():
			var radius := ring_radius()
			var angle: float = ring.middle + ring.turn * (length() * 0.5 - _offsets[slot]) / radius
			var blend := clampf(clock / RING_BLEND, 0.0, 1.0)
			at = at.lerp(ring.center + Vector2.from_angle(angle) * radius, blend)
			facing = facing.slerp(Vector2.from_angle(angle + ring.turn * PI * 0.5), blend)
		pieces[slot].place(at, facing)
		pieces[slot].set_present(arc >= birth_arc)

func pack() -> Array:
	return [path.points, path.origin, head_arc, birth_arc, plan, clock, ring, _loose_offsets, _gather_time, _gather_duration, pieces.map(func(piece: OuroborosPiece) -> int: return piece.index), _is_traced]

func unpack(state: Array, pool: Array[OuroborosPiece]) -> void:
	path.points = state[0]
	path.origin = state[1]
	head_arc = state[2]
	birth_arc = state[3]
	plan = state[4]
	clock = state[5]
	ring = state[6]
	_loose_offsets = state[7]
	_gather_time = state[8]
	_gather_duration = state[9]
	_is_traced = state[11]
	var chain: Array[OuroborosPiece] = []
	for index: int in state[10]:
		chain.append(pool[index])
	set_pieces(chain)
