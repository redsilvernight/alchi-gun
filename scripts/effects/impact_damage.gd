extends ImpactEffect
class_name ImpactDamage

@export var damage: float = 1.0
@export var duration: float = 0.0
@export var type_alchimie: Ingredient.TypeAlchimie = Ingredient.TypeAlchimie.FEU

func apply(target: Node, _source_position: Vector2, _shooter_id: int = 0) -> void:
	_apply_damage_over_time(target, damage, duration, type_alchimie)
	_react_hazard(target, type_alchimie)

func get_type_alchimie() -> int:
	return type_alchimie

func to_dict() -> Dictionary:
	return _with_ingredients({"type": "damage", "damage": damage, "duration": duration, "type_alchimie": type_alchimie})
