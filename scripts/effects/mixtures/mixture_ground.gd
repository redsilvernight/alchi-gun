class_name MixtureGround
extends Node2D

# Au-dessus du decor (Room.FLOOR_Z_INDEX), sous les alertes ennemies (PixelEffect.BELOW).
const LAYER: int = -5
const ALERT_DIM: float = 0.4
const BLOB_COUNT: int = 10

var radius: float = 0.0
var blobs: PackedVector3Array = []

var _shader: ShaderMaterial

func setup(signature: MixtureSignature, p_radius: float, ring_only: bool) -> void:
	radius = p_radius
	_make_blobs()
	_shader = ShaderMaterial.new()
	_shader.shader = signature.style.zone_shader
	_shader.set_shader_parameter("palette", signature.palette)
	_shader.set_shader_parameter("blobs", blobs)
	_shader.set_shader_parameter("radius", radius)
	_shader.set_shader_parameter("motif", signature.main_motif())
	_shader.set_shader_parameter("variant", signature.variant)
	_shader.set_shader_parameter("ring_only", ring_only)
	_shader.set_shader_parameter("noise_offset", floorf(randf() * 200.0))
	material = _shader

func update(age: float, grow: float, life: float) -> void:
	_shader.set_shader_parameter("age", age)
	_shader.set_shader_parameter("grow", grow)
	_shader.set_shader_parameter("life", life)

func set_dimmed(is_dimmed: bool) -> void:
	_shader.set_shader_parameter("dim", ALERT_DIM if is_dimmed else 1.0)

func _make_blobs() -> void:
	blobs.append(Vector3(0.0, 0.0, radius * 0.3))
	var turn: float = randf() * TAU
	for i in range(1, BLOB_COUNT):
		var offset: Vector2 = Vector2.from_angle(turn + TAU * (i + randf_range(-0.35, 0.35)) / (BLOB_COUNT - 1)) * radius * randf_range(0.42, 0.8)
		blobs.append(Vector3(offset.x, offset.y, radius * randf_range(0.07, 0.19)))

func _draw() -> void:
	draw_rect(Rect2(-Vector2.ONE * radius, Vector2.ONE * radius * 2.0), Color.WHITE)
