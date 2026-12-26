class_name CombatController
extends Node
## Thin coordinator for combat commands, wiring child components and CombatContext.
## Combat lifecycle events are published through CombatEventBridge onto EventBus.

@export_group("Scene References")
@export var state_machine: CombatStateMachine
@export var action_runner: CombatActionRunner
@export var turn_presenter: CombatTurnPresenter
@export var ai_executor: CombatAIExecutor
@export var event_bridge: CombatEventBridge

# Injected by Main through setup().
var board: Board

var session := CombatSessionState.new()
var queue := InitiativeQueue.new()

var _context: CombatContext
var _connected_selection_controller: BoardSelectionController
var _wired: bool = false


func _exit_tree() -> void:
	if _connected_selection_controller != null and is_instance_valid(_connected_selection_controller):
		if _connected_selection_controller.tile_deselected.is_connected(_on_board_tile_deselected):
			_connected_selection_controller.tile_deselected.disconnect(_on_board_tile_deselected)
	_connected_selection_controller = null
	_context = null


func setup(target_board: Board) -> void:
	if _wired and board == target_board:
		return
	board = target_board
	_resolve_fallback_nodes()
	if not _validate_wiring():
		return
	action_runner.setup(board, queue)
	turn_presenter.setup(board, session)
	ai_executor.setup(board, session, action_runner)
	_connect_signals()
	_context = CombatContext.new(self, board, session, queue, action_runner, turn_presenter, ai_executor, event_bridge)
	state_machine.setup(_context)
	_wired = true


func start_combat(stage_def: Dictionary = {}) -> bool:
	if not _wired or session.is_active or board == null or state_machine == null:
		return false
	session.configure_stage(stage_def)
	return state_machine.transition_to(&"Starting")


func end_and_reset() -> void:
	if not _wired:
		return
	var keep_auto_play := session.auto_play_enabled
	action_runner.clear_waiter()
	turn_presenter.end_turn_highlights()
	session.reset()
	session.auto_play_enabled = keep_auto_play
	queue.clear()
	action_runner.free_defeated_nodes()
	state_machine.transition_to(&"Inactive")
	event_bridge.emit_queue_updated([], null, 0, 0)


func pass_active_turn() -> bool:
	if not _wired or state_machine.current_state_name != &"PlayerTurn" or session.active_unit == null:
		return false
	event_bridge.emit_status("%s waits." % CombatActionRunner.format_unit(session.active_unit))
	_context.finish_current_turn()
	return state_machine.transition_to(&"NextTurn")


func execute_auto_player_action() -> void:
	if not _wired:
		return
	var unit := session.active_unit
	if state_machine.current_state_name != &"PlayerTurn" or unit == null or not unit.is_player():
		return
	var result := ai_executor.execute_action(unit, ai_executor.get_opposing_units(true))
	if not bool(result.get("dispatched", false)) or result.get("action", &"wait") == &"wait":
		pass_active_turn()
		return
	state_machine.transition_to(&"ResolvingAction", result)


func handle_tile_activation(tile: Vector2i) -> bool:
	if not _wired or not session.is_active:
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
	event_bridge.emit_status("Choose a green move tile, red capture tile, or Pass Turn for %s." % CombatActionRunner.format_unit(session.active_unit))
	return true


func _connect_signals() -> void:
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


func _on_status_emitted(message: String) -> void:
	event_bridge.emit_status(message)


func _on_board_tile_deselected() -> void:
	if state_machine.current_state_name == &"PlayerTurn":
		turn_presenter.restore_player_selection()


func _on_action_animation_done() -> void:
	if state_machine.current_state_name == &"ResolvingAction" and state_machine.current_state != null:
		state_machine.current_state.call("notify_animation_done")


func _on_damage_resolved(attacker: BaseUnit, defender: BaseUnit, amount: int, hp_after: int) -> void:
	event_bridge.emit_damage_dealt(attacker, defender, amount, hp_after)


func _on_unit_defeated(defender: BaseUnit, tile: Vector2i) -> void:
	event_bridge.emit_unit_defeated(defender, tile)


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
