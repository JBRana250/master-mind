class_name BenchView
extends Node
## Owns 3D BenchSlot nodes, count Label3D, world positioning of parked sprites,
## hover highlights, and selection state visuals.

signal slot_activated(slot_index: int)

var _slot_nodes: Array[BenchSlot] = []
var _count_label: Label3D
var _occupancy: BenchOccupancy
var _selected_slot: int = -1
var _hovered_slot: int = -1


func setup(slots_root: Node3D, count_label: Label3D, occupancy: BenchOccupancy, active_slot_count: int) -> void:
	_count_label = count_label
	_occupancy = occupancy
	_slot_nodes.clear()

	if slots_root != null:
		var idx := 0
		for child in slots_root.get_children():
			if child is BenchSlot:
				var slot_node := child as BenchSlot
				var is_active := idx < active_slot_count
				slot_node.visible = is_active
				if slot_node.click_body != null:
					slot_node.click_body.collision_layer = 2 if is_active else 0
				if is_active:
					slot_node.slot_index = idx
					if not slot_node.slot_activated.is_connected(_on_slot_activated):
						slot_node.slot_activated.connect(_on_slot_activated)
					_slot_nodes.append(slot_node)
				idx += 1

	if _occupancy != null:
		if not _occupancy.slot_changed.is_connected(_on_slot_changed):
			_occupancy.slot_changed.connect(_on_slot_changed)

	refresh_all_slots()


func get_slot_node_count() -> int:
	return _slot_nodes.size()


func slot_to_world(slot_index: int) -> Vector3:
	if slot_index >= 0 and slot_index < _slot_nodes.size():
		return _slot_nodes[slot_index].get_surface_center()
	return Vector3(0.0, 0.05, 0.0)


func get_selected_slot() -> int:
	return _selected_slot


func set_selected_slot(slot_index: int) -> void:
	if slot_index < -1 or slot_index >= _slot_nodes.size():
		slot_index = -1
	if _selected_slot != -1 and _selected_slot < _slot_nodes.size() and _occupancy != null:
		var prev_unit := _occupancy.get_unit_at(_selected_slot)
		if prev_unit != null:
			prev_unit.deselect()
	_selected_slot = slot_index
	for i in range(_slot_nodes.size()):
		_slot_nodes[i].set_selected(i == _selected_slot)
	if _selected_slot != -1 and _occupancy != null:
		var sel_unit := _occupancy.get_unit_at(_selected_slot)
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


func refresh_slot(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= _slot_nodes.size():
		return
	var unit: BaseUnit = _occupancy.get_unit_at(slot_index) if _occupancy != null else null
	_slot_nodes[slot_index].set_unit(unit)
	if unit != null and is_instance_valid(unit):
		unit.visible = true
		unit.global_position = slot_to_world(slot_index)
	_update_count_label()


func refresh_all_slots() -> void:
	for i in range(_slot_nodes.size()):
		refresh_slot(i)
	_update_count_label()


func _update_count_label() -> void:
	if _count_label == null or _occupancy == null:
		return
	_count_label.text = "BENCH  %d/%d" % [_occupancy.get_occupied_count(), _occupancy.get_slot_count()]


func _on_slot_changed(slot_index: int, unit: BaseUnit) -> void:
	if unit == null and _selected_slot == slot_index:
		set_selected_slot(-1)
	refresh_slot(slot_index)


func _on_slot_activated(slot_index: int) -> void:
	slot_activated.emit(slot_index)
