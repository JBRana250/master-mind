class_name UnitStateMachine
extends Node
## Reusable StateMachine component. Discovers child UnitState nodes in the scene tree.

signal state_changed(previous: StringName, current: StringName)

@export var initial_state: NodePath

var current_state: UnitState
var current_state_name: StringName = &""
var _states: Dictionary = {}
var _owner_unit: Node3D


func setup(owner_unit: Node3D) -> void:
	_owner_unit = owner_unit
	_states.clear()
	for child in get_children():
		if child is UnitState:
			var state := child as UnitState
			state.unit = _owner_unit
			state.state_machine = self
			var key := StringName(state.name)
			_states[key] = state
			if not state.transition_requested.is_connected(_on_transition_requested):
				state.transition_requested.connect(_on_transition_requested)

	if not initial_state.is_empty() and has_node(initial_state):
		var start := get_node(initial_state) as UnitState
		if start != null:
			transition_to(StringName(start.name))
	elif not _states.is_empty():
		var first_key: StringName = _states.keys()[0]
		transition_to(first_key)


func transition_to(state_name: StringName, context: Dictionary = {}) -> bool:
	if not _states.has(state_name):
		push_warning("UnitStateMachine: unknown state '%s'" % String(state_name))
		return false
	var next_state: UnitState = _states[state_name]
	if current_state == next_state and context.is_empty():
		return false

	var previous_name := current_state_name
	if current_state != null:
		current_state.exit()
	current_state = next_state
	current_state_name = state_name
	current_state.enter(context)
	state_changed.emit(previous_name, current_state_name)
	return true


func has_state(state_name: StringName) -> bool:
	return _states.has(state_name)


func _process(delta: float) -> void:
	if current_state != null:
		current_state.update(delta)


func _physics_process(delta: float) -> void:
	if current_state != null:
		current_state.physics_update(delta)


func _unhandled_input(event: InputEvent) -> void:
	if current_state != null:
		current_state.handle_input(event)


func _on_transition_requested(next_state_name: StringName, context: Dictionary) -> void:
	transition_to(next_state_name, context)
