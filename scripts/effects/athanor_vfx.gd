class_name AthanorVfx
extends RefCounted

const WHITE_HOT := Color(1.0, 0.96, 0.8)
const GOLD := Color(1.0, 0.78, 0.32)
const ORANGE := Color(1.0, 0.45, 0.1)
const EMBER := Color(0.78, 0.2, 0.08)
const SOOT := Color(0.16, 0.11, 0.12)
const SMOKE: Array[Color] = [Color(0.5, 0.44, 0.44), Color(0.36, 0.31, 0.33), Color(0.22, 0.18, 0.21)]
const BRICK := Color(0.45, 0.22, 0.17)
const TRAIL := Color(1.0, 0.5, 0.18)
const EMBER_ARC_HEIGHT := 190.0
const FIRE: Array[Color] = [WHITE_HOT, GOLD, ORANGE, EMBER, SOOT]

static func embers(parent: Node, at: Vector2, direction: Vector2, count: int, speed: float, spread: float, colors := FIRE) -> void:
	MeleeStrikeVfx.burst(parent, at, direction, colors[1], ceili(count * 0.5), speed, spread)
	MeleeStrikeVfx.burst(parent, at, direction, colors[2], floori(count * 0.5), speed * 0.75, spread)

static func bricks(parent: Node, at: Vector2) -> void:
	MeleeStrikeVfx.burst(parent, at, Vector2.UP, BRICK, 14, 340.0, 80.0)

static func smoke(parent: Node, at: Vector2, size: float) -> void:
	PixelEffect.spawn(parent, at, 0.9, PixelEffect.ABOVE, _paint_smoke.bind(size, randf() * TAU))

static func roar(parent: Node, at: Vector2, colors := FIRE) -> void:
	PixelEffect.spawn(parent, at, 0.5, PixelEffect.ABOVE, _paint_roar.bind(colors))

static func ember_arc(parent: Node, from: Vector2, to: Vector2, delay: float, duration: float, behind: bool, colors := FIRE) -> PixelEffect:
	return PixelEffect.spawn(parent, to, duration, 0 if behind else PixelEffect.ABOVE, _paint_ember.bind(from - to, delay / duration, colors))

static func splash(parent: Node, at: Vector2, radius: float, colors := FIRE) -> void:
	PixelEffect.spawn(parent, at, 0.45, PixelEffect.ABOVE, _paint_splash.bind(radius, colors))
	PixelEffect.spawn(parent, at, 0.9, PixelEffect.BELOW, _paint_scorch.bind(radius, colors))
	embers(parent, at, Vector2.UP, 8, 240.0, 60.0, colors)

static func blast(parent: Node, at: Vector2, radius: float) -> void:
	PixelEffect.spawn(parent, at, 0.55, PixelEffect.ABOVE, _paint_blast.bind(radius))
	embers(parent, at, Vector2.UP, 24, 460.0, 180.0)
	bricks(parent, at)
	for i in 3:
		smoke(parent, at + Vector2((i - 1) * radius * 0.45, -20.0 * (i % 2)), 1.5)

static func _paint_smoke(effect: PixelEffect, progress: float, size: float, seed_angle: float) -> void:
	for i in 5:
		var angle := seed_angle + i * 2.4
		var center := Vector2(cos(angle) * 20.0, sin(angle) * 9.0) * size * (0.6 + progress) + Vector2(0.0, -80.0 * progress * size)
		var radius := (17.0 + 6.0 * sin(angle * 3.0)) * size * minf(1.0, progress * 5.0) * (1.0 - progress * progress)
		_disc(effect, center + Vector2(0.0, 5.0), radius, SMOKE[2])
		_disc(effect, center, radius * 0.8, SMOKE[mini(int(progress * 3.0), 2)])

static func _paint_roar(effect: PixelEffect, progress: float, colors: Array[Color]) -> void:
	for wave in 3:
		var age := progress * 1.5 - wave * 0.22
		if age <= 0.0 or age >= 1.0:
			continue
		var radius := lerpf(40.0, 230.0, 1.0 - pow(1.0 - age, 2.0))
		for i in 64:
			if (i / 4 + wave) % 2 == 0:
				var point := Vector2.from_angle(TAU * i / 64.0) * radius
				effect.dot(point, 3 if age < 0.5 else 2, colors[0] if age < 0.35 else (colors[1] if age < 0.7 else colors[2]))

