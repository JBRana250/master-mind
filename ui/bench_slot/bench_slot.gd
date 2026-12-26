class_name BenchSlot
extends MeshInstance3D
## Authored 3D bench slot tile extending from the player's side of the board.
## Hosts a clickable StaticBody3D (layer 2), selection/hover overlays, and slot index label.

signal slot_activated(slot_index: int)

const BASE_COLOR_LIGHT := Color(0.24, 0.29, 0.37, 1.0)
const BASE_COLOR_DARK := Color(0.18, 0.22, 0.29, 1.0)
const SELECTED_COLOR := Color(0.98, 0.78, 0.16, 0.62)
const HOVER_BORDER_COLOR := Color(1.0, 0.98, 0.86, 0.95)
const HOVER_FILL_COLOR := Color(1.0, 1.0, 1.0, 0.14)

@export var slot_index: int = 0:
	set(value):
		slot_index = value
		if is_node_ready():
			_sync_label()

@export var is_dark_slot: bool = false:
	set(value):
		is_dark_slot = value
		if is_node_ready():
			_apply_base_material()

@export var is_selected: bool = false:
	set(value):
		is_selected = value
		if is_node_ready():
			_apply_visual_state()

@export var is_hovered: bool = false:
	set(value):
		is_hovered = value
		if is_node_ready():
			_apply_visual_state()

@export_group("Scene References")
@export var state_overlay: MeshInstance3D
@export var hover_fill: MeshInstance3D
@export var hover_frame: Node3D
@export var index_label: Label3D
@export var click_body: StaticBody3D

var _base_mat: StandardMaterial3D
var _state_mat: StandardMaterial3D
var _hover_fill_mat: StandardMaterial3D
var _hover_border_mat: StandardMaterial3D


func _ready() -> void:
	_resolve_fallback_nodes()
	_ensure_materials()
	if click_body != null:
		click_body.set_meta(&"bench_slot", self)
	_sync_label()
	_apply_base_material()
	_apply_visual_state()


func get_surface_center() -> Vector3:
	return global_position + Vector3(0.0, 0.05, 0.0)


func set_selected(selected: bool) -> void:
	is_selected = selected


func set_hovered(hovered: bool) -> void:
	is_hovered = hovered


func set_unit(unit: BaseUnit) -> void:
	if index_label == null:
		return
	if unit == null or not is_instance_valid(unit):
		index_label.text = "B%d" % (slot_index + 1)
		index_label.modulate = Color(0.75, 0.82, 0.94, 0.85)
	else:
		index_label.text = "B%d · %s" % [slot_index + 1, unit.troop_id.capitalize()]
		index_label.modulate = Color(0.98, 0.92, 0.72, 1.0)


func activate() -> void:
	slot_activated.emit(slot_index)


func _sync_label() -> void:
	if index_label != null:
		index_label.text = "B%d" % (slot_index + 1)


func _ensure_materials() -> void:
	if _base_mat == null:
		_base_mat = StandardMaterial3D.new()
		_base_mat.roughness = 0.72
		_base_mat.metallic = 0.06
		material_override = _base_mat

	if _state_mat == null and state_overlay != null:
		_state_mat = StandardMaterial3D.new()
		_state_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_state_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_state_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_state_mat.albedo_color = SELECTED_COLOR
		state_overlay.material_override = _state_mat

	if _hover_fill_mat == null and hover_fill != null:
		_hover_fill_mat = StandardMaterial3D.new()
		_hover_fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_hover_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hover_fill_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_hover_fill_mat.albedo_color = HOVER_FILL_COLOR
		hover_fill.material_override = _hover_fill_mat

	if _hover_border_mat == null and hover_frame != null:
		_hover_border_mat = StandardMaterial3D.new()
		_hover_border_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_hover_border_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hover_border_mat.albedo_color = HOVER_BORDER_COLOR
		for child in hover_frame.get_children():
			if child is MeshInstance3D:
				(child as MeshInstance3D).material_override = _hover_border_mat


func _apply_base_material() -> void:
	_ensure_materials()
	if _base_mat != null:
		_base_mat.albedo_color = BASE_COLOR_DARK if is_dark_slot else BASE_COLOR_LIGHT


func _apply_visual_state() -> void:
	if state_overlay != null:
		state_overlay.visible = is_selected
	if hover_fill != null:
		hover_fill.visible = is_hovered
	if hover_frame != null:
		hover_frame.visible = is_hovered


func _resolve_fallback_nodes() -> void:
	if state_overlay == null:
		state_overlay = get_node_or_null(^"StateOverlay") as MeshInstance3D
	if hover_fill == null:
		hover_fill = get_node_or_null(^"HoverFill") as MeshInstance3D
	if hover_frame == null:
		hover_frame = get_node_or_null(^"HoverFrame") as Node3D
	if index_label == null:
		index_label = get_node_or_null(^"IndexLabel") as Label3D
	if click_body == null:
		click_body = get_node_or_null(^"ClickBody") as StaticBody3D
