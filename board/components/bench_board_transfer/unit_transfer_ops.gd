class_name UnitTransferOps
extends RefCounted
## Executes bench <-> board occupancy transfers, swaps, and reparenting for BenchBoardTransfer.


static func deploy_or_swap_to_board(
	board: Board,
	bench: Bench,
	bench_units_root: Node3D,
	slot_index: int,
	tile: Vector2i
) -> Dictionary:
	var occupant := board.occupancy.get_unit_at(tile)
	if occupant == null and board.occupancy.get_player_unit_count() >= board.max_board_units:
		return {"message": "Board is full! Move a unit to the bench first.", "changed": false}

	var bench_unit := bench.occupancy.remove_unit_at(slot_index)
	if bench_unit == null:
		return {"message": "", "changed": false, "clear_selection": true}

	var message := ""
	if occupant != null and occupant.is_player():
		board.occupancy.unregister_unit(occupant)
		reparent(occupant, bench_units_root)
		bench.occupancy.place_unit(occupant, slot_index)
		reparent(bench_unit, board.units_root)
		board.occupancy.register_unit(bench_unit, tile, true)
		message = "Swapped %s ↔ %s at (%d,%d)." % [bench_unit.troop_id.capitalize(), occupant.troop_id.capitalize(), tile.x, tile.y]
	elif occupant == null:
		reparent(bench_unit, board.units_root)
		board.occupancy.register_unit(bench_unit, tile, true)
		message = "Deployed %s to (%d,%d)." % [bench_unit.troop_id.capitalize(), tile.x, tile.y]
	else:
		bench.occupancy.place_unit(bench_unit, slot_index)
		message = "Tile (%d,%d) is occupied by an enemy." % [tile.x, tile.y]
	return {"message": message, "changed": true, "clear_selection": true}


static func move_or_swap_to_bench(
	board: Board,
	bench: Bench,
	bench_units_root: Node3D,
	board_unit: BaseUnit,
	slot_index: int
) -> String:
	var tile = board.occupancy.get_unit_tile(board_unit)
	if not (tile is Vector2i):
		return ""
	board.deselect_current()
	var bench_unit := bench.occupancy.remove_unit_at(slot_index)
	board.occupancy.unregister_unit(board_unit)
	reparent(board_unit, bench_units_root)
	bench.occupancy.place_unit(board_unit, slot_index)
	if bench_unit != null:
		reparent(bench_unit, board.units_root)
		board.occupancy.register_unit(bench_unit, tile, true)
		return "Swapped %s (board) ↔ %s (B%d)." % [board_unit.troop_id.capitalize(), bench_unit.troop_id.capitalize(), slot_index + 1]
	return "Moved %s to bench B%d." % [board_unit.troop_id.capitalize(), slot_index + 1]


static func move_or_swap_bench(bench: Bench, from_slot: int, to_slot: int) -> String:
	var from_unit := bench.occupancy.remove_unit_at(from_slot)
	if from_unit == null:
		return ""
	var to_unit := bench.occupancy.remove_unit_at(to_slot)
	bench.occupancy.place_unit(from_unit, to_slot)
	if to_unit != null:
		bench.occupancy.place_unit(to_unit, from_slot)
		return "Swapped bench B%d ↔ B%d." % [from_slot + 1, to_slot + 1]
	return "Moved %s to B%d." % [from_unit.troop_id.capitalize(), to_slot + 1]


static func reparent(unit: BaseUnit, target_parent: Node3D) -> void:
	if unit == null or target_parent == null:
		return
	if unit.get_parent() != target_parent:
		if unit.get_parent() != null:
			unit.get_parent().remove_child(unit)
		target_parent.add_child(unit)
