class_name InitiativeQueue
extends RefCounted
## Pure Agility-based turn/initiative queue for combat.
## Holds no scene-tree references; sorts alive units deterministically by effective Agility.

var _round_queue: Array[BaseUnit] = []
var _all_participants: Array[BaseUnit] = []
var _round_number: int = 0
var _turn_number: int = 0


func setup(participants: Array[BaseUnit]) -> void:
	_all_participants.clear()
	for unit in participants:
		if _is_alive_unit(unit) and not (unit in _all_participants):
			_all_participants.append(unit)
	_round_queue.clear()
	_round_number = 0
	_turn_number = 0
	_refill_round_if_empty()


func clear() -> void:
	_round_queue.clear()
	_all_participants.clear()
	_round_number = 0
	_turn_number = 0


func get_round_number() -> int:
	return _round_number


func get_turn_number() -> int:
	return _turn_number


func is_empty() -> bool:
	_prune_invalid(_all_participants)
	return _all_participants.is_empty()


func remove_unit(unit: BaseUnit) -> void:
	if unit == null:
		return
	_all_participants.erase(unit)
	_round_queue.erase(unit)


func refresh_order() -> void:
	_prune_invalid(_all_participants)
	_prune_invalid(_round_queue)
	_round_queue.sort_custom(_compare_units)


func peek_next() -> BaseUnit:
	_prune_invalid(_all_participants)
	_prune_invalid(_round_queue)
	_refill_round_if_empty()
	if _round_queue.is_empty():
		return null
	return _round_queue[0]


func pop_next() -> BaseUnit:
	_prune_invalid(_all_participants)
	_prune_invalid(_round_queue)
	_refill_round_if_empty()
	if _round_queue.is_empty():
		return null
	var next_unit := _round_queue.pop_front() as BaseUnit
	_turn_number += 1
	return next_unit


func get_upcoming(max_count: int = 8) -> Array[BaseUnit]:
	var preview: Array[BaseUnit] = []
	_prune_invalid(_all_participants)
	_prune_invalid(_round_queue)
	if _all_participants.is_empty() or max_count <= 0:
		return preview

	for unit in _round_queue:
		if preview.size() >= max_count:
			return preview
		preview.append(unit)

	# Fill remaining slots from simulated upcoming rounds so the queue strip stays informative.
	var safety := 0
	while preview.size() < max_count and safety < 4:
		var next_round := _all_participants.duplicate()
		next_round.sort_custom(_compare_units)
		if next_round.is_empty():
			break
		for unit in next_round:
			if preview.size() >= max_count:
				return preview
			preview.append(unit)
		safety += 1
	return preview


func _refill_round_if_empty() -> void:
	if not _round_queue.is_empty():
		return
	_prune_invalid(_all_participants)
	if _all_participants.is_empty():
		return
	_round_queue = _all_participants.duplicate()
	_round_queue.sort_custom(_compare_units)
	_round_number += 1


func _prune_invalid(list: Array[BaseUnit]) -> void:
	var idx := list.size() - 1
	while idx >= 0:
		if not _is_alive_unit(list[idx]):
			list.remove_at(idx)
		idx -= 1


static func _is_alive_unit(unit: BaseUnit) -> bool:
	if unit == null or not is_instance_valid(unit):
		return false
	if unit.stats_component == null:
		return false
	return unit.stats_component.is_alive()


static func _compare_units(a: BaseUnit, b: BaseUnit) -> bool:
	var agi_a := _get_agility(a)
	var agi_b := _get_agility(b)
	if agi_a != agi_b:
		return agi_a > agi_b
	# Tie-break 1: player units act before enemies at identical Agility.
	if a.is_player() != b.is_player():
		return a.is_player()
	# Tie-break 2: higher star tier acts first.
	if a.star != b.star:
		return a.star > b.star
	# Tie-break 3: deterministic grid coordinate order.
	if a.grid_pos.y != b.grid_pos.y:
		return a.grid_pos.y < b.grid_pos.y
	if a.grid_pos.x != b.grid_pos.x:
		return a.grid_pos.x < b.grid_pos.x
	return String(a.name) < String(b.name)


static func _get_agility(unit: BaseUnit) -> int:
	if unit == null or not is_instance_valid(unit) or unit.stats_component == null:
		return 0
	return unit.stats_component.agility
