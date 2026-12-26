class_name CombatStateMachine
extends Node
## Discovers child CombatState nodes authored in combat_controller.tscn and manages transitions.

signal state_changed(previous: StringName, current: StringName)

@export var initial_state: NodePath

var current_state: CombatState
var current_state_name: StringName = &""
var _states: Dictionary = {}
var _ctx: CombatContext


func setup(combat_context: CombatContext) -> void:
	_ctx = combat_context
	_states.clear()
	for child in get_children():
		if child is CombatState:
			var state := child as CombatState
			state.ctx = _ctx
			state.state_machine = self
			var key := StringName(state.name)
			_states[key] = state
			if not state.transition_requested.is_connected(_on_transition_requested):
				state.transition_requested.connect(_on_transition_requested)

	if not initial_state.is_empty() and has_node(initial_state):
		var start := get_node(initial_state) as CombatState
		if start != null:
			transition_to(StringName(start.name))
	elif not _states.is_empty():
		var first_key: StringName = _states.keys()[0]
		transition_to(first_key)


func transition_to(state_name: StringName, data: Dictionary = {}) -> bool:
	if not _states.has(state_name):
		push_error("CombatStateMachine: unknown state '%s'." % String(state_name))
		return false
	var next_state: CombatState = _states[state_name]
	if current_state == next_state and data.is_empty():
		return false

	var previous_name := current_state_name
	if current_state != null:
		current_state.exit()
	current_state = next_state
	current_state_name = state_name
	current_state.enter(data)
	state_changed.emit(previous_name, current_state_name)
	return true


func _process(delta: float) -> void:
	if current_state != null:
		current_state.update(delta)


func _on_transition_requested(next_state_name: StringName, data: Dictionary) -> void:
	transition_to(next_state_name, data)
