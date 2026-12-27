class_name CombatPhaseWiring
extends RefCounted
## Resolves, validates, and connects/disconnects signals for CombatPhaseCoordinator.


static func resolve_fallbacks(coord: CombatPhaseCoordinator) -> void:
	if coord.round_state_machine == null:
		coord.round_state_machine = coord.get_node_or_null(^"Components/RoundStateMachine") as RoundStateMachine


static func validate(coord: CombatPhaseCoordinator) -> bool:
	var missing: Array[String] = []
	if coord.board == null: missing.append("Board")
	if coord.shop == null: missing.append("Shop")
	if coord.hud == null: missing.append("Hud")
	if coord.combat_controller == null: missing.append("CombatController")
	if coord.synergy_tracker == null: missing.append("SynergyTracker")
	if coord.stage_manager == null: missing.append("Stage")
	if coord.round_state_machine == null: missing.append("Components/RoundStateMachine")
	if missing.is_empty():
		return true
	push_error("CombatPhaseCoordinator missing required nodes: %s" % ", ".join(missing))
	return false


static func connect_signals(coord: CombatPhaseCoordinator, callbacks: Dictionary) -> void:
	_connect_once(coord.synergy_tracker.synergies_updated, callbacks["synergies_updated"])
	_connect_once(coord.stage_manager.stage_changed, callbacks["stage_changed"])
	if coord.combat_controller != null:
		_connect_once(coord.combat_controller.transform_choice_requested, callbacks["transform_requested"])
		_connect_once(coord.combat_controller.action_mode_changed, callbacks["action_mode_changed"])
		if coord.combat_controller.state_machine != null:
			_connect_once(coord.combat_controller.state_machine.state_changed, callbacks["combat_state_changed"])
	if coord.hud != null:
		_connect_once(coord.hud.fight_pressed, callbacks["fight_pressed"])
		_connect_once(coord.hud.pass_turn_pressed, callbacks["pass_turn_pressed"])
		_connect_once(coord.hud.ability_pressed, callbacks["ability_pressed"])
		_connect_once(coord.hud.auto_play_toggled, callbacks["auto_play_toggled"])
		_connect_once(coord.hud.transform_choice_selected, callbacks["transform_selected"])
		_connect_once(coord.hud.action_move_requested, callbacks["action_move"])
		_connect_once(coord.hud.action_attack_requested, callbacks["action_attack"])
		_connect_once(coord.hud.action_active_requested, callbacks["action_active"])
		_connect_once(coord.hud.action_pass_requested, callbacks["action_pass"])


static func sync_prep_hud(coord: CombatPhaseCoordinator, show_next_status: bool) -> void:
	if coord.hud == null:
		return
	if coord.hud.turn_queue_strip != null:
		coord.hud.turn_queue_strip.clear_queue()
	coord.hud.hide_transform_choice()
	coord.hud.hide_tactical_action_panel()
	coord.hud.set_synergies(coord.synergy_tracker.get_snapshot())
	coord.hud.set_stage_info(
		coord.stage_manager.get_current_stage(),
		coord.stage_manager.get_current_index(),
		coord.stage_manager.get_stage_count()
	)
	coord.hud.set_combat_ui_state("PREP", false)
	if show_next_status:
		var stage_def := coord.stage_manager.get_current_stage()
		coord.shop.set_status("Prep phase — next up: %s [%s]." % [
			str(stage_def.get("name", "")),
			str(stage_def.get("type", "regular")).to_upper(),
		])


static func _connect_once(sig: Signal, callback: Callable) -> void:
	if not sig.is_connected(callback):
		sig.connect(callback)


static func _disconnect_once(sig: Signal, callback: Callable) -> void:
	if sig.is_connected(callback):
		sig.disconnect(callback)


static func bind_signal_map(pairs: Array, bind: bool) -> void:
	for pair in pairs:
		var sig: Signal = pair[0]
		var cb: Callable = pair[1]
		if bind:
			_connect_once(sig, cb)
		else:
			_disconnect_once(sig, cb)
