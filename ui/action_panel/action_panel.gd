class_name TacticalActionPanel
extends Control
## Bottom-right tactical action cluster pairing UnitInfoBadge with the vertical
## Move / Attack-or-Heal / Active / Pass action stack and live input-glyph switching.

signal move_requested()
signal attack_requested()
signal active_requested()
signal pass_requested()

const ACTION_MOVE := &"combat_action_move"
const ACTION_ATTACK := &"combat_action_attack"
const ACTION_ACTIVE := &"combat_action_active"
const ACTION_PASS := &"combat_action_pass"
const FADE_DURATION := 0.16

@export_group("Scene References")
@export var unit_badge: UnitInfoBadge
@export var header_label: Label
@export var prompt_label: Label
@export var move_row: ActionButtonRow
@export var attack_row: ActionButtonRow
@export var active_row: ActionButtonRow
@export var pass_row: ActionButtonRow

var _device: InputGlyphResolver.InputDevice = InputGlyphResolver.InputDevice.KEYBOARD
var _controller_family: InputGlyphResolver.ControllerFamily = InputGlyphResolver.ControllerFamily.XBOX
var _fade_tween: Tween
var _showing: bool = false


func _ready() -> void:
	_resolve_fallback_nodes()
	_device = InputGlyphResolver.detect_default_device()
	_controller_family = InputGlyphResolver.detect_controller_family()
	_connect_signals()
	refresh_shortcuts()
	visible = false
	modulate.a = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)


func _input(event: InputEvent) -> void:
	var next_device := _device
	var next_family := _controller_family
	if event is InputEventJoypadButton:
		next_device = InputGlyphResolver.InputDevice.GAMEPAD
		next_family = InputGlyphResolver.detect_controller_family(event.device)
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) >= 0.5:
		next_device = InputGlyphResolver.InputDevice.GAMEPAD
		next_family = InputGlyphResolver.detect_controller_family(event.device)
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		next_device = InputGlyphResolver.InputDevice.TOUCH
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		next_device = InputGlyphResolver.InputDevice.KEYBOARD
	if next_device != _device or next_family != _controller_family:
		_device = next_device
		_controller_family = next_family
		refresh_shortcuts()


func show_for_turn(unit: BaseUnit, turn_number: int, state: Dictionary) -> void:
	if unit == null or not is_instance_valid(unit):
		hide_panel()
		return
	if unit_badge != null:
		unit_badge.bind_unit(unit)
	var unit_name := unit.stats_component.display_name if (unit.stats_component != null and not unit.stats_component.display_name.is_empty()) else unit.troop_id.capitalize()
	if header_label != null:
		header_label.text = "TACTICAL ACTION · TURN %d" % maxi(1, turn_number)
	if prompt_label != null:
		prompt_label.text = "Select an action for %s." % unit_name
	update_turn_state(state)
	refresh_shortcuts()
	_set_faded_visible(true)


func update_turn_state(state: Dictionary) -> void:
	var selected_mode: StringName = state.get("selected_mode", &"combined")
	var can_move := bool(state.get("can_move", false))
	var can_attack := bool(state.get("can_attack", false))
	var is_healer := bool(state.get("is_healer", false))
	var active_info: Dictionary = state.get("active_info", {})

	if move_row != null:
		move_row.configure("MOVE", "", not can_move, selected_mode == &"move")
	if attack_row != null:
		attack_row.configure("HEAL" if is_healer else "ATTACK", "", not can_attack, selected_mode == &"attack")
	if active_row != null:
		if active_info.is_empty():
			active_row.visible = false
		else:
			var ab_name := str(active_info.get("name", "Active")).to_upper()
			var base_cd := int(active_info.get("base_cooldown", 0))
			var cd := int(active_info.get("cooldown", 0))
			var is_ready := bool(active_info.get("ready", false))
			var subtitle := "NO COOLDOWN" if base_cd <= 0 else ("READY" if is_ready else "CD: %d" % cd)
			active_row.visible = true
			active_row.configure(ab_name, subtitle, not is_ready, selected_mode == &"active")
	if pass_row != null:
		pass_row.configure("PASS", "", false, false)


func hide_panel() -> void:
	if unit_badge != null:
		unit_badge.clear()
	_set_faded_visible(false)


func refresh_shortcuts() -> void:
	var kind := InputGlyphResolver.resolve_badge_kind(_device)
	if move_row != null:
		move_row.set_shortcut_badge(InputGlyphResolver.resolve_action_label(ACTION_MOVE, _device, _controller_family), kind)
	if attack_row != null:
		attack_row.set_shortcut_badge(InputGlyphResolver.resolve_action_label(ACTION_ATTACK, _device, _controller_family), kind)
	if active_row != null:
		active_row.set_shortcut_badge(InputGlyphResolver.resolve_action_label(ACTION_ACTIVE, _device, _controller_family), kind)
	if pass_row != null:
		pass_row.set_shortcut_badge(InputGlyphResolver.resolve_action_label(ACTION_PASS, _device, _controller_family), kind)


func _set_faded_visible(_show: bool) -> void:
	if _showing == _show and visible == _show:
		return
	_showing = _show
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _show:
		visible = true
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", 1.0 if _show else 0.0, FADE_DURATION)
	if not _show:
		_fade_tween.tween_callback(func() -> void:
			if not _showing:
				visible = false
		)


func _connect_signals() -> void:
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	if move_row != null and not move_row.pressed.is_connected(_on_move_pressed):
		move_row.pressed.connect(_on_move_pressed)
	if attack_row != null and not attack_row.pressed.is_connected(_on_attack_pressed):
		attack_row.pressed.connect(_on_attack_pressed)
	if active_row != null and not active_row.pressed.is_connected(_on_active_pressed):
		active_row.pressed.connect(_on_active_pressed)
	if pass_row != null and not pass_row.pressed.is_connected(_on_pass_pressed):
		pass_row.pressed.connect(_on_pass_pressed)


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		_device = InputGlyphResolver.InputDevice.GAMEPAD
		_controller_family = InputGlyphResolver.detect_controller_family(device)
	elif Input.get_connected_joypads().is_empty():
		_device = InputGlyphResolver.detect_default_device()
		_controller_family = InputGlyphResolver.ControllerFamily.GENERIC
	else:
		_controller_family = InputGlyphResolver.detect_controller_family()
	refresh_shortcuts()


func _on_move_pressed() -> void: move_requested.emit()
func _on_attack_pressed() -> void: attack_requested.emit()
func _on_active_pressed() -> void: active_requested.emit()
func _on_pass_pressed() -> void: pass_requested.emit()


func _resolve_fallback_nodes() -> void:
	if unit_badge == null: unit_badge = get_node_or_null(^"Cluster/UnitInfoBadge") as UnitInfoBadge
	if header_label == null: header_label = get_node_or_null(^"Cluster/ActionStackPanel/Content/HeaderLabel") as Label
	if prompt_label == null: prompt_label = get_node_or_null(^"Cluster/ActionStackPanel/Content/PromptLabel") as Label
	if move_row == null: move_row = get_node_or_null(^"Cluster/ActionStackPanel/Content/Actions/MoveRow") as ActionButtonRow
	if attack_row == null: attack_row = get_node_or_null(^"Cluster/ActionStackPanel/Content/Actions/AttackRow") as ActionButtonRow
	if active_row == null: active_row = get_node_or_null(^"Cluster/ActionStackPanel/Content/Actions/ActiveRow") as ActionButtonRow
	if pass_row == null: pass_row = get_node_or_null(^"Cluster/ActionStackPanel/Content/Actions/PassRow") as ActionButtonRow
