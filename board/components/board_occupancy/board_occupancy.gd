class_name BoardOccupancy
extends Node3D
## Owns authored BoardTile lookups, committed unit occupancy, and world-space mapping.
## Delegates move reservation tracking to BoardReservations and unit signal wiring to BoardUnitSignalBinder.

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
var _reservations := BoardReservations.new()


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
	_reservations.clear_all()
	if units_root == null:
		return
	for child in units_root.get_children():
		if child is BaseUnit:
			var unit := child as BaseUnit
			if not register_unit(unit, unit.grid_pos, true):
				push_warning("BoardOccupancy: skipped invalid authored unit '%s' at %s." % [unit.name, unit.grid_pos])


func get_tiles() -> Dictionary: return _tiles.duplicate()
func get_tile_node(tile: Vector2i) -> BoardTile: return _tiles.get(tile, null) as BoardTile
func get_unit_at(tile: Vector2i) -> BaseUnit: return _units_by_tile.get(tile, null) as BaseUnit
func get_reserved_unit(tile: Vector2i) -> BaseUnit: return _reservations.get_unit(tile)
func get_unit_tile(unit: BaseUnit) -> Variant: return _unit_tiles.get(unit, null)
func get_player_unit_count() -> int: return get_player_units().size()
func is_in_bounds(tile: Vector2i) -> bool: return tile.x >= 0 and tile.x < board_size.x and tile.y >= 0 and tile.y < board_size.y
func is_tile_occupied(tile: Vector2i) -> bool: return _units_by_tile.has(tile)
func is_tile_reserved(tile: Vector2i) -> bool: return _reservations.is_reserved(tile)
func is_tile_available(tile: Vector2i) -> bool: return is_in_bounds(tile) and not is_tile_occupied(tile) and not is_tile_reserved(tile)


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


func tile_to_world(tile: Vector2i) -> Vector3:
	var node := get_tile_node(tile)
	if node != null:
		return node.get_surface_center()
	return Vector3(float(tile.x) - (float(board_size.x - 1) * 0.5), 0.05, (float(board_size.y - 1) * 0.5) - float(tile.y))


func register_unit(unit: BaseUnit, tile: Vector2i, snap_to_world: bool = true) -> bool:
	if unit == null or not is_in_bounds(tile):
		return false
	var existing_occupant := get_unit_at(tile)
	if existing_occupant != null and existing_occupant != unit:
		return false
	if not _reservations.can_reserve(unit, tile):
		return false

	var prev_tile = _unit_tiles.get(unit, null)
	var is_new_placement := not (prev_tile is Vector2i)
	if prev_tile is Vector2i and prev_tile != tile and _units_by_tile.get(prev_tile, null) == unit:
		_units_by_tile.erase(prev_tile)
		occupancy_changed.emit(prev_tile, null)

	_reservations.clear_for(unit)
	_assign_tile(unit, tile, snap_to_world)
	BoardUnitSignalBinder.connect_unit(unit, _on_unit_move_completed, _on_unit_state_changed, _on_unit_defeated, _on_unit_tree_exiting)
	if is_new_placement or prev_tile != tile:
		unit_placed.emit(unit, tile)
	return true


func unregister_unit(unit: BaseUnit) -> void:
	if unit == null: return
	_reservations.clear_for(unit)
	BoardUnitSignalBinder.disconnect_unit(unit, _on_unit_move_completed, _on_unit_state_changed, _on_unit_defeated, _on_unit_tree_exiting)
	var prev_tile = _unit_tiles.get(unit, null)
	_unit_tiles.erase(unit)
	if prev_tile is Vector2i and _units_by_tile.get(prev_tile, null) == unit:
		_units_by_tile.erase(prev_tile)
		occupancy_changed.emit(prev_tile, null)
		unit_removed.emit(unit, prev_tile)


func reserve_move(unit: BaseUnit, target_tile: Vector2i) -> bool:
	if unit == null or not is_in_bounds(target_tile): return false
	var occupant := get_unit_at(target_tile)
	if (occupant != null and occupant != unit) or not _reservations.can_reserve(unit, target_tile): return false
	_reservations.reserve(unit, target_tile)
	move_reserved.emit(unit, target_tile)
	return true


func commit_move(unit: BaseUnit, target_tile: Vector2i) -> bool:
	if unit == null: return false
	var old_tile = _unit_tiles.get(unit, null)
	_reservations.clear_for(unit)
	var occupant := get_unit_at(target_tile)
	if not is_in_bounds(target_tile) or (occupant != null and occupant != unit):
		if old_tile is Vector2i: _snap_unit(unit, old_tile)
		return false
	if old_tile is Vector2i and old_tile != target_tile and _units_by_tile.get(old_tile, null) == unit:
		_units_by_tile.erase(old_tile)
		occupancy_changed.emit(old_tile, null)
	_assign_tile(unit, target_tile, true)
	move_committed.emit(unit, target_tile)
	return true


func cancel_move(unit: BaseUnit) -> void:
	if unit == null or not _reservations.has_unit(unit): return
	var cancelled_tile := _reservations.take_tile(unit)
	var committed_tile = _unit_tiles.get(unit, null)
	if committed_tile is Vector2i: _snap_unit(unit, committed_tile)
	move_cancelled.emit(unit, cancelled_tile)


func swap_units(unit_a: BaseUnit, unit_b: BaseUnit) -> bool:
	if unit_a == null or unit_b == null or unit_a == unit_b: return false
	var tile_a = _unit_tiles.get(unit_a, null)
	var tile_b = _unit_tiles.get(unit_b, null)
	if not (tile_a is Vector2i and tile_b is Vector2i): return false
	_reservations.clear_for(unit_a)
	_reservations.clear_for(unit_b)
	_assign_tile(unit_b, tile_a, true)
	_assign_tile(unit_a, tile_b, true)
	move_committed.emit(unit_a, tile_b)
	move_committed.emit(unit_b, tile_a)
	return true


func _assign_tile(unit: BaseUnit, tile: Vector2i, snap: bool) -> void:
	_units_by_tile[tile] = unit
	_unit_tiles[unit] = tile
	unit.grid_pos = tile
	unit.visible = true
	if snap: unit.global_position = tile_to_world(tile)
	occupancy_changed.emit(tile, unit)


func _snap_unit(unit: BaseUnit, tile: Vector2i) -> void:
	unit.grid_pos = tile
	unit.global_position = tile_to_world(tile)


func _on_unit_move_completed(unit: BaseUnit, target_tile: Vector2i) -> void: commit_move(unit, target_tile)
func _on_unit_defeated(unit: BaseUnit) -> void: unregister_unit(unit)
func _on_unit_tree_exiting(unit: BaseUnit) -> void: unregister_unit(unit)
func _on_unit_state_changed(previous: StringName, current: StringName, unit: BaseUnit) -> void:
	if previous == &"Moving" and current != &"Moving" and _reservations.has_unit(unit):
		cancel_move(unit)
