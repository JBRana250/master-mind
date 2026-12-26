extends RoundState
## Transition state restoring player squad, advancing (or resetting/retrying) the stage, and returning to Prep.


func enter(context: Dictionary = {}) -> void:
	if coordinator != null:
		coordinator.call("_on_enter_next_stage", bool(context.get("player_won", false)))
	transition_requested.emit(&"Prep", {})
