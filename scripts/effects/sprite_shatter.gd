class_name SpriteShatter
extends Node2D

const CELL := 2
const CHUNK_SIZE := 11.0
const DURATION := 1.1
const FLASH_TIME := 0.07
const DISSOLVE_START := 0.7
const GRAVITY := 420.0

var _texture: Texture2D
var _time := 0.0
var _offsets: PackedVector2Array
var _velocities: PackedVector2Array
var _floors: PackedFloat32Array
var _runs: Array[Rect2] = []
var _run_chunks: PackedInt32Array
var _run_thresholds: PackedFloat32Array

static func spawn(sprite: AnimatedSprite2D, parent: Node, push: Vector2) -> void:
	var shatter := SpriteShatter.new()
	shatter._texture = SpriteMotion.current_texture(sprite)
	shatter.texture_filter = sprite.texture_filter
	shatter.light_mask = sprite.light_mask
	shatter.material = SpriteMotion.flat_material(SpriteMotion.FLASH_WHITE)
	shatter._build(push)
	parent.add_child(shatter)
	shatter.global_transform = sprite.global_transform

func _build(push: Vector2) -> void:
	var body := SpriteMotion.used_rect(_texture)
	var grid := Vector2i((body.size / CHUNK_SIZE).ceil())
	var seeds := PackedVector2Array()
	for row in grid.y:
		for column in grid.x:
			var seed_point := body.position + (Vector2(column, row) + Vector2(randf(), randf())) * body.size / Vector2(grid)
			seeds.append(seed_point)
			var outward := (seed_point - body.get_center()) / (body.size * 0.5)
			_offsets.append(Vector2.ZERO)
			_velocities.append(outward * Vector2(70.0, 40.0) + push * 60.0 + Vector2(randf_range(-10.0, 10.0), randf_range(-110.0, -40.0)))
			_floors.append(maxf(0.0, body.end.y - seed_point.y - randf_range(-3.0, 6.0)))
	for y in range(int(body.position.y), int(body.end.y), CELL):
		var run_start := body.position.x
		var run_chunk := _nearest(seeds, grid, body, Vector2(run_start, y))
		for x in range(int(body.position.x) + CELL, int(body.end.x) + CELL, CELL):
			var chunk := _nearest(seeds, grid, body, Vector2(x, y)) if x < body.end.x else -1
			if chunk == run_chunk:
				continue
			_runs.append(Rect2(run_start, y, x - run_start, CELL))
			_run_chunks.append(run_chunk)
			_run_thresholds.append(randf())
			run_start = x
			run_chunk = chunk

func _nearest(seeds: PackedVector2Array, grid: Vector2i, body: Rect2, point: Vector2) -> int:
	var cell := Vector2i((point - body.position) / body.size * Vector2(grid)).clamp(Vector2i.ZERO, grid - Vector2i.ONE)
	var best := cell.y * grid.x + cell.x
	for row in range(maxi(cell.y - 1, 0), mini(cell.y + 2, grid.y)):
		for column in range(maxi(cell.x - 1, 0), mini(cell.x + 2, grid.x)):
			var i := row * grid.x + column
			if seeds[i].distance_squared_to(point) < seeds[best].distance_squared_to(point):
				best = i
	return best

func _process(delta: float) -> void:
	_time += delta
	if _time >= DURATION:
		queue_free()
		return
	if _time < FLASH_TIME:
		return
	material = null
	for i in _offsets.size():
		_velocities[i].y += GRAVITY * delta
		_offsets[i] += _velocities[i] * delta
		if _offsets[i].y >= _floors[i]:
			_offsets[i].y = _floors[i]
			_velocities[i] *= Vector2(0.45, -0.3)
	queue_redraw()

func _draw() -> void:
	var dissolve := (_time - DISSOLVE_START) / (DURATION - DISSOLVE_START)
	var origin := _texture.get_size() * 0.5
	for i in _runs.size():
		if _run_thresholds[i] < dissolve:
			continue
		var target := _runs[i]
		target.position += _offsets[_run_chunks[i]].round() - origin
		draw_texture_rect_region(_texture, target, _runs[i])
