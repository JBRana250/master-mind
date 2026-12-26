class_name MergeResolver
extends RefCounted
## Pure, stateless 3x merge detection helper for player troops across bench and board.
## Prefers keeping a deployed board unit as the merge survivor when any copy is on the board.

const MAX_STAR := 3


static func find_merge_group(
	units: Array[BaseUnit],
	merge_count: int = 3,
	is_on_board: Callable = Callable()
) -> Dictionary:
	var required := maxi(2, merge_count)
	var groups: Dictionary = {} # "troop_id:star" -> Array[BaseUnit]
	var group_order: Array[String] = []

	for unit in units:
		if unit == null or not is_instance_valid(unit):
			continue
		if not unit.is_player():
			continue
		if unit.star >= MAX_STAR:
			continue
		var key := "%s:%d" % [unit.troop_id, unit.star]
		if not groups.has(key):
			groups[key] = []
			group_order.append(key)
		(groups[key] as Array).append(unit)

	for key in group_order:
		var group: Array = groups[key]
		if group.size() < required:
			continue

		var candidates: Array[BaseUnit] = []
		for i in range(required):
			candidates.append(group[i] as BaseUnit)

		var survivor := _pick_survivor(candidates, is_on_board)
		var consumed: Array[BaseUnit] = []
		for candidate in candidates:
			if candidate != survivor:
				consumed.append(candidate)

		return {
			"troop_id": survivor.troop_id,
			"old_star": survivor.star,
			"new_star": mini(MAX_STAR, survivor.star + 1),
			"survivor": survivor,
			"consumed": consumed,
		}

	return {}


static func would_trigger_merge(
	units: Array[BaseUnit],
	troop_id: String,
	star: int = 1,
	merge_count: int = 3
) -> bool:
	if star >= MAX_STAR:
		return false
	var required := maxi(2, merge_count)
	var matches := 0
	for unit in units:
		if unit == null or not is_instance_valid(unit):
			continue
		if unit.is_player() and unit.troop_id == troop_id and unit.star == star:
			matches += 1
			if matches >= required - 1:
				return true
	return false


static func compute_merged_stats(troop_def: Dictionary, tier_def: Dictionary) -> Dictionary:
	var base_stats: Dictionary = troop_def.get("stats", {})
	var mults: Dictionary = tier_def.get("multipliers", {"hp": 1.0, "attack": 1.0, "agility": 1.0})
	return {
		"hp": roundi(float(base_stats.get("hp", 100)) * float(mults.get("hp", 1.0))),
		"attack": roundi(float(base_stats.get("attack", 20)) * float(mults.get("attack", 1.0))),
		"agility": roundi(float(base_stats.get("agility", 4)) * float(mults.get("agility", 1.0))),
	}


static func _pick_survivor(candidates: Array[BaseUnit], is_on_board: Callable) -> BaseUnit:
	if is_on_board.is_valid():
		for candidate in candidates:
			if bool(is_on_board.call(candidate)):
				return candidate
	return candidates[0]
