class_name HazardPuddle
extends Node2D

# Script commun a tous les hazards (flaque, cristal, tonneau) : seules les valeurs exportees changent.

@export var trigger_type: Ingredient.TypeAlchimie = Ingredient.TypeAlchimie.FEU
@export var explosion_damage: float = 4.0
@export var explosion_radius: float = 90.0
@export var blast_type: Ingredient.TypeAlchimie = Ingredient.TypeAlchimie.EXPLOSIF
# 0 = degats instantanes ; sinon zone persistante qui repartit explosion_damage sur cette duree.
@export var blast_duration: float = 0.0
@export var marker_color: Color = Color(1.0, 0.5, 0.15)

const MARKER_RADIUS: float = 58.0

@onready var _hurtbox: Area2D = $Hurtbox
@onready var _whole_sprite: Sprite2D = $WholeSprite
@onready var _triggered_sprite: Sprite2D = $TriggeredSprite

var _consumed: bool = false


# Halo pulsant a la couleur de l'element attendu : distingue le hazard d'un decor identique.
func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _consumed:
		return
	var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 250.0)
	draw_circle(Vector2.ZERO, MARKER_RADIUS, Color(marker_color, 0.1 + 0.1 * pulse))
	draw_arc(Vector2.ZERO, MARKER_RADIUS, 0.0, TAU, 32, Color(marker_color, 0.45 + 0.35 * pulse), 3.0)


func react_to_alchimie(type_alchimie: Ingredient.TypeAlchimie) -> void:
	if not multiplayer.is_server() or _consumed or type_alchimie != trigger_type:
		return
	_consumed = true
	_trigger.rpc()


@rpc("authority", "call_local", "reliable")
func _trigger() -> void:
	_consumed = true
	_whole_sprite.visible = false
	_triggered_sprite.visible = true
	queue_redraw()
	set_process(false)
	# Differe : le declenchement arrive depuis un signal de collision.
	_hurtbox.set_deferred("monitorable", false)
	var blast := ImpactArea.new()
	blast.type_alchimie = blast_type
	blast.radius = explosion_radius
	blast.damage = explosion_damage
	blast.duration = blast_duration
	blast.spawn_visual(get_tree(), global_position)
	if multiplayer.is_server():
		blast.apply(self, global_position)
