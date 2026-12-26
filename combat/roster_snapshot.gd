class_name RosterSnapshot
extends RefCounted
## Pure helper capturing and restoring deployed player units across combat encounters.


static func capture_player_units(board: Board) -> Array[Dictionary]:
	var snapshot: Array[Dictionary] = []
	if board == null or board.occupancy == null:
		return snapshot
	for unit in board.occupancy.get_player_units():
		var tile = board.occupancy.get_unit_tile(unit)
		if tile is Vector2i:
			snapshot.append({
				"troop_id": unit.troop_id,
				"star": unit.star,
				"tile": tile,
			})
	return snapshot


static func restore_player_units(board: Board, snapshot: Array[Dictionary]) -> void:
	if board == null or board.occupancy == null or board.units_root == null:
		return
	for unit in board.occupancy.get_all_units():
		if unit != null and is_instance_valid(unit) and unit.is_player():
			board.occupancy.unregister_unit(unit)
			unit.queue_free()

	for entry in snapshot:
		var troop_id := str(entry.get("troop_id", ""))
		var star := int(entry.get("star", 1))
		var tile: Vector2i = entry.get("tile", Vector2i.ZERO)
		var unit := UnitFactory.create_unit(troop_id, UnitGridPosition.Team.PLAYER, star)
		if unit == null:
			continue
		board.units_root.add_child(unit)
		board.occupancy.register_unit(unit, tile, true)
