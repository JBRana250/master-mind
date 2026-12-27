class_name BenchBoardTransfer
extends Node
## Extracted ShopPhaseCoordinator component managing bench selection and routing
## bench <-> board activations. Occupancy transfer math lives in UnitTransferOps.

signal status_reported(message: String)
signal roster_changed()
signal board_swap_completed(unit_a: BaseUnit, tile_a: Vector2i, unit_b: BaseUnit, tile_b: Vector2i)
signal event_suppression_changed(suppressed: bool)

var _board: Board = null
var _bench: Bench = null
var _bench_units_root: Node3D = null
var _selected_bench_slot: int = -1


func setup(board: Board, bench: Bench, bench_units_root: Node3D) -> void:
	_board = board
	_bench = bench
	_bench_units_root = bench_units_root


func clear_bench_selection() -> void:
	_selected_bench_slot = -1
	if _bench != null and _bench.view != null:
		_bench.view.set_selected_slot(-1)


func handle_bench_slot_activated(slot_index: int) -> void:
	if _board == null or _bench == null:
		return
	var clicked_unit := _bench.occupancy.get_unit_at(slot_index)
	var selected_board_unit := _board.selection_controller.get_selected_unit()

	if selected_board_unit != null and selected_board_unit.is_player():
		var msg := UnitTransferOps.move_or_swap_to_bench(_board, _bench, _bench_units_root, selected_board_unit, slot_index)
		if not msg.is_empty():
			status_reported.emit(msg)
			roster_changed.emit()
		return

	if _selected_bench_slot != -1:
		if _selected_bench_slot == slot_index:
			clear_bench_selection()
			return
		var bench_msg := UnitTransferOps.move_or_swap_bench(_bench, _selected_bench_slot, slot_index)
		if not bench_msg.is_empty():
			status_reported.emit(bench_msg)
		clear_bench_selection()
		if not bench_msg.is_empty():
			roster_changed.emit()
		return

	if clicked_unit != null:
		_select_bench_slot(slot_index)
	else:
		status_reported.emit("Bench slot B%d is empty." % (slot_index + 1))


func intercept_board_tile_activation(tile: Vector2i) -> bool:
	if _board == null or _bench == null:
		return false
	var tile_node := _board.occupancy.get_tile_node(tile)
	if tile_node == null:
		return false

	if _selected_bench_slot != -1:
		if _bench.occupancy.get_unit_at(_selected_bench_slot) == null:
			clear_bench_selection()
			return false
		if not tile_node.is_deployment_tile:
			status_reported.emit("Deploy only on player deployment tiles (rows 0–3).")
			return true
		var res := UnitTransferOps.deploy_or_swap_to_board(_board, _bench, _bench_units_root, _selected_bench_slot, tile)
		if not str(res.get("message", "")).is_empty():
			status_reported.emit(str(res["message"]))
		if bool(res.get("clear_selection", false)):
			clear_bench_selection()
		if bool(res.get("changed", false)):
			roster_changed.emit()
		return true

	var selected := _board.selection_controller.get_selected_unit()
	if selected != null and selected.is_player() and tile_node.is_deployment_tile:
		var occupant := _board.occupancy.get_unit_at(tile)
		if occupant == null:
			_move_board_unit_to_tile(selected, tile)
			return true
		if occupant != selected and occupant.is_player():
			_swap_board_units(selected, occupant)
			return true
	return false


func _move_board_unit_to_tile(unit: BaseUnit, tile: Vector2i) -> void:
	_board.deselect_current()
	_board.occupancy.register_unit(unit, tile, true)
	status_reported.emit("Moved %s to (%d,%d)." % [unit.troop_id.capitalize(), tile.x, tile.y])
	roster_changed.emit()


func _swap_board_units(a: BaseUnit, b: BaseUnit) -> void:
	var tile_a = _board.occupancy.get_unit_tile(a)
	var tile_b = _board.occupancy.get_unit_tile(b)
	if not (tile_a is Vector2i and tile_b is Vector2i):
		return
	_board.deselect_current()
	event_suppression_changed.emit(true)
	_board.occupancy.unregister_unit(a)
	_board.occupancy.unregister_unit(b)
	_board.occupancy.register_unit(a, tile_b, true)
	_board.occupancy.register_unit(b, tile_a, true)
	event_suppression_changed.emit(false)
	board_swap_completed.emit(a, tile_b, b, tile_a)
	status_reported.emit("Swapped %s ↔ %s." % [a.troop_id.capitalize(), b.troop_id.capitalize()])
	roster_changed.emit()


func _select_bench_slot(slot_index: int) -> void:
	_board.deselect_current()
	_selected_bench_slot = slot_index
	_bench.view.set_selected_slot(slot_index)
	_board.highlighter.set_deployment_visible(true)
	var unit := _bench.occupancy.get_unit_at(slot_index)
	if unit != null:
		status_reported.emit("Selected %s %s (B%d) — click deployment tile to place/swap." % [
			unit.troop_id.capitalize(), "★".repeat(unit.star), slot_index + 1,
		])
