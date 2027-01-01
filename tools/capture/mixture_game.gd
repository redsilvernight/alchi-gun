extends Node

# Usage : bash tools/capture/gpu_lock.sh bash tools/capture/mixture_game.sh perf | attacks | first | alert <dossier> [ingredient] | board <dossier> <type> | sheet <dossier> <type> | compare <dossier>
# Joue des zones de mixture dans scenes/game.tscn. perf : 40 ennemis, avec et sans 15 zones. first : image la plus longue des premiers tirs.
# alert : alertes ennemies sous une zone. board : planche des signatures d'une famille (numero de TypeAlchimie ; vol, impact, effet, statut).
# attacks : 40 ennemis de toutes sortes, au repos puis en attaque.
# compare : une ligne par famille, en couleur puis en gris. sheet : bande brute d'une famille pour mixture_sheet.py, qui assemble la planche des 52 ingredients.

const ENEMY_COUNT: int = 40
const ZONE_COUNT: int = 15
const MEASURE_TIME: float = 10.0
const WARMUP_TIME: float = 3.0
const BOARD_CELL := Vector2i(330, 280)
const WIDE_CELL := Vector2i(480, 420)
const BOARD_TIMES: Array[float] = [0.22, 0.24, 0.2, 0.42]
const COMPARED: Array[String] = ["huile_enflammee", "eclat_cryogene", "bile_de_vitriol", "arc_voltaique", "poudre_instable", "seve_de_vie", "bille_rebondissante", "noyau_gravitationnel"]
# Un bloc de 3 unites vaut 2 pixels ; une grande zone est montree a moitie de cette taille.
const SHEET_CELL := Vector2i(220, 188)
const SHEET_ZOOM: float = 2.0 / 3.0
const WIDE_ZOOM: float = 1.0 / 3.0
const WIDE_RADIUS: float = 130.0
const HEALED_OFFSET := Vector2(0, 240)
const HEALED_BOARD_OFFSET := Vector2(0, 183)
const CENTER := Vector2(672, 480)
const MIXTURES: Array[String] = ["huile_enflammee", "gel_eternel", "spore_pourpre", "orage_captif", "noyau_instable", "coulee_de_lave", "tempete_polaire", "bile_de_vitriol", "resine_conductrice", "eclat_meteore", "noyau_gravitationnel"]
# Familles sans zone, jouees en plus des 15 zones.
const ZONELESS: Array[String] = ["seve_de_vie", "bille_rebondissante"]
const ZONELESS_INTERVAL: float = 0.8
const ENEMIES: Array[String] = ["enemy_melee", "enemy_ranged", "enemy_erratic", "enemy_melee_swarm"]

const ATTACKERS: Array[String] = [
	"melee", "melee_brute", "melee_swarm", "melee_juggernaut", "ranged", "ranged_gunner", "ranged_sniper", "ranged_turret", "ranged_artillery",
	"erratic", "erratic_bomber", "erratic_phantom", "erratic_swift", "charger", "shield", "healer", "splitter", "splitter_shard",
]

var _game: Node
var _player: Node2D
var _zone_ends: Array[float] = []
var _frames: PackedFloat32Array = []
var _gpu_time: float = 0.0
var _cpu_time: float = 0.0
var _clock: float = 0.0
var _has_zones: bool = false
var _is_measuring: bool = false
var _attack_count: int = 0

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
	match options[0]:
		"perf":
			await _measure_all()
		"attacks":
			await _measure_attacks()
		"first":
			await _measure_first_shots()
		"alert":
			await _capture_alert(options[1], options[2] if options.size() > 2 else "coulee_de_lave")
		"board":
			await _capture_board(options[1], int(options[2]))
		"sheet":
			await _capture_sheet(options[1], int(options[2]))
		"compare":
			await _capture_comparison(options[1])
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
	var target: Node = get_tree().get_first_node_in_group("Enemies")
	effect.spawn_visual(get_tree(), at, target, _player)
	effect.apply(target, at, 1)
	return maxf(ingredients[0].duree_base, ZONELESS_INTERVAL if mixture_name in ZONELESS else 0.0)

func _measure_all() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for i in ENEMY_COUNT:
		_spawn(ENEMIES[i % ENEMIES.size()], CENTER + Vector2.from_angle(TAU * i / ENEMY_COUNT) * Vector2(420.0, 260.0) * (0.6 + 0.4 * (i % 2)), true)
	_zone_ends.resize(ZONE_COUNT + ZONELESS.size())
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

