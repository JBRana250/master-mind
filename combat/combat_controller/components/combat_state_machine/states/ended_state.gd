extends CombatState
## Terminal state after one side is defeated; notifies controller to award gold and display result.


func enter(data: Dictionary = {}) -> void:
	if ctx != null:
		ctx.enter_ended(bool(data.get("player_won", false)))
