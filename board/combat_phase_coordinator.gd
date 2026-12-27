class_name CombatPhaseCoordinator
extends Node
## Thin coordinator bridging RoundStateMachine, Shop, CombatController,
## SynergyTracker, StageManager, and HUD across Prep -> Combat -> Victory/Defeat -> NextStage.
## Wiring/validation lives in CombatPhaseWiring.

@export_group("Scene References")
@export var round_state_machine: RoundStateMachine

var board: Board
var shop: Shop
var shop_coordinator: ShopPhaseCoordinator
var combat_controller: CombatController
var synergy_tracker: SynergyTracker
var stage_manager: StageManager
var hud: Hud

var _phase: EventBus.Phase = EventBus.Phase.SHOP
var _player_snapshot: Array[Dictionary] = []
var _pending_prep_status: bool = false
var _initialized: bool = false


func setup(
	target_board: Board,
	target_shop: Shop,
	target_shop_coordinator: ShopPhaseCoordinator,
	target_combat_controller: CombatController,
	target_synergy_tracker: SynergyTracker,
	target_stage_manager: StageManager,
	target_hud: Hud
) -> void:
	board = target_board
	shop = target_shop
	shop_coordinator = target_shop_coordinator
	combat_controller = target_combat_controller
	synergy_tracker = target_synergy_tracker
	stage_manager = target_stage_manager
	hud = target_hud
	CombatPhaseWiring.resolve_fallbacks(self)
	if not CombatPhaseWiring.validate(self):
		return
	CombatPhaseWiring.bind_signal_map(_event_bus_pairs(), true)
	CombatPhaseWiring.connect_signals(self, {
		"synergies_updated": _on_synergies_updated, "stage_changed": _on_stage_changed,
		"fight_pressed": _on_fight_pressed, "pass_turn_pressed": _on_pass_turn_pressed,
		"ability_pressed": _on_ability_pressed, "auto_play_toggled": _on_auto_play_toggled,
		"transform_requested": _on_transform_choice_requested, "transform_selected": _on_transform_choice_selected,
		"action_mode_changed": _on_action_mode_changed, "combat_state_changed": _on_combat_state_changed,
		"action_move": _on_action_move, "action_attack": _on_action_attack,
		"action_active": _on_ability_pressed, "action_pass": _on_pass_turn_pressed,
	})
	synergy_tracker.setup(board)
	stage_manager.setup(board)
	round_state_machine.setup(self)
	_initialized = true

func _exit_tree() -> void:
	CombatPhaseWiring.bind_signal_map(_event_bus_pairs(), false)

func _event_bus_pairs() -> Array:
	return [
		[EventBus.turn_started, _on_turn_started],
		[EventBus.combat_ended, _on_combat_ended],
		[EventBus.combat_queue_updated, _on_combat_queue_updated],
	]

func _unhandled_input(event: InputEvent) -> void:
	if CombatPhaseActions.handle_unhandled_input(self, event): get_viewport().set_input_as_handled()

func _on_fight_pressed() -> void:
	match round_state_machine.current_state_name:
		&"Prep": round_state_machine.transition_to(&"Combat")
		&"Victory": round_state_machine.transition_to(&"NextStage", {"player_won": true})
		&"Defeat": round_state_machine.transition_to(&"NextStage", {"player_won": false})

func _on_pass_turn_pressed() -> void:
	if round_state_machine.current_state_name == &"Combat": combat_controller.pass_active_turn()

func _on_ability_pressed() -> void:
	if round_state_machine.current_state_name == &"Combat": combat_controller.toggle_active_ability_targeting()

func _on_auto_play_toggled(enabled: bool) -> void:
	if combat_controller != null:
		combat_controller.session.auto_play_enabled = enabled
		if enabled:
			if hud != null: hud.hide_transform_choice()
			combat_controller.resolve_transform_choice("")

func _on_action_move() -> void:
	if round_state_machine.current_state_name == &"Combat": combat_controller.set_action_mode(&"move")
func _on_action_attack() -> void:
	if round_state_machine.current_state_name == &"Combat": combat_controller.set_action_mode(&"attack")
func _on_action_mode_changed(_mode: StringName) -> void: CombatPhaseActions.refresh_mode_panel(self)
func _on_combat_state_changed(_prev: StringName, current: StringName) -> void: CombatPhaseActions.sync_state_panel(self, current)
func _on_combat_queue_updated(_up: Array, active: Node, _r: int, turn_num: int) -> void: CombatPhaseActions.refresh_on_queue_update(self, active, turn_num)
func _on_transform_choice_requested(ab_name: String, unit_label: String, choices: Array[String]) -> void:
	if hud != null: hud.show_transform_choice(ab_name, unit_label, choices)
