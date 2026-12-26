class_name DebugPanel
extends Control
## Optional editor-toggleable debug panel (off by default) for granting gold,
## spawning test unit copies (for rapid 3-star merge checks), and jumping stages.

@export var enabled: bool = false

@export_group("Scene References")
@export var board: Board
@export var shop: Shop
@export var bench: Bench
@export var shop_coordinator: ShopPhaseCoordinator
@export var stage_manager: StageManager
@export var round_state_machine: RoundStateMachine
@export var hud: Hud

@export_group("Buttons")
@export var gold_10_button: Button
@export var gold_50_button: Button
@export var spawn_pawn_button: Button
@export var spawn_knight_button: Button
@export var spawn_bishop_button: Button
@export var spawn_rook_button: Button
@export var jump_regular_button: Button
@export var jump_elite_button: Button
@export var jump_boss_button: Button


func _ready() -> void:
	visible = enabled
	if not enabled:
		return
	_resolve_fallback_nodes()
	if not _validate_wiring():
		return
	_connect_buttons()


func _grant_gold(amount: int) -> void:
	if shop == null or shop.economy == null:
		return
	shop.economy.add_gold(amount)
	_report("Debug: +%dg (now %dg)." % [amount, shop.economy.get_gold()])


func _spawn_copy(troop_id: String) -> void:
	if not _is_in_prep():
		_report("Debug: return to Prep before spawning test units.")
		return
	if shop_coordinator == null or shop_coordinator.merge_service == null:
		_report("Debug: shop_coordinator or merge_service is null")
		return
	if shop_coordinator.merge_service.place_or_merge_unit(troop_id, 1):
		_report("Debug: spawned %s copy." % troop_id.capitalize())


func _jump_stage(stage_type: String) -> void:
	if not _is_in_prep():
		_report("Debug: return to Prep before jumping stages.")
		return
	if stage_manager == null:
		return
	var stage_def := stage_manager.select_stage_by_type(stage_type)
	if stage_def.is_empty():
		_report("Debug: stage type '%s' not found." % stage_type)
		return
	_report("Debug: jumped to %s [%s]." % [
		str(stage_def.get("name", stage_type)),
		stage_type.to_upper(),
	])


func _is_in_prep() -> bool:
	if round_state_machine == null:
		return true
	return round_state_machine.current_state_name == &"Prep"


func _report(message: String) -> void:
	if hud != null:
		hud.set_status(message)


func _connect_buttons() -> void:
	_bind(gold_10_button, _grant_gold.bind(10))
	_bind(gold_50_button, _grant_gold.bind(50))
	_bind(spawn_pawn_button, _spawn_copy.bind("pawn"))
	_bind(spawn_knight_button, _spawn_copy.bind("knight"))
	_bind(spawn_bishop_button, _spawn_copy.bind("bishop"))
	_bind(spawn_rook_button, _spawn_copy.bind("rook"))
	_bind(jump_regular_button, _jump_stage.bind("regular"))
	_bind(jump_elite_button, _jump_stage.bind("elite"))
	_bind(jump_boss_button, _jump_stage.bind("boss"))


func _bind(button: Button, callback: Callable) -> void:
	if button != null and not button.pressed.is_connected(callback):
		button.pressed.connect(callback)
	else:
		_report("Bind failed")


func _resolve_fallback_nodes() -> void:
	if board == null and get_parent() != null:
		board = get_parent().get_parent() as Board
	if shop == null and board != null:
		shop = board.get_node_or_null(^"Shop") as Shop
	if bench == null and board != null:
		bench = board.get_node_or_null(^"Bench") as Bench
	if shop_coordinator == null and board != null:
		shop_coordinator = board.get_node_or_null(^"ShopPhaseCoordinator") as ShopPhaseCoordinator
	if stage_manager == null and board != null:
		stage_manager = board.get_node_or_null(^"Stage") as StageManager
	if round_state_machine == null and board != null:
		round_state_machine = board.get_node_or_null(^"CombatPhaseCoordinator/Components/RoundStateMachine") as RoundStateMachine
	if hud == null and board != null:
		hud = board.get_node_or_null(^"UILayer/Hud") as Hud

	var root := ^"PanelContainer/MarginContainer/VBox"
	if gold_10_button == null:
		gold_10_button = get_node_or_null(NodePath(String(root) + "/GoldRow/Gold10Button")) as Button
	if gold_50_button == null:
		gold_50_button = get_node_or_null(NodePath(String(root) + "/GoldRow/Gold50Button")) as Button
	if spawn_pawn_button == null:
		spawn_pawn_button = get_node_or_null(NodePath(String(root) + "/SpawnGrid/SpawnPawnButton")) as Button
	if spawn_knight_button == null:
		spawn_knight_button = get_node_or_null(NodePath(String(root) + "/SpawnGrid/SpawnKnightButton")) as Button
	if spawn_bishop_button == null:
		spawn_bishop_button = get_node_or_null(NodePath(String(root) + "/SpawnGrid/SpawnBishopButton")) as Button
	if spawn_rook_button == null:
		spawn_rook_button = get_node_or_null(NodePath(String(root) + "/SpawnGrid/SpawnRookButton")) as Button
	if jump_regular_button == null:
		jump_regular_button = get_node_or_null(NodePath(String(root) + "/StageRow/JumpRegularButton")) as Button
	if jump_elite_button == null:
		jump_elite_button = get_node_or_null(NodePath(String(root) + "/StageRow/JumpEliteButton")) as Button
	if jump_boss_button == null:
		jump_boss_button = get_node_or_null(NodePath(String(root) + "/StageRow/JumpBossButton")) as Button


func _validate_wiring() -> bool:
	var missing: Array[String] = []
	if shop == null:
		missing.append("Shop")
	if shop_coordinator == null:
		missing.append("ShopPhaseCoordinator")
	if stage_manager == null:
		missing.append("Stage")
	if missing.is_empty():
		return true
	push_error("DebugPanel missing required nodes: %s" % ", ".join(missing))
	return false
