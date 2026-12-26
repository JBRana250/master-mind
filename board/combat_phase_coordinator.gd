class_name CombatPhaseCoordinator
extends Node
## Thin coordinator bridging RoundStateMachine, Shop, CombatController,
## SynergyTracker, StageManager, HUD, and TurnQueueStrip.
## Drives Prep -> Combat -> Victory/Defeat -> NextStage -> Prep flow.

@export_group("Scene References")
@export var round_state_machine: RoundStateMachine

# Cross-system references, injected by Main through setup().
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
	_resolve_fallback_nodes()
	if not _validate_wiring():
		return
	_connect_signals()
	synergy_tracker.setup(board)
	stage_manager.setup(board)
	round_state_machine.setup(self)
	_initialized = true


func _on_fight_pressed() -> void:
	match round_state_machine.current_state_name:
		&"Prep":
			round_state_machine.transition_to(&"Combat")
		&"Victory":
			round_state_machine.transition_to(&"NextStage", {"player_won": true})
		&"Defeat":
			round_state_machine.transition_to(&"NextStage", {"player_won": false})

func _on_pass_turn_pressed() -> void:
	if round_state_machine.current_state_name == &"Combat":
		combat_controller.pass_active_turn()


func _exit_tree() -> void:
	_disconnect_signals()


func _on_auto_play_toggled(enabled: bool) -> void:
	if combat_controller != null:
		combat_controller.session.auto_play_enabled = enabled


func _on_enter_prep() -> void:
	synergy_tracker.set_locked(false)
	synergy_tracker.recompute(true)
	if shop_coordinator != null:
		shop_coordinator.set_phase_locked(false)
	board.highlighter.set_deployment_visible(true)
	_set_phase(EventBus.Phase.SHOP, "Preparation")

	if hud == null:
		return
	if hud.turn_queue_strip != null:
		hud.turn_queue_strip.clear_queue()
	hud.set_synergies(synergy_tracker.get_snapshot())
	hud.set_stage_info(
		stage_manager.get_current_stage(),
		stage_manager.get_current_index(),
		stage_manager.get_stage_count()
	)
	hud.set_combat_ui_state("PREP", false)
	#hud.set_counts(board.occupancy.get_player_units().size(), _get_bench_count(), _get_bench_cap())
	if _pending_prep_status and _initialized:
		_pending_prep_status = false
		var stage_def := stage_manager.get_current_stage()
		shop.set_status("Prep phase — next up: %s [%s]." % [
			str(stage_def.get("name", "")),
			str(stage_def.get("type", "regular")).to_upper(),
		])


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
	if reward_gold > 0 and shop != null and shop.economy != null:
		shop.economy.add_gold(reward_gold)

	var stage_def := stage_manager.get_current_stage()
	var stage_id := str(stage_def.get("id", ""))
	var stage_type := str(stage_def.get("type", "regular"))
	EventBus.stage_cleared.emit(stage_id, stage_type, reward_gold)

	_set_phase(EventBus.Phase.RESULT, "Victory")
	if hud == null:
		return
	if stage_manager.has_next_stage():
		hud.set_combat_ui_state("VICTORY", false, "Next Stage")
	else:
		hud.set_combat_ui_state("VICTORY", false, "New Run")


func _on_enter_defeat() -> void:
	_set_phase(EventBus.Phase.RESULT, "Defeat")
	if hud != null:
		hud.set_combat_ui_state("DEFEAT", false, "Retry Stage")


func _on_enter_next_stage(player_won: bool) -> void:
	board.deselect_current()
	combat_controller.end_and_reset()
	# Surviving enemies may stand on the squad's start tiles; remove them first.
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
		hud.set_combat_ui_state("COMBAT", base_unit != null and base_unit.is_player())


func _on_combat_ended(player_won: bool) -> void:
	if round_state_machine.current_state_name != &"Combat":
		return
	if player_won:
		var reward := combat_controller.session.reward_gold if combat_controller != null else 0
		round_state_machine.transition_to(&"Victory", {"reward_gold": reward})
	else:
		round_state_machine.transition_to(&"Defeat")


func _on_synergies_updated(snapshot: Array[Dictionary]) -> void:
	if hud != null:
		hud.set_synergies(snapshot)
	EventBus.synergies_updated.emit(snapshot)


func _on_stage_changed(stage_def: Dictionary, stage_index: int, total_stages: int) -> void:
	if hud != null:
		hud.set_stage_info(stage_def, stage_index, total_stages)
	EventBus.stage_changed.emit(str(stage_def.get("id", "")), str(stage_def.get("type", "regular")))


func _set_phase(next_phase: EventBus.Phase, label: String) -> void:
	var prev := _phase
	_phase = next_phase
	if hud != null:
		hud.set_phase_text(label)
	if not _initialized or prev == _phase:
		return
	EventBus.phase_changed.emit(prev, _phase)


func _connect_signals() -> void:
	if not EventBus.turn_started.is_connected(_on_turn_started):
		EventBus.turn_started.connect(_on_turn_started)
	if not EventBus.combat_ended.is_connected(_on_combat_ended):
		EventBus.combat_ended.connect(_on_combat_ended)
	if not synergy_tracker.synergies_updated.is_connected(_on_synergies_updated):
		synergy_tracker.synergies_updated.connect(_on_synergies_updated)
	if not stage_manager.stage_changed.is_connected(_on_stage_changed):
		stage_manager.stage_changed.connect(_on_stage_changed)
	if hud != null:
		if not hud.fight_pressed.is_connected(_on_fight_pressed):
			hud.fight_pressed.connect(_on_fight_pressed)
		if not hud.pass_turn_pressed.is_connected(_on_pass_turn_pressed):
			hud.pass_turn_pressed.connect(_on_pass_turn_pressed)
		if not hud.auto_play_toggled.is_connected(_on_auto_play_toggled):
			hud.auto_play_toggled.connect(_on_auto_play_toggled)


func _disconnect_signals() -> void:
	if EventBus.turn_started.is_connected(_on_turn_started):
		EventBus.turn_started.disconnect(_on_turn_started)
	if EventBus.combat_ended.is_connected(_on_combat_ended):
		EventBus.combat_ended.disconnect(_on_combat_ended)


func _resolve_fallback_nodes() -> void:
	if round_state_machine == null:
		round_state_machine = get_node_or_null(^"Components/RoundStateMachine") as RoundStateMachine


func _validate_wiring() -> bool:
	var missing: Array[String] = []
	if board == null:
		missing.append("Board")
	if shop == null:
		missing.append("Shop")
	if hud == null:
		missing.append("Hud")
	if combat_controller == null:
		missing.append("CombatController")
	if synergy_tracker == null:
		missing.append("SynergyTracker")
	if stage_manager == null:
		missing.append("Stage")
	if round_state_machine == null:
		missing.append("Components/RoundStateMachine")
	if missing.is_empty():
		return true
	push_error("CombatPhaseCoordinator missing required nodes: %s" % ", ".join(missing))
	return false
