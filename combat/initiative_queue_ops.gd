class_name InitiativeQueueOps
extends RefCounted
## Pure queue ordering, surge/delay shifting, and upcoming preview helpers for InitiativeQueue.


static func apply_surge(
	round_queue: Array[BaseUnit],
	team: int,
	advance_amount: int,
	exclude_units: Array = []
) -> Array[BaseUnit]:
	## Advances all living allies on `team` toward index 0, preserving relative order
	## and clamping at index 0 so no unit can double-lap.
	var surged: Array[BaseUnit] = []
	if advance_amount <= 0:
		return surged
	var units_to_move: Array[BaseUnit] = []
	for unit in round_queue:
		if unit.team != team or unit in exclude_units:
			continue
		units_to_move.append(unit)

	var min_slot := 0
	for unit in units_to_move:
		var current_idx := round_queue.find(unit)
		if current_idx == -1:
			continue
		var target_idx := clampi(current_idx - advance_amount, min_slot, round_queue.size() - 1)
		if target_idx < current_idx:
			round_queue.remove_at(current_idx)
			round_queue.insert(target_idx, unit)
			min_slot = target_idx + 1
		else:
			min_slot = maxi(min_slot, current_idx + 1)
		surged.append(unit)
	return surged


static func apply_delay(
	round_queue: Array[BaseUnit],
	team: int,
	delay_amount: int,
	exclude_units: Array = []
) -> Array[BaseUnit]:
	## Pushes all living units on `team` backward in `round_queue`, preserving relative order.
	var delayed: Array[BaseUnit] = []
	var last_idx := round_queue.size() - 1
	if delay_amount <= 0 or last_idx <= 0:
		return delayed

	var max_slot := last_idx
	var snapshot := round_queue.duplicate()
	var i := snapshot.size() - 1
	while i >= 0:
		var unit = snapshot[i]
		if unit.team == team and not (unit in exclude_units):
			var current_idx := round_queue.find(unit)
			if current_idx != -1:
				var target_idx := clampi(current_idx + delay_amount, 0, max_slot)
				if target_idx > current_idx:
					round_queue.remove_at(current_idx)
					round_queue.insert(target_idx, unit)
					max_slot = target_idx - 1
				else:
					max_slot = mini(max_slot, current_idx - 1)
				delayed.append(unit)
		i -= 1
	return delayed


static func advance_unit(round_queue: Array[BaseUnit], unit: BaseUnit, advance_amount: int) -> bool:
	if unit == null or advance_amount <= 0:
		return false
	var current_idx := round_queue.find(unit)
	if current_idx <= 0:
		return false
	var target_idx := clampi(current_idx - advance_amount, 0, round_queue.size() - 1)
	if target_idx < current_idx:
		round_queue.remove_at(current_idx)
		round_queue.insert(target_idx, unit)
		return true
	return false


static func build_upcoming(
	round_queue: Array[BaseUnit],
	all_participants: Array[BaseUnit],
	max_count: int = 8
) -> Array[BaseUnit]:
	var preview: Array[BaseUnit] = []
	if all_participants.is_empty() or max_count <= 0:
		return preview
	for unit in round_queue:
		if preview.size() >= max_count:
			return preview
		preview.append(unit)
	var safety := 0
	while preview.size() < max_count and safety < 4:
		var next_round := all_participants.duplicate()
		next_round.sort_custom(compare_units)
		if next_round.is_empty():
			break
		for unit in next_round:
			if preview.size() >= max_count:
				return preview
			preview.append(unit)
		safety += 1
	return preview


static func prune_invalid(list: Array[BaseUnit]) -> void:
	var idx := list.size() - 1
	while idx >= 0:
		if not is_alive_unit(list[idx]):
			list.remove_at(idx)
		idx -= 1


static func is_alive_unit(unit: BaseUnit) -> bool:
	if unit == null or not is_instance_valid(unit) or unit.stats_component == null:
		return false
	return unit.stats_component.is_alive()


static func compare_units(a: BaseUnit, b: BaseUnit) -> bool:
	var agi_a := get_agility(a)
	var agi_b := get_agility(b)
	if agi_a != agi_b:
		return agi_a > agi_b
	if a.is_player() != b.is_player():
		return a.is_player()
	if a.star != b.star:
		return a.star > b.star
	if a.grid_pos.y != b.grid_pos.y:
		return a.grid_pos.y < b.grid_pos.y
	if a.grid_pos.x != b.grid_pos.x:
		return a.grid_pos.x < b.grid_pos.x
	return String(a.name) < String(b.name)


static func get_agility(unit: BaseUnit) -> int:
	if unit == null or not is_instance_valid(unit) or unit.stats_component == null:
		return 0
	return unit.stats_component.agility
