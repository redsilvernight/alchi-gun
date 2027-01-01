class_name AttackVfx
extends RefCounted

const BLAST_COLORS: Array[Color] = [Color(1.0, 0.97, 0.88), Color(1.0, 0.8, 0.36), Color(0.95, 0.55, 0.16), Color(0.34, 0.29, 0.33)]
const SMOKE_COLORS: Array[Color] = [Color(0.5, 0.45, 0.48), Color(0.34, 0.3, 0.35), Color(0.22, 0.19, 0.24)]
const GUARD_COLOR := Color(0.82, 0.92, 1.0)
const LEAF_COLOR := Color(0.47, 0.88, 0.36)
const PETAL_COLOR := Color(1.0, 0.6, 0.74)
const HEAL_OUTLINE := Color(0.14, 0.24, 0.16)
const EXPLOSION_SFX := "enemy_blast"
const SHELL_HEIGHT := 230.0
const MUZZLE_DURATION := 0.12

static func explosion(parent: Node, position: Vector2, radius: float) -> void:
	AudioManager.play_sfx_at(EXPLOSION_SFX, position)
	MeleeStrikeVfx.ground_slam(parent, position, radius)
	PixelEffect.spawn(parent, position, 0.6, PixelEffect.ABOVE, _paint_blast.bind(radius, randf() * TAU))
	MeleeStrikeVfx.burst(parent, position, Vector2.UP, BLAST_COLORS[1], 16, 340.0, 80.0)

static func muzzle(parent: Node, position: Vector2, direction: Vector2, color: Color) -> void:
	PixelEffect.spawn(parent, position, MUZZLE_DURATION, PixelEffect.ABOVE, _paint_muzzle.bind(direction, color))
	MeleeStrikeVfx.burst(parent, position, direction, color, 6, 200.0, 25.0)

static func shot_impact(parent: Node, position: Vector2, direction: Vector2, color: Color) -> void:
	PixelEffect.spawn(parent, position, 0.18, PixelEffect.ABOVE, _paint_splash.bind(color))
	MeleeStrikeVfx.burst(parent, position, -direction, color, 8, 220.0, 60.0)

static func parry(parent: Node, position: Vector2, direction: Vector2) -> void:
	PixelEffect.spawn(parent, position, 0.24, PixelEffect.ABOVE, _paint_guard.bind(direction.angle()))
	MeleeStrikeVfx.burst(parent, position + direction * 40.0, direction, GUARD_COLOR, 10, 240.0, 50.0)

static func heal_bloom(parent: Node, position: Vector2) -> void:
	PixelEffect.spawn(parent, position, 0.6, PixelEffect.ABOVE, _paint_bloom)
	MeleeStrikeVfx.burst(parent, position, Vector2.UP, LEAF_COLOR, 12, 190.0, 80.0)

