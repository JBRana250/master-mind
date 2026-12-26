class_name Hud
extends Control
## In-game HUD for phase, economy, synergies, combat controls, and global game speed.

signal auto_play_toggled(enabled: bool)
signal cycle_shop_level_pressed()
signal cycle_stage_pressed()
signal fight_pressed()
signal pass_turn_pressed()

@export_group("Scene References")
@export var phase_label: Label
@export var gold_label: Label
@export var auto_button: Button
@export var speed_1x_button: Button
@export var speed_2x_button: Button
@export var speed_4x_button: Button
@export var speed_8x_button: Button
@export var stage_label: Label
@export var fight_button: Button
@export var pass_turn_button: Button
@export var synergy_badges_root: VBoxContainer
@export var turn_queue_strip: TurnQueueStrip

var _badge_panels: Array[PanelContainer] = []
var _badge_labels: Array[Label] = []
var _active_badge_style: StyleBoxFlat
var _inactive_badge_style: StyleBoxFlat


func _ready() -> void:
	_resolve_fallback_nodes()
	_cache_synergy_badges()
	_init_badge_styles()
	if auto_button != null and not auto_button.toggled.is_connected(_on_auto_toggled):
		auto_button.toggled.connect(_on_auto_toggled)
	if speed_1x_button != null:
		speed_1x_button.pressed.connect(_on_speed_1x_pressed)
	if speed_2x_button != null:
		speed_2x_button.pressed.connect(_on_speed_2x_pressed)
	if speed_4x_button != null:
		speed_4x_button.pressed.connect(_on_speed_4x_pressed)
	if speed_8x_button != null:
		speed_8x_button.pressed.connect(_on_speed_8x_pressed)
	_set_game_speed(1.0)
	if fight_button != null and not fight_button.pressed.is_connected(_on_fight_pressed):
		fight_button.pressed.connect(_on_fight_pressed)
	if pass_turn_button != null and not pass_turn_button.pressed.is_connected(_on_pass_turn_pressed):
		pass_turn_button.pressed.connect(_on_pass_turn_pressed)


func set_phase_text(phase_name: String) -> void:
	if phase_label != null:
		phase_label.text = "%s" % phase_name


func set_gold(amount: int) -> void:
	if gold_label != null:
		gold_label.text = "%dg" % amount

func set_stage_info(stage_def: Dictionary, stage_index: int, total_stages: int) -> void:
	if stage_label == null:
		return
	var stage_name := str(stage_def.get("name", "Stage"))
	var stage_type := str(stage_def.get("type", "regular")).to_upper()
	stage_label.text = "Stage %d/%d: %s [%s]" % [stage_index + 1, maxi(1, total_stages), stage_name, stage_type]


func set_combat_ui_state(phase_name: String, is_player_turn: bool, action_label: String = "") -> void:
	var in_shop := phase_name == "SHOP" or phase_name == "PREP"
	var in_combat := phase_name == "COMBAT"
	var in_victory := phase_name == "VICTORY"
	var in_defeat := phase_name == "DEFEAT"
	var in_result := phase_name == "RESULT" or in_victory or in_defeat
	if pass_turn_button != null:
		pass_turn_button.visible = in_combat and is_player_turn
	if auto_button != null:
		auto_button.visible = in_combat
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
		phase_label = get_node_or_null(^"VBoxContainer/TopPanel/MarginContainer/VBox/PhaseLabel") as Label
	if gold_label == null:
		gold_label = get_node_or_null(^"VBoxContainer/HBoxContainer/MarginContainer2/VBoxContainer/GoldLabel") as Label
	if auto_button == null:
		auto_button = get_node_or_null(^"VBoxContainer/TopPanel/MarginContainer/VBox/SynergyRow/AutoButton") as Button
	if speed_1x_button == null:
		speed_1x_button = get_node_or_null(^"VBoxContainer/TopPanel/MarginContainer/VBox/SynergyRow/Speed1xButton") as Button
	if speed_2x_button == null:
		speed_2x_button = get_node_or_null(^"VBoxContainer/TopPanel/MarginContainer/VBox/SynergyRow/Speed2xButton") as Button
	if speed_4x_button == null:
		speed_4x_button = get_node_or_null(^"VBoxContainer/TopPanel/MarginContainer/VBox/SynergyRow/Speed4xButton") as Button
	if speed_8x_button == null:
		speed_8x_button = get_node_or_null(^"VBoxContainer/TopPanel/MarginContainer/VBox/SynergyRow/Speed8xButton") as Button
	if stage_label == null:
		stage_label = get_node_or_null(^"VBoxContainer/TopPanel/MarginContainer/VBox/SynergyRow/StageLabel") as Label
	if fight_button == null:
		fight_button = get_node_or_null(^"VBoxContainer/TopPanel/MarginContainer/VBox/SynergyRow/FightButton") as Button
	if pass_turn_button == null:
		pass_turn_button = get_node_or_null(^"VBoxContainer/TopPanel/MarginContainer/VBox/SynergyRow/PassTurnButton") as Button
	if synergy_badges_root == null:
		synergy_badges_root = get_node_or_null(^"VBoxContainer/HBoxContainer/MarginContainer/SynergyBadges") as VBoxContainer
	if turn_queue_strip == null:
		turn_queue_strip = get_node_or_null(^"VBoxContainer/TurnQueueStrip") as TurnQueueStrip


func _on_auto_toggled(enabled: bool) -> void:
	if auto_button != null:
		auto_button.text = "Auto: On" if enabled else "Auto: Off"
	auto_play_toggled.emit(enabled)


func _set_game_speed(multiplier: float) -> void:
	Engine.time_scale = multiplier
	var buttons: Array[Button] = [speed_1x_button, speed_2x_button, speed_4x_button, speed_8x_button]
	var values: Array[float] = [1.0, 2.0, 4.0, 8.0]
	for i in range(buttons.size()):
		if buttons[i] != null:
			buttons[i].set_pressed_no_signal(is_equal_approx(multiplier, values[i]))


func _on_speed_1x_pressed() -> void:
	_set_game_speed(1.0)


func _on_speed_2x_pressed() -> void:
	_set_game_speed(2.0)


func _on_speed_4x_pressed() -> void:
	_set_game_speed(4.0)


func _on_speed_8x_pressed() -> void:
	_set_game_speed(8.0)


func _on_shop_level_pressed() -> void:
	cycle_shop_level_pressed.emit()


func _on_stage_pressed() -> void:
	cycle_stage_pressed.emit()


func _on_fight_pressed() -> void:
	fight_pressed.emit()


func _on_pass_turn_pressed() -> void:
	pass_turn_pressed.emit()
