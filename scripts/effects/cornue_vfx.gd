class_name CornueVfx
extends RefCounted

const ACID: Array[Color] = [Color(0.86, 0.97, 0.6), Color(0.66, 0.84, 0.35), Color(0.38, 0.65, 0.24), Color(0.21, 0.46, 0.21), Color(0.07, 0.19, 0.12)]
const GLASS: Array[Color] = [Color(0.86, 0.93, 0.91), Color(0.6, 0.7, 0.72), Color(0.36, 0.46, 0.53)]
const GLASS_OUTLINE := Color(0.08, 0.1, 0.13)
const TRAIL := Color(0.3, 0.56, 0.25)
const JET_STEPS := 64
const SHARD_LENGTH := 60.0

static func acid(parent: Node, at: Vector2, direction: Vector2, count: int, speed: float, spread: float) -> void:
	AthanorVfx.embers(parent, at, direction, count, speed, spread, ACID)

static func splash(parent: Node, at: Vector2, radius: float) -> void:
	AthanorVfx.splash(parent, at, radius, ACID)

static func glass(parent: Node, at: Vector2, count: int, speed: float) -> void:
	MeleeStrikeVfx.burst(parent, at, Vector2.UP, GLASS[0], ceili(count * 0.5), speed, 180.0)
	MeleeStrikeVfx.burst(parent, at, Vector2.UP, GLASS[1], floori(count * 0.5), speed * 0.7, 180.0)

static func rupture(parent: Node, at: Vector2, count: int) -> void:
	AthanorVfx.roar(parent, at, ACID)
	PixelEffect.spawn(parent, at, 0.7, PixelEffect.ABOVE, _paint_flying_glass.bind(count, randf() * TAU))
	glass(parent, at, 20, 420.0)
	acid(parent, at, Vector2.UP, 24, 460.0, 110.0)

# "aim" renvoie [bec, direction du jet au sol], relatifs a l'effet.
static func jet(parent: Node, at: Vector2, duration: float, behind: bool, reach: float, aim: Callable) -> PixelEffect:
	return PixelEffect.spawn(parent, at, duration, PixelEffect.BELOW if behind else PixelEffect.ABOVE, _paint_jet.bind(reach, aim))

static func shards(parent: Node, from: Vector2, height: float, ends: PackedVector2Array, times: Vector3) -> PixelEffect:
	var targets := PackedVector2Array()
	for end in ends:
		targets.append(end - from)
	return PixelEffect.spawn(parent, from, times.x + times.y + times.z, PixelEffect.ABOVE, _paint_shards.bind(height, targets, times))

static func _paint_jet(effect: PixelEffect, progress: float, reach: float, aim: Callable) -> void:
	var state: Array = aim.call()
	var beak: Vector2 = state[0]
	var direction: Vector2 = state[1]
	var clock := progress * 60.0
	for stream in 3:
		var landing: Vector2 = direction * reach * [0.96, 0.7, 0.45][stream]
		var control := Vector2(lerpf(beak.x, landing.x, 0.6), beak.y - 26.0 + stream * 14.0 + landing.y * 0.35)
		for layer in 3:
			for i in JET_STEPS:
				var along := (i + fposmod(clock * 0.5, 1.0)) / JET_STEPS
				var point := beak.bezier_interpolate(beak.lerp(control, 0.667), landing.lerp(control, 0.667), landing, along)
				var wobble := sin(along * 16.0 - clock * 0.9 + stream * 2.0)
				point.y += wobble * 5.0 * along
				var size := maxi(1, roundi((8.0 - stream) * (1.0 - along * 0.35) + wobble)) - layer * 2
				if size > 0:
					effect.dot(point - Vector2.ONE * PixelEffect.BLOCK * size * 0.5, size, [ACID[4], ACID[2], ACID[1]][layer])
		for i in 7:
			var hop := fposmod(clock * 0.09 + i * 0.37 + stream * 0.2, 1.0)
			var side := Vector2(sin(i * 2.4 + floorf(clock * 0.09 + i * 0.37)) * 34.0, 8.0 * cos(i * 1.7)) * hop
			effect.dot(landing + side + Vector2.UP * sin(hop * PI) * 30.0, 2 + int(3.0 * (1.0 - hop)), ACID[i % 3])

static func _paint_shards(effect: PixelEffect, progress: float, height: float, targets: PackedVector2Array, times: Vector3) -> void:
	var time := progress * (times.x + times.y + times.z)
	var out := clampf(time / times.x, 0.0, 1.0)
	var back := clampf((time - times.x - times.y) / times.z, 0.0, 1.0)
	var away := out * (1.0 - back * back)
	for i in targets.size():
		var lift := Vector2.UP * height * (1.0 - away)
		var angle := targets[i].angle()
		if back > 0.0:
			angle += back * TAU
		elif out >= 1.0:
			angle += sin(i * 2.1) * 0.35
			lift = Vector2.UP * 7.0
		_shard(effect, targets[i] * away + lift, angle, SHARD_LENGTH * (0.85 + 0.25 * sin(i * 1.9)))

static func _paint_flying_glass(effect: PixelEffect, progress: float, count: int, seed_angle: float) -> void:
	for i in count:
		var angle := seed_angle + TAU * (i + 0.4 * sin(i * 5.1)) / count
		var reach := (150.0 + 90.0 * absf(sin(i * 2.7))) * (1.0 - pow(1.0 - progress, 2.0))
		var point := Vector2.from_angle(angle) * reach * Vector2(1.0, 0.8) + Vector2.DOWN * 150.0 * progress * progress
		_shard(effect, point, angle + progress * 5.0 * (1 if i % 2 == 0 else -1), (22.0 + 16.0 * absf(sin(i * 3.3))) * (1.0 - progress * progress))

static func _shard(effect: PixelEffect, center: Vector2, angle: float, length: float) -> void:
	var axis := Vector2.from_angle(angle)
	var side := axis.orthogonal()
	var step := PixelEffect.BLOCK
	for layer in 2:
		var half := length * 0.5 + (step if layer == 0 else 0.0)
		var widest := length * 0.16 + (step if layer == 0 else 0.0)
		for along in range(-floori(half / step), floori(half / step) + 1):
			var ratio := along * step / half
			var width := widest * (1.0 - absf(ratio - 0.2) / (0.8 if ratio > 0.2 else 1.2))
			for across in range(-floori(width / step), floori(width / step) + 1):
				var color := GLASS_OUTLINE if layer == 0 else GLASS[0 if across < 0 else (1 if across < 2 else 2)]
				effect.dot(center + axis * along * step + side * across * step, 1, color)
