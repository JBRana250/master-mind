class_name EnemyAI
extends RefCounted
## Pure deterministic action selector shared by enemy AI and optional player auto-play.
## Delegates candidate scoring to AITargetScorer and spatial queries to AbilityTargetFinder.


static func choose_action(
	unit: BaseUnit,
	origin: Vector2i,
	stage_type: String,
	opponents: Array[BaseUnit],
	is_in_bounds: Callable,
	get_unit_at: Callable,
	is_tile_reserved: Callable = Callable(),
	all_units: Array[BaseUnit] = []
) -> Dictionary:
	var fallback := {"action": &"wait", "target_tile": origin}
	if unit == null or not is_instance_valid(unit) or unit.stats_component == null:
		return fallback

	var actions := MoveRuleEvaluator.evaluate(
		origin, unit.team, unit.is_player(), unit.get_movement_def(),
		is_in_bounds, get_unit_at, is_tile_reserved
	)
	var moves: Array[Vector2i] = actions["moves"]
	var captures: Array[Vector2i] = actions["captures"]

	# 1. Healer archetype: prioritize lowest HP% injured ally in range, then buff allies.
	if unit.stats_component.is_healer():
		var heal_tiles := AbilityTargetFinder.get_heal_targets(unit, origin, is_in_bounds, get_unit_at)
		var best_heal := AITargetScorer.pick_lowest_hp_ratio_ally(heal_tiles, get_unit_at)
		if best_heal != Vector2i(-1, -1):
			return {"action": &"heal", "target_tile": best_heal}
		var buff_pick := _pick_effect_action(unit, "buff_ally_agility", origin, all_units, is_in_bounds, get_unit_at, is_tile_reserved)
		if not buff_pick.is_empty():
			return buff_pick

	# 2. Multi-target attack replacement when minimum valid targets are met.
	var multi_info := AbilityTargetFinder.get_multi_target_attack_info(unit, origin, is_in_bounds, get_unit_at, is_tile_reserved)
	if not multi_info.is_empty():
		var multi_tiles: Array[Vector2i] = []
		var raw_multi: Variant = multi_info.get("tiles", [])
		if raw_multi is Array:
			multi_tiles.assign(raw_multi)
		return {"action": &"multi_target_attack", "ability_id": str(multi_info["id"]), "target_tile": multi_tiles[0], "target_tiles": multi_tiles}

	# 3. Guarded ally-sacrifice (never sacrifices a 3★ carry or healthy death-penalty unit).
	var sac_pick := _pick_effect_action(unit, "sacrifice_ally", origin, all_units, is_in_bounds, get_unit_at, is_tile_reserved)
	if not sac_pick.is_empty():
		return sac_pick

	# 4. Standard lethal/high-value capture.
	if not captures.is_empty() and not unit.stats_component.is_healer():
		return {"action": &"attack", "target_tile": AITargetScorer.pick_best_capture(unit, captures, stage_type, get_unit_at)}

	# 5. Swap-with-ally when no capture is available and an ally is wounded.
	var swap_pick := _pick_effect_action(unit, "swap_ally", origin, all_units, is_in_bounds, get_unit_at, is_tile_reserved)
	if not swap_pick.is_empty():
		return swap_pick

	if not moves.is_empty():
		return {"action": &"move", "target_tile": AITargetScorer.pick_best_move(origin, moves, opponents, unit.is_player())}

	return fallback


static func _pick_effect_action(
	unit: BaseUnit,
	effect: String,
	origin: Vector2i,
	all_units: Array[BaseUnit],
	is_in_bounds: Callable,
	get_unit_at: Callable,
	is_tile_reserved: Callable
) -> Dictionary:
	var entry := unit.stats_component.get_ability_by_effect(effect)
	if entry.is_empty():
		return {}
	var ab_id := str(entry["id"])
	var def: Dictionary = entry["def"]
	var tiles := AbilityTargetFinder.get_active_ability_targets(unit, ab_id, origin, all_units, is_in_bounds, get_unit_at)
	if tiles.is_empty():
		return {}
	match effect:
		"buff_ally_agility":
			var best_ally := AITargetScorer.pick_best_buff_ally(tiles, get_unit_at)
			if best_ally != null:
				return {"action": &"active_ability", "ability_id": ab_id, "target_tile": best_ally.grid_pos, "target_unit": best_ally}
		"sacrifice_ally":
			var safe_target := AITargetScorer.pick_safe_sacrifice(unit, def, tiles, is_in_bounds, get_unit_at, is_tile_reserved)
			if safe_target != null:
				return {"action": &"active_ability", "ability_id": ab_id, "target_tile": safe_target.grid_pos, "target_unit": safe_target}
		"swap_ally":
			var wounded_tile := AITargetScorer.pick_lowest_hp_ratio_ally(tiles, get_unit_at, 0.75)
			if wounded_tile != Vector2i(-1, -1):
				return {"action": &"active_ability", "ability_id": ab_id, "target_tile": wounded_tile, "target_unit": get_unit_at.call(wounded_tile)}
	return {}
