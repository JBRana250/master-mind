class_name InitiativeQueue
extends RefCounted
## Pure Agility-based turn queue owning round state and turn cycling.
## Delegates surge/delay shifts, sorting, pruning, and preview math to InitiativeQueueOps.

var _round_queue: Array[BaseUnit] = []
var _all_participants: Array[BaseUnit] = []
var _round_number: int = 0
var _turn_number: int = 0


func setup(participants: Array[BaseUnit]) -> void:
	_all_participants.clear()
	for unit in participants:
		if InitiativeQueueOps.is_alive_unit(unit) and not (unit in _all_participants):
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
	InitiativeQueueOps.prune_invalid(_all_participants)
	return _all_participants.is_empty()


func remove_unit(unit: BaseUnit) -> void:
	if unit == null:
		return
	_all_participants.erase(unit)
	_round_queue.erase(unit)


func refresh_order() -> void:
	_prune_all()
	_round_queue.sort_custom(InitiativeQueueOps.compare_units)


func add_unit(unit: BaseUnit, insert_at_front: bool = false) -> void:
	if not InitiativeQueueOps.is_alive_unit(unit):
		return
	if not (unit in _all_participants):
		_all_participants.append(unit)
	if not (unit in _round_queue):
		if insert_at_front:
			_round_queue.push_front(unit)
		else:
			_round_queue.append(unit)
			_round_queue.sort_custom(InitiativeQueueOps.compare_units)


func replace_unit(old_unit: BaseUnit, new_unit: BaseUnit) -> void:
	if old_unit == null or not InitiativeQueueOps.is_alive_unit(new_unit):
		return
	var p_idx := _all_participants.find(old_unit)
	if p_idx != -1:
		_all_participants[p_idx] = new_unit
	elif not (new_unit in _all_participants):
		_all_participants.append(new_unit)
	var q_idx := _round_queue.find(old_unit)
	if q_idx != -1:
		_round_queue[q_idx] = new_unit


func apply_queue_surge(team: int, advance_amount: int, exclude_units: Array = []) -> Array[BaseUnit]:
	_prune_all()
	_refill_round_if_empty()
	return InitiativeQueueOps.apply_surge(_round_queue, team, advance_amount, exclude_units)


func apply_queue_delay(team: int, delay_amount: int, exclude_units: Array = []) -> Array[BaseUnit]:
	_prune_all()
	return InitiativeQueueOps.apply_delay(_round_queue, team, delay_amount, exclude_units)


func advance_unit(unit: BaseUnit, advance_amount: int) -> bool:
	InitiativeQueueOps.prune_invalid(_round_queue)
	return InitiativeQueueOps.advance_unit(_round_queue, unit, advance_amount)


func peek_next() -> BaseUnit:
	_prune_all()
	_refill_round_if_empty()
	return null if _round_queue.is_empty() else _round_queue[0]


func pop_next() -> BaseUnit:
	_prune_all()
	_refill_round_if_empty()
	if _round_queue.is_empty():
		return null
	var next_unit := _round_queue.pop_front() as BaseUnit
	_turn_number += 1
	return next_unit


func get_upcoming(max_count: int = 8) -> Array[BaseUnit]:
	_prune_all()
	return InitiativeQueueOps.build_upcoming(_round_queue, _all_participants, max_count)


func _prune_all() -> void:
	InitiativeQueueOps.prune_invalid(_all_participants)
	InitiativeQueueOps.prune_invalid(_round_queue)


func _refill_round_if_empty() -> void:
	if not _round_queue.is_empty():
		return
	InitiativeQueueOps.prune_invalid(_all_participants)
	if _all_participants.is_empty():
		return
	_round_queue = _all_participants.duplicate()
	_round_queue.sort_custom(InitiativeQueueOps.compare_units)
	_round_number += 1
