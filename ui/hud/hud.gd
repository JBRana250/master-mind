class_name Hud
extends Control
## In-game HUD for phase, economy, stage, combat controls, and global game speed.
## Synergy badge caching, styling, and rendering live in HudSynergyBar.

signal auto_play_toggled(enabled: bool)
signal cycle_shop_level_pressed()
signal cycle_stage_pressed()
signal fight_pressed()
signal pass_turn_pressed()
signal ability_pressed()
signal transform_choice_selected(troop_id: String)
signal action_move_requested()
signal action_attack_requested()
signal action_active_requested()
signal action_pass_requested()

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
@export var ability_button: Button
@export var synergy_badges_root: VBoxContainer
@export var turn_queue_strip: TurnQueueStrip
@export var transform_choice_dialog: TransformChoiceDialog
@export var action_panel: TacticalActionPanel

const SPEED_VALUES: Array[float] = [1.0, 2.0, 4.0, 8.0]
var _synergy_bar := HudSynergyBar.new()


func _ready() -> void:
	_resolve_fallback_nodes()
	_synergy_bar.setup(synergy_badges_root)
	if auto_button != null and not auto_button.toggled.is_connected(_on_auto_toggled):
		auto_button.toggled.connect(_on_auto_toggled)
	var speed_buttons: Array[Button] = [speed_1x_button, speed_2x_button, speed_4x_button, speed_8x_button]
	for i in range(speed_buttons.size()):
		if speed_buttons[i] != null:
			speed_buttons[i].pressed.connect(_set_game_speed.bind(SPEED_VALUES[i]))
	_set_game_speed(1.0)
	if fight_button != null and not fight_button.pressed.is_connected(_on_fight_pressed):
		fight_button.pressed.connect(_on_fight_pressed)
	if pass_turn_button != null and not pass_turn_button.pressed.is_connected(_on_pass_turn_pressed):
		pass_turn_button.pressed.connect(_on_pass_turn_pressed)
	if ability_button != null and not ability_button.pressed.is_connected(_on_ability_pressed):
		ability_button.pressed.connect(_on_ability_pressed)
	if transform_choice_dialog != null and not transform_choice_dialog.choice_selected.is_connected(_on_transform_choice_selected):
		transform_choice_dialog.choice_selected.connect(_on_transform_choice_selected)
	if action_panel != null:
		if not action_panel.move_requested.is_connected(_on_action_move): action_panel.move_requested.connect(_on_action_move)
		if not action_panel.attack_requested.is_connected(_on_action_attack): action_panel.attack_requested.connect(_on_action_attack)
		if not action_panel.active_requested.is_connected(_on_action_active): action_panel.active_requested.connect(_on_action_active)
		if not action_panel.pass_requested.is_connected(_on_action_pass): action_panel.pass_requested.connect(_on_action_pass)


func set_phase_text(phase_name: String) -> void:
	if phase_label != null:
		phase_label.text = phase_name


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
		pass_turn_button.visible = in_combat and is_player_turn and action_panel == null
	if ability_button != null and (action_panel != null or not (in_combat and is_player_turn)):
		ability_button.visible = false
	if auto_button != null:
		auto_button.visible = in_combat
	if fight_button == null:
		return
	if in_shop:
		fight_button.text = action_label if not action_label.is_empty() else "Start Combat"
		fight_button.disabled = false
	elif in_combat:
		fight_button.text = action_label if not action_label.is_empty() else "In Combat..."
		fight_button.disabled = true
	elif in_result:
		var fallback_text := "Next Stage" if in_victory else ("Retry Stage" if in_defeat else "Return to Shop")
		fight_button.text = action_label if not action_label.is_empty() else fallback_text
		fight_button.disabled = false


func set_synergies(snapshot: Array[Dictionary]) -> void:
	_synergy_bar.render(snapshot)


func set_active_ability_ui(info: Dictionary) -> void:
	if ability_button == null or action_panel != null:
		if ability_button != null: ability_button.visible = false
		return
	if info.is_empty():
		ability_button.visible = false
		return
	var ab_name := str(info.get("name", "Ability"))
	var cd := int(info.get("cooldown", 0))
	var is_ready := bool(info.get("ready", false))
	ability_button.text = ab_name if is_ready else "%s (CD %d)" % [ab_name, cd]
	ability_button.disabled = not is_ready
	ability_button.visible = true


