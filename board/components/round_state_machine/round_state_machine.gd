class_name RoundStateMachine
extends Node
## Discovers child RoundState nodes authored in scene tree and manages round/stage transitions.

signal state_changed(previous: StringName, current: StringName)

@export var initial_state: NodePath

var current_state: RoundState
var current_state_name: StringName = &""
var _states: Dictionary = {}
var _coordinator: Node


func setup(owner_coordinator: Node) -> void:
	_coordinator = owner_coordinator
	_states.clear()
	for child in get_children():
		if child is RoundState:
			var state := child as RoundState
			state.coordinator = _coordinator
			state.state_machine = self
			var key := StringName(state.name)
			_states[key] = state
			if not state.transition_requested.is_connected(_on_transition_requested):
				state.transition_requested.connect(_on_transition_requested)

	if not initial_state.is_empty() and has_node(initial_state):
		var start := get_node(initial_state) as RoundState
		if start != null:
			transition_to(StringName(start.name))
	elif not _states.is_empty():
		transition_to(_states.keys()[0] as StringName)


func transition_to(state_name: StringName, context: Dictionary = {}) -> bool:
	if not _states.has(state_name):
		push_error("RoundStateMachine: unknown state '%s'." % String(state_name))
		return false
	var next_state: RoundState = _states[state_name]
	if current_state == next_state and context.is_empty():
		return false

	var previous_name := current_state_name
	if current_state != null:
		current_state.exit()
	current_state = next_state
	current_state_name = state_name
	state_changed.emit(previous_name, current_state_name)
	current_state.enter(context)
	return true


func _on_transition_requested(next_state_name: StringName, context: Dictionary) -> void:
	transition_to(next_state_name, context)
