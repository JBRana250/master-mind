class_name BoardSelectionController
extends Node3D
## Coordinates unit selection, tile activation, move/attack dispatch, and
## deselection using injected BoardOccupancy and BoardHighlighter references.

signal tile_selected(tile: Vector2i)
signal tile_deselected()

var _occupancy: BoardOccupancy = null
var _highlighter: BoardHighlighter = null
var _selected_unit: BaseUnit = null
var _tile_interceptor: Callable = Callable()


func setup(occupancy: BoardOccupancy, highlighter: BoardHighlighter) -> void:
	assert(occupancy != null, "BoardSelectionController requires BoardOccupancy.")
	assert(highlighter != null, "BoardSelectionController requires BoardHighlighter.")
	_occupancy = occupancy
	_highlighter = highlighter


func set_tile_interceptor(interceptor: Callable) -> void:
	_tile_interceptor = interceptor


func get_selected_unit() -> BaseUnit:
	return _selected_unit


func activate_tile(tile: Vector2i) -> void:
	assert(_occupancy != null, "BoardSelectionController requires BoardOccupancy.")
	assert(_highlighter != null, "BoardSelectionController requires BoardHighlighter.")
	if not _occupancy.is_in_bounds(tile):
		return
	if _tile_interceptor.is_valid() and bool(_tile_interceptor.call(tile)):
		return

	if _selected_unit != null:
		if _highlighter.has_capture_tile(tile):
			_execute_attack(tile)
			return
		if _highlighter.has_legal_move(tile):
			_execute_move(tile)
			return
		if tile == _occupancy.get_unit_tile(_selected_unit):
			deselect_current()
			return

	var occupant := _occupancy.get_unit_at(tile)
	if occupant != null:
		select_unit(occupant)
		return

	_select_empty_tile(tile)


func select_unit(unit: BaseUnit) -> void:
	assert(_occupancy != null, "BoardSelectionController requires BoardOccupancy.")
	assert(_highlighter != null, "BoardSelectionController requires BoardHighlighter.")
	assert(unit != null, "BoardSelectionController.select_unit requires a non-null unit.")

	if _selected_unit != null and _selected_unit != unit:
		_selected_unit.deselect()

	_selected_unit = unit
	var origin: Vector2i = unit.grid_pos
	var committed_tile = _occupancy.get_unit_tile(unit)
	if committed_tile is Vector2i:
		origin = committed_tile

	var actions := MoveRuleEvaluator.evaluate(
		origin,
		unit.team,
		unit.is_player(),
		unit.get_movement_def(),
		_occupancy.is_in_bounds,
		_occupancy.get_unit_at,
		_occupancy.is_tile_reserved
	)
	var moves: Array[Vector2i] = actions["moves"]
	var captures: Array[Vector2i] = actions["captures"]
	unit.select()
	_highlighter.set_legal_actions(moves, captures, origin)
	tile_selected.emit(origin)


func deselect_current() -> void:
	assert(_highlighter != null, "BoardSelectionController requires BoardHighlighter.")
	if _selected_unit != null:
		_selected_unit.deselect()
		_selected_unit = null
	_highlighter.clear_selection_highlights()
	tile_deselected.emit()


func _execute_attack(tile: Vector2i) -> void:
	var target_unit := _occupancy.get_unit_at(tile)
	_selected_unit.attack_tile(tile, _occupancy.tile_to_world(tile))
	if target_unit != null:
		target_unit.play_hit_flash()
	deselect_current()


func _execute_move(tile: Vector2i) -> void:
	var moving_unit := _selected_unit
	if not _occupancy.reserve_move(moving_unit, tile):
		deselect_current()
		return
	deselect_current()
	moving_unit.move_to_tile(tile, _occupancy.tile_to_world(tile))


func _select_empty_tile(tile: Vector2i) -> void:
	if _selected_unit != null:
		_selected_unit.deselect()
		_selected_unit = null
	_highlighter.set_selected_tile(tile)
	tile_selected.emit(tile)
