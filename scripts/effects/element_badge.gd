class_name ElementBadge
extends Node2D

# Contre-picks (F.5) : pastille permanente au-dessus de l'ennemi et mot flottant a l'impact.
# La forme et le texte doublent la couleur : "!" plein = faiblesse, bouclier sombre = resistance.

const FONT_SIZE: int = 18
const CHIP_HEIGHT: float = 26.0
const CHIP_GAP: float = 6.0
const ICON_WIDTH: float = 22.0
const PADDING: float = 7.0
const DARK := Color(0.08, 0.07, 0.1, 0.92)
const RESIST_COLOR := Color(0.78, 0.8, 0.86)
const POPUP_RISE: float = 55.0
const POPUP_DURATION: float = 0.8
const POPUP_Z: int = 60
const POPUP_HEIGHT: float = 50.0
const RESIST_DROP: float = 36.0

static var _tops: Dictionary[Texture2D, float] = {}

var _chips: Array[Array] = []

func _init(vulnerable_to: int = -1, resistant_to: int = -1) -> void:
	if vulnerable_to >= 0:
		_chips.append([vulnerable_to, true])
	if resistant_to >= 0:
		_chips.append([resistant_to, false])
	z_index = POPUP_Z
	material = _unshaded()

func _ready() -> void:
	# Meme taille a l'ecran quelle que soit l'echelle de la scene ennemie.
	scale = Vector2.ONE / (get_parent() as Node2D).scale
	var sprite := get_parent().get_node_or_null("Sprite2D") as AnimatedSprite2D
	if sprite == null:
		return
	# Haut reel du dessin : les images portent une marge transparente variable.
	var texture: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
	if not _tops.has(texture):
		var image: Image = texture.get_image()
		_tops[texture] = image.get_used_rect().position.y if image != null else 0.0
	var top: float = _tops[texture]
	position.y = sprite.position.y + (top - texture.get_height() / 2.0) * sprite.scale.y - CHIP_HEIGHT * scale.y * 0.6

func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var widths: Array[float] = []
	var total: float = CHIP_GAP * (_chips.size() - 1)
	for chip in _chips:
		var width: float = font.get_string_size(MixturePreview.TYPE_LABELS[chip[0]], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + ICON_WIDTH + PADDING * 2.0
		widths.append(width)
		total += width
	var x: float = -total / 2.0
	for i in _chips.size():
		var color: Color = MixturePreview.TYPE_COLORS[_chips[i][0]]
		var is_weak: bool = _chips[i][1]
		var rect := Rect2(x, -CHIP_HEIGHT / 2.0, widths[i], CHIP_HEIGHT)
		draw_rect(rect, color if is_weak else DARK)
		draw_rect(rect, DARK if is_weak else color, false, 3.0)
		var ink: Color = DARK if is_weak else RESIST_COLOR
		var icon := Vector2(x + PADDING + ICON_WIDTH / 2.0 - 3.0, 0.0)
		if is_weak:
			draw_rect(Rect2(icon + Vector2(-2.5, -9.0), Vector2(5.0, 12.0)), ink)
			draw_rect(Rect2(icon + Vector2(-2.5, 5.0), Vector2(5.0, 5.0)), ink)
		else:
			draw_colored_polygon(PackedVector2Array([icon + Vector2(-8, -9), icon + Vector2(8, -9), icon + Vector2(8, 1), icon + Vector2(0, 10), icon + Vector2(-8, 1)]), ink)
		draw_string(font, Vector2(x + PADDING + ICON_WIDTH, 7.0), MixturePreview.TYPE_LABELS[_chips[i][0]], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, ink)
		x += widths[i] + CHIP_GAP

static func popup(parent: Node, at: Vector2, type_alchimie: int, is_weak: bool) -> void:
	var label := Label.new()
	label.text = "FAIBLE !" if is_weak else "Résiste"
	label.add_theme_font_size_override("font_size", 34 if is_weak else 24)
	label.add_theme_color_override("font_color", MixturePreview.TYPE_COLORS[type_alchimie] if is_weak else RESIST_COLOR)
	label.add_theme_color_override("font_outline_color", DARK)
	label.add_theme_constant_override("outline_size", 10)
	label.z_index = POPUP_Z + 1
	label.material = _unshaded()
	parent.add_child(label)
	label.global_position = at + Vector2(-label.get_minimum_size().x / 2.0, -POPUP_HEIGHT + (0.0 if is_weak else RESIST_DROP))
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - POPUP_RISE, POPUP_DURATION)
	tween.parallel().tween_property(label, "modulate:a", 0.0, POPUP_DURATION * 0.4).set_delay(POPUP_DURATION * 0.6)
	tween.tween_callback(label.queue_free)

static func _unshaded() -> CanvasItemMaterial:
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return unshaded
