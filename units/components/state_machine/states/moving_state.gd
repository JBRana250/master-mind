extends UnitState
## Smooth hop transition moving the unit to a target world position.

@export var move_duration: float = 0.24
@export var hop_height: float = 0.42

var _tween: Tween
var _target_tile: Vector2i = Vector2i.ZERO


func enter(context: Dictionary = {}) -> void:
	if unit == null:
		transition_requested.emit(&"Idle", {})
		return
	if not context.has("target_world_pos"):
		transition_requested.emit(&"Idle", {})
		return

	var start_pos: Vector3 = unit.global_position
	var end_pos: Vector3 = context["target_world_pos"]
	_target_tile = context.get("target_tile", Vector2i.ZERO)

	if _tween != null and _tween.is_valid():
		_tween.kill()

	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_method(
		func(t: float) -> void:
			var flat := start_pos.lerp(end_pos, t)
			flat.y += sin(t * PI) * hop_height
			unit.global_position = flat,
		0.0,
		1.0,
		move_duration
	)
	_tween.finished.connect(_on_move_finished)


func exit() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null


func _on_move_finished() -> void:
	if unit != null and unit.has_method("notify_move_completed"):
		unit.call("notify_move_completed", _target_tile)
	transition_requested.emit(&"Idle", {})
