class_name CombatPhaseCoordinator
extends Node
## Thin coordinator bridging RoundStateMachine, Shop, CombatController,
## SynergyTracker, StageManager, HUD, and TurnQueueStrip.
## Drives Prep -> Combat -> Victory/Defeat -> NextStage -> Prep flow.

@export_group("Scene References")
@export var board: Board
@export var shop: Shop
@export var shop_coordinator: ShopPhaseCoordinator
@export var combat_controller: CombatController
@export var synergy_tracker: SynergyTracker
@export var stage_manager: StageManager
@export var round_state_machine: RoundStateMachine
@export var hud: Hud
@export var turn_queue_strip: TurnQueueStrip

var _phase: EventBus.Phase = EventBus.Phase.SHOP
var _player_snapshot: Array[Dictionary] = []
var _pending_prep_status: bool = false
var _initialized: bool = false


func _ready() -> void:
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


func _on_cycle_stage_pressed() -> void:
	if round_state_machine.current_state_name != &"Prep":
		return
	var stage_def := stage_manager.cycle_stage()
	if hud != null and not stage_def.is_empty():
		hud.set_status("Loaded stage: %s [%s] — reward %dg." % [
			str(stage_def.get("name", "")),
			str(stage_def.get("type", "regular")).to_upper(),
			int(stage_def.get("gold_reward", 0)),
		])


func _on_pass_turn_pressed() -> void:
	if round_state_machine.current_state_name == &"Combat":
		combat_controller.pass_active_turn()


func _on_enter_prep() -> void:
	synergy_tracker.set_locked(false)
	synergy_tracker.recompute(true)
	if shop_coordinator != null:
		shop_coordinator.set_phase_locked(false)
	board.highlighter.set_deployment_visible(true)
	_set_phase(EventBus.Phase.SHOP, "PREP")

	if turn_queue_strip != null:
		turn_queue_strip.clear_queue()
	if hud == null:
		return
	hud.set_synergies(synergy_tracker.get_snapshot())
	hud.set_stage_info(
		stage_manager.get_current_stage(),
		stage_manager.get_current_index(),
		stage_manager.get_stage_count()
	)
	hud.set_combat_ui_state("PREP", false)
	hud.set_counts(board.occupancy.get_player_units().size(), _get_bench_count(), _get_bench_cap())
	if _pending_prep_status and _initialized:
		_pending_prep_status = false
		var stage_def := stage_manager.get_current_stage()
		hud.set_status("Prep phase — next up: %s [%s]." % [
			str(stage_def.get("name", "")),
			str(stage_def.get("type", "regular")).to_upper(),
		])


func _on_enter_combat() -> bool:
	var stage_def := stage_manager.get_current_stage()
	if stage_def.is_empty():
		_set_status("No stage definitions loaded.")
		return false

	_player_snapshot = RosterSnapshot.capture_player_units(board)
	if _player_snapshot.is_empty():
		_set_status("Deploy at least 1 player unit on the board before starting combat.")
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

	_set_phase(EventBus.Phase.COMBAT, "COMBAT")
	if hud != null:
		hud.set_combat_ui_state("COMBAT", false)
	return true


func _on_enter_victory(reward_gold: int) -> void:
	if reward_gold > 0 and shop != null and shop.economy != null:
		shop.economy.add_gold(reward_gold)

	var stage_def := stage_manager.get_current_stage()
	var stage_id := str(stage_def.get("id", ""))
	var stage_type := str(stage_def.get("type", "regular"))
	var bus := get_node_or_null(^"/root/EventBus")
	if bus != null:
		bus.emit_signal("stage_cleared", stage_id, stage_type, reward_gold)

	_set_phase(EventBus.Phase.RESULT, "VICTORY")
	if hud == null:
		return
	if stage_manager.has_next_stage():
		hud.set_combat_ui_state("VICTORY", false, "Next Stage")
		hud.set_status("Victory! +%dg reward. Click Next Stage to continue." % reward_gold)
	else:
		hud.set_combat_ui_state("VICTORY", false, "New Run")
		hud.set_status("Boss defeated! Run cleared (+%dg). Click New Run to restart." % reward_gold)


func _on_enter_defeat() -> void:
	_set_phase(EventBus.Phase.RESULT, "DEFEAT")
	if hud != null:
		hud.set_combat_ui_state("DEFEAT", false, "Retry Stage")
		hud.set_status("Defeat! Click Retry Stage to replay this encounter.")


