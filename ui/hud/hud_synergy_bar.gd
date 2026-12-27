class_name HudSynergyBar
extends RefCounted
## Caches, styles, and renders authored synergy badge panels inside Hud.

const ACTIVE_TEXT_COLOR := Color(0.99, 0.9, 0.56, 1.0)
const INACTIVE_TEXT_COLOR := Color(0.68, 0.74, 0.84, 0.85)

var _panels: Array[PanelContainer] = []
var _labels: Array[Label] = []
var _active_style: StyleBoxFlat
var _inactive_style: StyleBoxFlat


func setup(badges_root: VBoxContainer) -> void:
	_panels.clear()
	_labels.clear()
	_active_style = _make_style(Color(0.26, 0.22, 0.1, 0.96), Color(0.98, 0.78, 0.22, 0.95))
	_inactive_style = _make_style(Color(0.11, 0.14, 0.2, 0.82), Color(0.32, 0.38, 0.48, 0.65))
	if badges_root == null:
		return
	for child in badges_root.get_children():
		if child is PanelContainer:
			var panel := child as PanelContainer
			var lbl := panel.get_node_or_null(^"Label") as Label
			if lbl != null:
				_panels.append(panel)
				_labels.append(lbl)


func render(snapshot: Array[Dictionary]) -> void:
	for i in range(_panels.size()):
		var panel := _panels[i]
		var lbl := _labels[i]
		if i >= snapshot.size():
			panel.visible = false
			continue
		var entry := snapshot[i]
		var syn_name := str(entry.get("name", ""))
		var count := int(entry.get("count", 0))
		var target := int(entry.get("target_threshold", 0))
		var is_active := bool(entry.get("is_active", false))
		var summary := str(entry.get("effect_summary", ""))
		panel.tooltip_text = str(entry.get("tooltip", ""))
		lbl.tooltip_text = panel.tooltip_text
		if is_active and not summary.is_empty():
			lbl.text = "%s %d/%d (%s)" % [syn_name, count, target, summary]
			panel.add_theme_stylebox_override("panel", _active_style)
			lbl.add_theme_color_override("font_color", ACTIVE_TEXT_COLOR)
		else:
			lbl.text = "%s %d/%d" % [syn_name, count, target]
			panel.add_theme_stylebox_override("panel", _inactive_style)
			lbl.add_theme_color_override("font_color", INACTIVE_TEXT_COLOR)
		panel.visible = true


func _make_style(bg: Color, border: Color) -> StyleBoxFlat:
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
