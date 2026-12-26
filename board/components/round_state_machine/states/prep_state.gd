extends RoundState
## Shop/Prep phase: player buys, merges, positions units, and picks when to start combat.


func enter(_context: Dictionary = {}) -> void:
	if coordinator != null:
		coordinator.call("_on_enter_prep")
