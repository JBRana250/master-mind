extends UnitState
## Quick lunge animation toward a target position, then returns and enters Idle.

@export var lunge_duration: float = 0.14
@export var lunge_ratio: float = 0.52

var _tween: Tween
var _origin: Vector3
var _target_tile: Vector2i = Vector2i.ZERO


func enter(context: Dictionary = {}) -> void:
	if unit == null or not context.has("target_world_pos"):
		transition_requested.emit(&"Idle", {})
		return

	_origin = unit.global_position
	var target_pos: Vector3 = context["target_world_pos"]
	_target_tile = context.get("target_tile", Vector2i.ZERO)
	var impact_pos := _origin.lerp(target_pos, lunge_ratio)
	impact_pos.y += 0.12

	if _tween != null and _tween.is_valid():
		_tween.kill()

	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_QUAD)
	_tween.tween_property(unit, "global_position", impact_pos, lunge_duration).set_ease(Tween.EASE_OUT)
	_tween.tween_property(unit, "global_position", _origin, lunge_duration).set_ease(Tween.EASE_IN)
	_tween.finished.connect(_on_attack_finished)


func exit() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null


func _on_attack_finished() -> void:
	if unit != null and unit.has_method("notify_attack_completed"):
		unit.call("notify_attack_completed", _target_tile)
	transition_requested.emit(&"Idle", {})
