class_name Hud
extends Control
## Lightweight in-game HUD showing phase, gold, counts, synergy tiers, stage selector, and combat buttons.

signal toggle_reposition_pressed(active: bool)
signal toggle_deployment_pressed()
signal cycle_shop_level_pressed()
signal cycle_stage_pressed()
signal fight_pressed()
signal pass_turn_pressed()

@export_group("Scene References")
@export var phase_label: Label
@export var gold_label: Label
@export var counts_label: Label
@export var status_label: Label
@export var reposition_button: Button
@export var deployment_button: Button
@export var shop_level_button: Button
@export var stage_button: Button
@export var fight_button: Button
@export var pass_turn_button: Button
@export var synergy_badges_root: HBoxContainer

var _badge_panels: Array[PanelContainer] = []
var _badge_labels: Array[Label] = []
var _active_badge_style: StyleBoxFlat
var _inactive_badge_style: StyleBoxFlat


func _ready() -> void:
	_resolve_fallback_nodes()
	_cache_synergy_badges()
	_init_badge_styles()
	if reposition_button != null and not reposition_button.toggled.is_connected(_on_reposition_toggled):
		reposition_button.toggled.connect(_on_reposition_toggled)
	if deployment_button != null and not deployment_button.pressed.is_connected(_on_deployment_pressed):
		deployment_button.pressed.connect(_on_deployment_pressed)
	if shop_level_button != null and not shop_level_button.pressed.is_connected(_on_shop_level_pressed):
		shop_level_button.pressed.connect(_on_shop_level_pressed)
	if stage_button != null and not stage_button.pressed.is_connected(_on_stage_pressed):
		stage_button.pressed.connect(_on_stage_pressed)
	if fight_button != null and not fight_button.pressed.is_connected(_on_fight_pressed):
		fight_button.pressed.connect(_on_fight_pressed)
	if pass_turn_button != null and not pass_turn_button.pressed.is_connected(_on_pass_turn_pressed):
		pass_turn_button.pressed.connect(_on_pass_turn_pressed)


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
		reposition_button.set_pressed_no_signal(active)
		reposition_button.text = "Reposition: On" if active else "Reposition: Off"


func set_deployment_visible(_is_visible: bool) -> void:
	if deployment_button != null:
		deployment_button.text = "Deployment: On" if _is_visible else "Deployment: Off"


func set_stage_info(stage_def: Dictionary, stage_index: int, total_stages: int) -> void:
	if stage_button == null:
		return
	var stage_name := str(stage_def.get("name", "Stage"))
	var stage_type := str(stage_def.get("type", "regular")).to_upper()
	stage_button.text = "Stage %d/%d: %s [%s]" % [stage_index + 1, maxi(1, total_stages), stage_name, stage_type]


func set_combat_ui_state(phase_name: String, is_player_turn: bool, action_label: String = "") -> void:
	var in_shop := phase_name == "SHOP" or phase_name == "PREP"
	var in_combat := phase_name == "COMBAT"
	var in_victory := phase_name == "VICTORY"
	var in_defeat := phase_name == "DEFEAT"
	var in_result := phase_name == "RESULT" or in_victory or in_defeat
	if shop_level_button != null:
		shop_level_button.disabled = not in_shop
	if reposition_button != null:
		reposition_button.disabled = not in_shop
	if stage_button != null:
		stage_button.disabled = not in_shop
	if pass_turn_button != null:
		pass_turn_button.visible = in_combat and is_player_turn
	if fight_button != null:
		if in_shop:
			fight_button.text = action_label if not action_label.is_empty() else "Start Combat"
			fight_button.disabled = false
		elif in_combat:
			fight_button.text = action_label if not action_label.is_empty() else "In Combat..."
			fight_button.disabled = true
		elif in_result:
			var fallback_text := "Return to Shop"
			if in_victory:
				fallback_text = "Next Stage"
			elif in_defeat:
				fallback_text = "Retry Stage"
			fight_button.text = action_label if not action_label.is_empty() else fallback_text
			fight_button.disabled = false


