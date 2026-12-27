class_name UnitInfoBadge
extends PanelContainer
## Displays the active unit's billboarded sprite portrait, name/star tier,
## primary role tag badge, HP bar with numeric value, and AGI readout.

@export_group("Scene References")
@export var portrait_rect: TextureRect
@export var portrait_fallback_label: Label
@export var name_label: Label
@export var role_badge: PanelContainer
@export var role_label: Label
@export var hp_bar: ProgressBar
@export var hp_label: Label
@export var agi_label: Label

var _bound_unit: BaseUnit = null


func _ready() -> void:
	_resolve_fallback_nodes()


func _exit_tree() -> void:
	_disconnect_unit()


func bind_unit(unit: BaseUnit) -> void:
	if _bound_unit != unit:
		_disconnect_unit()
		_bound_unit = unit
		_connect_unit()
	_refresh_all()


func clear() -> void:
	_disconnect_unit()
	_bound_unit = null
	if portrait_rect != null:
		portrait_rect.texture = null
		portrait_rect.visible = false
	if portrait_fallback_label != null:
		portrait_fallback_label.text = ""
		portrait_fallback_label.visible = false
	if name_label != null:
		name_label.text = ""
	if role_badge != null:
		role_badge.visible = false
	if hp_bar != null:
		hp_bar.value = 0.0
	if hp_label != null:
		hp_label.text = "HP 0 / 0"
	if agi_label != null:
		agi_label.text = "AGI: 0"


func _refresh_all() -> void:
	if _bound_unit == null or not is_instance_valid(_bound_unit):
		return
	var stats := _bound_unit.stats_component
	var display_name := _get_unit_display_name(_bound_unit)
	if name_label != null:
		name_label.text = "%s · %d★" % [display_name.to_upper(), clampi(_bound_unit.star, 1, 3)]
	var role_text := _resolve_role_tag(stats)
	if role_badge != null and role_label != null:
		role_label.text = role_text.to_upper()
		role_badge.visible = not role_text.is_empty()
	_refresh_portrait(_bound_unit, display_name)
	_refresh_hp()
	_refresh_agi()


func _refresh_portrait(unit: BaseUnit, display_name: String) -> void:
	var tex: Texture2D = _resolve_unit_texture(unit)
	if portrait_rect != null:
		portrait_rect.texture = tex
		portrait_rect.visible = tex != null
	if portrait_fallback_label != null:
		portrait_fallback_label.text = display_name.substr(0, 1).to_upper() if not display_name.is_empty() else "?"
		portrait_fallback_label.visible = tex == null


func _refresh_hp() -> void:
	if _bound_unit == null or not is_instance_valid(_bound_unit) or _bound_unit.stats_component == null:
		return
	var stats := _bound_unit.stats_component
	var cur := maxi(0, stats.hp)
	var maximum := maxi(1, stats.max_hp)
	if hp_bar != null:
		hp_bar.max_value = float(maximum)
		hp_bar.value = float(clampi(cur, 0, maximum))
	if hp_label != null:
		hp_label.text = ("HP %d / %d (+%d)" % [cur, maximum, stats.shield]) if stats.shield > 0 else ("HP %d / %d" % [cur, maximum])


func _refresh_agi() -> void:
	if agi_label == null:
		return
	var agi := _bound_unit.stats_component.agility if (_bound_unit != null and is_instance_valid(_bound_unit) and _bound_unit.stats_component != null) else 0
	agi_label.text = "AGI: %d" % agi


static func _resolve_unit_texture(unit: BaseUnit) -> Texture2D:
	if unit.sprite_display != null and unit.sprite_display.sprite_texture != null:
		return unit.sprite_display.sprite_texture
	if unit.sprite_texture != null:
		return unit.sprite_texture
	return UnitFactory.get_sprite_texture(unit.troop_id)


static func _resolve_role_tag(stats: UnitStats) -> String:
	if stats == null:
		return ""
	for tag in stats.tags:
		if not tag.is_empty() and tag.to_lower() != "kingdom":
			return tag
	if not stats.tags.is_empty():
		return stats.tags[0]
	return stats.archetype


static func _get_unit_display_name(unit: BaseUnit) -> String:
	if unit.stats_component != null and not unit.stats_component.display_name.is_empty():
		return unit.stats_component.display_name
	return unit.troop_id.capitalize()


func _connect_unit() -> void:
	if _bound_unit == null or _bound_unit.stats_component == null:
		return
	var stats := _bound_unit.stats_component
	if not stats.hp_changed.is_connected(_on_hp_changed):
		stats.hp_changed.connect(_on_hp_changed)
	if not stats.shield_changed.is_connected(_on_shield_changed):
		stats.shield_changed.connect(_on_shield_changed)
	if not stats.stats_changed.is_connected(_on_stats_changed):
		stats.stats_changed.connect(_on_stats_changed)


func _disconnect_unit() -> void:
	if _bound_unit == null or not is_instance_valid(_bound_unit) or _bound_unit.stats_component == null:
		return
	var stats := _bound_unit.stats_component
	if stats.hp_changed.is_connected(_on_hp_changed):
		stats.hp_changed.disconnect(_on_hp_changed)
	if stats.shield_changed.is_connected(_on_shield_changed):
		stats.shield_changed.disconnect(_on_shield_changed)
	if stats.stats_changed.is_connected(_on_stats_changed):
		stats.stats_changed.disconnect(_on_stats_changed)


func _on_hp_changed(_current: int, _maximum: int) -> void:
	_refresh_hp()


func _on_shield_changed(_current: int) -> void:
	_refresh_hp()


func _on_stats_changed() -> void:
	_refresh_all()


func _resolve_fallback_nodes() -> void:
	if portrait_rect == null: portrait_rect = get_node_or_null(^"Row/PortraitFrame/Portrait") as TextureRect
	if portrait_fallback_label == null: portrait_fallback_label = get_node_or_null(^"Row/PortraitFrame/FallbackLabel") as Label
	if name_label == null: name_label = get_node_or_null(^"Row/InfoColumn/TitleRow/NameLabel") as Label
	if role_badge == null: role_badge = get_node_or_null(^"Row/InfoColumn/RoleBadge") as PanelContainer
	if role_label == null: role_label = get_node_or_null(^"Row/InfoColumn/RoleBadge/RoleLabel") as Label
	if hp_bar == null: hp_bar = get_node_or_null(^"Row/InfoColumn/HpRow/HpBar") as ProgressBar
	if hp_label == null: hp_label = get_node_or_null(^"Row/InfoColumn/HpRow/HpBar/HpLabel") as Label
	if agi_label == null: agi_label = get_node_or_null(^"Row/InfoColumn/AgiLabel") as Label
