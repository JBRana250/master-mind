extends CombatState
## Checks win/loss conditions, pops the next alive unit from the Agility queue, and dispatches its turn.


func enter(_data: Dictionary = {}) -> void:
	if ctx == null:
		transition_requested.emit(&"Inactive", {})
		return

	var outcome := ctx.check_outcome()
	if outcome == "player_won":
		transition_requested.emit(&"Ended", {"player_won": true})
		return
	if outcome == "enemy_won":
		transition_requested.emit(&"Ended", {"player_won": false})
		return

	var next_unit := ctx.advance_turn()
	if next_unit == null:
		transition_requested.emit(&"Ended", {"player_won": false})
		return

	if ctx.is_player_turn():
		transition_requested.emit(&"PlayerTurn", {"unit": next_unit})
	else:
		transition_requested.emit(&"EnemyTurn", {"unit": next_unit})
