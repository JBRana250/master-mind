class_name RayAuraEvaluator
extends RefCounted
## Pure ray-based aura evaluator driven by JSON `ray_debuff_aura` ability definitions.
## Supports any configured ray directions (diagonal, orthogonal, omni) and scaling by
## abs(back_val - front_val) along active rays.

const DEFAULT_DIAGONALS: Array[Vector2i] = [
	Vector2i(1, 1),
	Vector2i(-1, 1),
	Vector2i(1, -1),
	Vector2i(-1, -1),
]


static func evaluate_rays(
	units: Array[BaseUnit],
	is_in_bounds: Callable,
	get_unit_at: Callable,
	get_unit_tile: Callable,
	debuff_bonus_by_team: Dictionary = {}
) -> Dictionary:
	## Returns Dictionary mapping BaseUnit -> {"penalty": int, "sources": int, "rays": Array[Dictionary]}.
	var result: Dictionary = {}
	for unit in units:
		if not _is_alive(unit) or unit.stats_component == null:
			continue
		var aura_entries := unit.stats_component.get_abilities_by_effect("ray_debuff_aura")
		if aura_entries.is_empty():
			continue
		var origin_val = get_unit_tile.call(unit)
		var origin: Vector2i = origin_val if origin_val is Vector2i else unit.grid_pos
		var team_bonus := int(round(float(debuff_bonus_by_team.get(unit.team, 0.0))))

		for entry_data in aura_entries:
			var ab_id := str(entry_data["id"])
			var aura_def: Dictionary = entry_data["def"]
			var dirs := _parse_directions(aura_def.get("ray_directions", []), unit.is_player())
			var max_dist := maxi(1, int(aura_def.get("max_distance", 7)))
			var block_on_ally := bool(aura_def.get("block_on_ally", true))
			var base_pen := maxi(1, roundi(AbilityRules.resolve_star_value(aura_def.get("agi_penalty_base", 1), unit, 1.0)))
			var per_diff := maxi(0, roundi(AbilityRules.resolve_star_value(aura_def.get("agi_penalty_per_diff", 1), unit, 1.0)))

			for dir in dirs:
				var ray_hit := _scan_ray(origin, dir, max_dist, unit.team, block_on_ally, is_in_bounds, get_unit_at)
				var front := ray_hit.get("front", null) as BaseUnit
				if front == null:
					continue
				var back := ray_hit.get("back", null) as BaseUnit
				var front_val := _unit_value(front)
				var back_val := _unit_value(back) if back != null else 0
				var diff := absi(back_val - front_val)
				var penalty := maxi(1, base_pen + diff * per_diff + team_bonus)

				if not result.has(front):
					result[front] = {"penalty": 0, "sources": 0, "rays": []}
				var entry: Dictionary = result[front]
				entry["penalty"] = int(entry["penalty"]) + penalty
				entry["sources"] = int(entry["sources"]) + 1
				(entry["rays"] as Array).append({
					"source": unit,
					"ability_id": ab_id,
					"front_val": front_val,
					"back_val": back_val,
					"diff": diff,
					"penalty": penalty,
				})
	return result


static func is_unit_debuffed_by_ray(
	target: BaseUnit,
	units: Array[BaseUnit],
	is_in_bounds: Callable,
	get_unit_at: Callable,
	get_unit_tile: Callable
) -> bool:
	var hits := evaluate_rays(units, is_in_bounds, get_unit_at, get_unit_tile)
	return hits.has(target)


static func _parse_directions(raw_dirs: Variant, is_player: bool) -> Array[Vector2i]:
	var dirs: Array[Vector2i] = []
	if raw_dirs is Array and not (raw_dirs as Array).is_empty():
		var y_sign := 1 if is_player else -1
		for pair in raw_dirs:
			if pair is Array and pair.size() == 2:
				dirs.append(Vector2i(int(pair[0]), int(pair[1]) * y_sign))
	return dirs if not dirs.is_empty() else DEFAULT_DIAGONALS


static func _scan_ray(
	origin: Vector2i,
	dir: Vector2i,
	max_distance: int,
	caster_team: int,
	block_on_ally: bool,
	is_in_bounds: Callable,
	get_unit_at: Callable
) -> Dictionary:
	var front: BaseUnit = null
	var back: BaseUnit = null
	for dist in range(1, max_distance + 1):
		var tile := origin + dir * dist
		if not bool(is_in_bounds.call(tile)):
			break
		var occ := get_unit_at.call(tile) as BaseUnit
		if occ == null or not _is_alive(occ):
			continue
		if front == null:
			if occ.team == caster_team:
				if block_on_ally:
					break
				continue
			front = occ
		else:
			back = occ
			break
	return {"front": front, "back": back}


static func _unit_value(unit: BaseUnit) -> int:
	if unit == null or not is_instance_valid(unit) or unit.stats_component == null:
		return 0
	return maxi(1, unit.stats_component.cost) + maxi(0, unit.star - 1)


static func _is_alive(unit: BaseUnit) -> bool:
	return unit != null and is_instance_valid(unit) and unit.stats_component != null and unit.stats_component.is_alive()