func set_synergies(snapshot: Array[Dictionary]) -> void:
	for i in range(_badge_panels.size()):
		var panel := _badge_panels[i]
		var lbl := _badge_labels[i]
		if i >= snapshot.size():
			panel.visible = false
			continue
		var entry := snapshot[i]
		var syn_name := str(entry.get("name", ""))
		var count := int(entry.get("count", 0))
		var target := int(entry.get("target_threshold", 0))
		var is_active := bool(entry.get("is_active", false))
		var summary := str(entry.get("effect_summary", ""))
		if is_active and not summary.is_empty():
			lbl.text = "%s %d/%d (%s)" % [syn_name, count, target, summary]
			panel.add_theme_stylebox_override("panel", _active_badge_style)
			lbl.add_theme_color_override("font_color", Color(0.99, 0.9, 0.56, 1.0))
		else:
			lbl.text = "%s %d/%d" % [syn_name, count, target]
			panel.add_theme_stylebox_override("panel", _inactive_badge_style)
			lbl.add_theme_color_override("font_color", Color(0.68, 0.74, 0.84, 0.85))
		panel.visible = true


func _cache_synergy_badges() -> void:
	_badge_panels.clear()
	_badge_labels.clear()
	if synergy_badges_root == null:
		return
	for child in synergy_badges_root.get_children():
		if child is PanelContainer:
			var panel := child as PanelContainer
			var lbl := panel.get_node_or_null(^"Label") as Label
			if lbl != null:
				_badge_panels.append(panel)
				_badge_labels.append(lbl)


func _init_badge_styles() -> void:
	_active_badge_style = _make_badge_style(Color(0.26, 0.22, 0.1, 0.96), Color(0.98, 0.78, 0.22, 0.95))
	_inactive_badge_style = _make_badge_style(Color(0.11, 0.14, 0.2, 0.82), Color(0.32, 0.38, 0.48, 0.65))


func _make_badge_style(bg: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	return box


func _resolve_fallback_nodes() -> void:
	if phase_label == null:
		phase_label = get_node_or_null(^"PanelContainer/MarginContainer/VBox/Row/PhaseLabel") as Label
	if gold_label == null:
		gold_label = get_node_or_null(^"PanelContainer/MarginContainer/VBox/Row/GoldLabel") as Label
	if counts_label == null:
		counts_label = get_node_or_null(^"PanelContainer/MarginContainer/VBox/Row/CountsLabel") as Label
	if status_label == null:
		status_label = get_node_or_null(^"PanelContainer/MarginContainer/VBox/Row/StatusLabel") as Label
	if reposition_button == null:
		reposition_button = get_node_or_null(^"PanelContainer/MarginContainer/VBox/Row/RepositionButton") as Button
	if deployment_button == null:
		deployment_button = get_node_or_null(^"PanelContainer/MarginContainer/VBox/Row/DeploymentButton") as Button
	if shop_level_button == null:
		shop_level_button = get_node_or_null(^"PanelContainer/MarginContainer/VBox/Row/ShopLevelButton") as Button
	if stage_button == null:
		stage_button = get_node_or_null(^"PanelContainer/MarginContainer/VBox/SynergyRow/StageButton") as Button
	if fight_button == null:
		fight_button = get_node_or_null(^"PanelContainer/MarginContainer/VBox/SynergyRow/FightButton") as Button
	if pass_turn_button == null:
		pass_turn_button = get_node_or_null(^"PanelContainer/MarginContainer/VBox/SynergyRow/PassTurnButton") as Button
	if synergy_badges_root == null:
		synergy_badges_root = get_node_or_null(^"PanelContainer/MarginContainer/VBox/SynergyRow/SynergyBadges") as HBoxContainer


func _on_reposition_toggled(toggled_on: bool) -> void:
	set_reposition_active(toggled_on)
	toggle_reposition_pressed.emit(toggled_on)


func _on_deployment_pressed() -> void:
	toggle_deployment_pressed.emit()


func _on_shop_level_pressed() -> void:
	cycle_shop_level_pressed.emit()


func _on_stage_pressed() -> void:
	cycle_stage_pressed.emit()


func _on_fight_pressed() -> void:
	fight_pressed.emit()


func _on_pass_turn_pressed() -> void:
	pass_turn_pressed.emit()
