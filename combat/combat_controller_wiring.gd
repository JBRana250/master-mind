class_name CombatControllerWiring
extends RefCounted
## Resolves, validates, and connects CombatController child components.


static func resolve_fallbacks(controller: CombatController) -> void:
	if controller.state_machine == null:
		controller.state_machine = controller.get_node_or_null(^"Components/CombatStateMachine") as CombatStateMachine
	if controller.action_runner == null:
		controller.action_runner = controller.get_node_or_null(^"Components/CombatActionRunner") as CombatActionRunner
	if controller.turn_presenter == null:
		controller.turn_presenter = controller.get_node_or_null(^"Components/CombatTurnPresenter") as CombatTurnPresenter
	if controller.ai_executor == null:
		controller.ai_executor = controller.get_node_or_null(^"Components/CombatAIExecutor") as CombatAIExecutor
	if controller.event_bridge == null:
		controller.event_bridge = controller.get_node_or_null(^"Components/CombatEventBridge") as CombatEventBridge
	if controller.ability_resolver == null:
		controller.ability_resolver = controller.get_node_or_null(^"Components/AbilityResolver") as AbilityResolver


static func validate(controller: CombatController) -> bool:
	var missing: Array[String] = []
	if controller.board == null:
		missing.append("Board")
	else:
		if controller.board.occupancy == null: missing.append("Board/Occupancy")
		if controller.board.highlighter == null: missing.append("Board/Highlighter")
		if controller.board.selection_controller == null: missing.append("Board/SelectionController")
	if controller.state_machine == null: missing.append("Components/CombatStateMachine")
	if controller.action_runner == null: missing.append("Components/CombatActionRunner")
	if controller.turn_presenter == null: missing.append("Components/CombatTurnPresenter")
	if controller.ai_executor == null: missing.append("Components/CombatAIExecutor")
	if controller.event_bridge == null: missing.append("Components/CombatEventBridge")
	if controller.ability_resolver == null: missing.append("Components/AbilityResolver")
	if missing.is_empty():
		return true
	push_error("CombatController missing required nodes: %s" % ", ".join(missing))
	return false


static func connect_signals(controller: CombatController, callbacks: Dictionary) -> void:
	_connect_once(controller.action_runner.action_animation_done, callbacks["action_done"])
	_connect_once(controller.action_runner.damage_resolved, callbacks["damage"])
	_connect_once(controller.action_runner.unit_defeated, callbacks["runner_defeated"])
	_connect_once(controller.action_runner.status_reported, callbacks["status"])
	_connect_once(controller.ability_resolver.ability_triggered, callbacks["ability"])
	_connect_once(controller.ability_resolver.damage_resolved, callbacks["damage"])
	_connect_once(controller.ability_resolver.heal_resolved, callbacks["heal"])
	_connect_once(controller.ability_resolver.unit_defeated, callbacks["resolver_defeated"])
	_connect_once(controller.ability_resolver.status_reported, callbacks["status"])
	_connect_once(controller.ability_resolver.queue_update_requested, callbacks["queue_update"])
	_connect_once(controller.turn_presenter.status_emitted, callbacks["status"])


static func disconnect_selection(selection_controller: BoardSelectionController, callback: Callable) -> void:
	if selection_controller != null and is_instance_valid(selection_controller):
		if selection_controller.tile_deselected.is_connected(callback):
			selection_controller.tile_deselected.disconnect(callback)


static func build_active_ability_info(unit: BaseUnit) -> Dictionary:
	if unit == null or not unit.is_player() or unit.stats_component == null:
		return {}
	var active_entries := unit.stats_component.get_active_abilities()
	if active_entries.is_empty():
		return {}
	var entry: Dictionary = active_entries[0]
	var ab_id := str(entry["id"])
	var def: Dictionary = entry["def"]
	var cd := unit.stats_component.status.get_cooldown(ab_id)
	var base_cd := int(def.get("cooldown", 0))
	return {"id": StringName(ab_id), "name": str(def.get("name", ab_id.capitalize())), "cooldown": cd, "base_cooldown": base_cd, "ready": cd <= 0}


