class_name CombatAIExecutor
extends Node
## Plans and dispatches both enemy and optional player-auto combat actions,
## including generic JSON-defined active and multi-target abilities.

var _board: Board
var _session: CombatSessionState
var _action_runner: CombatActionRunner
var _ability_resolver: AbilityResolver


func setup(target_board: Board, session: CombatSessionState, action_runner: CombatActionRunner, ability_resolver: AbilityResolver = null) -> void:
	_board = target_board
	_session = session
	_action_runner = action_runner
	_ability_resolver = ability_resolver


func execute_action(unit: BaseUnit, opponents: Array[BaseUnit]) -> Dictionary:
	var origin := _get_unit_tile(unit)
	var all_units := get_alive_board_units()
	var decision := EnemyAI.choose_action(
		unit, origin, _session.stage_type, opponents,
		_board.occupancy.is_in_bounds, _board.occupancy.get_unit_at,
		_board.occupancy.is_tile_reserved, all_units
	)
	var requested_action: StringName = decision.get("action", &"wait")
	var target_tile: Vector2i = decision.get("target_tile", origin)
	var target_unit := decision.get("target_unit", null) as BaseUnit
	var ability_id := str(decision.get("ability_id", ""))
	var dispatched := false
	var instant := false

	match requested_action:
		&"attack":
			var defender := _board.occupancy.get_unit_at(target_tile) as BaseUnit
			if defender != null and is_instance_valid(defender):
				_action_runner.dispatch_attack(unit, target_tile)
				dispatched = true
		&"move":
			dispatched = _action_runner.dispatch_move(unit, target_tile)
		&"heal":
			if _ability_resolver != null:
				dispatched = _ability_resolver.execute_heal(unit, target_tile)
				instant = true
		&"multi_target_attack":
			if _ability_resolver != null and not ability_id.is_empty():
				var tiles: Array[Vector2i] = []
				var raw_tiles: Variant = decision.get("target_tiles", [])
				if raw_tiles is Array:
					tiles.assign(raw_tiles)
				dispatched = _ability_resolver.execute_multi_target_attack(unit, ability_id, tiles)
				instant = true
		&"active_ability":
			if _ability_resolver != null and not ability_id.is_empty() and target_unit != null:
				dispatched = _ability_resolver.execute_active_ability(unit, ability_id, target_unit)
				instant = true
		_:
			dispatched = false
	return {
		"action": requested_action if dispatched else &"wait",
		"requested_action": requested_action,
		"target_tile": target_tile,
		"unit": unit,
		"dispatched": dispatched,
		"instant": instant,
	}


func get_alive_board_units() -> Array[BaseUnit]:
	var alive: Array[BaseUnit] = []
	if _board == null or _board.occupancy == null:
		return alive
	for unit in _board.occupancy.get_all_units():
		if unit != null and is_instance_valid(unit) and unit.stats_component != null and unit.stats_component.is_alive():
			alive.append(unit)
	return alive


func get_opposing_units(for_player_unit: bool) -> Array[BaseUnit]:
	var opponents: Array[BaseUnit] = []
	for unit in get_alive_board_units():
		if unit.is_player() != for_player_unit:
			opponents.append(unit)
	return opponents


func _get_unit_tile(unit: BaseUnit) -> Vector2i:
	var committed = _board.occupancy.get_unit_tile(unit)
	return committed if committed is Vector2i else unit.grid_pos
