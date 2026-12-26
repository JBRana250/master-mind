class_name CombatController
extends Node
## Coordinates combat state transitions and delegates focused work to child components.

signal combat_started(stage_id: String)
signal combat_ended(player_won: bool, reward_gold: int)
signal turn_started(unit: BaseUnit, turn_number: int, round_number: int)
signal turn_ended(unit: BaseUnit, turn_number: int)
signal queue_updated(upcoming: Array[BaseUnit], active_unit: BaseUnit, round_number: int, turn_number: int)
signal damage_dealt(attacker: BaseUnit, defender: BaseUnit, amount: int, remaining_hp: int)
signal unit_defeated_in_combat(unit: BaseUnit, tile: Vector2i)
signal status_changed(message: String)
signal combat_state_changed(previous: StringName, current: StringName)

@export_group("Scene References")
@export var state_machine: CombatStateMachine
@export var action_runner: CombatActionRunner
@export var turn_presenter: CombatTurnPresenter
@export var ai_executor: CombatAIExecutor
@export var event_bridge: CombatEventBridge

# Injected by Main through setup().
var board: Board

var session := CombatSessionState.new()
var _queue := InitiativeQueue.new()
var _connected_selection_controller: BoardSelectionController


func setup(target_board: Board) -> void:
	board = target_board
	_resolve_fallback_nodes()
	if not _validate_wiring():
		return
	action_runner.setup(board, _queue)
	turn_presenter.setup(board, session)
	ai_executor.setup(board, session, action_runner)
	_connect_signals()
	state_machine.setup(self)


func is_combat_active() -> bool:
	return session.is_active


func set_auto_play_enabled(enabled: bool) -> void:
	session.auto_play_enabled = enabled


func is_auto_play_enabled() -> bool:
	return session.auto_play_enabled


func execute_auto_player_action() -> void:
	var unit := session.active_unit
	if state_machine.current_state_name != &"PlayerTurn" or unit == null or not unit.is_player():
		return
	var result := ai_executor.execute_action(unit, ai_executor.get_opposing_units(true))
	if not bool(result.get("dispatched", false)) or result.get("action", &"wait") == &"wait":
		pass_active_turn()
		return
	state_machine.transition_to(&"ResolvingAction", result)


func start_combat(stage_def: Dictionary = {}) -> bool:
	if session.is_active or board == null or state_machine == null:
		return false
	session.configure_stage(stage_def)
	return state_machine.transition_to(&"Starting")


func end_and_reset() -> void:
	var keep_auto_play := session.auto_play_enabled
	action_runner.clear_waiter()
	turn_presenter.end_turn_highlights()
	session.reset()
	session.auto_play_enabled = keep_auto_play
	_queue.clear()
	action_runner.free_defeated_nodes()
	state_machine.transition_to(&"Inactive")
	queue_updated.emit([], null, 0, 0)


func pass_active_turn() -> bool:
	if state_machine.current_state_name != &"PlayerTurn" or session.active_unit == null:
		return false
	status_changed.emit("%s waits." % CombatActionRunner.format_unit(session.active_unit))
	_finish_current_turn()
	return state_machine.transition_to(&"NextTurn")


func handle_tile_activation(tile: Vector2i) -> bool:
	if not session.is_active:
		return false
	if state_machine.current_state_name != &"PlayerTurn" or session.active_unit == null:
		return true
	if tile in session.legal_captures:
		action_runner.dispatch_attack(session.active_unit, tile)
		state_machine.transition_to(&"ResolvingAction", {
			"action": &"attack", "unit": session.active_unit, "target_tile": tile
		})
		return true
	if tile in session.legal_moves:
		if not action_runner.dispatch_move(session.active_unit, tile):
			return true
		state_machine.transition_to(&"ResolvingAction", {
			"action": &"move", "unit": session.active_unit, "target_tile": tile
		})
		return true
	status_changed.emit("Choose a green move tile, red capture tile, or Pass Turn for %s." % CombatActionRunner.format_unit(session.active_unit))
	return true


## --- State callbacks invoked by CombatStateMachine child states ---

func _on_enter_inactive() -> void:
	session.is_active = false
	turn_presenter.end_turn_highlights()
	session.clear_turn_actions()


func _prepare_combat_start() -> bool:
	var all_units := ai_executor.get_alive_board_units()
	if not session.has_both_sides(all_units):
		status_changed.emit("Need at least 1 player and 1 enemy unit on the board to fight.")
		return false
	session.is_active = true
	session.clear_turn_actions()
	action_runner.clear_defeated_list()
	board.deselect_current()
	turn_presenter.hide_deployment_highlight()
	_queue.setup(all_units)
	combat_started.emit(session.stage_id)
	event_bridge.emit_combat_started(session.stage_id)
	_emit_queue_update()
	status_changed.emit("Combat started (%s · %s)!" % [session.stage_id, session.stage_type.to_upper()])
	return true


func _check_combat_outcome() -> String:
	return session.get_combat_outcome(ai_executor.get_alive_board_units())

func _advance_to_next_turn() -> BaseUnit:
	session.active_unit = _queue.pop_next()
	if session.active_unit == null:
		return null
	_emit_queue_update()
	turn_started.emit(session.active_unit, _queue.get_turn_number(), _queue.get_round_number())
	event_bridge.emit_turn_started(session.active_unit, _queue.get_turn_number())
	return session.active_unit


func _begin_player_turn(unit: BaseUnit) -> void:
	turn_presenter.begin_player_turn(unit)


func _end_player_turn_highlights() -> void:
	turn_presenter.end_turn_highlights()


func _begin_enemy_turn(unit: BaseUnit) -> void:
	turn_presenter.begin_enemy_turn(unit)


