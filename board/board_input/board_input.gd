class_name BoardInput
extends Node
## Cross-platform pointer/touch/cursor input coordinator emitting unified board/bench/shop signals.
## Delegates 3D raycasting to BoardRaycaster and InputMap parsing to BoardCursorActions.

signal tile_hovered(tile: Vector2i)
signal tile_unhovered()
signal tile_activated(tile: Vector2i)
signal bench_slot_hovered(slot_index: int)
signal bench_slot_activated(slot_index: int)
signal shop_slot_hovered(slot_index: int)
signal shop_slot_activated(slot_index: int)
signal shop_action_activated(action_id: StringName)
signal extension_unhovered()
signal cancel_requested()
signal toggle_deployment_requested()

const CLICK_DRAG_THRESHOLD := 12.0
const TAP_DRAG_THRESHOLD := 18.0

@export var board_size: Vector2i = Vector2i(8, 8)
@export var cursor_pos: Vector2i = Vector2i(0, 0)

var _camera: Camera3D
var _hovered_tile: Variant = null
var _hovered_ext: Dictionary = {}
var _mouse_press_pos: Vector2 = Vector2.ZERO
var _mouse_pressed: bool = false
var _touch_press_positions: Dictionary = {}
var _active_touch_count: int = 0
var _using_cursor: bool = false


func setup(camera: Camera3D, size: Vector2i) -> void:
	_camera = camera
	board_size = size


func get_hovered_tile() -> Variant:
	return _hovered_tile


func _unhandled_input(event: InputEvent) -> void:
	if _handle_actions(event):
		return
	if event is InputEventMouseMotion:
		_using_cursor = false
		_update_hover_from_screen_pos((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
	elif event is InputEventScreenTouch:
		_handle_screen_touch(event as InputEventScreenTouch)


func _handle_mouse_button(mb: InputEventMouseButton) -> void:
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		_mouse_pressed = true
		_mouse_press_pos = mb.position
		_using_cursor = false
		_update_hover_from_screen_pos(mb.position)
	elif _mouse_pressed:
		_mouse_pressed = false
		if mb.position.distance_to(_mouse_press_pos) <= CLICK_DRAG_THRESHOLD:
			_activate_at_screen_pos(mb.position)


func _handle_screen_touch(st: InputEventScreenTouch) -> void:
	if st.pressed:
		_active_touch_count += 1
		_touch_press_positions[st.index] = st.position
		if _active_touch_count == 1:
			_using_cursor = false
			_update_hover_from_screen_pos(st.position)
	else:
		var start_pos: Vector2 = _touch_press_positions.get(st.index, st.position)
		_touch_press_positions.erase(st.index)
		var was_single_touch := _active_touch_count == 1
		_active_touch_count = max(0, _active_touch_count - 1)
		if was_single_touch and st.position.distance_to(start_pos) <= TAP_DRAG_THRESHOLD:
			_activate_at_screen_pos(st.position)


func _handle_actions(event: InputEvent) -> bool:
	var action := BoardCursorActions.parse_action(event)
	if action.is_empty():
		return false
	match action["type"]:
		&"move":
			var move_dir: Vector2i = action["dir"]
			if not _using_cursor and _hovered_tile is Vector2i:
				cursor_pos = _hovered_tile
			_using_cursor = true
			cursor_pos = Vector2i(
				clampi(cursor_pos.x + move_dir.x, 0, board_size.x - 1),
				clampi(cursor_pos.y + move_dir.y, 0, board_size.y - 1)
			)
			_set_hovered_tile(cursor_pos)
		&"confirm":
			var target: Vector2i = _hovered_tile if _hovered_tile is Vector2i else cursor_pos
			_set_hovered_tile(target)
			tile_activated.emit(target)
		&"cancel":
			cancel_requested.emit()
		&"toggle_deployment":
			toggle_deployment_requested.emit()
	get_viewport().set_input_as_handled()
	return true


func _activate_at_screen_pos(screen_pos: Vector2) -> void:
	var hit := BoardRaycaster.raycast_target(_camera, screen_pos) if is_inside_tree() else {}
	match str(hit.get("kind", "")):
		"tile":
			var tile: Vector2i = hit["tile"]
			cursor_pos = tile
			_set_hovered_extension({})
			_set_hovered_tile(tile)
			tile_activated.emit(tile)
		"bench":
			_set_hovered_tile(null)
			_set_hovered_extension(hit)
			bench_slot_activated.emit(int(hit["index"]))
		"shop":
			_set_hovered_tile(null)
			_set_hovered_extension(hit)
			shop_slot_activated.emit(int(hit["index"]))
		"shop_action":
			_set_hovered_tile(null)
			_set_hovered_extension({})
			shop_action_activated.emit(hit["action"] as StringName)
		_:
			_set_hovered_tile(null)
			_set_hovered_extension({})
			cancel_requested.emit()


func _update_hover_from_screen_pos(screen_pos: Vector2) -> void:
	var hit := BoardRaycaster.raycast_target(_camera, screen_pos) if is_inside_tree() else {}
	var kind := str(hit.get("kind", ""))
	if kind == "tile":
		_set_hovered_extension({})
		_set_hovered_tile(hit["tile"])
	elif kind == "bench" or kind == "shop":
		_set_hovered_tile(null)
		_set_hovered_extension(hit)
	else:
		_set_hovered_tile(null)
		_set_hovered_extension({})


func _set_hovered_tile(new_tile: Variant) -> void:
	if _hovered_tile == new_tile:
		return
	_hovered_tile = new_tile
	if _hovered_tile is Vector2i:
		tile_hovered.emit(_hovered_tile)
	else:
		tile_unhovered.emit()


func _set_hovered_extension(hit: Dictionary) -> void:
	if _hovered_ext.get("kind", "") == hit.get("kind", "") and _hovered_ext.get("index", -1) == hit.get("index", -1):
		return
	_hovered_ext = hit
	var kind := str(hit.get("kind", ""))
	if kind == "bench":
		bench_slot_hovered.emit(int(hit["index"]))
	elif kind == "shop":
		shop_slot_hovered.emit(int(hit["index"]))
	else:
		extension_unhovered.emit()