static func _paint_ember(effect: PixelEffect, progress: float, start: Vector2, delay: float, colors: Array[Color]) -> void:
	var flight := (progress - delay) / (1.0 - delay)
	if flight <= 0.0:
		return
	effect.dot(start.lerp(Vector2.ZERO, flight) * Vector2(1.0, 1.0) - Vector2.ONE * 6.0, 4, Color(colors[4], 0.35 * flight))
	for ghost in range(7, -1, -1):
		var moment := flight - ghost * 0.035
		if moment <= 0.0:
			continue
		var point := start.lerp(Vector2.ZERO, moment) + Vector2.UP * sin(moment * PI) * EMBER_ARC_HEIGHT
		if ghost == 0:
			_disc(effect, point, 17.0, colors[4])
			_disc(effect, point, 14.0, colors[2])
			_disc(effect, point + Vector2(-2.0, -2.0), 8.0, colors[0])
		else:
			_disc(effect, point, 13.0 - ghost * 1.5, colors[1 + mini(ghost / 3, 2)])

static func _paint_splash(effect: PixelEffect, progress: float, radius: float, colors: Array[Color]) -> void:
	if progress < 0.3:
		_disc(effect, Vector2(0.0, -10.0), radius * (0.75 - progress), colors[1], 0.7)
		_disc(effect, Vector2(0.0, -10.0), radius * (0.5 - progress), colors[0], 0.7)
	var spread := radius * (1.0 - pow(1.0 - progress, 2.0))
	for i in 22:
		var side := Vector2.from_angle(TAU * i / 22.0)
		var height := (34.0 + 26.0 * absf(sin(i * 2.3))) * sin(progress * PI)
		var foot := side * spread * Vector2(1.0, MeleeStrikeVfx.GROUND_RATIO)
		var size := 1 + int((1.0 - progress) * 4.0)
		effect.dot(foot - Vector2(0.0, height * 0.5), size, colors[3])
		effect.dot(foot - Vector2(0.0, height), size, colors[1] if progress < 0.45 else colors[2])

static func _paint_scorch(effect: PixelEffect, progress: float, radius: float, colors: Array[Color]) -> void:
	for i in 70:
		var point := Vector2.from_angle(i * 2.4) * radius * 0.8 * sqrt(i / 70.0) * Vector2(1.0, MeleeStrikeVfx.GROUND_RATIO)
		if absf(sin(i * 12.9)) > progress:
			effect.dot(point, 3, colors[4] if progress > 0.35 or i % 3 > 0 else colors[2])

static func _paint_blast(effect: PixelEffect, progress: float, radius: float) -> void:
	if progress < 0.45:
		var size := radius * (0.55 + progress)
		for layer: Array in [[1.0, SOOT], [0.92, ORANGE], [0.7, GOLD], [0.45, WHITE_HOT]]:
			for i in 9:
				var lobe := Vector2.from_angle(TAU * i / 9.0 + 0.3) * size * 0.5
				_disc(effect, lobe, size * 0.5 * float(layer[0]) * (1.0 - progress), layer[1])
			_disc(effect, Vector2.ZERO, size * 0.62 * float(layer[0]) * (1.0 - progress * 1.4), layer[1])
	var spread := radius * lerpf(0.5, 1.9, 1.0 - pow(1.0 - progress, 2.0))
	for i in 72:
		var point := Vector2.from_angle(TAU * i / 72.0) * spread * (1.0 + 0.06 * sin(i * 2.4))
		effect.dot(point, 1 + int((1.0 - progress) * 4.0), WHITE_HOT if progress < 0.3 else (ORANGE if progress < 0.65 else EMBER))

static func _disc(effect: PixelEffect, center: Vector2, radius: float, color: Color, ratio := 1.0) -> void:
	var step := PixelEffect.BLOCK
	var snapped_center := (center / step).round() * step
	for row in range(-floori(radius * ratio / step), floori(radius * ratio / step) + 1):
		var half := floorf(sqrt(maxf(0.0, radius * radius - pow(row * step / ratio, 2.0))) / step) * step
		effect.draw_rect(Rect2(snapped_center + Vector2(-half, row * step), Vector2(half * 2.0 + step, step)), color)
