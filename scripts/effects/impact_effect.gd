extends Resource
class_name ImpactEffect

var ingredients: PackedStringArray = []

func apply(_target: Node, _source_position: Vector2, _shooter_id: int = 0) -> void:
	pass

func spawn_visual(tree: SceneTree, source_position: Vector2, target: Node = null, shooter: Node = null) -> void:
	var signature: MixtureSignature = get_signature()
	if tree == null or tree.current_scene == null or not signature.is_styled():
		return
	var radius: float = get_radius()
	var duration: float = get_visual_duration()
	var shock_radius: float = MixtureImpactVfx.DIRECT_HIT_RADIUS
	if radius > 0.0:
		shock_radius = 0.0 if duration > 0.0 else radius
	MixtureImpactVfx.play_impact(tree.current_scene, source_position, signature, shock_radius)
	if radius > 0.0:
		MixtureZoneVfx.play_zone(tree.current_scene, source_position, signature, radius, duration, get("damage") if "damage" in self else 0.0)
	else:
		MixtureStatusVfx.attach(get_status_target(target, shooter), signature, duration)

# Qui porte le statut : la cible touchee, sauf pour un effet qui profite au tireur.
func get_status_target(target: Node, _shooter: Node) -> Node:
	return target

func get_radius() -> float:
	return get("radius") if "radius" in self else 0.0

func get_visual_duration() -> float:
	return get("duration") if "duration" in self else 0.0

func get_type_alchimie() -> int:
	return -1

func get_signature() -> MixtureSignature:
	return MixtureSignature.of(get_type_alchimie(), ingredients)

func get_impact_sfx() -> String:
	var style: MixtureFamilyStyle = get_signature().style
	return style.impact_sfx if style != null else ""

func spawn_projectile_visual(bullet: Bullet) -> void:
	MixtureProjectileVfx.attach(bullet, get_signature(), [])

func to_dict() -> Dictionary:
	return {"type": "none"}

func _with_ingredients(data: Dictionary) -> Dictionary:
	if not ingredients.is_empty():
		data["ingredients"] = ingredients
	return data

static func from_dict(data: Variant) -> ImpactEffect:
	if not data is Dictionary:
		return null
	var effect: ImpactEffect = _create_from_dict(data)
	if effect != null:
		effect.ingredients = _read_ingredients(data)
	return effect

static func _create_from_dict(data: Dictionary) -> ImpactEffect:
	match data.get("type"):
		"damage":
			var e := ImpactDamage.new()
			e.damage = _read_number(data, "damage")
			e.duration = _read_number(data, "duration")
			e.type_alchimie = _read_type(data, "type_alchimie", Ingredient.TypeAlchimie.FEU)
			return e
		"area":
			var e := ImpactArea.new()
			e.damage = _read_number(data, "damage")
			e.radius = _read_number(data, "radius")
			e.duration = _read_number(data, "duration")
			e.type_alchimie = _read_type(data, "type_alchimie", Ingredient.TypeAlchimie.FEU)
			return e
		"heal":
			var e := ImpactHeal.new()
			e.amount = _read_number(data, "amount")
			return e
		"pull":
			var e := ImpactPull.new()
			e.radius = _read_number(data, "radius")
			e.duration = _read_number(data, "duration")
			e.pull_strength = _read_number(data, "pull_strength")
			return e
		"composite":
			var e := ImpactComposite.new()
			var effects_data: Variant = data.get("effects")
			if effects_data is Array:
				for sub_data in effects_data:
					var sub_effect: ImpactEffect = ImpactEffect.from_dict(sub_data)
					if sub_effect != null:
						e.effets.append(sub_effect)
			e.type_dominant = _read_type(data, "type_dominant", -1)
			return e
		_:
			return null

static func _read_number(data: Dictionary, key: String) -> float:
	var value: Variant = data.get(key)
	return value if (value is float or value is int) and is_finite(value) else 0.0

static func _read_type(data: Dictionary, key: String, fallback: int) -> int:
	var value: Variant = data.get(key)
	return value if value is int and value >= 0 and value < Ingredient.TypeAlchimie.size() else fallback

static func _read_ingredients(data: Dictionary) -> PackedStringArray:
	var ids: PackedStringArray = []
	var value: Variant = data.get("ingredients")
	if value is Array or value is PackedStringArray:
		for id in value:
			if id is String:
				ids.append(id)
	return ids

const DOT_TICK_INTERVAL: float = 0.5

func _react_hazard(target: Node, type_alchimie: Ingredient.TypeAlchimie) -> void:
	if target.has_method("react_to_alchimie"):
		target.react_to_alchimie(type_alchimie)

func _deal_damage(target: Node, amount: float, type_alchimie: int) -> void:
	if target.has_method("take_typed_damage"):
		target.take_typed_damage(amount, type_alchimie)
	else:
		target.take_damage(amount)

func _apply_damage_over_time(target: Node, total_damage: float, duration: float, type_alchimie: int) -> void:
	if not target.has_method("take_damage"):
		return
	if duration <= 0.0:
		_deal_damage(target, total_damage, type_alchimie)
		return
	var ticks: int = maxi(1, roundi(duration / DOT_TICK_INTERVAL))
	var damage_per_tick: float = total_damage / ticks
	var timer := Timer.new()
	timer.wait_time = DOT_TICK_INTERVAL
	timer.one_shot = false
	target.add_child(timer)
	var ticks_left: Array[int] = [ticks]
	timer.timeout.connect(func() -> void:
		if not is_instance_valid(target) or not target.has_method("take_damage"):
			timer.queue_free()
			return
		_deal_damage(target, damage_per_tick, type_alchimie)
		ticks_left[0] -= 1
		if ticks_left[0] <= 0:
			timer.queue_free()
	)
	timer.start()