static func shell(parent: Node, texture: Texture2D, from: Vector2, to: Vector2, duration: float, elapsed: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * 0.85
	sprite.z_index = PixelEffect.ABOVE
	parent.add_child(sprite)
	var fly := func(progress: float) -> void:
		var climb := Vector2.UP * SHELL_HEIGHT * 4.0
		sprite.global_position = from.lerp(to, progress) + climb * progress * (1.0 - progress)
		sprite.rotation = (to - from + climb * (1.0 - 2.0 * progress)).angle()
	fly.call(elapsed / duration)
	sprite.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_method(fly, elapsed / duration, 1.0, maxf(duration - elapsed, 0.01))
	return sprite

static func _paint_blast(effect: PixelEffect, progress: float, radius: float, turn: float) -> void:
	var flat := Vector2(1.0, MeleeStrikeVfx.GROUND_RATIO)
	var spread := lerpf(0.45, 1.0, 1.0 - pow(1.0 - progress, 3.0))
	for pass_index in 2:
		for i in 14:
			var reach := radius * spread * (0.35 + 0.5 * absf(sin(i * 2.3)))
			var puff := Vector2.from_angle(turn + TAU * i / 14.0) * reach * flat + Vector2.UP * (18.0 + 60.0 * progress * absf(cos(i * 1.9)))
			var size := roundi((1.0 - progress) * (12.0 + 5.0 * absf(sin(i * 1.3))))
			var tone := int(progress * 6.0) + i % 2
			if pass_index == 0:
				_paint_disc(effect, puff, size + 2, SMOKE_COLORS[2])
			elif size > 0:
				_paint_disc(effect, puff, size, BLAST_COLORS[tone] if tone < 3 else SMOKE_COLORS[(tone + i) % 3])
	if progress > 0.5:
		return
	for i in 32:
		var rim := Vector2.from_angle(turn + TAU * i / 32.0) * radius * minf(spread * 1.15, 1.0) * flat
		effect.dot(rim, 1 + int((0.5 - progress) * 8.0), BLAST_COLORS[int(progress * 6.0)])

static func _paint_disc(effect: PixelEffect, center: Vector2, size: int, color: Color) -> void:
	var origin := (center / PixelEffect.BLOCK).round()
	for row in size:
		var height := row + 0.5 - size * 0.5
		var half := roundf(sqrt(maxf(0.0, size * size * 0.25 - height * height)))
		effect.draw_rect(Rect2((origin + Vector2(-half, row - size / 2)) * PixelEffect.BLOCK, Vector2(half * 2.0, 1.0) * PixelEffect.BLOCK), color)

static func _paint_muzzle(effect: PixelEffect, progress: float, direction: Vector2, color: Color) -> void:
	var length := roundi(lerpf(14.0, 5.0, progress))
	var side := direction.orthogonal()
	for pass_index in 2:
		for step in length:
			var along := float(step) / length
			var half := roundi(4.0 * sin((0.25 + 0.75 * along) * PI) * (1.0 - progress * 0.6)) - pass_index * 2
			for lateral in range(-half, half + 1):
				effect.dot(direction * step * PixelEffect.BLOCK + side * lateral * PixelEffect.BLOCK, 1, color if pass_index == 0 else BLAST_COLORS[0])
	for ray in 4:
		var axis := direction.rotated(PI * 0.25 + ray * PI * 0.5)
		for step in range(2, roundi(8.0 * (1.0 - progress))):
			effect.dot(axis * step * PixelEffect.BLOCK, 1, color)

static func _paint_splash(effect: PixelEffect, progress: float, color: Color) -> void:
	var size := 3 if progress < 0.6 else 2
	for is_outline: bool in [true, false]:
		for ray in 8:
			var axis := Vector2.from_angle(ray * TAU / 8.0)
			for step in range(int(progress * 8.0), 6 + int(progress * 7.0) - (ray % 2) * 3):
				var point := axis * step * PixelEffect.BLOCK
				if is_outline:
					effect.dot(point - Vector2.ONE * PixelEffect.BLOCK, size + 2, MeleeStrikeVfx.OUTLINE_COLOR)
				else:
					effect.dot(point, size, BLAST_COLORS[0] if step < 4 else color)

static func _paint_guard(effect: PixelEffect, progress: float, angle: float) -> void:
	var size := 4 - int(progress * 4.0)
	for i in 23:
		var bend := lerpf(-1.0, 1.0, i / 22.0)
		if absf(bend) < progress * 0.9 - 0.3:
			continue
		var point := Vector2(cos(bend) * 58.0 + progress * 12.0, sin(bend) * 58.0).rotated(angle)
		effect.dot(point - Vector2.ONE * PixelEffect.BLOCK, size + 2, MeleeStrikeVfx.OUTLINE_COLOR)
		effect.dot(point, size, GUARD_COLOR if i % 3 > 0 else Color.WHITE)

static func paint_aim(effect: PixelEffect, from: Vector2, direction: Vector2, length: float, is_locked: bool, clock: float) -> void:
	var march := int(clock * 40.0)
	for is_outline: bool in [true, false]:
		for i in int(length / PixelEffect.BLOCK):
			if not is_locked and posmod(i - march, 10) > 5:
				continue
			var point := from + direction * i * PixelEffect.BLOCK
			if is_outline:
				effect.dot(point - Vector2.ONE * PixelEffect.BLOCK, 4, MeleeStrikeVfx.OUTLINE_COLOR)
			else:
				effect.dot(point, 2, MeleeStrikeVfx.WARNING_COLOR)

static func paint_heal(effect: PixelEffect, from: Vector2, to: Vector2, progress: float, clock: float) -> void:
	var path := to - from
	var side := path.normalized().orthogonal()
	var reach := minf(progress * 2.5, 1.0)
	for i in 22:
		var along := fmod(i / 22.0 + clock * 0.9, 1.0)
		if along <= reach:
			_paint_leaf(effect, from + path * along + side * sin(along * TAU * 1.5 + i * PI) * 14.0, i)
	if reach < 1.0:
		return
	for i in 14:
		var angle := TAU * i / 14.0 + clock * 2.4
		_paint_leaf(effect, to + Vector2(cos(angle) * 50.0, sin(angle) * 50.0 * MeleeStrikeVfx.GROUND_RATIO + 44.0 - 70.0 * fmod(clock * 0.8 + (i % 4) * 0.25, 1.0)), i)

static func _paint_bloom(effect: PixelEffect, progress: float) -> void:
	var rise := 1.0 - pow(1.0 - progress, 2.0)
	for i in 12:
		if progress < 0.6 or i % 3 > int(progress * 10.0) - 6:
			_paint_leaf(effect, Vector2(cos(i * 2.4) * (26.0 + 30.0 * rise), 40.0 - rise * (50.0 + 45.0 * absf(sin(i * 1.7)))), i)

static func _paint_leaf(effect: PixelEffect, at: Vector2, index: int) -> void:
	var color := LEAF_COLOR if index % 3 > 0 else PETAL_COLOR
	var block := PixelEffect.BLOCK
	effect.dot(at - Vector2(2.0, 1.0) * block, 5, HEAL_OUTLINE)
	effect.dot(at - Vector2(1.0, 0.0) * block, 3, color)
	effect.dot(at, 1, color.lightened(0.5))
