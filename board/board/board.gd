<<<<<<< HEAD
class_name Board
extends Node3D
## Manages the editor-authored 8x8 grid of BoardTile nodes, visual highlight states,
## unit occupancy, and cross-platform tile picking signals.
## NOTE: Tiles are authored explicitly in board.tscn — never instantiated in code.

@export var board_size: Vector2i = Vector2i(8, 8)
@export var show_deployment_on_start: bool = true

var _tiles: Dictionary = {} # Vector2i -> BoardTile
var _units_by_tile: Dictionary = {} # Vector2i -> BaseUnit
var _selected_unit: BaseUnit = null
var _selected_tile: Variant = null
var _hovered_tile: Variant = null
var _legal_moves: Array[Vector2i] = []
var _capture_tiles: Array[Vector2i] = []
var _deployment_visible: bool = false

@onready var tiles_root: Node3D = $Tiles
@onready var units_root: Node3D = $Units
@onready var camera_rig: BoardCameraRig = $BoardCameraRig
@onready var board_input: BoardInput = $BoardInput


func _ready() -> void:
	_register_authored_tiles()
	_register_authored_units()

	if camera_rig != null and board_input != null:
		board_input.setup(camera_rig.get_camera(), board_size)
		board_input.tile_hovered.connect(_on_tile_hovered)
		board_input.tile_unhovered.connect(_on_tile_unhovered)
		board_input.tile_activated.connect(_on_tile_activated)
		board_input.cancel_requested.connect(_on_cancel_requested)
		board_input.toggle_deployment_requested.connect(_on_toggle_deployment_requested)

	_deployment_visible = show_deployment_on_start
	_refresh_highlights()


func get_tile_node(tile: Vector2i) -> BoardTile:
	return _tiles.get(tile, null) as BoardTile


func get_unit_at(tile: Vector2i) -> BaseUnit:
	return _units_by_tile.get(tile, null) as BaseUnit


func tile_to_world(tile: Vector2i) -> Vector3:
	var node := get_tile_node(tile)
	if node != null:
		return node.get_surface_center()
	return Vector3(
		float(tile.x) - (float(board_size.x - 1) * 0.5),
		0.05,
		(float(board_size.y - 1) * 0.5) - float(tile.y)
	)


