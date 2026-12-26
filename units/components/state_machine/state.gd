class_name UnitState
extends Node
## Base class for states managed by UnitStateMachine.
## Subclasses override enter/exit/update and emit transition_requested instead of coupling directly.

@warning_ignore("unused_signal")
signal transition_requested(next_state_name: StringName, context: Dictionary)

var unit: Node3D
var state_machine: UnitStateMachine


func enter(_context: Dictionary = {}) -> void:
	pass


func exit() -> void:
	pass


func update(_delta: float) -> void:
	pass


func physics_update(_delta: float) -> void:
	pass


func handle_input(_event: InputEvent) -> void:
	pass
