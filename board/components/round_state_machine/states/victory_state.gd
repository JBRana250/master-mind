extends RoundState
## Stage victory state: awards stage gold reward, emits stage_cleared, and waits for Next Stage / New Run.


func enter(context: Dictionary = {}) -> void:
	if coordinator != null:
		coordinator.call("_on_enter_victory", int(context.get("reward_gold", 0)))
