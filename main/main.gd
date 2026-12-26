extends Node3D
## Root composition of the playable prototype.
## Validates the authored children once, injects references into the flow nodes
## in a fixed order, and republishes system signals onto EventBus.
## Phase-specific rules live in Systems/ShopFlow and Systems/RoundFlow.

@export_group("Scene References")
@export var board: Board
@export var shop: Shop
@export var bench: Bench
@export var bench_units_root: Node3D
@export var hud: Hud
@export var synergy_tracker: SynergyTracker
@export var stage_manager: StageManager
@export var combat_controller: CombatController
@export var shop_flow: ShopPhaseCoordinator
@export var round_flow: CombatPhaseCoordinator


func _ready() -> void:
	_resolve_fallback_nodes()
	if not _validate_wiring():
		return

	# Children are ready by now (Board, Shop and Bench have run their own setup).
	# Order matters: combat binds first, then shop flow, then round flow,
	# which enters the first Prep state.
	combat_controller.setup(board)
	_connect_event_bridges()
	shop_flow.setup(board, shop, bench, hud, bench_units_root)
	round_flow.setup(board, shop, shop_flow, combat_controller, synergy_tracker, stage_manager, hud)


func _connect_event_bridges() -> void:
	board.selection_controller.tile_selected.connect(_on_tile_selected)
	board.selection_controller.tile_deselected.connect(_on_tile_deselected)
	board.occupancy.move_committed.connect(_on_move_committed)
	shop.offer_purchased.connect(_on_offer_purchased)


func _on_tile_selected(tile: Vector2i) -> void:
	EventBus.tile_selected.emit(tile)


func _on_tile_deselected() -> void:
	EventBus.tile_deselected.emit()


func _on_move_committed(unit: BaseUnit, tile: Vector2i) -> void:
	EventBus.move_committed.emit(unit, tile)


func _on_offer_purchased(slot_index: int, troop_def: Dictionary) -> void:
	EventBus.offer_purchased.emit(slot_index, troop_def)


func _resolve_fallback_nodes() -> void:
	if board == null:
		board = get_node_or_null(^"Board") as Board
	if shop == null:
		shop = get_node_or_null(^"Shop") as Shop
	if bench == null:
		bench = get_node_or_null(^"Bench") as Bench
	if bench_units_root == null:
		bench_units_root = get_node_or_null(^"BenchUnits") as Node3D
	if hud == null:
		hud = get_node_or_null(^"UI/Hud") as Hud
	if synergy_tracker == null:
		synergy_tracker = get_node_or_null(^"Systems/SynergyTracker") as SynergyTracker
	if stage_manager == null:
		stage_manager = get_node_or_null(^"Systems/StageManager") as StageManager
	if combat_controller == null:
		combat_controller = get_node_or_null(^"Systems/CombatController") as CombatController
	if shop_flow == null:
		shop_flow = get_node_or_null(^"Systems/ShopFlow") as ShopPhaseCoordinator
	if round_flow == null:
		round_flow = get_node_or_null(^"Systems/RoundFlow") as CombatPhaseCoordinator


func _validate_wiring() -> bool:
	var required: Dictionary = {
		"Board": board,
		"Shop": shop,
		"Bench": bench,
		"BenchUnits": bench_units_root,
		"UI/Hud": hud,
		"Systems/SynergyTracker": synergy_tracker,
		"Systems/StageManager": stage_manager,
		"Systems/CombatController": combat_controller,
		"Systems/ShopFlow": shop_flow,
		"Systems/RoundFlow": round_flow,
	}
	var missing: Array[String] = []
	for path: String in required:
		if required[path] == null:
			missing.append(path)
	# Components the flows connect to; absent if a child failed its own startup check.
	if board != null and (board.occupancy == null or board.highlighter == null
			or board.selection_controller == null or board.board_input == null):
		missing.append("Board components")
	if shop != null and (shop.economy == null or shop.offer_state == null or shop.controls_view == null):
		missing.append("Shop components")
	if bench != null and (bench.occupancy == null or bench.view == null):
		missing.append("Bench components")

	if missing.is_empty():
		return true
	push_error("Main missing required nodes: %s" % ", ".join(missing))
	return false
