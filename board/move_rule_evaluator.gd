class_name MoveRuleEvaluator
extends RefCounted
## Pure, stateless chess movement and capture rule evaluator.
## Accepts board bounds and occupancy query Callables; holds no scene-tree references.


static func evaluate(
	origin: Vector2i,
	unit_team: int,
	is_player: bool,
	movement: Dictionary,
	is_in_bounds: Callable,
	get_unit_at: Callable,
	is_tile_reserved: Callable = Callable()
) -> Dictionary:
	var moves: Array[Vector2i] = []
	var captures: Array[Vector2i] = []
	if movement.is_empty():
		return {"moves": moves, "captures": captures}

	var y_sign: int = 1 if is_player else -1
	var move_type: String = str(movement.get("type", "step"))
	var has_separate_attacks: bool = movement.has("attack_offsets")

	if move_type == "slide":
		_evaluate_slide(
			origin,
			unit_team,
			y_sign,
			movement,
			has_separate_attacks,
			is_in_bounds,
			get_unit_at,
			is_tile_reserved,
			moves,
			captures
		)
	else:
		_evaluate_offsets(
			origin,
			unit_team,
			y_sign,
			movement,
			has_separate_attacks,
			is_in_bounds,
			get_unit_at,
			is_tile_reserved,
			moves,
			captures
		)

	if has_separate_attacks:
		_evaluate_separate_attacks(
			origin,
			unit_team,
			y_sign,
			movement,
			is_in_bounds,
			get_unit_at,
			captures
		)

	return {"moves": moves, "captures": captures}


static func _evaluate_slide(
	origin: Vector2i,
	unit_team: int,
	y_sign: int,
	movement: Dictionary,
	has_separate_attacks: bool,
	is_in_bounds: Callable,
	get_unit_at: Callable,
	is_tile_reserved: Callable,
	moves: Array[Vector2i],
	captures: Array[Vector2i]
) -> void:
	var max_dist: int = int(movement.get("max_distance", 7))
	for raw_dir in movement.get("directions", []):
		var step_dir := Vector2i(int(raw_dir[0]), int(raw_dir[1]) * y_sign)
		for dist in range(1, max_dist + 1):
			var candidate := origin + step_dir * dist
			if not bool(is_in_bounds.call(candidate)):
				break
			var occupant = get_unit_at.call(candidate)
			if occupant == null:
				if _is_reserved(is_tile_reserved, candidate):
					break
				moves.append(candidate)
			else:
				if occupant.team != unit_team and not has_separate_attacks:
					captures.append(candidate)
				break


static func _evaluate_offsets(
	origin: Vector2i,
	unit_team: int,
	y_sign: int,
	movement: Dictionary,
	has_separate_attacks: bool,
	is_in_bounds: Callable,
	get_unit_at: Callable,
	is_tile_reserved: Callable,
	moves: Array[Vector2i],
	captures: Array[Vector2i]
) -> void:
	for raw_offset in movement.get("offsets", []):
		var candidate := origin + Vector2i(int(raw_offset[0]), int(raw_offset[1]) * y_sign)
		if not bool(is_in_bounds.call(candidate)):
			continue
		var occupant = get_unit_at.call(candidate)
		if occupant == null:
			if not _is_reserved(is_tile_reserved, candidate):
				moves.append(candidate)
		elif occupant.team != unit_team and not has_separate_attacks:
			captures.append(candidate)


static func _evaluate_separate_attacks(
	origin: Vector2i,
	unit_team: int,
	y_sign: int,
	movement: Dictionary,
	is_in_bounds: Callable,
	get_unit_at: Callable,
	captures: Array[Vector2i]
) -> void:
	for raw_atk in movement.get("attack_offsets", []):
		var candidate := origin + Vector2i(int(raw_atk[0]), int(raw_atk[1]) * y_sign)
		if not bool(is_in_bounds.call(candidate)):
			continue
		var occupant = get_unit_at.call(candidate)
		if occupant != null and occupant.team != unit_team:
			captures.append(candidate)


static func _is_reserved(is_tile_reserved: Callable, tile: Vector2i) -> bool:
	return is_tile_reserved.is_valid() and bool(is_tile_reserved.call(tile))
