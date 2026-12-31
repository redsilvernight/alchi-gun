extends "res://tools/capture/mixture_game.gd"

# Usage : bash tools/capture/gpu_lock.sh bash tools/capture/decors_game.sh <dossier> salles | sols | hub | accessoires | ecrans | menus
# salles : une salle de chaque sorte par etage. sols : les huit familles, une alerte et un projectile ambre sur chaque sol. ecrans : HUD et ecrans de jeu.

const ROOM_SIZE := Vector2i(1344, 960)
const SCREEN_SIZE := Vector2i(1152, 648)
const FLOORS: Array[String] = ["grotte", "crypte", "alchimie"]
const STONE_TILESET := "res://resources/tilesets/dungeon_stone_terrain.tres"
const HUB_TILESET := "res://resources/tilesets/hub_shop_terrain.tres"
const HUB_COLORS: Array[Color] = [Color(0.62, 0.56, 0.46), Color(1, 0.95, 0.85)]
const FAMILIES: Array[String] = ["huile_enflammee", "eclat_cryogene", "bile_de_vitriol", "orage_captif", "poudre_instable", "seve_de_vie", "bille_rebondissante", "noyau_gravitationnel"]
const FAMILY_SPOTS: Array[Vector2] = [Vector2(200, 200), Vector2(480, 200), Vector2(760, 200), Vector2(1100, 200), Vector2(220, 500), Vector2(500, 480), Vector2(700, 480), Vector2(1040, 620)]
const SHOTS: Array[String] = ["gunner", "sniper", "turret", "artillery", "boss"]

var _folder: String

func _ready() -> void:
	var options: PackedStringArray = OS.get_cmdline_user_args()
	_folder = options[0]
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	match options[1]:
		"salles":
			for floor_index in FLOORS.size():
				await _open_game(floor_index)
				await _capture_rooms(FLOORS[floor_index])
				await _close_scene()
		"sols":
			for floor_index in FLOORS.size():
				await _open_game(floor_index)
				await _capture_floor(FLOORS[floor_index])
				if floor_index == 0:
					await _capture_floor("pierre", STONE_TILESET)
					_game.get_node("CanvasModulate").color = HUB_COLORS[0]
					_game.get_node("AmbientLight").color = HUB_COLORS[1]
					await _capture_floor("hub", HUB_TILESET)
				await _close_scene()
		"hub":
			await _open_scene("res://scenes/world/hub.tscn", ROOM_SIZE)
			await _frame_view(ROOM_SIZE / 2.0)
			await _save(_folder + "/hub.png")
		"accessoires":
			await _open_scene("res://scenes/debug/props_gallery.tscn", ROOM_SIZE)
			_hide_screens()
			for floor_index in FLOORS.size():
				await _frame_view(ROOM_SIZE / 2.0 + Vector2(0, floor_index * ROOM_SIZE.y))
				await _save("%s/accessoires_%s.png" % [_folder, FLOORS[floor_index]])
		"ecrans":
			await _capture_screens()
		"menus":
			await _capture_menus()
	get_tree().quit()

func _process(_delta: float) -> void:
	if is_instance_valid(_player):
		_player.lifepoint = _player.max_lifepoint * 0.7