static func build_player_action_state(controller: CombatController) -> Dictionary:
	var unit := controller.session.active_unit
	var is_healer := unit != null and unit.stats_component != null and unit.stats_component.is_healer()
	var can_attack := (not controller.session.legal_heals.is_empty()) if is_healer else (not controller.session.legal_captures.is_empty())
	return {
		"can_move": not controller.session.legal_moves.is_empty(),
		"can_attack": can_attack,
		"is_healer": is_healer,
		"active_info": build_active_ability_info(unit),
		"selected_mode": controller.session.action_mode,
	}


static func toggle_action_mode(controller: CombatController, mode: StringName) -> bool:
	if controller.state_machine.current_state_name != &"PlayerTurn" or controller.session.active_unit == null:
		return false
	if mode == &"combined":
		controller.turn_presenter.restore_player_selection()
		controller.action_mode_changed.emit(&"combined")
		return true
	var state := build_player_action_state(controller)
	if mode == &"move" and not bool(state["can_move"]):
		controller.event_bridge.emit_status("No legal move tiles available.")
		return false
	if mode == &"attack" and not bool(state["can_attack"]):
		controller.event_bridge.emit_status("No valid %s targets available." % ("heal" if bool(state["is_healer"]) else "attack"))
		return false
	if controller.session.action_mode == mode:
		controller.turn_presenter.restore_player_selection()
		controller.action_mode_changed.emit(&"combined")
		return true
	controller.session.pending_ability = &""
	controller.session.legal_abilities.clear()
	controller.turn_presenter.apply_action_mode_highlights(mode)
	controller.action_mode_changed.emit(mode)
	return true


static func toggle_active_ability(controller: CombatController, context: CombatContext) -> bool:
	if controller.state_machine.current_state_name != &"PlayerTurn" or controller.session.active_unit == null:
		return false
	var info := build_active_ability_info(controller.session.active_unit)
	if info.is_empty() or not bool(info["ready"]):
		return false
	var ab_id: StringName = info["id"]
	if controller.session.pending_ability == ab_id:
		controller.turn_presenter.restore_player_selection()
		controller.action_mode_changed.emit(&"combined")
		return true
	var tiles := AbilityTargetFinder.get_active_ability_targets(
		controller.session.active_unit, String(ab_id), context.unit_tile(controller.session.active_unit), context.collect_units(),
		controller.board.occupancy.is_in_bounds, controller.board.occupancy.get_unit_at, controller.board.occupancy.get_unit_tile
	)
	if tiles.is_empty():
		controller.event_bridge.emit_status("No valid targets for %s." % str(info["name"]))
		return false
	controller.turn_presenter.show_ability_targets(ab_id, tiles)
	controller.action_mode_changed.emit(&"active")
	controller.event_bridge.emit_status("Select a violet tile for %s." % str(info["name"]))
	return true


static func dispatch_capture(
	controller: CombatController,
	context: CombatContext,
	unit: BaseUnit,
	tile: Vector2i
) -> void:
	var multi_info := AbilityTargetFinder.get_multi_target_attack_info(
		unit, context.unit_tile(unit), controller.board.occupancy.is_in_bounds,
		controller.board.occupancy.get_unit_at, controller.board.occupancy.is_tile_reserved
	)
	if not multi_info.is_empty():
		var multi_tiles: Array[Vector2i] = []
		var raw_multi: Variant = multi_info.get("tiles", [])
		if raw_multi is Array:
			multi_tiles.assign(raw_multi)
		controller.ability_resolver.execute_multi_target_attack(unit, str(multi_info["id"]), multi_tiles)
		context.finish_current_turn()
		controller.state_machine.transition_to(&"NextTurn")
		return
	controller.action_runner.dispatch_attack(unit, tile)
	controller.state_machine.transition_to(&"ResolvingAction", {"action": &"attack", "unit": unit, "target_tile": tile})


static func _connect_once(sig: Signal, callback: Callable) -> void:
	if not sig.is_connected(callback):
		sig.connect(callback)
