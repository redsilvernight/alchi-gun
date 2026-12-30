class_name SpriteMotion
extends Node

const SHADER: Shader = preload("res://scripts/effects/sprite_motion.gdshader")
const FLASH_WHITE := Color(1.6, 1.6, 1.6, 1.0)
const FLASH_RED := Color(1.3, 0.25, 0.2, 0.75)
const RECOIL_DISTANCE := 8.0
const FLASH_DURATION := 0.08
const HIT_SQUASH := Vector2(1.16, 0.84)

static var _used_rects: Dictionary[Texture2D, Rect2] = {}

var _sprite: AnimatedSprite2D
var _material: ShaderMaterial
var _tween: Tween
var _last_push := Vector2.ZERO
var _hurt_color: Color

func _init(sprite: AnimatedSprite2D, hurt_color := Color.TRANSPARENT) -> void:
	_hurt_color = hurt_color
	_sprite = sprite
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_sprite.material = _material

static func flat_material(color: Color) -> ShaderMaterial:
	var flat := ShaderMaterial.new()
	flat.shader = SHADER
	flat.set_shader_parameter("flash", color)
	return flat

static func current_texture(sprite: AnimatedSprite2D) -> Texture2D:
	return sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)

static func used_rect(texture: Texture2D) -> Rect2:
	if not _used_rects.has(texture):
		var image := texture.get_image()
		_used_rects[texture] = Rect2(image.get_used_rect()) if image != null else Rect2(Vector2.ZERO, texture.get_size())
	return _used_rects[texture]

func set_tint(color: Color) -> void:
	_material.set_shader_parameter("tint", color)

func hit(push: Vector2, distance := RECOIL_DISTANCE) -> void:
	_last_push = push
	var tween := _restart(HIT_SQUASH)
	_material.set_shader_parameter("recoil", push * distance / _sprite.global_scale.abs())
	_material.set_shader_parameter("flash", FLASH_WHITE)
	tween.tween_property(_material, "shader_parameter/recoil", Vector2.ZERO, 0.24).set_delay(0.06).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_material, "shader_parameter/stretch", Vector2.ONE, 0.2).set_delay(0.06).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_callback(_material.set_shader_parameter.bind("flash", _hurt_color)).set_delay(FLASH_DURATION)
	tween.tween_callback(_material.set_shader_parameter.bind("flash", Color.TRANSPARENT)).set_delay(FLASH_DURATION + 0.12)

func reveal() -> void:
	var tween := _restart(Vector2(0.5, 0.02))
	_material.set_shader_parameter("recoil", Vector2.ZERO)
	_material.set_shader_parameter("flash", Color.TRANSPARENT)
	MeleeStrikeVfx.dust(_sprite.owner.get_parent(), feet_position())
	tween.set_parallel(false)
	tween.tween_property(_material, "shader_parameter/stretch", Vector2(0.78, 1.28), 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(_material, "shader_parameter/stretch", Vector2(1.22, 0.76), 0.1).set_ease(Tween.EASE_IN)
	tween.tween_callback(_land)
	tween.tween_property(_material, "shader_parameter/stretch", Vector2.ONE, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

func die() -> void:
	if _tween != null:
		_tween.kill()
	if _sprite.is_visible_in_tree():
		SpriteShatter.spawn(_sprite, _sprite.owner.get_parent(), _last_push)
		_land()
	_sprite.visible = false

func feet_position() -> Vector2:
	var texture := current_texture(_sprite)
	return _sprite.to_global(Vector2(0.0, used_rect(texture).end.y - texture.get_height() * 0.5))

func _land() -> void:
	MeleeStrikeVfx.dust(_sprite.owner.get_parent(), feet_position())

func _restart(stretch: Vector2) -> Tween:
	if _tween != null:
		_tween.kill()
	var texture := current_texture(_sprite)
	_material.set_shader_parameter("feet", used_rect(texture).end.y - texture.get_height() * 0.5)
	_material.set_shader_parameter("stretch", stretch)
	_tween = create_tween().set_parallel()
	return _tween
