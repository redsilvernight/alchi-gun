class_name ImpactComposite
extends ImpactEffect

var effets: Array[ImpactEffect] = []
var type_dominant: int = -1

func apply(target: Node, source_position: Vector2, shooter_id: int = 0) -> void:
	for effet in effets:
		effet.apply(target, source_position, shooter_id)

func spawn_visual(tree: SceneTree, source_position: Vector2, target: Node = null) -> void:
	var dominant: ImpactEffect = _get_dominant()
	var has_styled_dominant: bool = get_signature().is_styled()
	if dominant == null and has_styled_dominant:
		super(tree, source_position, target)
	for effet in effets:
		if effet == dominant or not has_styled_dominant:
			effet.spawn_visual(tree, source_position, target)
		else:
			_spawn_accent(effet, tree, source_position, target)

func _spawn_accent(effet: ImpactEffect, tree: SceneTree, source_position: Vector2, target: Node) -> void:
	if tree == null or tree.current_scene == null:
		return
	var signature: MixtureSignature = effet.get_signature()
	var duration: float = effet.get_visual_duration()
	MixtureImpactVfx.play_accent(tree.current_scene, source_position, signature)
	if effet.get_radius() > 0.0:
		MixtureAccentRingVfx.play(tree.current_scene, source_position, signature, effet.get_radius(), duration)
	else:
		MixtureStatusVfx.attach(target, signature, duration)

func _get_dominant() -> ImpactEffect:
	for effet in effets:
		if effet.get_type_alchimie() == type_dominant:
			return effet
	return effets[0] if type_dominant == -1 and not effets.is_empty() else null

func get_signature() -> MixtureSignature:
	var dominant: ImpactEffect = _get_dominant()
	return dominant.get_signature() if dominant != null else MixtureSignature.of(type_dominant, ingredients)

func get_impact_sfx() -> String:
	var dominant: ImpactEffect = _get_dominant()
	return dominant.get_impact_sfx() if dominant != null else super()

func spawn_projectile_visual(bullet: Bullet) -> void:
	var accents: Array[MixtureSignature] = []
	var dominant: ImpactEffect = _get_dominant()
	for effet in effets:
		if effet != dominant:
			accents.append(effet.get_signature())
	MixtureProjectileVfx.attach(bullet, get_signature(), accents)

func to_dict() -> Dictionary:
	var effects_data: Array = []
	for effet in effets:
		effects_data.append(effet.to_dict())
	return _with_ingredients({"type": "composite", "effects": effects_data, "type_dominant": type_dominant})
