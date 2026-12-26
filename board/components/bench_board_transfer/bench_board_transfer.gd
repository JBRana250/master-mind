class_name BenchBoardTransfer
extends Node
## Extracted ShopPhaseCoordinator component managing bench selection, reposition mode,
## bench ↔ board deployment/swapping, bench reordering, and board unit repositioning.

signal status_reported(message: String)
signal roster_changed()
signal reposition_mode_changed(active: bool)
signal board_swap_completed(unit_a: BaseUnit, tile_a: Vector2i, unit_b: BaseUnit, tile_b: Vector2i)
signal event_suppression_changed(suppressed: bool)

var _board: Board = null
var _bench: Bench = null
var _bench_units_root: Node3D = null
var _selected_bench_slot: int = -1
var _reposition_mode: bool = false


func setup(board: Board, bench: Bench, bench_units_root: Node3D) -> void:
	_board = board
	_bench = bench
	_bench_units_root = bench_units_root


func is_reposition_mode() -> bool:
	return _reposition_mode


func set_reposition_mode(active: bool) -> void:
	_reposition_mode = active
	reposition_mode_changed.emit(active)
	if active and _board != null and _board.highlighter != null:
		_board.highlighter.set_deployment_visible(true)
		status_reported.emit("Reposition mode ON — click player unit then deployment tile.")
	else:
		status_reported.emit("Reposition mode OFF — normal move/attack preview.")


func clear_selection_and_reposition() -> void:
	_reposition_mode = false
	clear_bench_selection()
	reposition_mode_changed.emit(false)


func clear_bench_selection() -> void:
	_selected_bench_slot = -1
	if _bench != null and _bench.view != null:
		_bench.view.set_selected_slot(-1)


func handle_bench_slot_activated(slot_index: int) -> void:
	if _board == null or _bench == null:
		return
	var clicked_unit := _bench.occupancy.get_unit_at(slot_index)
	var selected_board_unit := _board.selection_controller.get_selected_unit()

	# Case 1: A player unit on the board is selected → move it to bench (or swap).
	if selected_board_unit != null and selected_board_unit.is_player():
		_move_or_swap_board_to_bench(selected_board_unit, slot_index)
		return

	# Case 2: Another bench slot is already selected → move or swap within bench.
	if _selected_bench_slot != -1:
		if _selected_bench_slot == slot_index:
			clear_bench_selection()
			return
		_move_or_swap_bench_slots(_selected_bench_slot, slot_index)
		return

	# Case 3: Select occupied bench slot.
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

	# Bench unit selected → deploy to empty deployment tile or swap with player unit there.
	if _selected_bench_slot != -1:
		var bench_unit := _bench.occupancy.get_unit_at(_selected_bench_slot)
		if bench_unit == null:
			clear_bench_selection()
			return false
		if not tile_node.is_deployment_tile:
			status_reported.emit("Deploy only on player deployment tiles (rows 0–3).")
			return true
		_deploy_or_swap_bench_to_board(_selected_bench_slot, tile)
		return true

	# Reposition mode: freely move/swap player units across deployment tiles.
	if _reposition_mode:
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


func _deploy_or_swap_bench_to_board(slot_index: int, tile: Vector2i) -> void:
	var bench_unit := _bench.occupancy.remove_unit_at(slot_index)
	if bench_unit == null:
		clear_bench_selection()
		return

	var occupant := _board.occupancy.get_unit_at(tile)
	if occupant != null and occupant.is_player():
		_board.occupancy.unregister_unit(occupant)
		_reparent_unit(occupant, _bench_units_root)
		_bench.occupancy.place_unit(occupant, slot_index)
		_reparent_unit(bench_unit, _board.units_root)
		_board.occupancy.register_unit(bench_unit, tile, true)
		status_reported.emit("Swapped %s ↔ %s at (%d,%d)." % [
			bench_unit.troop_id.capitalize(),
			occupant.troop_id.capitalize(),
			tile.x,
			tile.y,
		])
	elif occupant == null:
		_reparent_unit(bench_unit, _board.units_root)
		_board.occupancy.register_unit(bench_unit, tile, true)
		status_reported.emit("Deployed %s to (%d,%d)." % [bench_unit.troop_id.capitalize(), tile.x, tile.y])
	else:
		# Enemy occupied tile (recover safely).
		_bench.occupancy.place_unit(bench_unit, slot_index)
		status_reported.emit("Tile (%d,%d) is occupied by an enemy." % [tile.x, tile.y])

	clear_bench_selection()
	roster_changed.emit()


func _move_or_swap_board_to_bench(board_unit: BaseUnit, slot_index: int) -> void:
	var tile = _board.occupancy.get_unit_tile(board_unit)
	if not (tile is Vector2i):
		return
	_board.deselect_current()

	var bench_unit := _bench.occupancy.remove_unit_at(slot_index)
	_board.occupancy.unregister_unit(board_unit)
	_reparent_unit(board_unit, _bench_units_root)
	_bench.occupancy.place_unit(board_unit, slot_index)

	if bench_unit != null:
		_reparent_unit(bench_unit, _board.units_root)
		_board.occupancy.register_unit(bench_unit, tile, true)
		status_reported.emit("Swapped %s (board) ↔ %s (B%d)." % [
			board_unit.troop_id.capitalize(),
			bench_unit.troop_id.capitalize(),
			slot_index + 1,
		])
	else:
		status_reported.emit("Moved %s to bench B%d." % [board_unit.troop_id.capitalize(), slot_index + 1])

	roster_changed.emit()


func _move_or_swap_bench_slots(from_slot: int, to_slot: int) -> void:
	var from_unit := _bench.occupancy.remove_unit_at(from_slot)
	if from_unit == null:
		clear_bench_selection()
		return
	var to_unit := _bench.occupancy.remove_unit_at(to_slot)
	_bench.occupancy.place_unit(from_unit, to_slot)
	if to_unit != null:
		_bench.occupancy.place_unit(to_unit, from_slot)
		status_reported.emit("Swapped bench B%d ↔ B%d." % [from_slot + 1, to_slot + 1])
	else:
		status_reported.emit("Moved %s to B%d." % [from_unit.troop_id.capitalize(), to_slot + 1])
	clear_bench_selection()
	roster_changed.emit()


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
			unit.troop_id.capitalize(),
			"★".repeat(unit.star),
			slot_index + 1,
		])


func _reparent_unit(unit: BaseUnit, target_parent: Node3D) -> void:
	if unit == null or target_parent == null:
		return
	if unit.get_parent() != target_parent:
		if unit.get_parent() != null:
			unit.get_parent().remove_child(unit)
		target_parent.add_child(unit)