func _on_transform_choice_selected(troop_id: String) -> void:
	if combat_controller != null: combat_controller.resolve_transform_choice(troop_id)


func _on_enter_prep() -> void:
	synergy_tracker.set_locked(false)
	synergy_tracker.recompute(true)
	if shop_coordinator != null:
		shop_coordinator.set_phase_locked(false)
	board.highlighter.set_deployment_visible(true)
	_set_phase(EventBus.Phase.SHOP, "Preparation")
	var show_status := _pending_prep_status and _initialized
	if show_status:
		_pending_prep_status = false
	CombatPhaseWiring.sync_prep_hud(self, show_status)


func _on_enter_combat() -> bool:
	var stage_def := stage_manager.get_current_stage()
	if stage_def.is_empty():
		return false
	_player_snapshot = RosterSnapshot.capture_player_units(board)
	if _player_snapshot.is_empty():
		return false
	synergy_tracker.set_locked(true)
	synergy_tracker.recompute(true)
	if shop_coordinator != null:
		shop_coordinator.set_phase_locked(true)
	board.selection_controller.set_tile_interceptor(combat_controller.handle_tile_activation)
	if not combat_controller.start_combat(stage_def):
		synergy_tracker.set_locked(false)
		if shop_coordinator != null:
			shop_coordinator.set_phase_locked(false)
		return false
	_set_phase(EventBus.Phase.COMBAT, "Combat")
	if hud != null:
		hud.set_combat_ui_state("COMBAT", false)
	return true


func _on_enter_victory(reward_gold: int) -> void:
	if reward_gold > 0 and shop != null and shop.economy != null: shop.economy.add_gold(reward_gold)
	var stage_def := stage_manager.get_current_stage()
	EventBus.stage_cleared.emit(str(stage_def.get("id", "")), str(stage_def.get("type", "regular")), reward_gold)
	_set_phase(EventBus.Phase.RESULT, "Victory")
	if hud != null:
		hud.hide_tactical_action_panel()
		hud.set_combat_ui_state("VICTORY", false, "Next Stage" if stage_manager.has_next_stage() else "New Run")

func _on_enter_defeat() -> void:
	_set_phase(EventBus.Phase.RESULT, "Defeat")
	if hud != null:
		hud.hide_tactical_action_panel()
		hud.set_combat_ui_state("DEFEAT", false, "Retry Stage")

func _on_enter_next_stage(player_won: bool) -> void:
	if hud != null:
		hud.hide_transform_choice()
		hud.hide_tactical_action_panel()
	board.deselect_current()
	combat_controller.end_and_reset()
	stage_manager.clear_enemies()
	RosterSnapshot.restore_player_units(board, _player_snapshot)
	if player_won:
		if stage_manager.has_next_stage():
			stage_manager.advance_stage()
		else:
			stage_manager.reset_to_first_stage()
	else:
		stage_manager.spawn_current_enemies()
	_pending_prep_status = true


func _on_turn_started(unit: Node, _turn_number: int) -> void:
	if hud != null and round_state_machine.current_state_name == &"Combat":
		var base_unit := unit as BaseUnit
		var is_p := base_unit != null and base_unit.is_player()
		hud.set_combat_ui_state("COMBAT", is_p)
		hud.set_active_ability_ui(combat_controller.get_active_ability_info() if is_p else {})

func _on_combat_ended(player_won: bool) -> void:
	if round_state_machine.current_state_name != &"Combat":
		return
	if player_won:
		round_state_machine.transition_to(&"Victory", {"reward_gold": combat_controller.session.reward_gold if combat_controller != null else 0})
	else:
		round_state_machine.transition_to(&"Defeat")

func _on_synergies_updated(snapshot: Array[Dictionary]) -> void:
	if hud != null: hud.set_synergies(snapshot)
	EventBus.synergies_updated.emit(snapshot)

func _on_stage_changed(stage_def: Dictionary, stage_index: int, total_stages: int) -> void:
	if hud != null: hud.set_stage_info(stage_def, stage_index, total_stages)
	EventBus.stage_changed.emit(str(stage_def.get("id", "")), str(stage_def.get("type", "regular")))

func _set_phase(next_phase: EventBus.Phase, label: String) -> void:
	var prev := _phase
	_phase = next_phase
	if hud != null: hud.set_phase_text(label)
	if _initialized and prev != _phase:
		EventBus.phase_changed.emit(prev, _phase)
