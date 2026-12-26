class_name Hud
extends Control
## Lightweight in-game HUD showing phase, gold, board/bench counts, and shop-phase toggles.

signal toggle_reposition_pressed(active: bool)
signal toggle_deployment_pressed()
signal cycle_shop_level_pressed()

@export_group("Scene References")
@export var phase_label: Label
@export var gold_label: Label
@export var counts_label: Label
@export var status_label: Label
@export var reposition_button: Button
@export var deployment_button: Button
@export var shop_level_button: Button


func _ready() -> void:
	_resolve_fallback_nodes()
	if reposition_button != null and not reposition_button.toggled.is_connected(_on_reposition_toggled):
		reposition_button.toggled.connect(_on_reposition_toggled)
	if deployment_button != null and not deployment_button.pressed.is_connected(_on_deployment_pressed):
		deployment_button.pressed.connect(_on_deployment_pressed)
	if shop_level_button != null and not shop_level_button.pressed.is_connected(_on_shop_level_pressed):
		shop_level_button.pressed.connect(_on_shop_level_pressed)


func set_phase_text(phase_name: String) -> void:
	if phase_label != null:
		phase_label.text = "Phase: %s" % phase_name


func set_gold(amount: int) -> void:
	if gold_label != null:
		gold_label.text = "Gold: %dg" % amount


func set_counts(board_count: int, bench_count: int, bench_cap: int) -> void:
	if counts_label != null:
		counts_label.text = "Board: %d · Bench: %d/%d" % [board_count, bench_count, bench_cap]


func set_status(message: String) -> void:
	if status_label != null:
		status_label.text = message


func set_shop_level_text(level: int) -> void:
	if shop_level_button != null:
		shop_level_button.text = "Shop Lv: %d" % level


func set_reposition_active(active: bool) -> void:
	if reposition_button != null:
		reposition_button.button_pressed = active
		reposition_button.text = "Reposition: On" if active else "Reposition: Off"


func set_deployment_visible(_is_visible: bool) -> void:
	if deployment_button != null:
		deployment_button.text = "Deployment: On" if _is_visible else "Deployment: Off"


func _resolve_fallback_nodes() -> void:
	if phase_label == null:
		phase_label = get_node_or_null(^"PanelContainer/MarginContainer/Row/PhaseLabel") as Label
	if gold_label == null:
		gold_label = get_node_or_null(^"PanelContainer/MarginContainer/Row/GoldLabel") as Label
	if counts_label == null:
		counts_label = get_node_or_null(^"PanelContainer/MarginContainer/Row/CountsLabel") as Label
	if status_label == null:
		status_label = get_node_or_null(^"PanelContainer/MarginContainer/Row/StatusLabel") as Label
	if reposition_button == null:
		reposition_button = get_node_or_null(^"PanelContainer/MarginContainer/Row/RepositionButton") as Button
	if deployment_button == null:
		deployment_button = get_node_or_null(^"PanelContainer/MarginContainer/Row/DeploymentButton") as Button
	if shop_level_button == null:
		shop_level_button = get_node_or_null(^"PanelContainer/MarginContainer/Row/ShopLevelButton") as Button


func _on_reposition_toggled(toggled_on: bool) -> void:
	set_reposition_active(toggled_on)
	toggle_reposition_pressed.emit(toggled_on)


func _on_deployment_pressed() -> void:
	toggle_deployment_pressed.emit()


func _on_shop_level_pressed() -> void:
	cycle_shop_level_pressed.emit()
