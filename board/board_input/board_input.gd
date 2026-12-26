class_name BoardInput
extends Node
## Cross-platform tile picking and cursor navigation component.
## Emits unified signals for mouse, touch, web pointer, keyboard, and gamepad input.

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

const TILE_COLLISION_MASK := 2
const RAY_LENGTH := 100.0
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
		var mm := event as InputEventMouseMotion
		_using_cursor = false
		_update_hover_from_screen_pos(mm.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_mouse_pressed = true
				_mouse_press_pos = mb.position
				_using_cursor = false
				_update_hover_from_screen_pos(mb.position)
			elif _mouse_pressed:
				_mouse_pressed = false
				if mb.position.distance_to(_mouse_press_pos) <= CLICK_DRAG_THRESHOLD:
					_activate_at_screen_pos(mb.position)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			# Right-click short tap cancels only if not used to drag; leave orbit to camera rig.
			pass
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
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
	var move_dir := Vector2i.ZERO
	if _is_action_just_pressed(event, &"board_cursor_left", &"ui_left"):
		move_dir = Vector2i(-1, 0)
	elif _is_action_just_pressed(event, &"board_cursor_right", &"ui_right"):
		move_dir = Vector2i(1, 0)
	elif _is_action_just_pressed(event, &"board_cursor_up", &"ui_up"):
		# +y moves forward toward the enemy side (top of screen).
		move_dir = Vector2i(0, 1)
	elif _is_action_just_pressed(event, &"board_cursor_down", &"ui_down"):
		move_dir = Vector2i(0, -1)

	if move_dir != Vector2i.ZERO:
		if not _using_cursor and _hovered_tile is Vector2i:
			cursor_pos = _hovered_tile
		_using_cursor = true
		cursor_pos = Vector2i(
			clampi(cursor_pos.x + move_dir.x, 0, board_size.x - 1),
			clampi(cursor_pos.y + move_dir.y, 0, board_size.y - 1)
		)
		_set_hovered_tile(cursor_pos)
		get_viewport().set_input_as_handled()
		return true

	if _is_action_just_pressed(event, &"board_confirm", &"ui_accept"):
		var target: Vector2i = _hovered_tile if _hovered_tile is Vector2i else cursor_pos
		_set_hovered_tile(target)
		tile_activated.emit(target)
		get_viewport().set_input_as_handled()
		return true

	if _is_action_just_pressed(event, &"board_cancel", &"ui_cancel"):
		cancel_requested.emit()
		get_viewport().set_input_as_handled()
		return true

	if InputMap.has_action(&"board_toggle_deployment") and event.is_action_pressed(&"board_toggle_deployment"):
		toggle_deployment_requested.emit()
		get_viewport().set_input_as_handled()
		return true

	return false


func _is_action_just_pressed(event: InputEvent, primary: StringName, fallback: StringName) -> bool:
	if InputMap.has_action(primary) and event.is_action_pressed(primary):
		return true
	if InputMap.has_action(fallback) and event.is_action_pressed(fallback):
		return true
	return false


func _activate_at_screen_pos(screen_pos: Vector2) -> void:
	var hit := _raycast_target(screen_pos)
	var kind := str(hit.get("kind", ""))
	match kind:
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
	var hit := _raycast_target(screen_pos)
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


func _raycast_target(screen_pos: Vector2) -> Dictionary:
	if _camera == null or not is_inside_tree():
		return {}
	var origin := _camera.project_ray_origin(screen_pos)
	var direction := _camera.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * RAY_LENGTH, TILE_COLLISION_MASK)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var space_state := _camera.get_world_3d().direct_space_state
	var result := space_state.intersect_ray(query)
	if result.is_empty():
		return {}
	var collider: Object = result.get("collider")
	if collider == null:
		return {}
	if collider.has_meta(&"board_tile"):
		var tile_node := collider.get_meta(&"board_tile") as BoardTile
		if tile_node != null:
			return {"kind": "tile", "tile": tile_node.grid_pos}
	if collider.has_meta(&"bench_slot"):
		var bench_node := collider.get_meta(&"bench_slot") as BenchSlot
		if bench_node != null:
			return {"kind": "bench", "index": bench_node.slot_index}
	if collider.has_meta(&"shop_slot"):
		var shop_node := collider.get_meta(&"shop_slot") as ShopOfferSlot
		if shop_node != null:
			return {"kind": "shop", "index": shop_node.slot_index}
	if collider.has_meta(&"shop_action"):
		return {"kind": "shop_action", "action": collider.get_meta(&"shop_action")}
	return {}
