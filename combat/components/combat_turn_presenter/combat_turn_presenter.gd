class_name CombatTurnPresenter
extends Node
## Owns turn selection, legal-action/heal/ability highlights, and player/enemy status prompts.

signal status_emitted(message: String)

var _board: Board
var _session: CombatSessionState


func setup(target_board: Board, session: CombatSessionState) -> void:
	_board = target_board
	_session = session


func begin_player_turn(unit: BaseUnit) -> void:
	if _board == null or _board.occupancy == null or _session == null:
		return
	_session.active_unit = unit
	_session.pending_ability = &""
	_session.action_mode = &"combined"
	var origin := _get_unit_tile(unit)
	var actions := MoveRuleEvaluator.evaluate(
		origin, unit.team, unit.is_player(), unit.get_movement_def(),
		_board.occupancy.is_in_bounds, _board.occupancy.get_unit_at,
		_board.occupancy.is_tile_reserved
	)
	_session.legal_moves = actions["moves"]
	if unit.stats_component != null and unit.stats_component.is_healer():
		_session.legal_captures.clear()
		_session.legal_heals = AbilityTargetFinder.get_heal_targets(
			unit, origin, _board.occupancy.is_in_bounds, _board.occupancy.get_unit_at
		)
	else:
		_session.legal_captures = actions["captures"]
		_session.legal_heals.clear()
	_session.legal_abilities.clear()

	unit.select()
	apply_action_mode_highlights(&"combined")
	var agility := unit.stats_component.agility if unit.stats_component != null else 0
	var pin_tag := " [PINNED]" if (unit.stats_component != null and unit.stats_component.status.is_pinned()) else ""
	var multi_info := AbilityTargetFinder.get_multi_target_attack_info(unit, origin, _board.occupancy.is_in_bounds, _board.occupancy.get_unit_at, _board.occupancy.is_tile_reserved)
	var extra := ""
	if not multi_info.is_empty():
		var m_def: Dictionary = multi_info["def"]
		extra = " (%s ready!)" % str(m_def.get("name", str(multi_info["id"]).capitalize())).to_upper()
	elif not _session.legal_heals.is_empty():
		extra = " (Heal allies in teal)"
	var prompt := "is blocked — Pass Turn." if (_session.legal_moves.is_empty() and _session.legal_captures.is_empty() and _session.legal_heals.is_empty()) else ("— pick action%s or Pass." % extra)
	status_emitted.emit("Your turn: %s (AGI %d)%s %s" % [CombatActionRunner.format_unit(unit), agility, pin_tag, prompt])


func apply_action_mode_highlights(mode: StringName) -> void:
	if _board == null or _board.highlighter == null or _session == null or _session.active_unit == null:
		return
	_session.action_mode = mode
	var origin := _get_unit_tile(_session.active_unit)
	var empty: Array[Vector2i] = []
	match mode:
		&"move":
			_board.highlighter.set_legal_actions(_session.legal_moves, empty, origin, empty, empty)
		&"attack":
			_board.highlighter.set_legal_actions(empty, _session.legal_captures, origin, _session.legal_heals, empty)
		&"active":
			_board.highlighter.set_legal_actions(empty, empty, origin, empty, _session.legal_abilities)
		_:
			_session.action_mode = &"combined"
			_board.highlighter.set_legal_actions(_session.legal_moves, _session.legal_captures, origin, _session.legal_heals, empty)


func show_ability_targets(ability_id: StringName, tiles: Array[Vector2i]) -> void:
	if _board == null or _session == null or _session.active_unit == null:
		return
	_session.pending_ability = ability_id
	_session.legal_abilities = tiles.duplicate()
	apply_action_mode_highlights(&"active")


func begin_enemy_turn(unit: BaseUnit) -> void:
	if _board == null or _session == null:
		return
	_session.active_unit = unit
	unit.select()
	if _board.highlighter != null:
		_board.highlighter.set_selected_tile(_get_unit_tile(unit))
	var agility := unit.stats_component.agility if unit.stats_component != null else 0
	status_emitted.emit("Enemy turn: %s (AGI %d)..." % [CombatActionRunner.format_unit(unit), agility])


func hide_deployment_highlight() -> void:
	if _board != null and _board.highlighter != null:
		_board.highlighter.set_deployment_visible(false)


func end_turn_highlights() -> void:
	if _session != null:
		_session.legal_moves.clear()
		_session.legal_captures.clear()
		_session.legal_heals.clear()
		_session.legal_abilities.clear()
		_session.pending_ability = &""
		_session.action_mode = &"combined"
		if _session.active_unit != null and is_instance_valid(_session.active_unit):
			_session.active_unit.deselect()
	if _board != null and _board.highlighter != null:
		_board.highlighter.clear_selection_highlights()


func restore_player_selection() -> void:
	if _session == null or _board == null:
		return
	var unit := _session.active_unit
	if unit == null or not is_instance_valid(unit):
		return
	_session.pending_ability = &""
	_session.legal_abilities.clear()
	unit.select()
	apply_action_mode_highlights(&"combined")


func _get_unit_tile(unit: BaseUnit) -> Vector2i:
	var committed = _board.occupancy.get_unit_tile(unit)
	return committed if committed is Vector2i else unit.grid_pos
