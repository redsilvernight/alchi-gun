class_name HazardPuddle
extends Node2D

const EXPLOSION_VFX_SCENE: String = "res://scenes/effects/area_effect_vfx.tscn"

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
	var vfx: Node2D = (load(EXPLOSION_VFX_SCENE) as PackedScene).instantiate()
	get_tree().current_scene.add_child(vfx)
	vfx.global_position = global_position
	vfx.play(Ingredient.TypeAlchimie.EXPLOSIF, explosion_radius, 0.0, explosion_damage)
	if not multiplayer.is_server():
		return
	for enemy in get_tree().get_nodes_in_group("Enemies"):
		if is_instance_valid(enemy) and enemy.has_method("take_damage") and enemy.global_position.distance_to(global_position) <= explosion_radius:
			enemy.take_damage(explosion_damage)
