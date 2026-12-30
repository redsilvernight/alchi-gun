extends ImpactEffect
class_name ImpactDamage

@export var damage: float = 1.0
@export var duration: float = 0.0
@export var type_alchimie: Ingredient.TypeAlchimie = Ingredient.TypeAlchimie.FEU

func apply(target: Node, _source_position: Vector2, _shooter_id: int = 0) -> void:
	_apply_damage_over_time(target, damage, duration)
	_react_hazard(target, type_alchimie)

func get_type_alchimie() -> int:
	return type_alchimie

func get_impact_sfx() -> String:
	var style: MixtureFamilyStyle = get_signature().style
	return style.impact_sfx if style != null else ""

func spawn_visual(tree: SceneTree, source_position: Vector2, target: Node = null) -> void:
	var signature: MixtureSignature = get_signature()
	if tree == null or tree.current_scene == null or not signature.is_styled():
		return
	MixtureImpactVfx.play_impact(tree.current_scene, source_position, signature, MixtureImpactVfx.DIRECT_HIT_RADIUS)
	MixtureStatusVfx.attach(target, signature, duration)

func to_dict() -> Dictionary:
	return _with_ingredients({"type": "damage", "damage": damage, "duration": duration, "type_alchimie": type_alchimie})
