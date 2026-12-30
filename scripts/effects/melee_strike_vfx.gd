class_name MeleeStrikeVfx
extends RefCounted

const TRAIL_COLOR := Color(0.27, 0.13, 0.46)
const TRAIL_ALPHA := 0.85
const TRAIL_FADE := 0.24
const SLASH_COLOR := Color(1.0, 0.97, 0.88)
const SLASH_FADE_COLOR := Color(1.0, 0.55, 0.3)
const OUTLINE_COLOR := Color(0.24, 0.12, 0.12)
const SPARK_COLOR := Color(1.0, 0.78, 0.35)
const DUST_COLOR := Color(0.4, 0.35, 0.42)
const WAVE_COLORS: Array[Color] = [Color(0.86, 0.8, 0.74), Color(0.62, 0.56, 0.58), Color(0.42, 0.38, 0.45)]
const WAVE_SHADE := Color(0.3, 0.24, 0.28)
const CRACK_COLOR := Color(0.13, 0.1, 0.13)
const WARNING_COLOR := Color(1.0, 0.3, 0.2)
const GROUND_RATIO := 0.6
const SHAKE_RANGE := 600.0

static func trail(sprite: AnimatedSprite2D, parent: Node, offset: Vector2, strength: float, color := TRAIL_COLOR) -> void:
	var ghost := Sprite2D.new()
	ghost.texture = SpriteMotion.current_texture(sprite)
	ghost.texture_filter = sprite.texture_filter
	ghost.material = SpriteMotion.flat_material(color)
	ghost.modulate.a = TRAIL_ALPHA * strength
	ghost.z_index = PixelEffect.BELOW
	parent.add_child(ghost)
	ghost.global_transform = sprite.global_transform
	ghost.global_position += offset
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, TRAIL_FADE)
	tween.tween_callback(ghost.queue_free)

static func impact(parent: Node, position: Vector2, direction: Vector2) -> void:
	PixelEffect.spawn(parent, position, 0.22, PixelEffect.ABOVE, _paint_slash.bind(direction.angle()))
	burst(parent, position, direction, SPARK_COLOR, 12, 260.0, 45.0)

static func dust(parent: Node, position: Vector2) -> void:
	burst(parent, position, Vector2.UP, DUST_COLOR, 12, 90.0, 85.0)

static func warning_zone(parent: Node, position: Vector2, radius: float, duration: float) -> PixelEffect:
	var warning := PixelEffect.spawn(parent, position, duration, PixelEffect.BELOW, _paint_warning.bind(radius))
	warning.mark_alert(radius)
	return warning

static func ground_slam(parent: Node, position: Vector2, radius: float) -> void:
	PixelEffect.spawn(parent, position, 0.9, PixelEffect.BELOW, _paint_cracks.bind(radius, randi()))
	PixelEffect.spawn(parent, position, 0.4, PixelEffect.BELOW, _paint_wave.bind(radius))
	for player in parent.get_tree().get_nodes_in_group("Players"):
		if player.is_multiplayer_authority() and player.global_position.distance_to(position) < SHAKE_RANGE:
			player.shake_camera(7.0, 0.24)

static func flash(target: CanvasItem) -> void:
	target.modulate = Color(3.0, 3.0, 3.0)
	target.create_tween().tween_property(target, "modulate", Color.WHITE, 0.14).set_delay(0.06)

static func _paint_slash(effect: PixelEffect, progress: float, angle: float) -> void:
	var is_fresh := progress < 0.55
	var drawn := minf(progress / 0.25, 1.0)
	var eroded := maxf(0.0, (progress - 0.5) / 0.5)
	var points: Array[Vector2] = []
	var sizes: Array[int] = []
	for arc in 3:
		for i in 45:
			var along := i / 44.0
			if along > drawn or along < eroded:
				continue
			var bend := lerpf(-1.25, 1.25, along)
			points.append(Vector2(cos(bend) * 44.0 - 36.0 + (arc - 1) * 17.0, sin(bend) * 56.0).rotated(angle))
			sizes.append(2 if is_fresh and arc == 1 and absf(bend) < 0.95 else 1)
	if is_fresh:
		for i in points.size():
			effect.dot(points[i] - Vector2.ONE * PixelEffect.BLOCK, sizes[i] + 2, OUTLINE_COLOR)
	for i in points.size():
		effect.dot(points[i], sizes[i], SLASH_COLOR if is_fresh else SLASH_FADE_COLOR)
	if progress < 0.5:
		_paint_star(effect, 1.0 - progress)

