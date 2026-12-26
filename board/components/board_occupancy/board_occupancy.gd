class_name BoardOccupancy
extends Node3D
## Owns authored BoardTile lookups, committed unit occupancy, world-space mapping,
## and explicit move reservations so async unit animations cannot desync grid state.

signal occupancy_changed(tile: Vector2i, unit: BaseUnit)
signal unit_placed(unit: BaseUnit, tile: Vector2i)
signal unit_removed(unit: BaseUnit, tile: Vector2i)
signal move_reserved(unit: BaseUnit, target_tile: Vector2i)
signal move_committed(unit: BaseUnit, target_tile: Vector2i)
signal move_cancelled(unit: BaseUnit, target_tile: Vector2i)

var board_size: Vector2i = Vector2i(8, 8)

var _tiles: Dictionary = {} # Vector2i -> BoardTile
var _units_by_tile: Dictionary = {} # Vector2i -> BaseUnit (committed)
var _unit_tiles: Dictionary = {} # BaseUnit -> Vector2i (reverse committed map)
var _reserved_tiles: Dictionary = {} # Vector2i -> BaseUnit (in-flight destination)
var _reserved_by_unit: Dictionary = {} # BaseUnit -> Vector2i (unit's active reservation)

func setup(tiles_root: Node3D, units_root: Node3D, size: Vector2i) -> void:
	board_size = size
	register_authored_tiles(tiles_root)
	register_authored_units(units_root)

func register_authored_tiles(tiles_root: Node3D) -> void:
	_tiles.clear()
	if tiles_root == null:
		push_error("BoardOccupancy: missing 'Tiles' node in board.tscn.")
		return
	for child in tiles_root.get_children():
		if child is BoardTile:
			var tile := child as BoardTile
			_tiles[tile.grid_pos] = tile


func register_authored_units(units_root: Node3D) -> void:
	for existing_unit in _unit_tiles.keys().duplicate():
		unregister_unit(existing_unit as BaseUnit)
	_units_by_tile.clear()
	_unit_tiles.clear()
	_reserved_tiles.clear()
	_reserved_by_unit.clear()

	if units_root == null:
		return
	for child in units_root.get_children():
		if child is BaseUnit:
			var unit := child as BaseUnit
			if not register_unit(unit, unit.grid_pos, true):
				push_warning("BoardOccupancy: skipped invalid authored unit '%s' at %s." % [unit.name, unit.grid_pos])


func get_tiles() -> Dictionary:
	return _tiles.duplicate()


func get_tile_node(tile: Vector2i) -> BoardTile:
	return _tiles.get(tile, null) as BoardTile


func get_unit_at(tile: Vector2i) -> BaseUnit:
	return _units_by_tile.get(tile, null) as BaseUnit


func get_reserved_unit(tile: Vector2i) -> BaseUnit:
	return _reserved_tiles.get(tile, null) as BaseUnit


func get_unit_tile(unit: BaseUnit) -> Variant:
	return _unit_tiles.get(unit, null)


func get_all_units() -> Array[BaseUnit]:
	var result: Array[BaseUnit] = []
	for key in _unit_tiles.keys():
		var unit := key as BaseUnit
		if unit != null and is_instance_valid(unit):
			result.append(unit)
	return result


func get_player_units() -> Array[BaseUnit]:
	var result: Array[BaseUnit] = []
	for unit in get_all_units():
		if unit.is_player():
			result.append(unit)
	return result


func get_player_unit_count() -> int:
	return get_player_units().size()


