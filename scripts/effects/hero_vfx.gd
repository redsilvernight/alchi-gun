class_name HeroVfx
extends RefCounted

# Palettes : contour, moyen, vif, coeur.
const WATER_PALETTE: PackedColorArray = [Color(0.06, 0.2, 0.36), Color(0.16, 0.5, 0.82), Color(0.36, 0.8, 1.0), Color(0.92, 1.0, 1.0)]
const NO_MIXTURE_PALETTE: PackedColorArray = [Color(0.18, 0.07, 0.3), Color(0.44, 0.17, 0.66), Color(0.7, 0.36, 0.96), Color(0.97, 0.92, 1.0)]
const GLASS_COLOR := Color(0.74, 0.86, 0.86)
const DUST_COLORS: PackedColorArray = [Color(0.93, 0.88, 0.8), Color(0.62, 0.53, 0.5)]
const DUST_DURATION := 0.34
const PIXEL := 2.0
const MUZZLE_OVERLAP := 5.0
const FLASH_DURATION := 0.16
const CHARGE_DURATION := 0.36
const VIALS_DURATION := 2.6
const VAPOR_DURATION := 2.4

static func mixture_palette(effect: ImpactEffect) -> PackedColorArray:
	var signature: MixtureSignature = effect.get_signature() if effect != null else null
	if signature == null or signature.style == null:
		return NO_MIXTURE_PALETTE
	var colors := signature.style.palette
	return PackedColorArray([colors[1], colors[3], colors[4], colors[6]])

static func dust(parent: Node, at: Vector2, drift: Vector2, count: int) -> void:
	PixelEffect.spawn(parent, at, DUST_DURATION, PixelEffect.BELOW, _paint_dust.bind(drift, count, randi()))

static func charge(sprite: Node2D, muzzle: Vector2, palette: PackedColorArray) -> void:
	_spawn_at_muzzle(sprite, muzzle, CHARGE_DURATION, _paint_charge.bind(palette))

static func muzzle_flash(sprite: Node2D, muzzle: Vector2, direction: Vector2, palette: PackedColorArray) -> void:
	var is_water := palette == WATER_PALETTE
	_spawn_at_muzzle(sprite, muzzle - direction * MUZZLE_OVERLAP, FLASH_DURATION, _paint_flash.bind(direction, palette, is_water))

static func break_vials(parent: Node, at: Vector2, palettes: Array[PackedColorArray]) -> void:
	for i in palettes.size():
		var side := Vector2(-22.0 + 44.0 * i, 2.0)
		PixelEffect.spawn(parent, at + side, VIALS_DURATION, PixelEffect.BELOW, _paint_puddle.bind(palettes[i], randi()))
		PixelEffect.spawn(parent, at + side, 0.5, PixelEffect.ABOVE, _paint_shards.bind(palettes[i], randi()))
		_vapor(parent, at + side, palettes[i], 4)

static func last_breath(parent: Node, at: Vector2, palette: PackedColorArray) -> void:
	_vapor(parent, at + Vector2(0.0, -26.0), palette, 3)

static func _vapor(parent: Node, at: Vector2, palette: PackedColorArray, count: int) -> void:
	PixelEffect.spawn(parent, at, VAPOR_DURATION, PixelEffect.ABOVE, _paint_vapor.bind(palette, randi(), count))

static func _spawn_at_muzzle(sprite: Node2D, muzzle: Vector2, duration: float, painter: Callable) -> void:
	PixelEffect.spawn(sprite.owner, sprite.to_global(muzzle), duration, PixelEffect.ABOVE, painter)

static func _paint_dust(effect: PixelEffect, progress: float, drift: Vector2, count: int, pattern: int) -> void:
	var random := _random(pattern)
	var spread := 1.0 - (1.0 - progress) * (1.0 - progress)
	for i in count:
		var side := (float(i) + 0.5) / count * 2.0 - 1.0
		var way := Vector2(side * (6.0 + 3.0 * count), -random.randf_range(3.0, 12.0)) + drift * random.randf_range(0.5, 1.0)
		var size := maxi(1, roundi((1.0 - progress) * random.randf_range(3.0, 5.0)))
		_dot(effect, way * spread + Vector2(0.0, PIXEL), size, DUST_COLORS[1])
		_dot(effect, way * spread, size, DUST_COLORS[0])

