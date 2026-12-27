class_name CombatPhaseActions
extends RefCounted
## Routes TacticalActionPanel requests, InputMap combat shortcuts, and combat
## state/queue updates into CombatController and Hud.


static func handle_unhandled_input(coord: CombatPhaseCoordinator, event: InputEvent) -> bool:
	if coord == null or coord.round_state_machine == null or coord.combat_controller == null:
		return false
	if coord.round_state_machine.current_state_name != &"Combat":
		return false
	if coord.combat_controller.state_machine == null or coord.combat_controller.state_machine.current_state_name != &"PlayerTurn":
		return false
	if _pressed(event, &"combat_action_move"):
		coord.combat_controller.set_action_mode(&"move")
		return true
	if _pressed(event, &"combat_action_attack"):
		coord.combat_controller.set_action_mode(&"attack")
		return true
	if _pressed(event, &"combat_action_active"):
		coord.combat_controller.toggle_active_ability_targeting()
		return true
	if _pressed(event, &"combat_action_pass"):
		coord.combat_controller.pass_active_turn()
		return true
	return false


static func sync_state_panel(coord: CombatPhaseCoordinator, current_state: StringName) -> void:
	if coord.hud == null or coord.combat_controller == null:
		return
	var in_combat := coord.round_state_machine != null and coord.round_state_machine.current_state_name == &"Combat"
	if in_combat and current_state == &"PlayerTurn":
		var unit := coord.combat_controller.session.active_unit
		if unit != null and is_instance_valid(unit) and unit.is_player():
			coord.hud.show_tactical_action_panel(unit, coord.combat_controller.queue.get_turn_number(), coord.combat_controller.get_player_action_state())
			return
	coord.hud.hide_tactical_action_panel()


static func refresh_on_queue_update(coord: CombatPhaseCoordinator, active_unit: Node, turn_number: int) -> void:
	if coord.hud == null or coord.combat_controller == null or coord.round_state_machine == null:
		return
	if coord.round_state_machine.current_state_name != &"Combat":
		return
	if coord.combat_controller.state_machine == null or coord.combat_controller.state_machine.current_state_name != &"PlayerTurn":
		return
	var unit := active_unit as BaseUnit
	if unit != null and is_instance_valid(unit) and unit.is_player():
		coord.hud.show_tactical_action_panel(unit, turn_number, coord.combat_controller.get_player_action_state())


static func refresh_mode_panel(coord: CombatPhaseCoordinator) -> void:
	if coord.hud == null or coord.combat_controller == null:
		return
	if coord.combat_controller.state_machine != null and coord.combat_controller.state_machine.current_state_name == &"PlayerTurn":
		coord.hud.update_tactical_action_panel(coord.combat_controller.get_player_action_state())


static func _pressed(event: InputEvent, action: StringName) -> bool:
	return InputMap.has_action(action) and event.is_action_pressed(action)
