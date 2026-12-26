class_name CombatState
extends Node
## Base state for CombatStateMachine.
## Subclasses emit transition_requested instead of mutating combat state directly.

@warning_ignore("unused_signal")
signal transition_requested(next_state_name: StringName, data: Dictionary)

var ctx: CombatContext
var state_machine: CombatStateMachine


func enter(_data: Dictionary = {}) -> void:
	pass


func exit() -> void:
	pass


func update(_delta: float) -> void:
	pass
