class_name TransformChoiceDialog
extends Control
## Editor-authored modal letting the player pick a target troop for a multi-option transform
## (e.g. 1-star Pawn Promotion: Knight or Bishop) when Auto-Play is off.

signal choice_selected(troop_id: String)

@export_group("Scene References")
@export var title_label: Label
@export var subtitle_label: Label
@export var buttons_root: HBoxContainer

var _option_buttons: Array[Button] = []
var _option_ids: Array[String] = []


func _ready() -> void:
	_resolve_fallback_nodes()
	_cache_buttons()
	visible = false


func show_choices(ability_name: String, unit_label: String, choices: Array[String]) -> void:
	if _option_buttons.is_empty():
		_resolve_fallback_nodes()
		_cache_buttons()
	_option_ids = choices.duplicate()
	if title_label != null:
		title_label.text = ability_name
	if subtitle_label != null:
		subtitle_label.text = "Choose what %s transforms into:" % unit_label
	for i in range(_option_buttons.size()):
		var btn := _option_buttons[i]
		if i < _option_ids.size():
			var troop_id := _option_ids[i]
			btn.text = _format_troop_name(troop_id)
			var tex := UnitFactory.get_sprite_texture(troop_id)
			btn.icon = tex
			btn.visible = true
		else:
			btn.visible = false
	visible = true


func hide_dialog() -> void:
	_option_ids.clear()
	visible = false


func _cache_buttons() -> void:
	_option_buttons.clear()
	if buttons_root == null:
		return
	for child in buttons_root.get_children():
		if child is Button:
			var btn := child as Button
			var idx := _option_buttons.size()
			var cb := _on_option_pressed.bind(idx)
			if not btn.pressed.is_connected(cb):
				btn.pressed.connect(cb)
			_option_buttons.append(btn)


func _on_option_pressed(index: int) -> void:
	if index < 0 or index >= _option_ids.size():
		return
	var chosen := _option_ids[index]
	hide_dialog()
	choice_selected.emit(chosen)


func _format_troop_name(troop_id: String) -> String:
	var game_data := get_node_or_null(^"/root/GameData")
	if game_data != null and bool(game_data.get("is_loaded")):
		var def: Dictionary = game_data.call("get_troop", troop_id)
		if not def.is_empty() and def.has("name"):
			return str(def["name"])
	return troop_id.capitalize()


func _resolve_fallback_nodes() -> void:
	if title_label == null:
		title_label = get_node_or_null(^"CenterContainer/Panel/Margin/VBox/TitleLabel") as Label
	if subtitle_label == null:
		subtitle_label = get_node_or_null(^"CenterContainer/Panel/Margin/VBox/SubtitleLabel") as Label
	if buttons_root == null:
		buttons_root = get_node_or_null(^"CenterContainer/Panel/Margin/VBox/ButtonsRow") as HBoxContainer
