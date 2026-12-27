class_name BoardCursorActions
extends RefCounted
## Translates keyboard and gamepad InputMap events into semantic board cursor commands.


static func parse_action(event: InputEvent) -> Dictionary:
	var move_dir := Vector2i.ZERO
	if _pressed(event, &"board_cursor_left", &"ui_left"):
		move_dir = Vector2i(-1, 0)
	elif _pressed(event, &"board_cursor_right", &"ui_right"):
		move_dir = Vector2i(1, 0)
	elif _pressed(event, &"board_cursor_up", &"ui_up"):
		move_dir = Vector2i(0, 1)
	elif _pressed(event, &"board_cursor_down", &"ui_down"):
		move_dir = Vector2i(0, -1)

	if move_dir != Vector2i.ZERO:
		return {"type": &"move", "dir": move_dir}
	if _pressed(event, &"board_confirm", &"ui_accept"):
		return {"type": &"confirm"}
	if _pressed(event, &"board_cancel", &"ui_cancel"):
		return {"type": &"cancel"}
	if InputMap.has_action(&"board_toggle_deployment") and event.is_action_pressed(&"board_toggle_deployment"):
		return {"type": &"toggle_deployment"}
	return {}


static func _pressed(event: InputEvent, primary: StringName, fallback: StringName) -> bool:
	if InputMap.has_action(primary) and event.is_action_pressed(primary):
		return true
	return InputMap.has_action(fallback) and event.is_action_pressed(fallback)
