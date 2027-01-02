class_name PortalVisual
extends Node2D
## Rendu partage des portails (arche, tourbillon, halo, lueur). L'origine sert au tri Y :
## le sol de la marche est a GROUND sous elle, un heros debout devant passe donc par-dessus.

const ART_SIZE: Vector2i = Vector2i(96, 124)
const PIXEL: int = 2
const GROUND: float = 56.0
const FRAME_RATE: float = 8.0
const RISE_TIME: float = 0.55
const OPEN_TIME: float = 0.35
const HALO_PERIOD: float = 2.4
const HALO_LOW: float = 0.55
const COVER: Rect2 = Rect2(-100, -190, 200, 190)
const COVER_ALPHA: float = 0.45

@export var swirl_texture: Texture2D
@export var color: Color = Color(0.35, 0.85, 0.8)

@onready var _halo: Sprite2D = $Halo
@onready var _swirl: Sprite2D = $Swirl
@onready var _arch: Sprite2D = $Arch
@onready var _motes: CPUParticles2D = $Motes

var _time: float = 0.0


func _ready() -> void:
	_swirl.texture = swirl_texture
	_halo.modulate = color
	_motes.color = color.lightened(0.5)
	var glow: WallLight = WallLight.new()
	glow.set_color(color)
	glow.scale = Vector2.ONE * 0.8
	glow.position = Vector2(0, -40)
	glow.shadow_enabled = false
	add_child(glow)
	_appear()


# L'arche sort du sol par rangees entieres de pixels, puis le passage s'ouvre dans un eclat.
func _appear() -> void:
	_swirl.self_modulate.a = 0.0
	_halo.self_modulate.a = 0.0
	_motes.emitting = false
	_set_rise(0.0)
	var tween: Tween = create_tween()
	tween.tween_method(_set_rise, 0.0, 1.0, RISE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_motes.set_emitting.bind(true))
	tween.tween_property(_swirl, "self_modulate", Color(2.5, 2.5, 2.5, 1.0), OPEN_TIME * 0.4)
	tween.tween_property(_swirl, "self_modulate", Color.WHITE, OPEN_TIME * 0.6)


func _set_rise(ratio: float) -> void:
	var rows: int = roundi(ART_SIZE.y * ratio)
	_arch.visible = rows > 0
	_arch.region_rect = Rect2(0, 0, ART_SIZE.x, rows)
	_arch.position.y = GROUND - rows * PIXEL


func _process(delta: float) -> void:
	_time += delta
	_swirl.frame = int(_time * FRAME_RATE) % _swirl.hframes
	var opened: float = clampf((_time - RISE_TIME) / OPEN_TIME, 0.0, 1.0)
	var pulse: float = 0.5 - 0.5 * cos(_time * TAU / HALO_PERIOD)
	_halo.self_modulate.a = opened * lerpf(HALO_LOW, 1.0, pulse)
	modulate.a = move_toward(modulate.a, COVER_ALPHA if _covers_a_player() else 1.0, delta * 4.0)


# Un heros passe derriere l'arche doit rester visible.
func _covers_a_player() -> bool:
	for player: Node2D in get_tree().get_nodes_in_group("Players"):
		if COVER.has_point(player.global_position - global_position):
			return true
	return false
