class_name BoardUnitSignalBinder
extends RefCounted
## Connects and disconnects BaseUnit lifecycle signals for BoardOccupancy.


static func connect_unit(
	unit: BaseUnit,
	on_move_completed: Callable,
	on_state_changed: Callable,
	on_defeated: Callable,
	on_tree_exiting: Callable
) -> void:
	if not unit.move_completed.is_connected(on_move_completed):
		unit.move_completed.connect(on_move_completed)
	var state_cb := on_state_changed.bind(unit)
	if not unit.state_changed.is_connected(state_cb):
		unit.state_changed.connect(state_cb)
	if not unit.defeated.is_connected(on_defeated):
		unit.defeated.connect(on_defeated)
	var exit_cb := on_tree_exiting.bind(unit)
	if not unit.tree_exiting.is_connected(exit_cb):
		unit.tree_exiting.connect(exit_cb)


static func disconnect_unit(
	unit: BaseUnit,
	on_move_completed: Callable,
	on_state_changed: Callable,
	on_defeated: Callable,
	on_tree_exiting: Callable
) -> void:
	if not is_instance_valid(unit):
		return
	if unit.move_completed.is_connected(on_move_completed):
		unit.move_completed.disconnect(on_move_completed)
	var state_cb := on_state_changed.bind(unit)
	if unit.state_changed.is_connected(state_cb):
		unit.state_changed.disconnect(state_cb)
	if unit.defeated.is_connected(on_defeated):
		unit.defeated.disconnect(on_defeated)
	var exit_cb := on_tree_exiting.bind(unit)
	if unit.tree_exiting.is_connected(exit_cb):
		unit.tree_exiting.disconnect(exit_cb)
