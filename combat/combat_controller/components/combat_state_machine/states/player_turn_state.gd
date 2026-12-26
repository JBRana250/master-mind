extends CombatState
## Waits for manual input or runs the player's turn through the combat AI when Auto is enabled.

@export var auto_action_delay: float = 0.35

var _auto_elapsed: float = 0.0


func enter(context: Dictionary = {}) -> void:
	if controller == null:
		transition_requested.emit(&"Inactive", {})
		return
	var unit := context.get("unit", null) as BaseUnit
	if unit == null or not is_instance_valid(unit):
		transition_requested.emit(&"NextTurn", {})
		return
	_auto_elapsed = 0.0
	controller.call("_begin_player_turn", unit)


func update(delta: float) -> void:
	if controller == null or not bool(controller.call("is_auto_play_enabled")):
		_auto_elapsed = 0.0
		return
	_auto_elapsed += delta
	if _auto_elapsed >= auto_action_delay:
		_auto_elapsed = 0.0
		controller.call("execute_auto_player_action")


func exit() -> void:
	if controller != null:
		controller.call("_end_player_turn_highlights")
