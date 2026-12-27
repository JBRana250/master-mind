class_name ActionButtonRow
extends Button
## Reusable tactical action button row displaying a platform-adaptive shortcut
## badge (keycap, rounded gamepad pill, or hidden on touch), label, and subtitle.

@export_group("Scene References")
@export var badge_panel: PanelContainer
@export var badge_label: Label
@export var title_label: Label
@export var subtitle_label: Label

const VARIATION_NORMAL := &"TacticalActionButton"
const VARIATION_SELECTED := &"TacticalActionButtonSelected"
const VARIATION_KEYCAP := &"TacticalKeycap"
const VARIATION_GAMEPAD := &"TacticalGamepadPill"


func _ready() -> void:
	_resolve_fallback_nodes()


func configure(action_title: String, subtitle: String, _is_disabled: bool, is_selected: bool) -> void:
	if title_label != null:
		title_label.text = action_title
		title_label.modulate = Color(0.95, 0.84, 0.56, 1.0) if is_selected else (Color(0.5, 0.55, 0.62, 0.72) if _is_disabled else Color(0.92, 0.94, 0.97, 1.0))
	if subtitle_label != null:
		subtitle_label.text = subtitle
		subtitle_label.visible = not subtitle.is_empty()
		subtitle_label.modulate = Color(0.86, 0.76, 0.48, 0.92) if is_selected else (Color(0.46, 0.51, 0.58, 0.7) if _is_disabled else Color(0.64, 0.71, 0.79, 0.95))
	disabled = _is_disabled
	theme_type_variation = VARIATION_SELECTED if is_selected else VARIATION_NORMAL
	if badge_panel != null:
		badge_panel.modulate = Color(1.0, 0.92, 0.72, 1.0) if is_selected else (Color(0.6, 0.64, 0.7, 0.55) if _is_disabled else Color(1.0, 1.0, 1.0, 1.0))


func set_shortcut_badge(_text: String, badge_kind: StringName) -> void:
	if badge_panel == null or badge_label == null:
		return
	var should_show := badge_kind != &"hidden" and not _text.is_empty()
	badge_panel.visible = should_show
	if not should_show:
		return
	badge_label.text = _text
	badge_panel.theme_type_variation = VARIATION_GAMEPAD if badge_kind == &"gamepad_pill" else VARIATION_KEYCAP


func _resolve_fallback_nodes() -> void:
	if badge_panel == null: badge_panel = get_node_or_null(^"Content/Badge") as PanelContainer
	if badge_label == null: badge_label = get_node_or_null(^"Content/Badge/BadgeLabel") as Label
	if title_label == null: title_label = get_node_or_null(^"Content/TextStack/TitleLabel") as Label
	if subtitle_label == null: subtitle_label = get_node_or_null(^"Content/TextStack/SubtitleLabel") as Label
