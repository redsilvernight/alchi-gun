class_name PixelEffect
extends Node2D

const BLOCK := 2.6
const BELOW := -1
const ABOVE := 1

var _duration: float
var _painter: Callable
var _time := 0.0

static func spawn(parent: Node, at: Vector2, duration: float, layer: int, painter: Callable) -> PixelEffect:
	var effect := PixelEffect.new()
	effect._duration = duration
	effect._painter = painter
	effect.z_index = layer
	effect.light_mask = 0
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	effect.material = unshaded
	parent.add_child(effect)
	effect.global_position = at
	return effect

func dot(at: Vector2, size: int, color: Color) -> void:
	draw_rect(Rect2((at / BLOCK).round() * BLOCK, Vector2.ONE * BLOCK * size), color)

func _process(delta: float) -> void:
	_time += delta
	if _time >= _duration:
		queue_free()
	queue_redraw()

func _draw() -> void:
	_painter.call(self, minf(_time / _duration, 1.0))