func _measure_attacks() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for i in ENEMY_COUNT:
		_spawn("enemy_" + ATTACKERS[i % ATTACKERS.size()], CENTER + Vector2.from_angle(TAU * i / ENEMY_COUNT) * Vector2(420.0, 260.0) * (0.6 + 0.4 * (i % 2)), false)
	for is_active: bool in [false, true, false, true]:
		for enemy: EnemyBase in get_tree().get_nodes_in_group("Enemies"):
			if enemy.max_lifepoint > 1000.0:
				enemy.active = is_active
				enemy.lifepoint = enemy.max_lifepoint - 1000.0
		await get_tree().create_timer(WARMUP_TIME).timeout
		_frames.clear()
		_gpu_time = 0.0
		_cpu_time = 0.0
		_attack_count = 0
		_is_measuring = true
		await get_tree().create_timer(MEASURE_TIME).timeout
		_is_measuring = false
		print("fenetre : %.1f attaques en cours en moyenne" % (float(_attack_count) / _frames.size()))
		_report(0, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))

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
		_attack_count += get_tree().get_nodes_in_group("Enemies").filter(func(enemy: EnemyBase) -> bool: return enemy._is_striking()).size()
		_gpu_time += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		_cpu_time += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
	if not _has_zones:
		return
	for i in _zone_ends.size():
		if _clock >= _zone_ends[i]:
			var at: Vector2 = CENTER + Vector2((i % 5 - 2) * 210.0, (i / 5 - 1) * 210.0)
			_zone_ends[i] = _clock + _play_zone(MIXTURES[i % MIXTURES.size()] if i < ZONE_COUNT else ZONELESS[i - ZONE_COUNT], at)

func _capture_alert(folder: String, mixture_name: String) -> void:
	for spot: Vector2 in [Vector2(-150, -40), Vector2(150, 60)]:
		_spawn("enemy_melee", CENTER + spot, false)
	for has_zone: bool in [false, true]:
		if has_zone:
			_play_zone(mixture_name, CENTER)
			await get_tree().create_timer(0.6).timeout
		GroundZone.spawn(_game, CENTER + Vector2(-120, -90), CENTER + Vector2(120, -90), 34.0, 1.2)
		GroundZone.spawn(_game, CENTER + Vector2(0, 80), CENTER + Vector2(0, 80), 90.0, 1.2)
		await get_tree().create_timer(0.8).timeout
		await _save("%s/alerte_%s_zone.png" % [folder, "sous" if has_zone else "sans"])
		await get_tree().create_timer(1.0).timeout

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func _capture_board(folder: String, type: int) -> void:
	var cell: Vector2i = WIDE_CELL if type == Ingredient.TypeAlchimie.EXPLOSIF else BOARD_CELL
	var board: Image = await _capture_rows(MixtureSignature._family(type), cell)
	board.save_png("%s/%s_signatures.png" % [folder, MixtureFamilyStyle.PATHS[type].get_file().get_basename()])

func _capture_sheet(folder: String, type: int) -> void:
	var family: Array = MixtureSignature._family(type)
	var strip: Image = await _capture_rows(family, SHEET_CELL, true)
	strip.save_png("%s/%d.png" % [folder, type])
	var file := FileAccess.open("%s/%d.txt" % [folder, type], FileAccess.WRITE)
	for ingredient: Ingredient in family:
		file.store_line("%s|%d" % [ingredient.nom, roundi(_radius_of(ingredient))])

func _radius_of(ingredient: Ingredient) -> float:
	var ingredients: Array[Ingredient] = [ingredient]
	var effect: ImpactComposite = MixtureToEffect.convertir(AlchemyResolver.resoudre(ingredients))
	return effect.effets.reduce(func(radius: float, sub: ImpactEffect) -> float: return maxf(radius, sub.get_radius()), 0.0)

func _capture_comparison(folder: String) -> void:
	var board: Image = await _capture_rows(COMPARED.map(Ingredient.from_id), BOARD_CELL)
	var gray: Image = board.duplicate()
	gray.convert(Image.FORMAT_L8)
	gray.convert(board.get_format())
	var both := Image.create(board.get_width() * 2, board.get_height(), false, board.get_format())
	both.blit_rect(board, Rect2i(Vector2i.ZERO, board.get_size()), Vector2i.ZERO)
	both.blit_rect(gray, Rect2i(Vector2i.ZERO, board.get_size()), Vector2i(board.get_width(), 0))
	both.save_png(folder + "/familles_comparees.png")

