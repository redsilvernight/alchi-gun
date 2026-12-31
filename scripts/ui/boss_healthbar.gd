extends CanvasLayer

@onready var _bar: ProgressBar = $Bar
const COVERED_ALPHA := 0.35
const FADE_SPEED := 4.0

var _boss: Node = null

func _ready() -> void:
	visible = false
	_bar.show_percentage = false
	var game: Node = get_tree().get_first_node_in_group("Game")
	if game:
		game.dungeon_map_changed.connect(_check_boss_room_visited.bind(game))
		_check_boss_room_visited(game)

func _process(delta: float) -> void:
	if _boss is BossBase and _boss.is_node_ready():
		var target := COVERED_ALPHA if _bar.get_global_rect().intersects(_boss.screen_rect()) else 1.0
		_bar.modulate.a = move_toward(_bar.modulate.a, target, FADE_SPEED * delta)

func bind_boss(boss: Node) -> void:
	_boss = boss
	if boss is BossBase:
		$Bar/Label.text = boss.display_name
	_show_lifepoint()
	if not boss.is_node_ready():
		boss.ready.connect(_show_lifepoint)
	boss.health_changed.connect(_on_health_changed)
	boss.tree_exiting.connect(_on_boss_removed)

func _show_lifepoint() -> void:
	_on_health_changed(_boss.max_lifepoint, _boss.lifepoint)

func _check_boss_room_visited(game: Node) -> void:
	for room_info in game.dungeon_map.values():
		if room_info.get("is_boss", false) and room_info.get("visited", false):
			visible = true
			return

func _on_health_changed(max_lifepoint: float, lifepoint: float) -> void:
	_bar.max_value = max_lifepoint
	_bar.value = lifepoint

func _on_boss_removed() -> void:
	queue_free()