static func _paint_star(effect: PixelEffect, size: float) -> void:
	for pass_index in 2:
		for ray in 8:
			var length := roundi((10.0 if ray % 2 == 0 else 6.0) * size)
			for step in length:
				var point := Vector2.RIGHT.rotated(ray * TAU / 8.0) * step * PixelEffect.BLOCK
				var width := 3 if step < 4 else 1
				if pass_index == 0:
					effect.dot(point - Vector2.ONE * PixelEffect.BLOCK * 2.0, width + 2, SPARK_COLOR)
				else:
					effect.dot(point - Vector2.ONE * PixelEffect.BLOCK, width, SLASH_COLOR)

static func _paint_warning(effect: PixelEffect, progress: float, radius: float) -> void:
	var half := Vector2(radius, radius * GROUND_RATIO)
	var step := PixelEffect.BLOCK * 2.0
	var filled := floorf(progress * 8.0) / 8.0
	var fill := Color(WARNING_COLOR, 0.32 if progress < 0.85 else 0.6)
	for row in range(-floori(half.y / step), floori(half.y / step) + 1):
		for column in range(-floori(half.x / step), floori(half.x / step) + 1):
			var cell := Vector2(column, row) * step
			if (row + column) % 2 == 0 and (cell / half).length() <= filled:
				effect.dot(cell, 2, fill)
	for i in 64:
		if (i / 4) % 2 == 0 or progress > 0.85:
			var rim := Vector2.from_angle(TAU * i / 64.0) * half
			effect.dot(rim + Vector2.DOWN * PixelEffect.BLOCK * 2.0, 2, OUTLINE_COLOR)
			effect.dot(rim, 2, WARNING_COLOR)

static func _paint_wave(effect: PixelEffect, progress: float, radius: float) -> void:
	var spread := radius * lerpf(0.35, 1.3, 1.0 - pow(1.0 - progress, 2.0))
	var color := WAVE_COLORS[mini(int(progress * 3.0), 2)]
	for i in 36:
		var jitter := 1.0 + 0.1 * sin(i * 2.4)
		var point := Vector2.from_angle(TAU * i / 36.0) * spread * jitter * Vector2(1.0, GROUND_RATIO)
		point.y -= sin(progress * PI) * 12.0 * absf(sin(i * 1.7))
		var size := 1 + int((1.0 - progress) * 4.0 + 0.5 * absf(sin(i * 3.1)))
		effect.dot(point + Vector2.DOWN * PixelEffect.BLOCK, size, WAVE_SHADE)
		effect.dot(point, size, color)

static func _paint_cracks(effect: PixelEffect, progress: float, radius: float, pattern: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = pattern
	for branch in 7:
		var angle := TAU * (branch + random.randf_range(-0.3, 0.3)) / 7.0
		var point := Vector2.ZERO
		for step in roundi(radius * random.randf_range(0.45, 0.8) / PixelEffect.BLOCK):
			angle += random.randf_range(-0.35, 0.35)
			point += Vector2.from_angle(angle) * PixelEffect.BLOCK * Vector2(1.0, GROUND_RATIO)
			if random.randf() > (progress - 0.6) / 0.4:
				effect.dot(point, 2 if step < 6 else 1, CRACK_COLOR)

static func burst(parent: Node, position: Vector2, direction: Vector2, color: Color, count: int, speed: float, spread: float) -> void:
	var particles := CPUParticles2D.new()
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = count
	particles.lifetime = 0.35
	particles.direction = direction
	particles.spread = spread
	particles.initial_velocity_min = speed * 0.4
	particles.initial_velocity_max = speed
	particles.gravity = Vector2(0, 320)
	particles.scale_amount_min = 2.0
	particles.scale_amount_max = 5.0
	particles.color = color
	particles.z_index = 1
	parent.add_child(particles)
	particles.global_position = position
	particles.emitting = true
	particles.finished.connect(particles.queue_free)