static func _paint_charge(effect: PixelEffect, progress: float, palette: PackedColorArray) -> void:
	for i in 4:
		var way := Vector2.from_angle(TAU * i / 4.0 + progress * 2.5)
		var distance := (1.0 - fposmod(progress * 2.0 + i * 0.25, 1.0)) * 18.0
		_dot(effect, way * distance, 1, palette[2])
	if progress > 0.35:
		_dot(effect, Vector2.ZERO, 2 if progress < 0.75 else 3, palette[2])
		_dot(effect, Vector2.ZERO, 1, palette[3])

static func _paint_flash(effect: PixelEffect, progress: float, direction: Vector2, palette: PackedColorArray, is_water: bool) -> void:
	var angle := direction.angle()
	if progress < 0.6:
		var size := 1.0 if progress < 0.35 else 0.6
		var rays: Array[Vector2] = [Vector2(20, 0), Vector2(13, 0.55), Vector2(13, -0.55), Vector2(7, 1.35), Vector2(7, -1.35)]
		if is_water:
			rays = [Vector2(18, 0), Vector2(15, 0.3), Vector2(15, -0.3)]
		for layer in 3:
			for ray: Vector2 in rays:
				var way := Vector2.from_angle(angle + ray.y)
				var length := roundi(ray.x * size * (1.0 if layer < 2 else 0.55))
				for step in length:
					var width := 3 if step < length * 0.55 else 1
					var thickness: int = [width + 2, width, maxi(width - 1, 1)][layer]
					_dot(effect, way * step * PIXEL, thickness, [palette[0], palette[2], palette[3]][layer])
	for i in 9:
		var spread := sin(i * 2.4) * (0.5 if is_water else 1.0)
		var reach := (12.0 + 34.0 * progress) * (0.6 + 0.4 * absf(sin(i * 1.7)))
		var fall := Vector2(0.0, 16.0 * progress * progress) if is_water else Vector2(0.0, -8.0 * progress)
		_dot(effect, Vector2.from_angle(angle + spread) * reach + fall, 2 if progress < 0.55 else 1, palette[1 + i % 2])

static func _paint_shards(effect: PixelEffect, progress: float, palette: PackedColorArray, pattern: int) -> void:
	var random := _random(pattern)
	for i in 14:
		var way := Vector2(random.randf_range(-1.0, 1.0) * 38.0, -random.randf_range(20.0, 62.0))
		var at := Vector2(way.x * progress, way.y * progress * 2.0 * (1.0 - progress))
		_dot(effect, at, 2 if i % 3 == 0 else 1, GLASS_COLOR if i % 2 == 0 else palette[2])

static func _paint_puddle(effect: PixelEffect, progress: float, palette: PackedColorArray, pattern: int) -> void:
	var random := _random(pattern)
	var radius := 11.0 * minf(progress / 0.12, 1.0)
	var wobble := random.randf() * TAU
	for row in range(-6, 7):
		for column in range(-12, 13):
			var cell := Vector2(column, row * 1.8)
			var edge := radius * (0.82 + 0.18 * sin(cell.angle() * 3.0 + wobble))
			var is_left := random.randf() > (progress - 0.55) / 0.45
			if cell.length() <= edge and is_left:
				var is_rim := cell.length() > edge - 1.6
				_dot(effect, Vector2(column, row) * PIXEL, 1, palette[0] if is_rim else palette[2] if row < -1 and column < 2 else palette[1])

static func _paint_vapor(effect: PixelEffect, progress: float, palette: PackedColorArray, pattern: int, count: int) -> void:
	var random := _random(pattern)
	var pale := palette[2].lerp(palette[3], 0.6)
	for i in count:
		var start := random.randf() * 0.45
		var drift := random.randf_range(-14.0, 14.0)
		var life := (progress - start) / 0.55
		var phase := random.randf() * TAU
		if life <= 0.0 or life >= 1.0:
			continue
		var center := Vector2(drift + sin(life * 5.0 + phase) * 6.0, -life * 84.0)
		var radius := 1.0 + 1.7 * sin(life * PI)
		for row in range(-4, 5):
			for column in range(-4, 5):
				var is_kept := life < 0.45 or posmod(row + column + i, 2) == 0
				if Vector2(column, row).length() <= radius and is_kept:
					_dot(effect, center + Vector2(column, row) * PIXEL, 1, pale if row + column < 0 else palette[2])

static func _random(pattern: int) -> RandomNumberGenerator:
	var random := RandomNumberGenerator.new()
	random.seed = pattern
	return random

static func _dot(effect: PixelEffect, at: Vector2, size: int, color: Color) -> void:
	var corner := (at / PIXEL - Vector2.ONE * (size - 1) * 0.5).round() * PIXEL
	effect.draw_rect(Rect2(corner, Vector2.ONE * PIXEL * size), color)
