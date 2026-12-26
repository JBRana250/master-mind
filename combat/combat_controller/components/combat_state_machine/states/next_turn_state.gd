extends CombatState
## Checks win/loss conditions, pops the next alive unit from the Agility queue, and dispatches its turn.


func enter(_context: Dictionary = {}) -> void:
	if controller == null:
		transition_requested.emit(&"Inactive", {})
		return

	var outcome := str(controller.call("_check_combat_outcome"))
	if outcome == "player_won":
		transition_requested.emit(&"Ended", {"player_won": true})
		return
	if outcome == "enemy_won":
		transition_requested.emit(&"Ended", {"player_won": false})
		return

	var next_unit := controller.call("_advance_to_next_turn") as BaseUnit
	if next_unit == null:
		transition_requested.emit(&"Ended", {"player_won": false})
		return

	if next_unit.is_player():
		transition_requested.emit(&"PlayerTurn", {"unit": next_unit})
	else:
		transition_requested.emit(&"EnemyTurn", {"unit": next_unit})