func _capture_rows(family: Array, cell: Vector2i, is_sheet: bool = false) -> Image:
	var healed_offset: Vector2 = HEALED_OFFSET if is_sheet else HEALED_BOARD_OFFSET
	_player.global_position = CENTER + healed_offset
	_player.visible = is_sheet
	_spawn("enemy_melee", CENTER + Vector2(60, 0), false)
	var camera: Camera2D = get_viewport().get_camera_2d()
	camera.top_level = true
	camera.global_position = CENTER
	if is_sheet:
		camera.zoom = Vector2.ONE * SHEET_ZOOM
	var label := Label.new()
	label.position = CENTER + Vector2(-150, -120)
	label.z_index = 20
	label.add_theme_font_size_override("font_size", 22)
	label.visible = not is_sheet
	_game.add_child(label)
	var columns: int = BOARD_TIMES.size()
	var board := Image.create(cell.x * columns, cell.y * family.size(), false, Image.FORMAT_RGB8)
	for row in family.size():
		label.text = family[row].nom
		var ingredients: Array[Ingredient] = [family[row]]
		_game.projectile_spawner.spawn({
			"scene_path": Weapon.MIXTURE_BULLET_SCENE, "damage": 1.0, "speed": 420.0, "lifetime": 2.0, "trajectory": Bullet.TrajectoryType.LINEAR,
			"shooter_id": 1, "bounce_count": MixtureToEffect.extraire_bounce_count(AlchemyResolver.resoudre(ingredients)), "impact_effect_data": MixtureToEffect.convertir(AlchemyResolver.resoudre(ingredients)).to_dict(),
			"from_position": CENTER + Vector2(-150, 0), "direction": Vector2.RIGHT,
		})
		for column in columns:
			await get_tree().create_timer(BOARD_TIMES[column]).timeout
			# Le statut d'un soin se lit sur le heros, place plus bas.
			var is_healed: bool = column == columns - 1 and family[row].type_alchimie == Ingredient.TypeAlchimie.SOIN
			var focus: Vector2 = CENTER + (healed_offset if is_healed else Vector2.ZERO)
			_player.visible = is_sheet or is_healed
			label.position = focus + Vector2(-150, -120)
			if is_sheet:
				camera.zoom = Vector2.ONE * (WIDE_ZOOM if column in [1, 2] and _radius_of(family[row]) > WIDE_RADIUS else SHEET_ZOOM)
			camera.force_update_scroll()
			await RenderingServer.frame_post_draw
			var shot: Image = get_viewport().get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			board.blit_rect(shot, Rect2i(Vector2i(get_viewport().get_canvas_transform() * focus) - cell / 2, cell), Vector2i(cell.x * column, cell.y * row))
		await get_tree().create_timer(0.8).timeout
		for effect in _game.find_children("*", "Node2D", true, false):
			if effect is MixtureZoneVfx or effect is MixtureStatusVfx:
				effect.queue_free()
		for timer in _game.find_children("*", "Timer", true, false):
			if timer.get_parent() == _game or timer.get_parent().get_parent() == _game.ennemis:
				timer.queue_free()
	return board

func _measure_first_shots() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_spawn("enemy_melee", CENTER + Vector2(150, 0), false)
	await get_tree().create_timer(2.0).timeout
	var weapon: Weapon = _player.weapon
	for shot in 4:
		var ingredients: Array[Ingredient] = [load(Ingredient.DIR + "huile_enflammee.tres")]
		_frames.clear()
		_is_measuring = true
		weapon._fire_bullet(1.0, 420.0, Vector2.RIGHT, Bullet.TrajectoryType.LINEAR, MixtureToEffect.convertir(AlchemyResolver.resoudre(ingredients)), Weapon.MIXTURE_BULLET_SCENE)
		await get_tree().create_timer(1.0).timeout
		_is_measuring = false
		var longest: float = Array(_frames).max()
		print("tir %d, fenetre : image la plus longue %.1f ms, a %.2f s" % [shot + 1, longest, Array(_frames.slice(0, _frames.find(longest))).reduce(func(sum: float, value: float) -> float: return sum + value, 0.0) / 1000.0])
		await get_tree().create_timer(3.0).timeout