func _compute_and_execute_enemy_action(unit: BaseUnit) -> Dictionary:
	var result := ai_executor.execute_action(unit, ai_executor.get_opposing_units(false))
	if not bool(result.get("dispatched", false)):
		status_changed.emit("%s holds position." % CombatActionRunner.format_unit(unit))
	return result


func _register_action_waiter(unit: BaseUnit, action_type: StringName, _target_tile: Vector2i) -> void:
	action_runner.register_waiter(unit, action_type)


func _resolve_completed_action(attacker: BaseUnit, action_type: StringName, target_tile: Vector2i) -> void:
	action_runner.resolve_action(attacker, action_type, target_tile)
	_emit_queue_update()


func _finish_current_turn() -> void:
	turn_presenter.end_turn_highlights()
	var finished_unit := session.active_unit
	if finished_unit != null:
		turn_ended.emit(finished_unit, _queue.get_turn_number())
		event_bridge.emit_turn_ended(finished_unit, _queue.get_turn_number())
	session.clear_turn_actions()
	_emit_queue_update()


func _on_enter_ended(player_won: bool) -> void:
	session.is_active = false
	turn_presenter.end_turn_highlights()
	session.clear_turn_actions()
	_queue.clear()
	_emit_queue_update()
	var reward := session.reward_gold if player_won else 0
	status_changed.emit(("Victory! Earned +%dg — click Return to Shop." % reward) if player_won else "Defeat! Click Return to Shop to reorganize and retry.")
	combat_ended.emit(player_won, reward)
	event_bridge.emit_combat_ended(player_won)


func _connect_signals() -> void:
	if not state_machine.state_changed.is_connected(_on_state_changed):
		state_machine.state_changed.connect(_on_state_changed)
	if not action_runner.action_animation_done.is_connected(_on_action_animation_done):
		action_runner.action_animation_done.connect(_on_action_animation_done)
	if not action_runner.damage_resolved.is_connected(_on_damage_resolved):
		action_runner.damage_resolved.connect(_on_damage_resolved)
	if not action_runner.unit_defeated.is_connected(_on_unit_defeated):
		action_runner.unit_defeated.connect(_on_unit_defeated)
	if not action_runner.status_reported.is_connected(_on_status_emitted):
		action_runner.status_reported.connect(_on_status_emitted)
	if not turn_presenter.status_emitted.is_connected(_on_status_emitted):
		turn_presenter.status_emitted.connect(_on_status_emitted)
	if _connected_selection_controller != board.selection_controller:
		if _connected_selection_controller != null and is_instance_valid(_connected_selection_controller):
			if _connected_selection_controller.tile_deselected.is_connected(_on_board_tile_deselected):
				_connected_selection_controller.tile_deselected.disconnect(_on_board_tile_deselected)
		_connected_selection_controller = board.selection_controller
	if _connected_selection_controller != null and not _connected_selection_controller.tile_deselected.is_connected(_on_board_tile_deselected):
		_connected_selection_controller.tile_deselected.connect(_on_board_tile_deselected)


func _on_state_changed(previous: StringName, current: StringName) -> void:
	combat_state_changed.emit(previous, current)


func _on_status_emitted(message: String) -> void:
	status_changed.emit(message)


func _on_board_tile_deselected() -> void:
	if state_machine.current_state_name == &"PlayerTurn":
		turn_presenter.restore_player_selection()


func _on_action_animation_done() -> void:
	if state_machine.current_state_name == &"ResolvingAction" and state_machine.current_state != null:
		state_machine.current_state.call("notify_animation_done")


func _on_damage_resolved(attacker: BaseUnit, defender: BaseUnit, amount: int, hp_after: int) -> void:
	damage_dealt.emit(attacker, defender, amount, hp_after)
	event_bridge.emit_damage_dealt(attacker, defender, amount, hp_after)


func _on_unit_defeated(defender: BaseUnit, tile: Vector2i) -> void:
	unit_defeated_in_combat.emit(defender, tile)
	event_bridge.emit_unit_defeated(defender, tile)


func _emit_queue_update() -> void:
	queue_updated.emit(_queue.get_upcoming(9), session.active_unit, _queue.get_round_number(), _queue.get_turn_number())


func _resolve_fallback_nodes() -> void:
	if state_machine == null: state_machine = get_node_or_null(^"Components/CombatStateMachine") as CombatStateMachine
	if action_runner == null: action_runner = get_node_or_null(^"Components/CombatActionRunner") as CombatActionRunner
	if turn_presenter == null: turn_presenter = get_node_or_null(^"Components/CombatTurnPresenter") as CombatTurnPresenter
	if ai_executor == null: ai_executor = get_node_or_null(^"Components/CombatAIExecutor") as CombatAIExecutor
	if event_bridge == null: event_bridge = get_node_or_null(^"Components/CombatEventBridge") as CombatEventBridge


func _validate_wiring() -> bool:
	var missing: Array[String] = []
	if board == null: missing.append("Board")
	else:
		if board.occupancy == null: missing.append("Board/Occupancy")
		if board.highlighter == null: missing.append("Board/Highlighter")
		if board.selection_controller == null: missing.append("Board/SelectionController")
	if state_machine == null: missing.append("Components/CombatStateMachine")
	if action_runner == null: missing.append("Components/CombatActionRunner")
	if turn_presenter == null: missing.append("Components/CombatTurnPresenter")
	if ai_executor == null: missing.append("Components/CombatAIExecutor")
	if event_bridge == null: missing.append("Components/CombatEventBridge")
	if missing.is_empty(): return true
	push_error("CombatController missing required nodes: %s" % ", ".join(missing))
	return false
