class_name MeleeStrikeVfx
extends RefCounted

const TRAIL_COLOR := Color(0.75, 0.7, 0.9, 0.45)
const TRAIL_FADE := 0.18
const SLASH_COLOR := Color(1.0, 0.95, 0.85)
const SPARK_COLOR := Color(1.0, 0.78, 0.35)
const DUST_COLOR := Color(0.5, 0.46, 0.58, 0.8)

static func trail(sprite: AnimatedSprite2D, parent: Node) -> void:
	var ghost := Sprite2D.new()
	ghost.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	ghost.texture_filter = sprite.texture_filter
	ghost.modulate = TRAIL_COLOR
	parent.add_child(ghost)
	ghost.global_transform = sprite.global_transform
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, TRAIL_FADE)
	tween.tween_callback(ghost.queue_free)

static func impact(parent: Node, position: Vector2, direction: Vector2) -> void:
	var slash := Node2D.new()
	parent.add_child(slash)
	slash.global_position = position
	slash.rotation = direction.angle()
	slash.z_index = 1
	for offset: float in [-9.0, 0.0, 9.0]:
		var line := Line2D.new()
		line.width = 5.0 if offset == 0.0 else 3.0
		line.default_color = SLASH_COLOR
		for i in 9:
			var angle := lerpf(-1.2, 1.2, i / 8.0)
			line.add_point(Vector2(cos(angle) * 34.0 - 30.0 + offset, sin(angle) * 40.0))
		slash.add_child(line)
	var tween := slash.create_tween()
	tween.tween_property(slash, "modulate", Color(1.0, 0.55, 0.3, 0.0), 0.22)
	tween.tween_callback(slash.queue_free)
	_burst(parent, position, direction, SPARK_COLOR, 18, 260.0, 45.0)

static func dust(parent: Node, position: Vector2) -> void:
	_burst(parent, position, Vector2.UP, DUST_COLOR, 10, 90.0, 85.0)

static func flash(target: CanvasItem) -> void:
	var tween := target.create_tween()
	target.modulate = Color(3.0, 3.0, 3.0)
	tween.tween_property(target, "modulate", Color(1.6, 0.4, 0.4), 0.08).set_delay(0.06)
	tween.tween_property(target, "modulate", Color.WHITE, 0.14)

static func _burst(parent: Node, position: Vector2, direction: Vector2, color: Color, count: int, speed: float, spread: float) -> void:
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
	particles.scale_amount_max = 4.0
	particles.color = color
	particles.z_index = 1
	parent.add_child(particles)
	particles.global_position = position
	particles.emitting = true
	particles.finished.connect(particles.queue_free)
