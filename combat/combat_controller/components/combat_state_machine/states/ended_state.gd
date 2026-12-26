extends CombatState
## Terminal state after one side is defeated; notifies controller to award gold and display result.


func enter(context: Dictionary = {}) -> void:
	var player_won := bool(context.get("player_won", false))
	if controller != null:
		controller.call("_on_enter_ended", player_won)
