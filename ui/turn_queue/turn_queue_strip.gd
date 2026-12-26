class_name TurnQueueStrip
extends Control
## Lightweight editor-authored initiative queue strip showing Agility-ordered upcoming turns.

@export_group("Scene References")
@export var round_label: Label
@export var slots_root: HBoxContainer

var _slots: Array[PanelContainer] = []
var _labels: Array[Label] = []
var _player_style: StyleBoxFlat
var _enemy_style: StyleBoxFlat
var _active_player_style: StyleBoxFlat
var _active_enemy_style: StyleBoxFlat


func _ready() -> void:
	_resolve_fallback_nodes()
	_cache_authored_slots()
	_init_styles()
	if not EventBus.combat_queue_updated.is_connected(_on_combat_queue_updated):
		EventBus.combat_queue_updated.connect(_on_combat_queue_updated)
	clear_queue()


func _exit_tree() -> void:
	if EventBus.combat_queue_updated.is_connected(_on_combat_queue_updated):
		EventBus.combat_queue_updated.disconnect(_on_combat_queue_updated)


func _on_combat_queue_updated(upcoming: Array, active_unit: Node, round_number: int, turn_number: int) -> void:
	var typed_upcoming: Array[BaseUnit] = []
	typed_upcoming.assign(upcoming)
	update_queue(typed_upcoming, active_unit as BaseUnit, round_number, turn_number)


func update_queue(upcoming: Array[BaseUnit], active_unit: BaseUnit, round_number: int, turn_number: int) -> void:
	if upcoming.is_empty() and active_unit == null:
		clear_queue()
		return

	visible = true
	if round_label != null:
		round_label.text = "R%d · T%d" % [maxi(1, round_number), maxi(1, turn_number)]

	var display_list: Array[BaseUnit] = []
	if active_unit != null and is_instance_valid(active_unit):
		display_list.append(active_unit)
	for unit in upcoming:
		if display_list.size() >= _slots.size():
			break
		if unit != null and is_instance_valid(unit):
			display_list.append(unit)

	for i in range(_slots.size()):
		var slot := _slots[i]
		var lbl := _labels[i]
		if i >= display_list.size():
			slot.visible = false
			continue
		var unit := display_list[i]
		var is_active := i == 0 and active_unit != null and unit == active_unit
		var agi := unit.stats_component.agility if unit.stats_component != null else 0
		var side := "P" if unit.is_player() else "E"
		var short_name := unit.troop_id.substr(0, 3).capitalize()
		lbl.text = "%s·%s%s A%d" % [side, short_name, "★".repeat(unit.star), agi]
		if is_active:
			slot.add_theme_stylebox_override("panel", _active_player_style if unit.is_player() else _active_enemy_style)
			lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.78, 1.0))
		else:
			slot.add_theme_stylebox_override("panel", _player_style if unit.is_player() else _enemy_style)
			lbl.add_theme_color_override("font_color", Color(0.9, 0.94, 0.98, 0.94))
		slot.visible = true


func clear_queue() -> void:
	#visible = false
	for slot in _slots:
		slot.visible = false
	if round_label != null:
		round_label.text = "Queue"


func _cache_authored_slots() -> void:
	_slots.clear()
	_labels.clear()
	if slots_root == null:
		push_error("TurnQueueStrip: missing Slots HBoxContainer.")
		return
	for child in slots_root.get_children():
		if child is PanelContainer:
			var slot := child as PanelContainer
			var lbl := slot.get_node_or_null(^"Label") as Label
			if lbl != null:
				_slots.append(slot)
				_labels.append(lbl)


func _init_styles() -> void:
	_player_style = _make_style(Color(0.14, 0.25, 0.42, 0.92), Color(0.36, 0.62, 0.92, 0.8), 1)
	_enemy_style = _make_style(Color(0.36, 0.16, 0.19, 0.92), Color(0.86, 0.34, 0.38, 0.8), 1)
	_active_player_style = _make_style(Color(0.22, 0.38, 0.62, 0.98), Color(0.98, 0.8, 0.22, 1.0), 2)
	_active_enemy_style = _make_style(Color(0.52, 0.2, 0.24, 0.98), Color(0.98, 0.8, 0.22, 1.0), 2)


func _make_style(bg: Color, border: Color, border_w: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_w)
	box.set_corner_radius_all(4)
	box.content_margin_left = 7
	box.content_margin_right = 7
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	return box


func _resolve_fallback_nodes() -> void:
	if round_label == null:
		round_label = get_node_or_null(^"PanelContainer/MarginContainer/Row/RoundLabel") as Label
	if slots_root == null:
		slots_root = get_node_or_null(^"PanelContainer/MarginContainer/Row/Slots") as HBoxContainer
