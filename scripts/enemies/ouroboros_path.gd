class_name OuroborosPath
extends RefCounted

# Trace de la tete, un point tous les STEP. Une abscisse "arc" se compte depuis le premier point de la vie du serpent.

const STEP := 13.0
const TANGENT_REACH := 23.4
const ORBIT_SOFTNESS := 60.0

var points := PackedVector2Array()
var origin := 0

# radius > 0 : tourne autour de goal dans le sens turn ; sinon va droit sur goal puis continue.
static func trace(from: Vector2, heading: Vector2, goal: Vector2, radius: float, turn: float, length: float, bend: float) -> PackedVector2Array:
	var traced := PackedVector2Array()
	var at := from
	var angle := heading.angle()
	var has_passed := false
	for i in ceili(length / STEP):
		var offset := at - goal
		var wanted := angle
		if radius > 0.0:
			wanted = offset.angle() + turn * (PI * 0.5 + atan((offset.length() - radius) / ORBIT_SOFTNESS))
		elif not has_passed:
			has_passed = offset.length() < STEP * 2.0
			wanted = angle if has_passed else (-offset).angle()
		angle = rotate_toward(angle, wanted, STEP / bend)
		at += Vector2.from_angle(angle) * STEP
		traced.append(at)
	return traced

func start_at(at: Vector2, heading: Vector2) -> void:
	points = PackedVector2Array([at - heading * STEP, at])
	origin = 0

func end_arc() -> float:
	return (origin + points.size() - 1) * STEP

func point_at(arc: float) -> Vector2:
	var cell := clampf(arc / STEP - origin, 0.0, points.size() - 1.0)
	var index := mini(int(cell), points.size() - 2)
	return points[index].lerp(points[index + 1], cell - index)

func direction_at(arc: float) -> Vector2:
	var ahead := minf(arc + TANGENT_REACH, end_arc())
	return point_at(ahead - TANGENT_REACH * 2.0).direction_to(point_at(ahead))

func cut_after(arc: float) -> void:
	points.resize(clampi(ceili(arc / STEP) - origin + 1, 2, points.size()))

func forget_before(arc: float) -> void:
	var count := mini(floori(arc / STEP) - origin, points.size() - 2)
	if count > 0:
		points = points.slice(count)
		origin += count

func reversed_path() -> OuroborosPath:
	var path := OuroborosPath.new()
	path.points = points.duplicate()
	path.points.reverse()
	return path

# Relie en courbe la fin de ce chemin au debut du suivant, puis le prolonge avec lui.
func join(next: OuroborosPath) -> void:
	var from := points[-1]
	var to := next.points[0]
	var pull := from.distance_to(to) * 0.4
	var leave := from + points[-2].direction_to(from) * pull
	var arrive := to - to.direction_to(next.points[1]) * pull
	var last := from
	for i in range(1, 101):
		var at := from.bezier_interpolate(leave, arrive, to, i / 100.0)
		while last.distance_to(at) >= STEP:
			last = last.move_toward(at, STEP)
			points.append(last)
	points.append_array(next.points)

func wrap_on_circle(center: Vector2, radius: float, head_angle: float, turn: float, length: float) -> void:
	var count := ceili(length / STEP) + 4
	points.resize(count)
	origin = 0
	for i in count:
		points[i] = center + Vector2.from_angle(head_angle - turn * (count - 1 - i) * STEP / radius) * radius