func _on_enter_next_stage(player_won: bool) -> void:
	combat_controller.end_and_reset()
	RosterSnapshot.restore_player_units(board, _player_snapshot)
	if player_won:
		if stage_manager.has_next_stage():
			stage_manager.advance_stage()
		else:
			stage_manager.reset_to_first_stage()
	else:
		stage_manager.spawn_current_enemies()
	_pending_prep_status = true


func _on_turn_started(unit: BaseUnit, _turn_number: int, _round_number: int) -> void:
	if hud != null and round_state_machine.current_state_name == &"Combat":
		hud.set_combat_ui_state("COMBAT", unit != null and unit.is_player())


func _on_combat_ended(player_won: bool, reward_gold: int) -> void:
	if player_won:
		round_state_machine.transition_to(&"Victory", {"reward_gold": reward_gold})
	else:
		round_state_machine.transition_to(&"Defeat")


func _on_synergies_updated(snapshot: Array[Dictionary]) -> void:
	if hud != null:
		hud.set_synergies(snapshot)
	var bus := get_node_or_null(^"/root/EventBus")
	if bus != null:
		bus.emit_signal("synergies_updated", snapshot)


func _on_stage_changed(stage_def: Dictionary, stage_index: int, total_stages: int) -> void:
	if hud != null:
		hud.set_stage_info(stage_def, stage_index, total_stages)
	var bus := get_node_or_null(^"/root/EventBus")
	if bus != null:
		bus.emit_signal("stage_changed", str(stage_def.get("id", "")), str(stage_def.get("type", "regular")))


func _on_queue_updated(upcoming: Array, active_unit: BaseUnit, round_num: int, turn_num: int) -> void:
	if turn_queue_strip != null:
		turn_queue_strip.update_queue(upcoming, active_unit, round_num, turn_num)


func _set_phase(next_phase: EventBus.Phase, label: String) -> void:
	var prev := _phase
	_phase = next_phase
	if hud != null:
		hud.set_phase_text(label)
	if not _initialized or prev == _phase:
		return
	var bus := get_node_or_null(^"/root/EventBus")
	if bus != null:
		bus.emit_signal("phase_changed", prev, _phase)


func _set_status(msg: String) -> void:
	if hud != null:
		hud.set_status(msg)


func _get_bench_count() -> int:
	return shop_coordinator.bench.occupancy.get_occupied_count() if shop_coordinator != null and shop_coordinator.bench != null else 0


func _get_bench_cap() -> int:
	return shop_coordinator.bench.occupancy.get_slot_count() if shop_coordinator != null and shop_coordinator.bench != null else 8


func _connect_signals() -> void:
	combat_controller.turn_started.connect(_on_turn_started)
	combat_controller.combat_ended.connect(_on_combat_ended)
	combat_controller.queue_updated.connect(_on_queue_updated)
	combat_controller.status_changed.connect(_set_status)
	synergy_tracker.synergies_updated.connect(_on_synergies_updated)
	stage_manager.stage_changed.connect(_on_stage_changed)
	if hud != null:
		hud.fight_pressed.connect(_on_fight_pressed)
		hud.cycle_stage_pressed.connect(_on_cycle_stage_pressed)
		hud.pass_turn_pressed.connect(_on_pass_turn_pressed)


func _resolve_fallback_nodes() -> void:
	if board == null:
		board = get_parent() as Board
	if shop == null and board != null:
		shop = board.get_node_or_null(^"Shop") as Shop
	if shop_coordinator == null and board != null:
		shop_coordinator = board.get_node_or_null(^"ShopPhaseCoordinator") as ShopPhaseCoordinator
	if combat_controller == null and board != null:
		combat_controller = board.get_node_or_null(^"CombatController") as CombatController
	if synergy_tracker == null and board != null:
		synergy_tracker = board.get_node_or_null(^"SynergyTracker") as SynergyTracker
	if stage_manager == null and board != null:
		stage_manager = board.get_node_or_null(^"Stage") as StageManager
	if round_state_machine == null:
		round_state_machine = get_node_or_null(^"Components/RoundStateMachine") as RoundStateMachine
	if hud == null and board != null:
		hud = board.get_node_or_null(^"UILayer/Hud") as Hud
	if turn_queue_strip == null and board != null:
		turn_queue_strip = board.get_node_or_null(^"UILayer/TurnQueueStrip") as TurnQueueStrip


func _validate_wiring() -> bool:
	var missing: Array[String] = []
	if board == null:
		missing.append("Board")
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