func show_transform_choice(ability_name: String, unit_label: String, choices: Array[String]) -> void:
	if transform_choice_dialog != null:
		transform_choice_dialog.show_choices(ability_name, unit_label, choices)


func hide_transform_choice() -> void:
	if transform_choice_dialog != null:
		transform_choice_dialog.hide_dialog()


func show_tactical_action_panel(unit: BaseUnit, turn_number: int, state: Dictionary) -> void:
	if action_panel != null:
		action_panel.show_for_turn(unit, turn_number, state)


func update_tactical_action_panel(state: Dictionary) -> void:
	if action_panel != null:
		action_panel.update_turn_state(state)


func hide_tactical_action_panel() -> void:
	if action_panel != null:
		action_panel.hide_panel()


func _resolve_fallback_nodes() -> void:
	var row := ^"VBoxContainer/TopPanel/MarginContainer/VBox/SynergyRow/"
	if phase_label == null: phase_label = get_node_or_null(^"VBoxContainer/TopPanel/MarginContainer/VBox/PhaseLabel") as Label
	if gold_label == null: gold_label = get_node_or_null(^"VBoxContainer/HBoxContainer/MarginContainer2/VBoxContainer/GoldLabel") as Label
	if auto_button == null: auto_button = get_node_or_null(NodePath(str(row) + "AutoButton")) as Button
	if speed_1x_button == null: speed_1x_button = get_node_or_null(NodePath(str(row) + "Speed1xButton")) as Button
	if speed_2x_button == null: speed_2x_button = get_node_or_null(NodePath(str(row) + "Speed2xButton")) as Button
	if speed_4x_button == null: speed_4x_button = get_node_or_null(NodePath(str(row) + "Speed4xButton")) as Button
	if speed_8x_button == null: speed_8x_button = get_node_or_null(NodePath(str(row) + "Speed8xButton")) as Button
	if stage_label == null: stage_label = get_node_or_null(NodePath(str(row) + "StageLabel")) as Label
	if fight_button == null: fight_button = get_node_or_null(NodePath(str(row) + "FightButton")) as Button
	if pass_turn_button == null: pass_turn_button = get_node_or_null(NodePath(str(row) + "PassTurnButton")) as Button
	if ability_button == null: ability_button = get_node_or_null(NodePath(str(row) + "AbilityButton")) as Button
	if synergy_badges_root == null: synergy_badges_root = get_node_or_null(^"VBoxContainer/HBoxContainer/MarginContainer/SynergyBadges") as VBoxContainer
	if turn_queue_strip == null: turn_queue_strip = get_node_or_null(^"VBoxContainer/TurnQueueStrip") as TurnQueueStrip
	if transform_choice_dialog == null: transform_choice_dialog = get_node_or_null(^"TransformChoiceDialog") as TransformChoiceDialog
	if action_panel == null: action_panel = get_node_or_null(^"TacticalActionPanel") as TacticalActionPanel


func _on_auto_toggled(enabled: bool) -> void:
	if auto_button != null:
		auto_button.text = "Auto: On" if enabled else "Auto: Off"
	auto_play_toggled.emit(enabled)


func _set_game_speed(multiplier: float) -> void:
	Engine.time_scale = multiplier
	var buttons: Array[Button] = [speed_1x_button, speed_2x_button, speed_4x_button, speed_8x_button]
	for i in range(buttons.size()):
		if buttons[i] != null:
			buttons[i].set_pressed_no_signal(is_equal_approx(multiplier, SPEED_VALUES[i]))


func _on_shop_level_pressed() -> void: cycle_shop_level_pressed.emit()
func _on_stage_pressed() -> void: cycle_stage_pressed.emit()
func _on_fight_pressed() -> void: fight_pressed.emit()
func _on_pass_turn_pressed() -> void: pass_turn_pressed.emit()
func _on_ability_pressed() -> void: ability_pressed.emit()
func _on_transform_choice_selected(troop_id: String) -> void: transform_choice_selected.emit(troop_id)
func _on_action_move() -> void: action_move_requested.emit()
func _on_action_attack() -> void: action_attack_requested.emit()
func _on_action_active() -> void: action_active_requested.emit()
func _on_action_pass() -> void: action_pass_requested.emit()
