extends TextureProgressBar

var _fill_tween: Tween

## Sans animation : a l'arrivee, une barre qui bouge ferait croire a un soin ou a un degat.
func show_life(max_lifepoint: float, lifepoint: float) -> void:
	if _fill_tween:
		_fill_tween.kill()
	max_value = max_lifepoint
	value = lifepoint

func _on_heal_changed(max_lifepoint: float, lifepoint: float) -> void:
	max_value = max_lifepoint
	if _fill_tween:
		_fill_tween.kill()
	_fill_tween = create_tween()
	_fill_tween.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_fill_tween.tween_property(self, "value", lifepoint, 0.6)
