class_name CombatContext
extends RefCounted
## Lightweight state-machine context holding combat component refs and transition/query glue.

var controller: CombatController
var board: Board
var session: CombatSessionState
var queue: InitiativeQueue
var action_runner: CombatActionRunner
var turn_presenter: CombatTurnPresenter
var ai_executor: CombatAIExecutor
var event_bridge: CombatEventBridge
var ability_resolver: AbilityResolver


func _init(
	p_controller: CombatController, p_board: Board,
	p_session: CombatSessionState, p_queue: InitiativeQueue,
	p_action_runner: CombatActionRunner, p_turn_presenter: CombatTurnPresenter,
	p_ai_executor: CombatAIExecutor, p_event_bridge: CombatEventBridge,
	p_ability_resolver: AbilityResolver = null
) -> void:
	controller = p_controller
	board = p_board
	session = p_session
	queue = p_queue
	action_runner = p_action_runner
	turn_presenter = p_turn_presenter
	ai_executor = p_ai_executor
	event_bridge = p_event_bridge
	ability_resolver = p_ability_resolver


func prepare_start() -> bool:
	var all_units := collect_units()
	if not session.has_both_sides(all_units):
		event_bridge.emit_status("Need at least 1 player and 1 enemy unit on the board to fight.")
		return false
	session.is_active = true
	session.clear_turn_actions()
	action_runner.clear_defeated_list()
	if ability_resolver != null:
		ability_resolver.clear_death_guards()
	for unit in all_units:
		if unit.stats_component != null:
			unit.stats_component.reset_hp_to_max()
	board.deselect_current()
	turn_presenter.hide_deployment_highlight()
	queue.setup(all_units)
	if ability_resolver != null:
		ability_resolver.apply_opening_synergy_effects(all_units)
	event_bridge.emit_combat_started(session.stage_id)
	_emit_queue_update()
	event_bridge.emit_status("Combat started (%s · %s)!" % [session.stage_id, session.stage_type.to_upper()])
	return true


func check_outcome() -> String:
	return session.get_combat_outcome(collect_units())


func advance_turn() -> BaseUnit:
	session.active_unit = queue.pop_next()
	if session.active_unit == null:
		return null
	if session.active_unit.stats_component != null:
		session.active_unit.stats_component.status.tick_turn()
		session.active_unit.stats_component.refresh_agility()
	if ability_resolver != null:
		ability_resolver.refresh_board_auras()
	_emit_queue_update()
	event_bridge.emit_turn_started(session.active_unit, queue.get_turn_number())
	return session.active_unit


func begin_player_turn(unit: BaseUnit) -> void:
	turn_presenter.begin_player_turn(unit)


func begin_enemy_turn(unit: BaseUnit) -> void:
	turn_presenter.begin_enemy_turn(unit)


func compute_enemy_action(unit: BaseUnit) -> Dictionary:
	var result := ai_executor.execute_action(unit, ai_executor.get_opposing_units(false))
	if not bool(result.get("dispatched", false)):
		event_bridge.emit_status("%s holds position." % CombatActionRunner.format_unit(unit))
	return result


func commit_action(attacker: BaseUnit, action_type: StringName, target_tile: Vector2i) -> bool:
	action_runner.resolve_action(attacker, action_type, target_tile)
	if attacker != null and is_instance_valid(attacker) and attacker.stats_component != null:
		attacker.stats_component.status.moved_last_turn = (action_type == &"move")
		if action_type == &"attack":
			attacker.stats_component.status.first_strike_ready = false
		if action_type == &"move" and ability_resolver != null:
			var pending := ability_resolver.find_pending_transform(attacker, "reach_back_rank", target_tile)
			if not pending.is_empty():
				var choices: Array[String] = []
				choices.assign(pending.get("choices", []))
				if attacker.is_player() and not session.auto_play_enabled and choices.size() > 1:
					var ab_def: Dictionary = pending["def"]
					var ab_name := str(ab_def.get("name", str(pending["ability_id"]).capitalize()))
					controller.transform_choice_requested.emit(ab_name, CombatActionRunner.format_unit(attacker), choices)
					event_bridge.emit_status("%s! Choose what %s transforms into." % [ab_name, CombatActionRunner.format_unit(attacker)])
					return true
				complete_transform_choice(attacker, target_tile, "")
				return false
	if ability_resolver != null:
		ability_resolver.refresh_board_auras()
	_emit_queue_update()
	return false


func complete_transform_choice(attacker: BaseUnit, target_tile: Vector2i, chosen_troop_id: String) -> void:
	if ability_resolver != null and attacker != null and is_instance_valid(attacker):
		var transformed := ability_resolver.try_transform_unit(attacker, "reach_back_rank", target_tile, chosen_troop_id)
		if transformed != null and session.active_unit == attacker:
			session.active_unit = transformed
	if ability_resolver != null:
		ability_resolver.refresh_board_auras()
	_emit_queue_update()


func finish_current_turn() -> void:
	turn_presenter.end_turn_highlights()
	var finished_unit := session.active_unit
	if finished_unit != null:
		event_bridge.emit_turn_ended(finished_unit, queue.get_turn_number())
	session.clear_turn_actions()
	_emit_queue_update()


func enter_ended(player_won: bool) -> void:
	session.is_active = false
	turn_presenter.end_turn_highlights()
	session.clear_turn_actions()
	queue.clear()
	_emit_queue_update()
	var reward := session.reward_gold if player_won else 0
	event_bridge.emit_status(("Victory! Earned +%dg — click Return to Shop." % reward) if player_won else "Defeat! Click Return to Shop to reorganize and retry.")
	event_bridge.emit_combat_ended(player_won)


func is_player_turn() -> bool:
	return session.is_active and session.active_unit != null and session.active_unit.is_player()


func collect_units() -> Array[BaseUnit]:
	return ai_executor.get_alive_board_units()


func unit_tile(unit: BaseUnit) -> Vector2i:
	var committed = board.occupancy.get_unit_tile(unit)
	return committed if committed is Vector2i else unit.grid_pos


func _emit_queue_update() -> void:
	event_bridge.emit_queue_updated(queue.get_upcoming(9), session.active_unit, queue.get_round_number(), queue.get_turn_number())
