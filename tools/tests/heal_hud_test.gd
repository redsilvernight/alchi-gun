extends Node

var _failures: int = 0

func _ready() -> void:
	var player = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	player.name = "1"
	var huds: Array = []
	player.instance_hud.connect(func(hud) -> void:
		huds.append(hud)
		add_child(hud))
	add_child(player)
	await get_tree().process_frame
	var life_bar: Range = huds[0].get_node("VialPouch/VBoxBar/LifeBar")

	player.take_damage(20.0)
	await get_tree().create_timer(1.0).timeout
	_check(is_equal_approx(life_bar.value, 10.0), "degats : barre a %s" % life_bar.value)

	var enemy := Node2D.new()
	enemy.add_to_group("Enemies")
	add_child(enemy)
	var heal := ImpactHeal.new()
	heal.amount = 14.0
	heal.apply(enemy, Vector2.ZERO, 1)
	await get_tree().create_timer(1.0).timeout
	_check(is_equal_approx(player.lifepoint, 24.0), "soin : vie a %s" % player.lifepoint)
	_check(is_equal_approx(life_bar.value, 24.0), "soin : barre a %s" % life_bar.value)

	var grid := GridContainer.new()
	grid.columns = 5
	add_child(grid)
	var ingredients: Array[Ingredient] = [Ingredient.from_id("essence_vitale"), Ingredient.from_id("noyau_gravitationnel")]
	var mixture: Mixture = AlchemyResolver.resoudre(ingredients)
	MixturePreview.populate_delta_stats_grid(grid, mixture, mixture)
	_check(grid.get_child_count() == 15, "grille : %d cellules" % grid.get_child_count())
	_check(grid.get_child(7) is HBoxContainer and grid.get_child(13) is HBoxContainer, "soin et attraction en barres")

	ingredients = [Ingredient.from_id("bille_rebondissante")]
	mixture = AlchemyResolver.resoudre(ingredients)
	MixturePreview.populate_delta_stats_grid(grid, mixture, mixture)
	await get_tree().process_frame
	var bounce_cell: Node = grid.get_child(7)
	_check(grid.get_child_count() == 10 and bounce_cell is HBoxContainer and (bounce_cell.get_child(1) as Label).text == "2", "rebond en barre")

	print("heal_hud_test : %d echec(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)

func _check(condition: bool, label: String) -> void:
	print(("OK    " if condition else "ECHEC ") + label)
	if not condition:
		_failures += 1
