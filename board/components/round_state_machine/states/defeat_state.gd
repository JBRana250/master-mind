extends RoundState
## Stage defeat state: preserves stage index for retry and waits for Retry Stage button.


func enter(_context: Dictionary = {}) -> void:
	if coordinator != null:
		coordinator.call("_on_enter_defeat")