func is_in_bounds(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.x < board_size.x and tile.y >= 0 and tile.y < board_size.y


func is_tile_occupied(tile: Vector2i) -> bool:
	return _units_by_tile.has(tile)


func is_tile_reserved(tile: Vector2i) -> bool:
	return _reserved_tiles.has(tile)


func is_tile_available(tile: Vector2i) -> bool:
	return is_in_bounds(tile) and not is_tile_occupied(tile) and not is_tile_reserved(tile)


func tile_to_world(tile: Vector2i) -> Vector3:
	var node := get_tile_node(tile)
	if node != null:
		return node.get_surface_center()
	return Vector3(
		float(tile.x) - (float(board_size.x - 1) * 0.5),
		0.05,
		(float(board_size.y - 1) * 0.5) - float(tile.y)
	)


func register_unit(unit: BaseUnit, tile: Vector2i, snap_to_world: bool = true) -> bool:
	if unit == null or not is_in_bounds(tile):
		return false
	var existing_occupant := get_unit_at(tile)
	if existing_occupant != null and existing_occupant != unit:
		return false
	var existing_reservation := get_reserved_unit(tile)
	if existing_reservation != null and existing_reservation != unit:
		return false

	var prev_tile = _unit_tiles.get(unit, null)
	var is_new_placement := not (prev_tile is Vector2i)
	if prev_tile is Vector2i and prev_tile != tile and _units_by_tile.get(prev_tile, null) == unit:
		_units_by_tile.erase(prev_tile)
		occupancy_changed.emit(prev_tile, null)

	_clear_reservation(unit)
	_units_by_tile[tile] = unit
	_unit_tiles[unit] = tile
	unit.grid_pos = tile
	unit.visible = true
	if snap_to_world:
		unit.global_position = tile_to_world(tile)
	_connect_unit_signals(unit)
	occupancy_changed.emit(tile, unit)
	if is_new_placement or prev_tile != tile:
		unit_placed.emit(unit, tile)
	return true


func unregister_unit(unit: BaseUnit) -> void:
	if unit == null:
		return
	_clear_reservation(unit)
	_disconnect_unit_signals(unit)
	var prev_tile = _unit_tiles.get(unit, null)
	_unit_tiles.erase(unit)
	if prev_tile is Vector2i and _units_by_tile.get(prev_tile, null) == unit:
		_units_by_tile.erase(prev_tile)
		occupancy_changed.emit(prev_tile, null)
		unit_removed.emit(unit, prev_tile)


func reserve_move(unit: BaseUnit, target_tile: Vector2i) -> bool:
	if unit == null or not is_in_bounds(target_tile):
		return false
	var occupant := get_unit_at(target_tile)
	if occupant != null and occupant != unit:
		return false
	var reserved_by := get_reserved_unit(target_tile)
	if reserved_by != null and reserved_by != unit:
		return false

	_clear_reservation(unit)
	_reserved_tiles[target_tile] = unit
	_reserved_by_unit[unit] = target_tile
	move_reserved.emit(unit, target_tile)
	return true


func commit_move(unit: BaseUnit, target_tile: Vector2i) -> bool:
	if unit == null:
		return false
	var old_tile = _unit_tiles.get(unit, null)
	_clear_reservation(unit)

	var occupant := get_unit_at(target_tile)
	if not is_in_bounds(target_tile) or (occupant != null and occupant != unit):
		if old_tile is Vector2i:
			unit.grid_pos = old_tile
			unit.global_position = tile_to_world(old_tile)
		return false

	if old_tile is Vector2i and old_tile != target_tile and _units_by_tile.get(old_tile, null) == unit:
		_units_by_tile.erase(old_tile)
		occupancy_changed.emit(old_tile, null)

	_units_by_tile[target_tile] = unit
	_unit_tiles[unit] = target_tile
	unit.grid_pos = target_tile
	unit.global_position = tile_to_world(target_tile)
	occupancy_changed.emit(target_tile, unit)
	move_committed.emit(unit, target_tile)
	return true


func cancel_move(unit: BaseUnit) -> void:
	if unit == null or not _reserved_by_unit.has(unit):
		return
	var cancelled_tile: Vector2i = _reserved_by_unit[unit]
	_clear_reservation(unit)
	var committed_tile = _unit_tiles.get(unit, null)
	if committed_tile is Vector2i:
		unit.grid_pos = committed_tile
		unit.global_position = tile_to_world(committed_tile)
	move_cancelled.emit(unit, cancelled_tile)


func _clear_reservation(unit: BaseUnit) -> void:
	if not _reserved_by_unit.has(unit):
		return
	var reserved_tile: Vector2i = _reserved_by_unit[unit]
	_reserved_by_unit.erase(unit)
	if _reserved_tiles.get(reserved_tile, null) == unit:
		_reserved_tiles.erase(reserved_tile)


func _connect_unit_signals(unit: BaseUnit) -> void:
	if not unit.move_completed.is_connected(_on_unit_move_completed):
		unit.move_completed.connect(_on_unit_move_completed)
	var state_cb := _on_unit_state_changed.bind(unit)
	if not unit.state_changed.is_connected(state_cb):
		unit.state_changed.connect(state_cb)
	if not unit.defeated.is_connected(_on_unit_defeated):
		unit.defeated.connect(_on_unit_defeated)
	var exit_cb := _on_unit_tree_exiting.bind(unit)
	if not unit.tree_exiting.is_connected(exit_cb):
		unit.tree_exiting.connect(exit_cb)


func _disconnect_unit_signals(unit: BaseUnit) -> void:
	if not is_instance_valid(unit):
		return
	if unit.move_completed.is_connected(_on_unit_move_completed):
		unit.move_completed.disconnect(_on_unit_move_completed)
	var state_cb := _on_unit_state_changed.bind(unit)
	if unit.state_changed.is_connected(state_cb):
		unit.state_changed.disconnect(state_cb)
	if unit.defeated.is_connected(_on_unit_defeated):
		unit.defeated.disconnect(_on_unit_defeated)
	var exit_cb := _on_unit_tree_exiting.bind(unit)
	if unit.tree_exiting.is_connected(exit_cb):
		unit.tree_exiting.disconnect(exit_cb)


func _on_unit_move_completed(unit: BaseUnit, target_tile: Vector2i) -> void:
	commit_move(unit, target_tile)


func _on_unit_state_changed(previous: StringName, current: StringName, unit: BaseUnit) -> void:
	if previous == &"Moving" and current != &"Moving" and _reserved_by_unit.has(unit):
		cancel_move(unit)


func _on_unit_defeated(unit: BaseUnit) -> void:
	unregister_unit(unit)


func _on_unit_tree_exiting(unit: BaseUnit) -> void:
	unregister_unit(unit)
