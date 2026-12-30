extends Node

# Usage : bash tools/capture/gpu_lock.sh bash tools/capture/mixture_game.sh perf | order <dossier>
# Joue des zones de feu dans scenes/game.tscn. perf : 40 ennemis, avec puis sans 15 zones. order : captures du sol a z 0 et -10.

const ENEMY_COUNT: int = 40
const ZONE_COUNT: int = 15
const MEASURE_TIME: float = 10.0
const WARMUP_TIME: float = 3.0
const FLOOR_Z_INDEX: int = -10
const CENTER := Vector2(672, 480)
const MIXTURES: Array[String] = ["huile_enflammee", "coulee_de_lave", "flamme_follette"]
const ENEMIES: Array[String] = ["enemy_melee", "enemy_ranged", "enemy_erratic", "enemy_melee_swarm"]

var _game: Node
var _player: Node2D
var _zone_ends: Array[float] = []
var _frames: PackedFloat32Array = []
var _gpu_time: float = 0.0
var _cpu_time: float = 0.0
var _clock: float = 0.0
var _has_zones: bool = false
var _is_measuring: bool = false

func _ready() -> void:
	seed(7)
	_game = (load("res://scenes/game.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(_game)
	await _game.ready
	get_tree().current_scene = _game
	await get_tree().create_timer(1.0).timeout
	_player = _game.players.get_node("1")
	_player.global_position = CENTER
	var options: PackedStringArray = OS.get_cmdline_user_args()
	if options[0] == "perf":
		await _measure_all()
	else:
		await _capture_order(options[1])
	get_tree().quit()

func _spawn(enemy_name: String, at: Vector2, is_active: bool) -> void:
	var enemy: EnemyBase = _game.enemy_spawner.spawn({"scene_path": "res://scenes/enemies/%s.tscn" % enemy_name, "position": at})
	enemy.max_lifepoint = 1000000.0
	enemy.lifepoint = 1000000.0
	enemy._rpc_reveal()
	enemy.active = is_active

func _play_zone(mixture_name: String, at: Vector2) -> float:
	var ingredients: Array[Ingredient] = [load(Ingredient.DIR + mixture_name + ".tres")]
	var effect: ImpactEffect = MixtureToEffect.convertir(AlchemyResolver.resoudre(ingredients))
	effect.spawn_visual(get_tree(), at, _player)
	effect.apply(_player, at, 1)
	return ingredients[0].duree_base

func _measure_all() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for i in ENEMY_COUNT:
		_spawn(ENEMIES[i % ENEMIES.size()], CENTER + Vector2.from_angle(TAU * i / ENEMY_COUNT) * Vector2(420.0, 260.0) * (0.6 + 0.4 * (i % 2)), true)
	_zone_ends.resize(ZONE_COUNT)
	print("%s, fenetre %s, %s" % [RenderingServer.get_video_adapter_name(), get_window().size, Engine.get_version_info()["string"]])
	for has_zones: bool in [false, true, false, true]:
		_has_zones = has_zones
		_zone_ends.fill(0.0)
		await get_tree().create_timer(WARMUP_TIME).timeout
		_frames.clear()
		_gpu_time = 0.0
		_cpu_time = 0.0
		_is_measuring = true
		await get_tree().create_timer(MEASURE_TIME * 0.5).timeout
		var zones: int = _game.get_children().filter(func(node: Node) -> bool: return node is MixtureZoneVfx).size()
		var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		await get_tree().create_timer(MEASURE_TIME * 0.5).timeout
		_is_measuring = false
		_report(zones, draw_calls)

func _report(zones: int, draw_calls: int) -> void:
	var sorted: Array = Array(_frames)
	sorted.sort()
	var total: float = sorted.reduce(func(sum: float, value: float) -> float: return sum + value, 0.0)
	var mean: float = total / sorted.size()
	print("%d ennemis, %2d zones : moyenne %.2f ms, 99e centile %.2f ms, max %.2f ms, %.0f images/s (rendu : processeur %.2f ms, carte %.2f ms, %d appels)" % [
		get_tree().get_nodes_in_group("Enemies").filter(func(enemy: Node) -> bool: return enemy.active).size(), zones, mean, sorted[int(sorted.size() * 0.99)], sorted[-1], 1000.0 / mean,
		_cpu_time / sorted.size(), _gpu_time / sorted.size(), draw_calls])

func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	_player.lifepoint = _player.max_lifepoint
	_clock += delta
	if _is_measuring:
		var viewport: RID = get_viewport().get_viewport_rid()
		_frames.append(delta * 1000.0)
		_gpu_time += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		_cpu_time += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
	if not _has_zones:
		return
	for i in ZONE_COUNT:
		if _clock >= _zone_ends[i]:
			var at: Vector2 = CENTER + Vector2((i % 5 - 2) * 210.0, (i / 5 - 1) * 210.0)
			_zone_ends[i] = _clock + _play_zone(MIXTURES[i % MIXTURES.size()], at)

func _capture_order(folder: String) -> void:
	for spot: Vector2 in [Vector2(-190, -60), Vector2(-150, 40), Vector2(170, 0), Vector2(230, 70)]:
		_spawn("enemy_melee", CENTER + spot, false)
	for floor_z: int in [0, FLOOR_Z_INDEX]:
		for room in _game.rooms.get_children():
			for layer_name in ["Floor", "PropsDecor"]:
				if room.has_node(layer_name):
					room.get_node(layer_name).z_index = floor_z
		_play_zone("huile_enflammee", CENTER + Vector2(-170, 0))
		_play_zone("coulee_de_lave", CENTER + Vector2(200, 30))
		_play_zone("flamme_follette", CENTER)
		await get_tree().create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/order_z%d.png" % [folder, floor_z])
		await get_tree().create_timer(6.0).timeout
