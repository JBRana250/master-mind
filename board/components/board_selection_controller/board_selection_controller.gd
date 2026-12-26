class_name BoardSelectionController
extends Node3D
## Coordinates unit/tile selection and deselection using injected BoardOccupancy
## and BoardHighlighter references. It never moves or attacks: repositioning is
## handled by the Prep interceptor, chess actions by the CombatController.

signal tile_selected(tile: Vector2i)
signal tile_deselected()

var _occupancy: BoardOccupancy = null
var _highlighter: BoardHighlighter = null
var _selected_unit: BaseUnit = null
var _tile_interceptor: Callable = Callable()


func setup(occupancy: BoardOccupancy, highlighter: BoardHighlighter) -> void:
	if occupancy == null or highlighter == null:
		push_error("BoardSelectionController requires BoardOccupancy and BoardHighlighter.")
		return
	_occupancy = occupancy
	_highlighter = highlighter


func set_tile_interceptor(interceptor: Callable) -> void:
	_tile_interceptor = interceptor


func get_selected_unit() -> BaseUnit:
	# A selected unit can be freed by a squad restore or merge.
	if not is_instance_valid(_selected_unit):
		_selected_unit = null
	return _selected_unit


func activate_tile(tile: Vector2i) -> void:
	if _occupancy == null or not _occupancy.is_in_bounds(tile):
		return
	if _tile_interceptor.is_valid() and bool(_tile_interceptor.call(tile)):
		return

	var selected := get_selected_unit()
	if selected != null and tile == _occupancy.get_unit_tile(selected):
		deselect_current()
		return

	var occupant := _occupancy.get_unit_at(tile)
	if occupant != null:
		select_unit(occupant)
		return

	_select_empty_tile(tile)


func select_unit(unit: BaseUnit) -> void:
	if _highlighter == null or unit == null:
		return
	var selected := get_selected_unit()
	if selected != null and selected != unit:
		selected.deselect()

	_selected_unit = unit
	var origin: Vector2i = unit.grid_pos
	var committed_tile = _occupancy.get_unit_tile(unit)
	if committed_tile is Vector2i:
		origin = committed_tile
	unit.select()
	_highlighter.set_selected_tile(origin)
	tile_selected.emit(origin)


func deselect_current() -> void:
	if _highlighter == null:
		return
	if get_selected_unit() != null:
		_selected_unit.deselect()
		_selected_unit = null
	_highlighter.clear_selection_highlights()
	tile_deselected.emit()


func _select_empty_tile(tile: Vector2i) -> void:
	if get_selected_unit() != null:
		_selected_unit.deselect()
		_selected_unit = null
	_highlighter.set_selected_tile(tile)
	tile_selected.emit(tile)