func _open_scene(path: String, size: Vector2i) -> void:
	seed(7)
	get_window().size = size
	_game = (load(path) as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(_game)
	await _game.ready
	get_tree().current_scene = _game
	await get_tree().create_timer(1.0).timeout

func _open_game(floor_index: int, size: Vector2i = ROOM_SIZE) -> void:
	RunManager.current_floor = floor_index + 1
	await _open_scene("res://scenes/game.tscn", size)
	_player = _game.players.get_node("1")
	for boss in get_tree().get_nodes_in_group("Enemies"):
		boss.set_process_mode(Node.PROCESS_MODE_DISABLED)

func _close_scene() -> void:
	_player = null
	_game.queue_free()
	await get_tree().create_timer(0.5).timeout

func _frame_view(center: Vector2) -> void:
	var camera := Camera2D.new()
	_game.add_child(camera)
	camera.global_position = center
	camera.make_current()
	camera.reset_smoothing()
	await get_tree().create_timer(0.6).timeout

func _hide_screens() -> void:
	for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false

func _capture_rooms(floor_name: String) -> void:
	_hide_screens()
	var taken := {}
	for cell in _game.dungeon_map:
		var data: Dictionary = _game.dungeon_map[cell]
		var kind: String = "boss" if data["is_boss"] else "tresor" if data["is_treasure"] else "speciale" if data["is_special"] else "depart" if data["is_start"] else "salle"
		if taken.has(kind) or (kind == "salle" and data["open_sides"].size() < 2):
			continue
		taken[kind] = true
		var room: Room = _game.rooms.get_children().filter(func(node: Node) -> bool: return node.grid_position == cell)[0]
		if kind in ["salle", "boss"]:
			room._rpc_set_locked(true)
			await get_tree().create_timer(0.5).timeout
		await _frame_view(Vector2(cell) * _game.ROOM_CELL_SIZE + _game.ROOM_CELL_SIZE / 2.0)
		await _save("%s/%s_%s.png" % [_folder, floor_name, kind])
		if kind == "boss":
			for is_locked in [true, false]:
				room._rpc_set_locked(is_locked)
				await _frame_view(room.get_door(data["open_sides"][0]).global_position)
				await _save("%s/%s_porte_%s.png" % [_folder, floor_name, "fermee" if is_locked else "ouverte"])

func _capture_floor(floor_name: String, tileset: String = "") -> void:
	_hide_screens()
	var room: Room = _game.rooms.get_children().filter(func(node: Node) -> bool: return node.grid_position == Vector2i.ZERO)[0]
	if tileset != "":
		room._floor.tile_set = load(tileset)
	for prop in room.find_children("*", "TileMapLayer", true, false):
		if prop != room._floor:
			prop.visible = false
	_player.global_position = Vector2(672, 850)
	await _frame_view(ROOM_SIZE / 2.0)
	await _save("%s/sol_%s_nu.png" % [_folder, floor_name])
	if get_tree().get_first_node_in_group("Enemies") == null:
		_spawn("enemy_melee", Vector2(1150, 830), false)
	for i in FAMILIES.size():
		if FAMILIES[i] not in ZONELESS:
			_play_zone(FAMILIES[i], FAMILY_SPOTS[i])
	GroundZone.spawn(_game, Vector2(420, 760), Vector2(420, 760), 90.0, 1.2)
	await get_tree().create_timer(0.7).timeout
	for i in 3:
		_shoot("enemy_projectile", Vector2(120 + i * 110, 880))
	for i in SHOTS.size():
		_shoot("enemy_projectile_" + SHOTS[i], Vector2(800 + i * 80, 900))
	for i in FAMILIES.size():
		if FAMILIES[i] in ZONELESS:
			_play_zone(FAMILIES[i], FAMILY_SPOTS[i])
	await get_tree().create_timer(0.2).timeout
	await _save("%s/sol_%s.png" % [_folder, floor_name])
	await get_tree().create_timer(4.0).timeout

func _shoot(scene_name: String, from: Vector2) -> void:
	_game.projectile_spawner.spawn({
		"scene_path": "res://scenes/enemies/%s.tscn" % scene_name, "damage": 1.0, "speed": 60.0, "lifetime": 2.0, "trajectory": Bullet.TrajectoryType.LINEAR,
		"shooter_id": 0, "bounce_count": 0, "impact_effect_data": {}, "from_position": from, "direction": Vector2.RIGHT,
	})

func _capture_screens() -> void:
	await _open_game(0, SCREEN_SIZE)
	await _save(_folder + "/hud.png")
	for id in COMPARED + ["cendre_vive", "nerf_foudre", "griffe_orage", "eclair_zeus", "etincelle_vive"] as Array[String]:
		_player.inventory.add_ingredient(Ingredient.from_id(id), 3)
	for part_name in ["core_apollo", "tank_large", "water_barel_burst", "mixture_barrel_rapid", "core_sniper"]:
		_player.inventory.add_weapon_part(load("res://resources/GunParts/%s.tres" % part_name))
	_player.inventory_screen.root.visible = true
	await get_tree().create_timer(0.4).timeout
	await _save(_folder + "/inventaire.png")
	_player.inventory_screen.root.visible = false
	for screen in {"alchimie": _player.alchemy_crafting_screen, "armes": _player.weapon_crafting_screen}:
		var opened: Node = _player.alchemy_crafting_screen if screen == "alchimie" else _player.weapon_crafting_screen
		opened.open()
		await get_tree().create_timer(0.4).timeout
		await _save("%s/%s.png" % [_folder, screen])
		opened.close()
	var bar: CanvasLayer = (load("res://scenes/ui/boss_healthbar.tscn") as PackedScene).instantiate()
	_game.add_child(bar)
	bar.set_process(false)
	bar.visible = true
	bar.get_node("Bar").value = 65
	await _save(_folder + "/barre_boss.png")
	bar.queue_free()
	var summary: Node = (load("res://scenes/ui/run_summary_panel.tscn") as PackedScene).instantiate()
	_game.add_child(summary)
	summary.show_summary([_player], 120)
	await get_tree().create_timer(0.3).timeout
	await _save(_folder + "/bilan.png")

func _capture_menus() -> void:
	await _open_scene("res://scenes/ui/main_menu.tscn", SCREEN_SIZE)
	await _save(_folder + "/menu.png")
	for panel in ["OptionsPanel", "ProfilePanel"]:
		var opener: Button = _game._options_button if panel == "OptionsPanel" else _game._change_profile_button
		opener.pressed.emit()
		await get_tree().create_timer(0.2).timeout
		await _save("%s/menu_%s.png" % [_folder, panel])
		var back: Button = _game._back_button if panel == "OptionsPanel" else _game._profile_back_button
		back.pressed.emit()
		if not _game.get_node("Panel").visible or get_viewport().gui_get_focus_owner() != opener:
			push_error("retour de %s : menu ou focus non rendu" % panel)
	await _close_scene()
	await _open_scene("res://scenes/menu.tscn", SCREEN_SIZE)
	await _save(_folder + "/menu_multi.png")
	await _close_scene()
	var pause: Node = (load("res://scenes/ui/pause_menu.tscn") as PackedScene).instantiate()
	add_child(pause)
	pause.get_node("Root").visible = true
	await get_tree().create_timer(0.3).timeout
	await _save(_folder + "/pause.png")
	pause.queue_free()
	RunManager._loading_screen.show_loading()
	await get_tree().create_timer(0.3).timeout
	await _save(_folder + "/chargement.png")
