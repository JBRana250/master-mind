class_name CombatController
extends Node
## Thin coordinator for combat lifecycle commands and player turn input routing.
## Delegates wiring/validation to CombatControllerWiring and publishes events via CombatEventBridge.

signal transform_choice_requested(ability_name: String, unit_label: String, choices: Array[String])

@export_group("Scene References")
@export var state_machine: CombatStateMachine
@export var action_runner: CombatActionRunner
@export var turn_presenter: CombatTurnPresenter
@export var ai_executor: CombatAIExecutor
@export var event_bridge: CombatEventBridge
@export var ability_resolver: AbilityResolver

var board: Board
var session := CombatSessionState.new()
var queue := InitiativeQueue.new()

var _context: CombatContext
var _connected_selection_controller: BoardSelectionController
var _wired: bool = false


func _exit_tree() -> void:
	CombatControllerWiring.disconnect_selection(_connected_selection_controller, _on_board_tile_deselected)
	_connected_selection_controller = null
	_context = null


func setup(target_board: Board) -> void:
	if _wired and board == target_board:
		return
	board = target_board
	CombatControllerWiring.resolve_fallbacks(self)
	if not CombatControllerWiring.validate(self):
		return
	action_runner.setup(board, queue)
	turn_presenter.setup(board, session)
	ability_resolver.setup(board, queue, action_runner)
	ai_executor.setup(board, session, action_runner, ability_resolver)
	CombatControllerWiring.connect_signals(self, {
		"action_done": _on_action_animation_done,
		"damage": _on_damage_resolved,
		"heal": _on_heal_resolved,
		"ability": _on_ability_triggered,
		"runner_defeated": _on_unit_defeated,
		"resolver_defeated": _on_resolver_unit_defeated,
		"status": _on_status_emitted,
		"queue_update": _on_queue_update_requested,
	})
	_bind_selection_controller()
	_context = CombatContext.new(self, board, session, queue, action_runner, turn_presenter, ai_executor, event_bridge, ability_resolver)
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
	ability_resolver.clear_death_guards()
	action_runner.free_defeated_nodes()
	state_machine.transition_to(&"Inactive")
	event_bridge.emit_queue_updated([], null, 0, 0)


func pass_active_turn() -> bool:
	if not _wired or state_machine.current_state_name != &"PlayerTurn" or session.active_unit == null:
		return false
	event_bridge.emit_status("%s waits." % CombatActionRunner.format_unit(session.active_unit))
	_context.finish_current_turn()
	return state_machine.transition_to(&"NextTurn")


func get_active_ability_info() -> Dictionary:
	return CombatControllerWiring.build_active_ability_info(session.active_unit)


func toggle_active_ability_targeting() -> bool:
	if not _wired or state_machine.current_state_name != &"PlayerTurn" or session.active_unit == null:
		return false
	var info := get_active_ability_info()
	if info.is_empty() or not bool(info["ready"]):
		return false
	var ab_id: StringName = info["id"]
	if session.pending_ability == ab_id:
		session.pending_ability = &""
		session.legal_abilities.clear()
		turn_presenter.restore_player_selection()
		return true
	var tiles := AbilityTargetFinder.get_active_ability_targets(
		session.active_unit, String(ab_id), _context.unit_tile(session.active_unit), _context.collect_units(),
		board.occupancy.is_in_bounds, board.occupancy.get_unit_at, board.occupancy.get_unit_tile
	)
	if tiles.is_empty():
		event_bridge.emit_status("No valid targets for %s." % str(info["name"]))
		return false
	turn_presenter.show_ability_targets(ab_id, tiles)
	event_bridge.emit_status("Select a violet tile for %s." % str(info["name"]))
	return true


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
	if bool(result.get("instant", false)):
		_context.finish_current_turn()
		state_machine.transition_to(&"NextTurn")
		return
	state_machine.transition_to(&"ResolvingAction", result)


func handle_tile_activation(tile: Vector2i) -> bool:
	if not _wired or not session.is_active:
		return false
	if state_machine.current_state_name != &"PlayerTurn" or session.active_unit == null:
		return true
	var unit := session.active_unit
	if session.pending_ability != &"" and tile in session.legal_abilities:
		var target := board.occupancy.get_unit_at(tile)
		if target != null and ability_resolver.execute_active_ability(unit, String(session.pending_ability), target):
			_finish_instant_turn()
		return true
	if tile in session.legal_heals:
		if ability_resolver.execute_heal(unit, tile):
			_finish_instant_turn()
		return true
	if tile in session.legal_captures:
		CombatControllerWiring.dispatch_capture(self, _context, unit, tile)
		return true
	if tile in session.legal_moves:
		if action_runner.dispatch_move(unit, tile):
			state_machine.transition_to(&"ResolvingAction", {"action": &"move", "unit": unit, "target_tile": tile})
		return true
	event_bridge.emit_status("Choose a highlighted tile, Ability, or Pass Turn for %s." % CombatActionRunner.format_unit(unit))
	return true


func _finish_instant_turn() -> void:
	_context.finish_current_turn()
	state_machine.transition_to(&"NextTurn")


func _bind_selection_controller() -> void:
	if _connected_selection_controller != board.selection_controller:
		CombatControllerWiring.disconnect_selection(_connected_selection_controller, _on_board_tile_deselected)
		_connected_selection_controller = board.selection_controller
	if _connected_selection_controller != null and not _connected_selection_controller.tile_deselected.is_connected(_on_board_tile_deselected):
		_connected_selection_controller.tile_deselected.connect(_on_board_tile_deselected)


func _on_status_emitted(message: String) -> void: event_bridge.emit_status(message)
func _on_damage_resolved(a: BaseUnit, d: BaseUnit, amt: int, hp: int) -> void: event_bridge.emit_damage_dealt(a, d, amt, hp)
func _on_heal_resolved(h: BaseUnit, t: BaseUnit, amt: int, hp: int) -> void: event_bridge.emit_unit_healed(h, t, amt, hp)
func _on_ability_triggered(c: BaseUnit, id: String, t: BaseUnit, det: Dictionary) -> void: event_bridge.emit_ability_triggered(c, id, t, det)
func _on_resolver_unit_defeated(d: BaseUnit, tile: Vector2i, k: BaseUnit, is_s: bool) -> void: event_bridge.emit_unit_defeated(d, tile, k, is_s)
func _on_queue_update_requested() -> void:
	if _context != null: _context._emit_queue_update()

func _on_unit_defeated(d: BaseUnit, tile: Vector2i, k: BaseUnit, is_s: bool) -> void:
	event_bridge.emit_unit_defeated(d, tile, k, is_s)
	if ability_resolver != null: ability_resolver.handle_unit_defeated(d, tile, k, is_s)

func _on_board_tile_deselected() -> void:
	if state_machine.current_state_name == &"PlayerTurn": turn_presenter.restore_player_selection()

func resolve_transform_choice(troop_id: String) -> void:
	if state_machine != null and state_machine.current_state_name == &"ResolvingAction" and state_machine.current_state != null:
		state_machine.current_state.call("notify_transform_choice", troop_id)

func _on_action_animation_done() -> void:
	if state_machine.current_state_name == &"ResolvingAction" and state_machine.current_state != null:
		state_machine.current_state.call("notify_animation_done")
