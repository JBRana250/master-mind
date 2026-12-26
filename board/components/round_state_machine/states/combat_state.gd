extends RoundState
## Active combat phase: locks shop/bench/synergies, captures player squad, runs CombatController.


func enter(_context: Dictionary = {}) -> void:
	if coordinator == null:
		transition_requested.emit(&"Prep", {})
		return
	var started := bool(coordinator.call("_on_enter_combat"))
	if not started:
		transition_requested.emit(&"Prep", {})
