class_name AITargetScorer
extends RefCounted
## Pure tactical scoring helpers for ally heals/buffs/sacrifices, captures, and advance moves.


static func pick_lowest_hp_ratio_ally(tiles: Array[Vector2i], get_unit_at: Callable, max_ratio: float = 0.999) -> Vector2i:
	var best_tile := Vector2i(-1, -1)
	var best_ratio := max_ratio
	for tile in tiles:
		var ally := get_unit_at.call(tile) as BaseUnit
		if ally == null or ally.stats_component == null or not ally.stats_component.is_alive():
			continue
		var ratio := float(ally.stats_component.hp) / float(maxi(1, ally.stats_component.max_hp))
		if ratio < best_ratio:
			best_ratio = ratio
			best_tile = tile
	return best_tile


static func pick_best_buff_ally(tiles: Array[Vector2i], get_unit_at: Callable) -> BaseUnit:
	var best: BaseUnit = null
	var best_score := -9999.0
	for tile in tiles:
		var ally := get_unit_at.call(tile) as BaseUnit
		if ally == null or ally.stats_component == null or not ally.stats_component.is_alive():
			continue
		var score := float(ally.stats_component.attack) * 10.0 + float(ally.stats_component.agility)
		if score > best_score:
			best_score = score
			best = ally
	return best


static func pick_safe_sacrifice(
	caster: BaseUnit,
	ability_def: Dictionary,
	tiles: Array[Vector2i],
	is_in_bounds: Callable,
	get_unit_at: Callable,
	is_tile_reserved: Callable
) -> BaseUnit:
	var best: BaseUnit = null
	var best_score := -9999.0
	for tile in tiles:
		var cand := get_unit_at.call(tile) as BaseUnit
		if cand == null or cand.stats_component == null:
			continue
		var cand_actions := MoveRuleEvaluator.evaluate(
			tile, cand.team, cand.is_player(), cand.get_movement_def(),
			is_in_bounds, get_unit_at, is_tile_reserved
		)
		var is_blocked := (cand_actions["moves"] as Array).is_empty() and (cand_actions["captures"] as Array).is_empty()
		if not AbilityRules.is_safe_sacrifice_target(cand, caster, ability_def, is_blocked):
			continue
		var hp_ratio := float(cand.stats_component.hp) / float(maxi(1, cand.stats_component.max_hp))
		var score := (1.0 - hp_ratio) * 100.0 - float(cand.stats_component.cost) * 15.0 - float(cand.star) * 20.0
		if cand.stats_component.is_summon:
			score += 50.0
		if is_blocked:
			score += 25.0
		if score > best_score:
			best_score = score
			best = cand
	return best


static func pick_best_capture(
	attacker: BaseUnit,
	captures: Array[Vector2i],
	stage_type: String,
	get_unit_at: Callable
) -> Vector2i:
	var best_tile := captures[0]
	var best_score := -999999.0
	var prioritize_threat := stage_type == "elite" or stage_type == "boss"

	for tile in captures:
		var target := get_unit_at.call(tile) as BaseUnit
		if target == null or target.stats_component == null:
			continue
		var dmg := DamageCalculator.calculate_damage(attacker, target)
		var target_hp := target.stats_component.hp
		var score := 10000.0 if dmg >= target_hp else 0.0
		score += float(1000 - target_hp)
		score += float(target.stats_component.attack) * (8.0 if prioritize_threat else 2.0)
		score -= float(tile.y) * 0.1 + float(tile.x) * 0.01
		if score > best_score:
			best_score = score
			best_tile = tile
	return best_tile


static func pick_best_move(origin: Vector2i, moves: Array[Vector2i], opponents: Array[BaseUnit], is_player: bool) -> Vector2i:
	var best_tile := moves[0]
	var best_score := -999999.0
	for tile in moves:
		var score := -float(distance_to_nearest(tile, opponents)) * 100.0
		if (tile.y > origin.y if is_player else tile.y < origin.y):
			score += 10.0
		score -= absf(float(tile.x) - 3.5) * 1.5
		score -= float(tile.y) * 0.1 + float(tile.x) * 0.01
		if score > best_score:
			best_score = score
			best_tile = tile
	return best_tile


static func distance_to_nearest(tile: Vector2i, targets: Array[BaseUnit]) -> int:
	var min_dist := 999
	for target in targets:
		if target == null or not is_instance_valid(target):
			continue
		if target.stats_component != null and not target.stats_component.is_alive():
			continue
		min_dist = mini(min_dist, absi(tile.x - target.grid_pos.x) + absi(tile.y - target.grid_pos.y))
	return min_dist
