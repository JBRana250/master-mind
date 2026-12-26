extends CombatState
## Waits for manual player tile selection (move, capture, or pass) on the active unit's turn.


func enter(context: Dictionary = {}) -> void:
	if controller == null:
		transition_requested.emit(&"Inactive", {})
		return
	var unit := context.get("unit", null) as BaseUnit
	if unit == null or not is_instance_valid(unit):
		transition_requested.emit(&"NextTurn", {})
		return
	controller.call("_begin_player_turn", unit)


func exit() -> void:
	if controller != null:
		controller.call("_end_player_turn_highlights")
