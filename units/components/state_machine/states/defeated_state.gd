extends UnitState
## Defeated state: brief shrink/fade feedback and emits completion hook.

@export var fade_duration: float = 0.28

var _tween: Tween


func enter(_context: Dictionary = {}) -> void:
	if unit == null:
		return
	if unit.has_method("set_selection_ring_visible"):
		unit.call("set_selection_ring_visible", false)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(unit, "scale", Vector3.ONE * 0.01, fade_duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	_tween.finished.connect(_on_defeat_finished)


func exit() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null


func _on_defeat_finished() -> void:
	if unit != null:
		unit.visible = false
