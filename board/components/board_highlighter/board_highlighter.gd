class_name BoardHighlighter
extends Node3D
## Manages tile highlight layers (deployment, legal moves, captures, selection)
## and hover visual state for the board's authored BoardTile nodes.

signal deployment_visibility_changed(is_visible: bool)

var _tiles: Dictionary = {} # Vector2i -> BoardTile
var _deployment_visible: bool = false
var _selected_tile: Variant = null
var _hovered_tile: Variant = null
var _legal_moves: Array[Vector2i] = []
var _capture_tiles: Array[Vector2i] = []
var _heal_tiles: Array[Vector2i] = []
var _ability_tiles: Array[Vector2i] = []


func setup(tiles: Dictionary, deployment_visible: bool = false) -> void:
	_tiles = tiles
	_deployment_visible = deployment_visible
	refresh_highlights()


func is_deployment_visible() -> bool:
	return _deployment_visible


func get_selected_tile() -> Variant:
	return _selected_tile


func get_hovered_tile() -> Variant:
	return _hovered_tile


func get_legal_moves() -> Array[Vector2i]:
	return _legal_moves.duplicate()


func get_capture_tiles() -> Array[Vector2i]:
	return _capture_tiles.duplicate()


func has_legal_move(tile: Vector2i) -> bool:
	return tile in _legal_moves


func has_capture_tile(tile: Vector2i) -> bool:
	return tile in _capture_tiles


func set_tile_highlight(tile: Vector2i, state: BoardTile.HighlightState) -> void:
	var node := _tiles.get(tile, null) as BoardTile
	if node != null:
		node.set_highlight_state(state)


func clear_all_highlights() -> void:
	for tile_node: BoardTile in _tiles.values():
		tile_node.clear_highlight()


func set_deployment_visible(active: bool) -> void:
	if _deployment_visible == active:
		refresh_highlights()
		return
	_deployment_visible = active
	refresh_highlights()
	deployment_visibility_changed.emit(_deployment_visible)


func toggle_deployment_visible() -> bool:
	set_deployment_visible(not _deployment_visible)
	return _deployment_visible


func set_legal_actions(
	moves: Array[Vector2i],
	captures: Array[Vector2i],
	selected: Variant = null,
	heals: Array[Vector2i] = [],
	abilities: Array[Vector2i] = []
) -> void:
	_legal_moves = moves.duplicate()
	_capture_tiles = captures.duplicate()
	_heal_tiles = heals.duplicate()
	_ability_tiles = abilities.duplicate()
	_selected_tile = selected
	refresh_highlights()


func set_selected_tile(tile: Variant) -> void:
	_legal_moves.clear()
	_capture_tiles.clear()
	_heal_tiles.clear()
	_ability_tiles.clear()
	_selected_tile = tile
	refresh_highlights()


func clear_selection_highlights() -> void:
	_selected_tile = null
	_legal_moves.clear()
	_capture_tiles.clear()
	_heal_tiles.clear()
	_ability_tiles.clear()
	refresh_highlights()


func set_hovered_tile(tile: Vector2i) -> void:
	if _hovered_tile is Vector2i and _hovered_tile != tile:
		var prev_node := _tiles.get(_hovered_tile, null) as BoardTile
		if prev_node != null:
			prev_node.set_hovered(false)
	_hovered_tile = tile
	var node := _tiles.get(tile, null) as BoardTile
	if node != null:
		node.set_hovered(true)


func clear_hover() -> void:
	if _hovered_tile is Vector2i:
		var prev_node := _tiles.get(_hovered_tile, null) as BoardTile
		if prev_node != null:
			prev_node.set_hovered(false)
	_hovered_tile = null


func refresh_highlights() -> void:
	clear_all_highlights()

	if _deployment_visible:
		for tile_node: BoardTile in _tiles.values():
			if tile_node.is_deployment_tile:
				tile_node.set_highlight_state(BoardTile.HighlightState.DEPLOYMENT)

	for move_tile in _legal_moves:
		set_tile_highlight(move_tile, BoardTile.HighlightState.LEGAL_MOVE)

	for capture_tile in _capture_tiles:
		set_tile_highlight(capture_tile, BoardTile.HighlightState.CAPTURE)

	for heal_tile in _heal_tiles:
		set_tile_highlight(heal_tile, BoardTile.HighlightState.ALLY_HEAL)

	for ability_tile in _ability_tiles:
		set_tile_highlight(ability_tile, BoardTile.HighlightState.ABILITY)

	if _selected_tile is Vector2i:
		set_tile_highlight(_selected_tile, BoardTile.HighlightState.SELECTED)
