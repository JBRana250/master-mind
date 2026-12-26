class_name EnemyAI
extends RefCounted
## Pure deterministic tactical evaluator shared by enemy AI and optional player auto-play.
## Prioritizes lethal captures, then valuable low-HP targets, then advancing toward the nearest opponent.


static func choose_action(
	unit: BaseUnit,
	origin: Vector2i,
	stage_type: String,
	player_units: Array[BaseUnit],
	is_in_bounds: Callable,
	get_unit_at: Callable,
	is_tile_reserved: Callable = Callable()
) -> Dictionary:
	var fallback := {"action": &"wait", "target_tile": origin}
	if unit == null or not is_instance_valid(unit):
		return fallback

	var actions := MoveRuleEvaluator.evaluate(
		origin,
		unit.team,
		unit.is_player(),
		unit.get_movement_def(),
		is_in_bounds,
		get_unit_at,
		is_tile_reserved
	)
	var captures: Array[Vector2i] = actions["captures"]
	var moves: Array[Vector2i] = actions["moves"]

	if not captures.is_empty():
		var best_capture := _pick_best_capture(unit, captures, stage_type, get_unit_at)
		return {"action": &"attack", "target_tile": best_capture}

	if not moves.is_empty():
		var best_move := _pick_best_move(origin, moves, player_units, unit.is_player())
		return {"action": &"move", "target_tile": best_move}

	return fallback


static func _pick_best_capture(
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
		var target_atk := target.stats_component.attack
		var is_lethal := dmg >= target_hp

		var score := 0.0
		if is_lethal:
			score += 10000.0
		# Prefer finishing wounded targets; elite/boss AI also weights high-ATK threats.
		score += float(1000 - target_hp)
		if prioritize_threat:
			score += float(target_atk) * 8.0
		else:
			score += float(target_atk) * 2.0
		# Deterministic tie-break favoring lower row/column.
		score -= float(tile.y) * 0.1 + float(tile.x) * 0.01

		if score > best_score:
			best_score = score
			best_tile = tile
	return best_tile


static func _pick_best_move(
	origin: Vector2i,
	moves: Array[Vector2i],
	player_units: Array[BaseUnit],
	is_player: bool
) -> Vector2i:
	var best_tile := moves[0]
	var best_score := -999999.0

	for tile in moves:
		var nearest_dist := _distance_to_nearest_player(tile, player_units)
		var score := -float(nearest_dist) * 100.0
		# Slight preference for advancing toward the opposing side.
		var advances_toward_opponent := tile.y > origin.y if is_player else tile.y < origin.y
		if advances_toward_opponent:
			score += 10.0
		# Prefer central columns for board presence.
		score -= absf(float(tile.x) - 3.5) * 1.5
		# Deterministic tie-break.
		score -= float(tile.y) * 0.1 + float(tile.x) * 0.01

		if score > best_score:
			best_score = score
			best_tile = tile
	return best_tile


static func _distance_to_nearest_player(tile: Vector2i, player_units: Array[BaseUnit]) -> int:
	var min_dist := 999
	for target in player_units:
		if target == null or not is_instance_valid(target):
			continue
		if target.stats_component != null and not target.stats_component.is_alive():
			continue
		var dist := absi(tile.x - target.grid_pos.x) + absi(tile.y - target.grid_pos.y)
		if dist < min_dist:
			min_dist = dist
	return min_dist
