extends CombatState
## Prepares participants, synergy buffs, and the Agility-based InitiativeQueue before Turn 1.


func enter(_context: Dictionary = {}) -> void:
	if controller == null:
		transition_requested.emit(&"Inactive", {})
		return
	var ok := bool(controller.call("_prepare_combat_start"))
	if not ok:
		transition_requested.emit(&"Inactive", {})
		return
	transition_requested.emit(&"NextTurn", {})
