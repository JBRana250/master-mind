class_name RoundState
extends Node
## Base class for states managed by RoundStateMachine.
## Subclasses override enter/exit and emit transition_requested instead of mutating coordinator directly.

@warning_ignore("unused_signal")
signal transition_requested(next_state_name: StringName, context: Dictionary)

var coordinator: Node
var state_machine: RoundStateMachine


func enter(_context: Dictionary = {}) -> void:
	pass


func exit() -> void:
	pass
