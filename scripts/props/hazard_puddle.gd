class_name HazardPuddle
extends Node2D

@export var trigger_type: Ingredient.TypeAlchimie = Ingredient.TypeAlchimie.FEU
@export var explosion_damage: float = 4.0
@export var explosion_radius: float = 90.0

@onready var _hurtbox: Area2D = $Hurtbox
@onready var _whole_sprite: Sprite2D = $WholeSprite
@onready var _triggered_sprite: Sprite2D = $TriggeredSprite

var _consumed: bool = false


func react_to_alchimie(type_alchimie: Ingredient.TypeAlchimie) -> void:
	if _consumed or type_alchimie != trigger_type:
		return
	_consumed = true
	_trigger.rpc()


@rpc("any_peer", "call_local", "reliable")
func _trigger() -> void:
	_consumed = true
	_whole_sprite.visible = false
	_triggered_sprite.visible = true
	_hurtbox.monitorable = false
	var blast := ImpactArea.new()
	blast.type_alchimie = Ingredient.TypeAlchimie.EXPLOSIF
	blast.radius = explosion_radius
	blast.damage = explosion_damage
	blast.spawn_visual(get_tree(), global_position)
	if not multiplayer.is_server():
		return
	for enemy in get_tree().get_nodes_in_group("Enemies"):
		if is_instance_valid(enemy) and enemy.has_method("take_damage") and enemy.global_position.distance_to(global_position) <= explosion_radius:
			enemy.take_damage(explosion_damage)
