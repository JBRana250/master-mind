class_name AbilityTargetFinder
extends RefCounted
## Pure spatial target finders for active abilities, multi-target attacks, and heals.
## Queries board occupancy exclusively via Callables.

const ORTHOGONAL_DIRS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(-1, 0),
	Vector2i(0, 1),
	Vector2i(0, -1),
]


static func get_multi_target_attack_info(
	unit: BaseUnit,
	origin: Vector2i,
	is_in_bounds: Callable,
	get_unit_at: Callable,
	is_tile_reserved: Callable = Callable()
) -> Dictionary:
	if unit == null or unit.stats_component == null:
		return {}
	var entry := unit.stats_component.get_ability_by_effect("multi_target_attack")
	if entry.is_empty():
		return {}
	var ab_id := str(entry["id"])
	var def: Dictionary = entry["def"]
	var min_targets := maxi(2, int(def.get("min_targets", 2)))
	var actions := MoveRuleEvaluator.evaluate(
		origin, unit.team, unit.is_player(), unit.get_movement_def(),
		is_in_bounds, get_unit_at, is_tile_reserved
	)
	var captures: Array[Vector2i] = actions["captures"]
	if captures.size() < min_targets:
		return {}
	return {"id": ab_id, "def": def, "tiles": captures}


static func get_active_ability_targets(
	unit: BaseUnit,
	ability_id: String,
	origin: Vector2i,
	all_units: Array[BaseUnit],
	is_in_bounds: Callable,
	get_unit_at: Callable,
	get_unit_tile: Callable = Callable()
) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	if unit == null or unit.stats_component == null or not unit.stats_component.has_ability(ability_id):
		return tiles
	if not unit.stats_component.status.is_ability_ready(ability_id):
		return tiles
	var def := unit.stats_component.get_ability(ability_id)
	if unit.stats_component.status.is_pinned() and not bool(def.get("allowed_while_pinned", true)):
		return tiles

	if AbilityRules.has_effect(def, "swap_ally"):
		if bool(def.get("line_of_sight", true)):
			return _get_los_ally_tiles(unit, origin, def, is_in_bounds, get_unit_at)
		return _get_team_ally_tiles(unit, all_units, def, get_unit_tile)
	if (AbilityRules.has_effect(def, "buff_ally_agility")
			or AbilityRules.has_effect(def, "sacrifice_ally")
			or AbilityRules.has_effect(def, "apply_shield")
			or AbilityRules.has_effect(def, "surge")):
		return _get_team_ally_tiles(unit, all_units, def, get_unit_tile)
	return tiles


static func get_heal_targets(
	healer: BaseUnit,
	origin: Vector2i,
	is_in_bounds: Callable,
	get_unit_at: Callable
) -> Array[Vector2i]:
	var targets: Array[Vector2i] = []
	if healer == null or healer.stats_component == null or not healer.stats_component.is_healer():
		return targets
	var movement := healer.get_movement_def()
	var y_sign := 1 if healer.is_player() else -1
	for raw_offset in movement.get("offsets", []):
		var candidate := origin + Vector2i(int(raw_offset[0]), int(raw_offset[1]) * y_sign)
		if not bool(is_in_bounds.call(candidate)):
			continue
		var occ := get_unit_at.call(candidate) as BaseUnit
		if _is_alive(occ) and occ.team == healer.team and occ != healer:
			targets.append(candidate)
	return targets


static func _get_los_ally_tiles(unit: BaseUnit, origin: Vector2i, def: Dictionary, is_in_bounds: Callable, get_unit_at: Callable) -> Array[Vector2i]:
	var targets: Array[Vector2i] = []
	var dirs: Array[Vector2i] = []
	var raw_dirs: Variant = def.get("ray_directions", [])
	if raw_dirs is Array and not (raw_dirs as Array).is_empty():
		var y_sign := 1 if unit.is_player() else -1
		for pair in raw_dirs:
			if pair is Array and pair.size() == 2:
				dirs.append(Vector2i(int(pair[0]), int(pair[1]) * y_sign))
	else:
		dirs = ORTHOGONAL_DIRS
	var max_dist := maxi(1, int(def.get("max_distance", 7)))
	for dir in dirs:
		for dist in range(1, max_dist + 1):
			var candidate := origin + dir * dist
			if not bool(is_in_bounds.call(candidate)):
				break
			var occ := get_unit_at.call(candidate) as BaseUnit
			if occ == null:
				continue
			if _is_alive(occ) and occ.team == unit.team and occ != unit:
				targets.append(candidate)
			break
	return targets


static func _get_team_ally_tiles(unit: BaseUnit, all_units: Array[BaseUnit], def: Dictionary, get_unit_tile: Callable) -> Array[Vector2i]:
	var targets: Array[Vector2i] = []
	var allow_self := bool(def.get("allow_self", false))
	for ally in all_units:
		if not _is_alive(ally) or ally.team != unit.team:
			continue
		if ally == unit and not allow_self:
			continue
		var tile_val: Variant = get_unit_tile.call(ally) if get_unit_tile.is_valid() else ally.grid_pos
		targets.append(tile_val if tile_val is Vector2i else ally.grid_pos)
	return targets


static func _is_alive(unit: BaseUnit) -> bool:
	return unit != null and is_instance_valid(unit) and unit.stats_component != null and unit.stats_component.is_alive()
