class_name ShopPhaseCoordinator
extends Node
## Thin coordinator wiring Shop, Bench, HUD, EventBus, and Components/*
## (ShopMergeService, BenchBoardTransfer).

@export_group("Scene References")
@export var board: Board
@export var shop: Shop
@export var bench: Bench
@export var hud: Hud
@export var bench_units_root: Node3D
@export var merge_service: ShopMergeService
@export var transfer_service: BenchBoardTransfer

var _phase_locked: bool = false
var _suppress_board_event_bus: bool = false


func _ready() -> void:
	_resolve_fallback_nodes()
	if not _validate_wiring():
		return
	merge_service.setup(board, shop, bench, bench_units_root)
	transfer_service.setup(board, bench, bench_units_root)
	_connect_signals()
	shop.set_external_purchase_handler_enabled(true)
	board.selection_controller.set_tile_interceptor(transfer_service.intercept_board_tile_activation)
	_sync_hud()
	_emit_event_bus("phase_changed", [EventBus.Phase.SHOP, EventBus.Phase.SHOP])


func set_phase_locked(locked: bool) -> void:
	_phase_locked = locked
	if locked:
		transfer_service.clear_selection_and_reposition()
	elif board != null and board.selection_controller != null:
		board.selection_controller.set_tile_interceptor(transfer_service.intercept_board_tile_activation)


func set_reposition_mode(active: bool) -> void:
	if _phase_locked:
		return
	transfer_service.set_reposition_mode(active)


func resolve_all_merges() -> int:
	if merge_service == null:
		return 0
	return merge_service.resolve_all_merges()


func _on_buy_slot_requested(slot_index: int, troop_def: Dictionary) -> void:
	if _phase_locked:
		_set_feedback("Shop is locked during combat.")
		return
	merge_service.purchase_offer(slot_index, troop_def)


func _on_bench_slot_activated(slot_index: int) -> void:
	if _phase_locked:
		_set_feedback("Bench is locked during combat.")
		return
	transfer_service.handle_bench_slot_activated(slot_index)


func _sync_hud() -> void:
	if hud == null:
		return
	hud.set_gold(shop.economy.get_gold())
	hud.set_counts(
		board.occupancy.get_player_units().size(),
		bench.occupancy.get_occupied_count(),
		bench.occupancy.get_slot_count()
	)
	hud.set_shop_level_text(shop.offer_state.get_shop_level())
	hud.set_deployment_visible(board.highlighter.is_deployment_visible())
	hud.set_reposition_active(transfer_service.is_reposition_mode())


func _set_feedback(message: String) -> void:
	if shop != null:
		shop.set_status(message)
	if hud != null:
		hud.set_status(message)


func _connect_signals() -> void:
	shop.gold_changed.connect(_on_gold_changed)
	shop.buy_slot_requested.connect(_on_buy_slot_requested)
	shop.status_changed.connect(_on_shop_status_changed)
	shop.level_cycle_requested.connect(_on_cycle_shop_level)
	bench.slot_activated.connect(_on_bench_slot_activated)
	board.occupancy.unit_placed.connect(_on_board_unit_placed)
	board.occupancy.unit_removed.connect(_on_board_unit_removed)
	board.highlighter.deployment_visibility_changed.connect(_on_deployment_visibility_changed)
	merge_service.units_merged.connect(_on_units_merged)
	merge_service.status_reported.connect(_set_feedback)
	merge_service.roster_changed.connect(_sync_hud)
	transfer_service.status_reported.connect(_set_feedback)
	transfer_service.roster_changed.connect(_sync_hud)
	transfer_service.reposition_mode_changed.connect(_on_reposition_mode_changed)
	transfer_service.event_suppression_changed.connect(_on_event_suppression_changed)
	transfer_service.board_swap_completed.connect(_on_board_swap_completed)
	if board.board_input != null:
		board.board_input.bench_slot_hovered.connect(bench.view.set_hovered_slot)
		board.board_input.bench_slot_activated.connect(_on_bench_slot_activated)
		board.board_input.shop_slot_hovered.connect(shop.controls_view.set_hovered_slot)
		board.board_input.shop_slot_activated.connect(shop.activate_slot)
		board.board_input.shop_action_activated.connect(shop.trigger_action)
		board.board_input.extension_unhovered.connect(_on_extension_unhovered)
	if hud != null:
		hud.toggle_reposition_pressed.connect(set_reposition_mode)
		hud.toggle_deployment_pressed.connect(board.highlighter.toggle_deployment_visible)
		hud.cycle_shop_level_pressed.connect(_on_cycle_shop_level)


