class_name BoardReservations
extends RefCounted
## Tracks in-flight destination tile reservations for BoardOccupancy.

var _by_tile: Dictionary = {} # Vector2i -> BaseUnit
var _by_unit: Dictionary = {} # BaseUnit -> Vector2i


func clear_all() -> void:
	_by_tile.clear()
	_by_unit.clear()


func get_unit(tile: Vector2i) -> BaseUnit:
	return _by_tile.get(tile, null) as BaseUnit


func is_reserved(tile: Vector2i) -> bool:
	return _by_tile.has(tile)


func has_unit(unit: BaseUnit) -> bool:
	return _by_unit.has(unit)


func can_reserve(unit: BaseUnit, tile: Vector2i) -> bool:
	var existing := get_unit(tile)
	return existing == null or existing == unit


func reserve(unit: BaseUnit, tile: Vector2i) -> void:
	clear_for(unit)
	_by_tile[tile] = unit
	_by_unit[unit] = tile


func clear_for(unit: BaseUnit) -> void:
	if not _by_unit.has(unit):
		return
	var reserved_tile: Vector2i = _by_unit[unit]
	_by_unit.erase(unit)
	if _by_tile.get(reserved_tile, null) == unit:
		_by_tile.erase(reserved_tile)


func take_tile(unit: BaseUnit) -> Vector2i:
	var tile: Vector2i = _by_unit[unit]
	clear_for(unit)
	return tile
