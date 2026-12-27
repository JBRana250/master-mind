@tool
class_name BoardTile
extends MeshInstance3D
## A single authored 3D tile on the Master Mind board.
## Coordinates, deployment flag, and visual highlight states are editable in the Inspector.

enum HighlightState {
	NONE,
	DEPLOYMENT,
	LEGAL_MOVE,
	CAPTURE,
	SELECTED,
	ALLY_HEAL,
	ABILITY,
}

const LIGHT_TILE_COLOR := Color(0.90, 0.86, 0.78, 1.0)
const DARK_TILE_COLOR := Color(0.35, 0.40, 0.47, 1.0)

const STATE_COLORS: Dictionary = {
	HighlightState.DEPLOYMENT: Color(0.18, 0.62, 0.90, 0.34),
	HighlightState.LEGAL_MOVE: Color(0.16, 0.84, 0.44, 0.54),
	HighlightState.CAPTURE: Color(0.94, 0.22, 0.26, 0.62),
	HighlightState.SELECTED: Color(0.98, 0.78, 0.16, 0.62),
	HighlightState.ALLY_HEAL: Color(0.18, 0.88, 0.72, 0.58),
	HighlightState.ABILITY: Color(0.72, 0.40, 0.96, 0.58),
}

const HOVER_BORDER_COLOR := Color(1.0, 0.98, 0.86, 0.95)
const HOVER_FILL_COLOR := Color(1.0, 1.0, 1.0, 0.14)

@export var grid_pos: Vector2i = Vector2i.ZERO:
	set(value):
		grid_pos = value
		if is_inside_tree():
			set_meta(&"grid_x", value.x)
			set_meta(&"grid_y", value.y)

@export var is_dark_tile: bool = false:
	set(value):
		is_dark_tile = value
		if is_node_ready():
			_apply_base_material()

@export var is_deployment_tile: bool = false:
	set(value):
		is_deployment_tile = value
		if is_inside_tree():
			set_meta(&"tile_type", "deployment" if value else "enemy")

@export var highlight_state: HighlightState = HighlightState.NONE:
	set(value):
		highlight_state = value
		if is_node_ready():
			_apply_highlight()

@export var is_hovered: bool = false:
	set(value):
		is_hovered = value
		if is_node_ready():
			_apply_hover()

var _base_mat: StandardMaterial3D
var _state_mat: StandardMaterial3D
var _hover_fill_mat: StandardMaterial3D
var _hover_border_mat: StandardMaterial3D

@onready var _state_overlay: MeshInstance3D = $StateOverlay
@onready var _hover_fill: MeshInstance3D = $HoverFill
@onready var _hover_frame: Node3D = $HoverFrame
@onready var _click_body: StaticBody3D = $ClickBody


func _ready() -> void:
	_ensure_materials()
	set_meta(&"grid_x", grid_pos.x)
	set_meta(&"grid_y", grid_pos.y)
	set_meta(&"tile_type", "deployment" if is_deployment_tile else "enemy")
	if _click_body != null:
		_click_body.set_meta(&"board_tile", self)
	_apply_base_material()
	_apply_highlight()
	_apply_hover()


func set_highlight_state(new_state: HighlightState) -> void:
	highlight_state = new_state


func set_hovered(hovered: bool) -> void:
	is_hovered = hovered


func clear_highlight() -> void:
	highlight_state = HighlightState.NONE


func get_surface_center() -> Vector3:
	return global_position + Vector3(0.0, 0.05, 0.0)


func _ensure_materials() -> void:
	if _base_mat == null:
		_base_mat = StandardMaterial3D.new()
		_base_mat.roughness = 0.72
		_base_mat.metallic = 0.04
		material_override = _base_mat

	if _state_mat == null and _state_overlay != null:
		_state_mat = StandardMaterial3D.new()
		_state_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_state_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_state_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_state_overlay.material_override = _state_mat

	if _hover_fill_mat == null and _hover_fill != null:
		_hover_fill_mat = StandardMaterial3D.new()
		_hover_fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_hover_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hover_fill_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_hover_fill_mat.albedo_color = HOVER_FILL_COLOR
		_hover_fill.material_override = _hover_fill_mat

	if _hover_border_mat == null and _hover_frame != null:
		_hover_border_mat = StandardMaterial3D.new()
		_hover_border_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_hover_border_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hover_border_mat.albedo_color = HOVER_BORDER_COLOR
		for child in _hover_frame.get_children():
			if child is MeshInstance3D:
				(child as MeshInstance3D).material_override = _hover_border_mat


func _apply_base_material() -> void:
	_ensure_materials()
	if _base_mat != null:
		_base_mat.albedo_color = DARK_TILE_COLOR if is_dark_tile else LIGHT_TILE_COLOR


func _apply_highlight() -> void:
	_ensure_materials()
	if _state_overlay == null or _state_mat == null:
		return
	if highlight_state == HighlightState.NONE:
		_state_overlay.visible = false
		return
	_state_mat.albedo_color = STATE_COLORS.get(highlight_state, Color(1, 1, 1, 0))
	_state_overlay.visible = true


func _apply_hover() -> void:
	_ensure_materials()
	if _hover_fill != null:
		_hover_fill.visible = is_hovered
	if _hover_frame != null:
		_hover_frame.visible = is_hovered
