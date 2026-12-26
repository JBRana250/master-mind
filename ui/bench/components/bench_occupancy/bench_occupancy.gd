class_name BenchOccupancy
extends Node
## Owns player bench slot occupancy state and emits placement/removal signals.

signal slot_changed(slot_index: int, unit: BaseUnit)
signal unit_placed(unit: BaseUnit, slot_index: int)
signal unit_removed(unit: BaseUnit, slot_index: int)

var _slots: Array[BaseUnit] = []


func setup(slot_count: int) -> void:
	_slots.clear()
	for _i in range(maxi(0, slot_count)):
		_slots.append(null)


func get_slot_count() -> int:
	return _slots.size()


func get_occupied_count() -> int:
	var count := 0
	for unit in _slots:
		if unit != null and is_instance_valid(unit):
			count += 1
	return count


func has_free_slot() -> bool:
	return get_first_free_slot() != -1


func get_first_free_slot() -> int:
	for i in range(_slots.size()):
		if _slots[i] == null or not is_instance_valid(_slots[i]):
			return i
	return -1


func get_unit_at(slot_index: int) -> BaseUnit:
	if slot_index < 0 or slot_index >= _slots.size():
		return null
	var unit := _slots[slot_index]
	if unit != null and not is_instance_valid(unit):
		_slots[slot_index] = null
		return null
	return unit


func find_unit_slot(unit: BaseUnit) -> int:
	if unit == null:
		return -1
	for i in range(_slots.size()):
		if _slots[i] == unit:
			return i
	return -1


func get_units() -> Array[BaseUnit]:
	var result: Array[BaseUnit] = []
	for i in range(_slots.size()):
		var unit := get_unit_at(i)
		if unit != null:
			result.append(unit)
	return result


func place_unit(unit: BaseUnit, slot_index: int = -1) -> int:
	if unit == null or not is_instance_valid(unit):
		return -1

	var target := slot_index
	if target < 0:
		target = get_first_free_slot()
	if target < 0 or target >= _slots.size():
		return -1
	if get_unit_at(target) != null and get_unit_at(target) != unit:
		return -1

	var prev := find_unit_slot(unit)
	if prev != -1 and prev != target:
		_slots[prev] = null
		slot_changed.emit(prev, null)
		unit_removed.emit(unit, prev)

	_slots[target] = unit
	slot_changed.emit(target, unit)
	unit_placed.emit(unit, target)
	return target


func remove_unit(unit: BaseUnit) -> int:
	var slot := find_unit_slot(unit)
	if slot == -1:
		return -1
	_slots[slot] = null
	slot_changed.emit(slot, null)
	unit_removed.emit(unit, slot)
	return slot


func remove_unit_at(slot_index: int) -> BaseUnit:
	var unit := get_unit_at(slot_index)
	if unit == null:
		return null
	_slots[slot_index] = null
	slot_changed.emit(slot_index, null)
	unit_removed.emit(unit, slot_index)
	return unit
