extends CombatState
## Resting state while the player is in Shop/Preparation phase.


func enter(_data: Dictionary = {}) -> void:
	if ctx == null:
		return
	ctx.session.is_active = false
	ctx.turn_presenter.end_turn_highlights()
	ctx.session.clear_turn_actions()
