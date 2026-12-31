extends SceneTree

# Usage : godot --headless --fixed-fps 60 --path . --script res://tools/tests/boss_silhouette_test.gd
# Heros cache derriere le corps d'un boss : sa silhouette passe devant, sans clignoter.

const BOSS_POSITION := Vector2(672, 480)
const SHOWN := 0.8

var _failures := 0
var _world: Node2D
var _player: Node2D
var _boss: Node2D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_world = Node2D.new()
	root.add_child(_world)
	current_scene = _world
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	_player.name = "1"
	_world.add_child(_player)
	for scene: String in ["boss_01", "boss_02"]:
		_boss = (load("res://scenes/enemies/%s.tscn" % scene) as PackedScene).instantiate()
		_boss.position = BOSS_POSITION
		_world.add_child(_boss)
		_boss.visible = true
		_boss._start(&"walk", 1000.0)
		for distance: float in [40.0, 60.0, 90.0, 120.0, 140.0]:
			await _place(Vector2(0, -distance))
			_check(is_equal_approx(_alpha(), SHOWN), "%s : visible a %.0f unites au nord" % [scene, distance])
		for offset: Vector2 in [Vector2(0, 40), Vector2(0, -260), Vector2(200, -60)]:
			await _place(offset)
			_check(_alpha() == 0.0, "%s : pas de silhouette en %s" % [scene, offset])
		await _test_edge(scene)
		await _place(Vector2(0, -90))
		_player.is_dead = true
		await _frames(30)
		_check(_alpha() == 0.0, "%s : pas de silhouette pour un heros mort" % scene)
		_player.is_dead = false
		_boss.free()
	print("RESULTAT : %s" % ("OK" if _failures == 0 else "%d echec(s)" % _failures))
	quit(_failures)

func _test_edge(scene: String) -> void:
	var edge := 0.0
	await _place(Vector2(0, -60))
	while _boss._hides(_player, false):
		edge += 1.0
		_player.position.x = BOSS_POSITION.x + edge
	var reversals := 0
	var last := _alpha()
	var direction := 0.0
	for i in 120:
		_player.position.x = BOSS_POSITION.x + edge + 6.0 * sin(i * 0.7)
		await process_frame
		var change := signf(_alpha() - last)
		if change != 0.0 and direction != 0.0 and change != direction:
			reversals += 1
		direction = change if change != 0.0 else direction
		last = _alpha()
	_check(reversals <= 1, "%s : %d inversion au bord du corps" % [scene, reversals])

func _place(offset: Vector2) -> void:
	_player.position = BOSS_POSITION + offset
	await _frames(30)

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _alpha() -> float:
	return _boss._silhouettes[_player].modulate.a if _boss._silhouettes.has(_player) else 0.0

func _check(condition: bool, label: String) -> void:
	print("%s %s" % ["OK   " if condition else "ECHEC", label])
	if not condition:
		_failures += 1
