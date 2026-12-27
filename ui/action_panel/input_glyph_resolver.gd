class_name InputGlyphResolver
extends RefCounted
## Pure resolver translating InputMap actions into platform-appropriate keyboard
## keycaps, controller-family gamepad glyphs, or hidden touch badges.

enum InputDevice { KEYBOARD, GAMEPAD, TOUCH }
enum ControllerFamily { XBOX, PLAYSTATION, NINTENDO, GENERIC }

const XBOX_BUTTONS: Dictionary = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "VIEW", JOY_BUTTON_GUIDE: "HOME", JOY_BUTTON_START: "MENU",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "↑", JOY_BUTTON_DPAD_DOWN: "↓",
	JOY_BUTTON_DPAD_LEFT: "←", JOY_BUTTON_DPAD_RIGHT: "→",
}

const PS_BUTTONS: Dictionary = {
	JOY_BUTTON_A: "✕", JOY_BUTTON_B: "○", JOY_BUTTON_X: "□", JOY_BUTTON_Y: "△",
	JOY_BUTTON_BACK: "SHARE", JOY_BUTTON_GUIDE: "PS", JOY_BUTTON_START: "OPT",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
	JOY_BUTTON_DPAD_UP: "↑", JOY_BUTTON_DPAD_DOWN: "↓",
	JOY_BUTTON_DPAD_LEFT: "←", JOY_BUTTON_DPAD_RIGHT: "→",
}

const NINTENDO_BUTTONS: Dictionary = {
	JOY_BUTTON_A: "B", JOY_BUTTON_B: "A", JOY_BUTTON_X: "Y", JOY_BUTTON_Y: "X",
	JOY_BUTTON_BACK: "−", JOY_BUTTON_GUIDE: "HOME", JOY_BUTTON_START: "+",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "L", JOY_BUTTON_RIGHT_SHOULDER: "R",
	JOY_BUTTON_DPAD_UP: "↑", JOY_BUTTON_DPAD_DOWN: "↓",
	JOY_BUTTON_DPAD_LEFT: "←", JOY_BUTTON_DPAD_RIGHT: "→",
}


static func detect_default_device() -> InputDevice:
	if not Input.get_connected_joypads().is_empty():
		return InputDevice.GAMEPAD
	if DisplayServer.is_touchscreen_available() and not OS.has_feature("pc"):
		return InputDevice.TOUCH
	return InputDevice.KEYBOARD


static func detect_controller_family(device_id: int = 0) -> ControllerFamily:
	var connected := Input.get_connected_joypads()
	if connected.is_empty():
		return ControllerFamily.GENERIC
	var target_id := device_id if device_id in connected else connected[0]
	return classify_joy_name(Input.get_joy_name(target_id))


static func classify_joy_name(joy_name: String) -> ControllerFamily:
	var lower := joy_name.to_lower()
	if lower.contains("nintendo") or lower.contains("switch") or lower.contains("joy-con") or lower.contains("pro controller"):
		return ControllerFamily.NINTENDO
	if lower.contains("playstation") or lower.contains("dualshock") or lower.contains("dualsense") or lower.contains("ps4") or lower.contains("ps5") or lower.contains("sony"):
		return ControllerFamily.PLAYSTATION
	if lower.contains("xbox") or lower.contains("xinput") or lower.contains("microsoft"):
		return ControllerFamily.XBOX
	return ControllerFamily.GENERIC


static func resolve_badge_kind(device: InputDevice) -> StringName:
	match device:
		InputDevice.GAMEPAD:
			return &"gamepad_pill"
		InputDevice.TOUCH:
			return &"hidden"
		_:
			return &"keycap"


static func resolve_action_label(
	action_name: StringName,
	device: InputDevice,
	family: ControllerFamily = ControllerFamily.XBOX,
	os_name_override: String = ""
) -> String:
	if device == InputDevice.TOUCH or not InputMap.has_action(action_name):
		return ""
	var events := InputMap.action_get_events(action_name)
	if device == InputDevice.GAMEPAD:
		for ev in events:
			if ev is InputEventJoypadButton:
				return _format_joy_button((ev as InputEventJoypadButton).button_index, family)
		for ev in events:
			if ev is InputEventJoypadMotion:
				return _format_joy_axis((ev as InputEventJoypadMotion).axis, family)
		return ""
	var os_name := os_name_override if not os_name_override.is_empty() else OS.get_name()
	for ev in events:
		if ev is InputEventKey:
			return _format_key_event(ev as InputEventKey, os_name)
	return ""


static func _format_joy_button(button_index: int, family: ControllerFamily) -> String:
	match family:
		ControllerFamily.PLAYSTATION:
			return str(PS_BUTTONS.get(button_index, "B%d" % button_index))
		ControllerFamily.NINTENDO:
			return str(NINTENDO_BUTTONS.get(button_index, "B%d" % button_index))
		_:
			return str(XBOX_BUTTONS.get(button_index, "B%d" % button_index))


static func _format_joy_axis(axis: int, family: ControllerFamily) -> String:
	if axis == JOY_AXIS_TRIGGER_LEFT:
		return "L2" if family == ControllerFamily.PLAYSTATION else ("ZL" if family == ControllerFamily.NINTENDO else "LT")
	if axis == JOY_AXIS_TRIGGER_RIGHT:
		return "R2" if family == ControllerFamily.PLAYSTATION else ("ZR" if family == ControllerFamily.NINTENDO else "RT")
	return "AXIS"


static func _format_key_event(ev: InputEventKey, os_name: String) -> String:
	var is_mac := os_name.to_lower().contains("mac")
	var parts: Array[String] = []
	if ev.meta_pressed:
		parts.append("Cmd" if is_mac else "Win")
	if ev.ctrl_pressed:
		parts.append("Ctrl")
	if ev.alt_pressed:
		parts.append("Option" if is_mac else "Alt")
	if ev.shift_pressed:
		parts.append("Shift")
	var code: Key = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
	var key_text := _format_keycode(code, is_mac)
	if not key_text.is_empty():
		parts.append(key_text)
	return "+".join(parts)


static func _format_keycode(code: Key, is_mac: bool) -> String:
	match code:
		KEY_ENTER, KEY_KP_ENTER:
			return "Return" if is_mac else "Enter"
		KEY_BACKSPACE:
			return "Delete" if is_mac else "Bksp"
		KEY_ESCAPE:
			return "Esc"
		KEY_SPACE:
			return "Space"
		KEY_TAB:
			return "Tab"
		_:
			return OS.get_keycode_string(code)
