class_name Board
extends Node3D
## Thin coordinator wiring the editor-authored Tiles/Units, BoardCameraRig,
## BoardInput, and Board/Components (BoardOccupancy, BoardHighlighter, BoardSelectionController).
## NOTE: Tiles are authored explicitly in board.tscn — never instantiated in code.

signal board_ready(board: Board)

@export var board_size: Vector2i = Vector2i(8, 8)
@export_range(0, 64, 1) var max_board_units: int = 8
@export var show_deployment_on_start: bool = true

@export_group("Scene References")
@export var tiles_root: Node3D
@export var units_root: Node3D
@export var components_root: Node3D
@export var highlighter: BoardHighlighter
@export var occupancy: BoardOccupancy
@export var selection_controller: BoardSelectionController
@export var camera_rig: BoardCameraRig
@export var board_input: BoardInput
@export var count_label: Label3D


func _ready() -> void:
	_resolve_fallback_nodes()
	if not _validate_wiring():
		return

	# Explicit init order: occupancy registers tiles/units first, then highlighter & selection bind to it.
	occupancy.setup(tiles_root, units_root, board_size)
	highlighter.setup(occupancy.get_tiles(), show_deployment_on_start)
	selection_controller.setup(occupancy, highlighter)
	board_input.setup(camera_rig.get_camera(), board_size)
	_update_count_label()

	_connect_signals()
	board_ready.emit(self)


func deselect_current() -> void:
	if selection_controller != null:
		selection_controller.deselect_current()


func _resolve_fallback_nodes() -> void:
	if tiles_root == null:
		tiles_root = get_node_or_null(^"Tiles") as Node3D
	if units_root == null:
		units_root = get_node_or_null(^"Units") as Node3D
	if components_root == null:
		components_root = get_node_or_null(^"Components") as Node3D
	if highlighter == null:
		highlighter = get_node_or_null(^"Components/BoardHighlighter") as BoardHighlighter
	if occupancy == null:
		occupancy = get_node_or_null(^"Components/BoardOccupancy") as BoardOccupancy
	if selection_controller == null:
		selection_controller = get_node_or_null(^"Components/BoardSelectionController") as BoardSelectionController
	if camera_rig == null:
		camera_rig = get_node_or_null(^"BoardCameraRig") as BoardCameraRig
	if board_input == null:
		board_input = get_node_or_null(^"BoardInput") as BoardInput
	if count_label == null:
		count_label = get_node_or_null(^"BoardCountLabel") as Label3D


func _validate_wiring() -> bool:
	var missing: Array[String] = []
	if tiles_root == null:
		missing.append("Tiles")
	if units_root == null:
		missing.append("Units")
	if components_root == null:
		missing.append("Components")
	if highlighter == null:
		missing.append("Components/BoardHighlighter")
	if occupancy == null:
		missing.append("Components/BoardOccupancy")
	if selection_controller == null:
		missing.append("Components/BoardSelectionController")
	if camera_rig == null:
		missing.append("BoardCameraRig")
	if board_input == null:
		missing.append("BoardInput")
	if count_label == null:
		missing.append("BoardCountLabel")

	if missing.is_empty():
		return true

	var msg := "Board missing required nodes: %s" % ", ".join(missing)
	push_error(msg)
	return false


func _connect_signals() -> void:
	board_input.tile_hovered.connect(highlighter.set_hovered_tile)
	board_input.tile_unhovered.connect(highlighter.clear_hover)
	board_input.tile_activated.connect(selection_controller.activate_tile)
	board_input.cancel_requested.connect(selection_controller.deselect_current)
	board_input.toggle_deployment_requested.connect(highlighter.toggle_deployment_visible)
	occupancy.occupancy_changed.connect(_on_occupancy_changed)


func _on_occupancy_changed(_tile: Vector2i, _unit: BaseUnit) -> void:
	_update_count_label()


func _update_count_label() -> void:
	if count_label == null or occupancy == null:
		return
	count_label.text = "BOARD  %d/%d" % [occupancy.get_player_unit_count(), max_board_units]