func is_in_bounds(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.x < board_size.x and tile.y >= 0 and tile.y < board_size.y


func set_tile_highlight(tile: Vector2i, state: BoardTile.HighlightState) -> void:
	var node := get_tile_node(tile)
	if node != null:
		node.set_highlight_state(state)


func clear_all_highlights() -> void:
	for tile_node: BoardTile in _tiles.values():
		tile_node.clear_highlight()


func show_deployment_zone(active: bool) -> void:
	_deployment_visible = active
	_refresh_highlights()


func show_legal_actions(moves: Array[Vector2i], captures: Array[Vector2i], selected: Variant = null) -> void:
	_legal_moves = moves.duplicate()
	_capture_tiles = captures.duplicate()
	_selected_tile = selected
	_refresh_highlights()


func deselect_current() -> void:
	if _selected_unit != null:
		_selected_unit.deselect()
		_selected_unit = null
	_selected_tile = null
	_legal_moves.clear()
	_capture_tiles.clear()
	_refresh_highlights()
	_emit_tile_deselected()


func _register_authored_tiles() -> void:
	_tiles.clear()
	if tiles_root == null:
		push_error("Board: missing 'Tiles' node in board.tscn.")
		return
	for child in tiles_root.get_children():
		if child is BoardTile:
			var tile := child as BoardTile
			_tiles[tile.grid_pos] = tile


func _register_authored_units() -> void:
	_units_by_tile.clear()
	if units_root == null:
		return
	for child in units_root.get_children():
		if child is BaseUnit:
			var unit := child as BaseUnit
			_units_by_tile[unit.grid_pos] = unit
			unit.global_position = tile_to_world(unit.grid_pos)


func _refresh_highlights() -> void:
	clear_all_highlights()

	if _deployment_visible:
		for tile_pos: Vector2i in _tiles:
			var tile_node: BoardTile = _tiles[tile_pos]
			if tile_node.is_deployment_tile:
				tile_node.set_highlight_state(BoardTile.HighlightState.DEPLOYMENT)

	for move_tile in _legal_moves:
		set_tile_highlight(move_tile, BoardTile.HighlightState.LEGAL_MOVE)

	for capture_tile in _capture_tiles:
		set_tile_highlight(capture_tile, BoardTile.HighlightState.CAPTURE)

	if _selected_tile is Vector2i:
		set_tile_highlight(_selected_tile, BoardTile.HighlightState.SELECTED)


func _compute_unit_actions(unit: BaseUnit) -> Dictionary:
	var moves: Array[Vector2i] = []
	var captures: Array[Vector2i] = []
	if unit == null:
		return {"moves": moves, "captures": captures}

	var movement: Dictionary = unit.get_movement_def()
	if movement.is_empty():
		return {"moves": moves, "captures": captures}

	var y_sign: int = 1 if unit.is_player() else -1
	var move_type: String = str(movement.get("type", "step"))
	var origin: Vector2i = unit.grid_pos
	var has_separate_attacks: bool = movement.has("attack_offsets")

	if move_type == "slide":
		var max_dist: int = int(movement.get("max_distance", 7))
		for raw_dir in movement.get("directions", []):
			var step_dir := Vector2i(int(raw_dir[0]), int(raw_dir[1]) * y_sign)
			for dist in range(1, max_dist + 1):
				var candidate := origin + step_dir * dist
				if not is_in_bounds(candidate):
					break
				var occupant := get_unit_at(candidate)
				if occupant == null:
					moves.append(candidate)
				else:
					if occupant.team != unit.team and not has_separate_attacks:
						captures.append(candidate)
					break
	else:
		# "step" or "jump"
		for raw_offset in movement.get("offsets", []):
			var candidate := origin + Vector2i(int(raw_offset[0]), int(raw_offset[1]) * y_sign)
			if not is_in_bounds(candidate):
				continue
			var occupant := get_unit_at(candidate)
			if occupant == null:
				moves.append(candidate)
			elif occupant.team != unit.team and not has_separate_attacks:
				captures.append(candidate)

	if has_separate_attacks:
		for raw_atk in movement.get("attack_offsets", []):
			var candidate := origin + Vector2i(int(raw_atk[0]), int(raw_atk[1]) * y_sign)
			if not is_in_bounds(candidate):
				continue
			var occupant := get_unit_at(candidate)
			if occupant != null and occupant.team != unit.team:
				captures.append(candidate)

	return {"moves": moves, "captures": captures}


func _select_unit(unit: BaseUnit) -> void:
	if _selected_unit != null and _selected_unit != unit:
		_selected_unit.deselect()

	_selected_unit = unit
	_selected_tile = unit.grid_pos
	var actions := _compute_unit_actions(unit)
	_legal_moves = actions["moves"]
	_capture_tiles = actions["captures"]
	unit.select()
	_refresh_highlights()
	_emit_tile_selected(unit.grid_pos)


func _on_tile_hovered(tile: Vector2i) -> void:
	if _hovered_tile is Vector2i and _hovered_tile != tile:
		var prev_node := get_tile_node(_hovered_tile)
		if prev_node != null:
			prev_node.set_hovered(false)
	_hovered_tile = tile
	var node := get_tile_node(tile)
	if node != null:
		node.set_hovered(true)


func _on_tile_unhovered() -> void:
	if _hovered_tile is Vector2i:
		var prev_node := get_tile_node(_hovered_tile)
		if prev_node != null:
			prev_node.set_hovered(false)
	_hovered_tile = null


func _on_tile_activated(tile: Vector2i) -> void:
	if not is_in_bounds(tile):
		return

	# Execute move or attack if a unit is currently selected and tile is actionable.
	if _selected_unit != null:
		if tile in _capture_tiles:
			var target_unit := get_unit_at(tile)
			_selected_unit.attack_tile(tile, tile_to_world(tile))
			if target_unit != null:
				target_unit.play_hit_flash()
			deselect_current()
			return
		if tile in _legal_moves:
			var old_tile := _selected_unit.grid_pos
			_units_by_tile.erase(old_tile)
			_units_by_tile[tile] = _selected_unit
			var moving_unit := _selected_unit
			deselect_current()
			moving_unit.move_to_tile(tile, tile_to_world(tile))
			return
		if tile == _selected_unit.grid_pos:
			deselect_current()
			return

	# Otherwise select unit on that tile, or highlight empty tile selection.
	var occupant := get_unit_at(tile)
	if occupant != null:
		_select_unit(occupant)
		return

	if _selected_unit != null:
		_selected_unit.deselect()
		_selected_unit = null
	_legal_moves.clear()
	_capture_tiles.clear()
	_selected_tile = tile
	_refresh_highlights()
	_emit_tile_selected(tile)


func _on_cancel_requested() -> void:
	deselect_current()


func _on_toggle_deployment_requested() -> void:
	show_deployment_zone(not _deployment_visible)


func _emit_tile_selected(tile: Vector2i) -> void:
	var bus := get_node_or_null("/root/EventBus")
	if bus != null:
		bus.emit_signal("tile_selected", tile)


func _emit_tile_deselected() -> void:
	var bus := get_node_or_null("/root/EventBus")
	if bus != null:
		bus.emit_signal("tile_deselected")
=======
extends Node3D
## Placeholder: the board. Tiles will be authored as nodes in board.tscn, not generated in code.
>>>>>>> 92e0a5cfdb36e5ec38577da57806fa0f1eeb994a
