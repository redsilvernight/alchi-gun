class_name OuroborosVfx
extends RefCounted

const MERCURY: Array[Color] = [Color(1.0, 1.0, 0.98), Color(0.8, 0.81, 0.83), Color(0.56, 0.57, 0.6), Color(0.33, 0.33, 0.37), Color(0.11, 0.1, 0.13)]
const IRON := Color(0.36, 0.38, 0.4)
const BRASS := Color(0.68, 0.5, 0.25)
const TRAIL := Color(0.45, 0.46, 0.5)

static func drops(parent: Node, at: Vector2, direction: Vector2, count: int, speed: float, spread: float) -> void:
	AthanorVfx.embers(parent, at, direction, count, speed, spread, MERCURY)

static func splash(parent: Node, at: Vector2, radius: float) -> void:
	AthanorVfx.splash(parent, at, radius, MERCURY)

static func roar(parent: Node, at: Vector2) -> void:
	AthanorVfx.roar(parent, at, MERCURY)

static func arc(parent: Node, from: Vector2, to: Vector2, delay: float, duration: float, behind: bool) -> PixelEffect:
	return AthanorVfx.ember_arc(parent, from, to, delay, duration, behind, MERCURY)

static func shell(parent: Node, at: Vector2) -> void:
	MeleeStrikeVfx.burst(parent, at, Vector2.UP, IRON, 5, 300.0, 100.0)
	MeleeStrikeVfx.burst(parent, at, Vector2.UP, BRASS, 3, 260.0, 100.0)

# Cercle de points qui se resserre sur le noyau tant qu'il est a nu.
static func weak_point(core: Node2D, duration: float) -> void:
	PixelEffect.spawn(core.get_parent(), core.global_position, duration, PixelEffect.ABOVE, _paint_weak_point.bind(core, duration))

static func _paint_weak_point(effect: PixelEffect, progress: float, core: Node2D, duration: float) -> void:
	if not core.visible:
		return
	effect.global_position = core.global_position
	var beat := fmod(progress * duration, 0.5) / 0.5
	for i in 40:
		if (i / 5) % 2 == 0:
			var point := Vector2.from_angle(TAU * i / 40.0 + progress * duration) * lerpf(118.0, 74.0, beat)
			effect.dot(point + Vector2.DOWN * PixelEffect.BLOCK, 3, MERCURY[4])
			effect.dot(point, 3, AthanorVfx.GOLD if beat < 0.75 else MERCURY[0])
