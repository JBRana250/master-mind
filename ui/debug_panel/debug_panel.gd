class_name DebugPanel
extends Control
## Optional editor-toggleable debug panel (off by default) for granting gold,
## spawning test unit copies (for rapid 3-star merge checks), and jumping stages.

@export var enabled: bool = false

@export_group("Scene References")
@export var hud: Hud

@export_group("Buttons")
@export var gold_10_button: Button
@export var gold_50_button: Button
@export var spawn_pawn_button: Button
@export var spawn_knight_button: Button
@export var spawn_bishop_button: Button
@export var spawn_rook_button: Button
@export var spawn_king_button: Button
@export var spawn_queen_button: Button
@export var jump_regular_button: Button
@export var jump_elite_button: Button
@export var jump_boss_button: Button


func _ready() -> void:
	visible = enabled
	if not enabled:
		return
	_resolve_fallback_nodes()
	_connect_buttons()

func _grant_gold(amount: int) -> void:
	EventBus.grant_gold.emit(amount)

func _spawn_copy(troop_id: String) -> void:
	EventBus.grant_units.emit(troop_id, 1)


func _jump_stage(stage_type: String) -> void:
	EventBus.jump_to_stage.emit(stage_type)

func _report(message: String) -> void:
	push_warning("DebugPanel: %s" % message)


func _connect_buttons() -> void:
	_bind(gold_10_button, _grant_gold.bind(10))
	_bind(gold_50_button, _grant_gold.bind(50))
	_bind(spawn_pawn_button, _spawn_copy.bind("pawn"))
	_bind(spawn_knight_button, _spawn_copy.bind("knight"))
	_bind(spawn_bishop_button, _spawn_copy.bind("bishop"))
	_bind(spawn_rook_button, _spawn_copy.bind("rook"))
	_bind(spawn_king_button, _spawn_copy.bind("king"))
	_bind(spawn_queen_button, _spawn_copy.bind("queen"))
	_bind(jump_regular_button, _jump_stage.bind("regular"))
	_bind(jump_elite_button, _jump_stage.bind("elite"))
	_bind(jump_boss_button, _jump_stage.bind("boss"))


func _bind(button: Button, callback: Callable) -> void:
	if button != null and not button.pressed.is_connected(callback):
		button.pressed.connect(callback)
	else:
		_report("Bind failed")


func _resolve_fallback_nodes() -> void:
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
	if spawn_king_button == null:
		spawn_king_button = get_node_or_null(NodePath(String(root) + "/SpawnGrid/SpawnKingButton")) as Button
	if spawn_queen_button == null:
		spawn_queen_button = get_node_or_null(NodePath(String(root) + "/SpawnGrid/SpawnQueenButton")) as Button
	if jump_regular_button == null:
		jump_regular_button = get_node_or_null(NodePath(String(root) + "/StageRow/JumpRegularButton")) as Button
	if jump_elite_button == null:
		jump_elite_button = get_node_or_null(NodePath(String(root) + "/StageRow/JumpEliteButton")) as Button
	if jump_boss_button == null:
		jump_boss_button = get_node_or_null(NodePath(String(root) + "/StageRow/JumpBossButton")) as Button
