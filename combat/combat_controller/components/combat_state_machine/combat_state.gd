class_name CombatState
extends Node
## Base state for CombatStateMachine.
## Subclasses emit transition_requested instead of mutating controller state directly.

@warning_ignore("unused_signal")
signal transition_requested(next_state_name: StringName, context: Dictionary)

var controller: Node
var state_machine: CombatStateMachine


func enter(_context: Dictionary = {}) -> void:
	pass


func exit() -> void:
	pass


func update(_delta: float) -> void:
	pass
