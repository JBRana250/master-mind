class_name Bench
extends Node3D
## 3D Bench tray extending from the player's side (+Z) of the main board.
## Owns bench slot occupancy, world positioning of parked 3D BaseUnit sprites, and signals.

signal bench_ready(bench: Bench)
signal slot_activated(slot_index: int)
signal unit_placed(unit: BaseUnit, slot_index: int)
signal unit_removed(unit: BaseUnit, slot_index: int)

@export_group("Scene References")
@export var slots_root: Node3D
@export var count_label: Label3D

var _slot_nodes: Array[BenchSlot] = []
var _slots: Array[BaseUnit] = []
var _selected_slot: int = -1
var _hovered_slot: int = -1


func _ready() -> void:
	_resolve_fallback_nodes()
	if not _validate_wiring():
		return
	setup()
	_connect_signals()
	bench_ready.emit(self)


func setup() -> void:
	_slot_nodes.clear()
	_slots.clear()
	var idx := 0
	for child in slots_root.get_children():
		if child is BenchSlot:
			var slot_node := child as BenchSlot
			slot_node.slot_index = idx
			_slot_nodes.append(slot_node)
			_slots.append(null)
			idx += 1
	refresh_all_slots()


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


func slot_to_world(slot_index: int) -> Vector3:
	if slot_index >= 0 and slot_index < _slot_nodes.size():
		return _slot_nodes[slot_index].get_surface_center()
	return global_position + Vector3(0.0, 0.05, 0.0)


func get_selected_slot() -> int:
	return _selected_slot


func set_selected_slot(slot_index: int) -> void:
	if slot_index < -1 or slot_index >= _slot_nodes.size():
		slot_index = -1
	if _selected_slot != -1 and _selected_slot < _slot_nodes.size():
		var prev_unit := get_unit_at(_selected_slot)
		if prev_unit != null:
			prev_unit.deselect()
	_selected_slot = slot_index
	for i in range(_slot_nodes.size()):
		_slot_nodes[i].set_selected(i == _selected_slot)
	if _selected_slot != -1:
		var sel_unit := get_unit_at(_selected_slot)
		if sel_unit != null:
			sel_unit.select()


func set_hovered_slot(slot_index: int) -> void:
	if _hovered_slot == slot_index:
		return
	if _hovered_slot >= 0 and _hovered_slot < _slot_nodes.size():
		_slot_nodes[_hovered_slot].set_hovered(false)
	_hovered_slot = slot_index
	if _hovered_slot >= 0 and _hovered_slot < _slot_nodes.size():
		_slot_nodes[_hovered_slot].set_hovered(true)


func clear_hover() -> void:
	set_hovered_slot(-1)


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
		refresh_slot(prev)
		unit_removed.emit(unit, prev)

	_slots[target] = unit
	unit.visible = true
	unit.global_position = slot_to_world(target)
	refresh_slot(target)
	unit_placed.emit(unit, target)
	return target


func remove_unit(unit: BaseUnit) -> int:
	var slot := find_unit_slot(unit)
	if slot == -1:
		return -1
	_slots[slot] = null
	if _selected_slot == slot:
		set_selected_slot(-1)
	refresh_slot(slot)
	unit_removed.emit(unit, slot)
	return slot


func remove_unit_at(slot_index: int) -> BaseUnit:
	var unit := get_unit_at(slot_index)
	if unit == null:
		return null
	_slots[slot_index] = null
	if _selected_slot == slot_index:
		set_selected_slot(-1)
	refresh_slot(slot_index)
	unit_removed.emit(unit, slot_index)
	return unit


func refresh_slot(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= _slot_nodes.size():
		return
	var unit := get_unit_at(slot_index)
	_slot_nodes[slot_index].set_unit(unit)
	if unit != null:
		unit.visible = true
		unit.global_position = slot_to_world(slot_index)
	_update_count_label()


func refresh_all_slots() -> void:
	for i in range(_slot_nodes.size()):
		refresh_slot(i)
	_update_count_label()


func _update_count_label() -> void:
	if count_label != null:
		count_label.text = "BENCH  %d/%d" % [get_occupied_count(), _slots.size()]


func _resolve_fallback_nodes() -> void:
	if slots_root == null:
		slots_root = get_node_or_null(^"Slots") as Node3D
	if count_label == null:
		count_label = get_node_or_null(^"TrayLabel") as Label3D


func _validate_wiring() -> bool:
	if slots_root == null:
		push_error("Bench missing required node: Slots")
		return false
	return true


func _connect_signals() -> void:
	for slot_node in _slot_nodes:
		if not slot_node.slot_activated.is_connected(_on_slot_activated):
			slot_node.slot_activated.connect(_on_slot_activated)


func _on_slot_activated(slot_index: int) -> void:
	slot_activated.emit(slot_index)
