extends EnemyBase
@export var explosion_damage: float = 16.0
@export var explosion_radius: float = 140.0
@export var trigger_radius: float = 90.0
@onready var _sprite: Sprite2D = $Sprite2D
var _detonating: bool = false

func _physics_process(_delta: float) -> void:
	if not multiplayer.is_server():
		return
	if is_dead or _detonating:
		return
	var player: Node2D = _closest_living_player()
	if player != null and global_position.distance_to(player.global_position) <= trigger_radius:
		_detonating = true
		_detonate.rpc()

func take_damage(_degat: float) -> void:
	if not multiplayer.is_server() or is_dead or _detonating:
		return
	_detonating = true
	_detonate.rpc()

@rpc("any_peer", "call_local", "reliable")
func _detonate() -> void:
	_sprite.visible = false
	var vfx: Node2D = (load("res://scenes/effects/area_effect_vfx.tscn") as PackedScene).instantiate()
	get_tree().current_scene.add_child(vfx)
	vfx.global_position = global_position
	vfx.play(Ingredient.TypeAlchimie.EXPLOSIF, explosion_radius, 0.0, explosion_damage)
	if not multiplayer.is_server():
		return
	is_dead = true
	for player in get_tree().get_nodes_in_group("Players"):
		if not player.is_dead and global_position.distance_to(player.global_position) <= explosion_radius:
			player.take_damage(explosion_damage)
	_on_death()
	queue_free()
