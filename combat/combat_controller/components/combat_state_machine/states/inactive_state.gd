extends CombatState
## Resting state while the player is in Shop/Preparation phase.


func enter(_context: Dictionary = {}) -> void:
	if controller != null:
		controller.call("_on_enter_inactive")
