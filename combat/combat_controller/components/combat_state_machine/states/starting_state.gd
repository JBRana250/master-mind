extends CombatState
## Prepares participants, synergy buffs, and the Agility-based InitiativeQueue before Turn 1.


func enter(_data: Dictionary = {}) -> void:
	if ctx == null or not ctx.prepare_start():
		transition_requested.emit(&"Inactive", {})
		return
	transition_requested.emit(&"NextTurn", {})
