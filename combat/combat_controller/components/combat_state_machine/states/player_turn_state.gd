extends CombatState
## Waits for manual input or runs the player's turn through the combat AI when Auto is enabled.

@export var auto_action_delay: float = 0.35

var _auto_elapsed: float = 0.0


func enter(data: Dictionary = {}) -> void:
	if ctx == null:
		transition_requested.emit(&"Inactive", {})
		return
	var unit := data.get("unit", null) as BaseUnit
	if unit == null or not is_instance_valid(unit):
		transition_requested.emit(&"NextTurn", {})
		return
	_auto_elapsed = 0.0
	ctx.begin_player_turn(unit)


func update(delta: float) -> void:
	if ctx == null or not ctx.session.auto_play_enabled:
		_auto_elapsed = 0.0
		return
	_auto_elapsed += delta
	if _auto_elapsed >= auto_action_delay:
		_auto_elapsed = 0.0
		ctx.controller.execute_auto_player_action()


func exit() -> void:
	if ctx != null:
		ctx.turn_presenter.end_turn_highlights()
