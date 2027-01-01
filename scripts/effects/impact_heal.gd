extends ImpactEffect
class_name ImpactHeal

const VISUAL_DURATION: float = 0.8

@export var amount: float = 1.0

func apply(target: Node, _source_position: Vector2, shooter_id: int = 0) -> void:
	if not target.is_in_group("Enemies"):
		return
	var tree := target.get_tree()
	if tree == null:
		return
	for player in tree.get_nodes_in_group("Players"):
		if player.name.is_valid_int() and int(player.name) == shooter_id and player.has_method("heal"):
			player.heal(amount)
			return

# Comme apply() : seul un ennemi touche soigne le tireur.
func get_status_target(target: Node, shooter: Node) -> Node:
	return shooter if target != null and target.is_in_group("Enemies") else null

func get_visual_duration() -> float:
	return VISUAL_DURATION

func get_type_alchimie() -> int:
	return Ingredient.TypeAlchimie.SOIN

func to_dict() -> Dictionary:
	return _with_ingredients({"type": "heal", "amount": amount})
