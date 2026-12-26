class_name CombatTurnPresenter
extends Node
## Owns turn selection, legal-action highlights, and player/enemy status prompts.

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
	var origin := _get_unit_tile(unit)
	var actions := MoveRuleEvaluator.evaluate(
		origin, unit.team, unit.is_player(), unit.get_movement_def(),
		_board.occupancy.is_in_bounds, _board.occupancy.get_unit_at,
		_board.occupancy.is_tile_reserved
	)
	_session.legal_moves = actions["moves"]
	_session.legal_captures = actions["captures"]
	unit.select()
	if _board.highlighter != null:
		_board.highlighter.set_legal_actions(_session.legal_moves, _session.legal_captures, origin)
	var agility := unit.stats_component.agility if unit.stats_component != null else 0
	var prompt := "is blocked — click Pass Turn." if _session.legal_moves.is_empty() and _session.legal_captures.is_empty() else "— pick move/capture or Pass Turn."
	status_emitted.emit("Your turn: %s (AGI %d) %s" % [CombatActionRunner.format_unit(unit), agility, prompt])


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
	unit.select()
	if _board.highlighter != null:
		_board.highlighter.set_legal_actions(
			_session.legal_moves, _session.legal_captures, _get_unit_tile(unit)
		)


func _get_unit_tile(unit: BaseUnit) -> Vector2i:
	var committed = _board.occupancy.get_unit_tile(unit)
	return committed if committed is Vector2i else unit.grid_pos