func _on_shop_status_changed(message: String) -> void:
	if hud != null:
		hud.set_status(message)


func _on_reposition_mode_changed(active: bool) -> void:
	if hud != null:
		hud.set_reposition_active(active)


func _on_event_suppression_changed(suppressed: bool) -> void:
	_suppress_board_event_bus = suppressed


func _on_board_swap_completed(a: BaseUnit, tile_a: Vector2i, b: BaseUnit, tile_b: Vector2i) -> void:
	_emit_event_bus("unit_placed", [a, tile_a])
	_emit_event_bus("unit_placed", [b, tile_b])


func _on_extension_unhovered() -> void:
	if bench != null and bench.view != null:
		bench.view.clear_hover()
	if shop != null and shop.controls_view != null:
		shop.controls_view.clear_hover()


func _on_gold_changed(previous: int, current: int) -> void:
	if hud != null:
		hud.set_gold(current)
	_emit_event_bus("gold_changed", [previous, current])


func _on_board_unit_placed(unit: BaseUnit, tile: Vector2i) -> void:
	if not _suppress_board_event_bus:
		_emit_event_bus("unit_placed", [unit, tile])


func _on_board_unit_removed(unit: BaseUnit, tile: Vector2i) -> void:
	if not _suppress_board_event_bus:
		_emit_event_bus("unit_removed", [unit, tile])


func _on_units_merged(troop_id: String, new_star: int, survivor: BaseUnit) -> void:
	_emit_event_bus("units_merged", [troop_id, new_star, survivor])


func _on_deployment_visibility_changed(is_visible: bool) -> void:
	if hud != null:
		hud.set_deployment_visible(is_visible)


func _on_cycle_shop_level() -> void:
	if _phase_locked:
		return
	var max_level := 5
	var game_data := get_node_or_null(^"/root/GameData")
	if game_data != null and bool(game_data.get("is_loaded")):
		var cfg := game_data.call("get_shop_config") as Dictionary
		var levels: Array = cfg.get("levels", [])
		if not levels.is_empty():
			max_level = levels.size()
	var next_level := (shop.offer_state.get_shop_level() % max_level) + 1
	shop.offer_state.set_shop_level(next_level)
	shop.offer_state.reroll(true)
	_set_feedback("Shop level set to Lv. %d (free test roll)." % next_level)
	_sync_hud()


func _emit_event_bus(signal_name: StringName, args: Array) -> void:
	var bus := get_node_or_null(^"/root/EventBus")
	if bus == null:
		return
	match args.size():
		2: bus.emit_signal(signal_name, args[0], args[1])
		3: bus.emit_signal(signal_name, args[0], args[1], args[2])


func _resolve_fallback_nodes() -> void:
	if board == null:
		board = get_parent() as Board
		if board == null:
			board = get_node_or_null(^"..") as Board
	if shop == null and board != null:
		shop = board.get_node_or_null(^"Shop") as Shop
	if bench == null and board != null:
		bench = board.get_node_or_null(^"Bench") as Bench
	if hud == null and board != null:
		hud = board.get_node_or_null(^"UILayer/Hud") as Hud
	if bench_units_root == null and board != null:
		bench_units_root = board.get_node_or_null(^"BenchUnits") as Node3D
	if merge_service == null:
		merge_service = get_node_or_null(^"Components/ShopMergeService") as ShopMergeService
	if transfer_service == null:
		transfer_service = get_node_or_null(^"Components/BenchBoardTransfer") as BenchBoardTransfer


func _validate_wiring() -> bool:
	var missing: Array[String] = []
	if board == null: missing.append("Board")
	if shop == null: missing.append("Shop")
	if bench == null: missing.append("Bench")
	if bench_units_root == null: missing.append("BenchUnits")
	if merge_service == null: missing.append("Components/ShopMergeService")
	if transfer_service == null: missing.append("Components/BenchBoardTransfer")
	if missing.is_empty():
		return true
	push_error("ShopPhaseCoordinator missing required nodes: %s" % ", ".join(missing))
	return false
