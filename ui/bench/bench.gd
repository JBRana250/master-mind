class_name Bench
extends Node3D
## Thin coordinator wiring Bench scene nodes and Components/*
## (BenchOccupancy, BenchView).

signal bench_ready(bench: Bench)
signal slot_activated(slot_index: int)
signal unit_placed(unit: BaseUnit, slot_index: int)
signal unit_removed(unit: BaseUnit, slot_index: int)

@export_range(0, 8, 1) var max_bench_slots: int = 8

@export_group("Scene References")
@export var slots_root: Node3D
@export var count_label: Label3D
@export var occupancy: BenchOccupancy
@export var view: BenchView


func _ready() -> void:
	_resolve_fallback_nodes()
	if not _validate_wiring():
		return

	# Explicit init order: occupancy allocates slot storage -> view binds to authored slot nodes.
	var slot_count := _count_authored_slots()
	occupancy.setup(slot_count)
	view.setup(slots_root, count_label, occupancy, slot_count)

	_connect_signals()
	bench_ready.emit(self)


func _count_authored_slots() -> int:
	var count := 0
	for child in slots_root.get_children():
		if child is BenchSlot:
			count += 1
	return mini(count, maxi(0, max_bench_slots))


func _resolve_fallback_nodes() -> void:
	if slots_root == null:
		slots_root = get_node_or_null(^"Slots") as Node3D
	if count_label == null:
		count_label = get_node_or_null(^"TrayLabel") as Label3D
	if occupancy == null:
		occupancy = get_node_or_null(^"Components/BenchOccupancy") as BenchOccupancy
	if view == null:
		view = get_node_or_null(^"Components/BenchView") as BenchView


func _validate_wiring() -> bool:
	var missing: Array[String] = []
	if slots_root == null:
		missing.append("Slots")
	if occupancy == null:
		missing.append("Components/BenchOccupancy")
	if view == null:
		missing.append("Components/BenchView")

	if missing.is_empty():
		return true

	push_error("Bench missing required nodes: %s" % ", ".join(missing))
	return false


func _connect_signals() -> void:
	occupancy.unit_placed.connect(func(unit: BaseUnit, slot_index: int) -> void: unit_placed.emit(unit, slot_index))
	occupancy.unit_removed.connect(func(unit: BaseUnit, slot_index: int) -> void: unit_removed.emit(unit, slot_index))
	view.slot_activated.connect(func(slot_index: int) -> void: slot_activated.emit(slot_index))
