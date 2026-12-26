class_name BoardCameraRig
extends Node3D
## 3D top-down tactical camera rig supporting desktop mouse, touch pinch-to-zoom,
## web browsers, and console/keyboard actions.

@export var default_yaw_degrees: float = 0.0
@export var default_pitch_degrees: float = -54.0
@export var default_distance: float = 12.6
@export var min_distance: float = 7.5
@export var max_distance: float = 19.0
@export var zoom_step: float = 1.15
@export var rotate_speed_degrees: float = 65.0
@export var clamp_yaw: bool = true
@export var max_yaw_degrees: float = 45.0
@export var min_pitch_degrees: float = -78.0
@export var max_pitch_degrees: float = -34.0
@export var mouse_orbit_sensitivity: float = 0.28
@export var pinch_zoom_sensitivity: float = 0.032
@export var smooth_speed: float = 10.0

var _target_yaw: float
var _target_pitch: float
var _target_distance: float
var _orbit_dragging: bool = false
var _touch_points: Dictionary = {}
var _last_pinch_distance: float = -1.0

@onready var yaw_pivot: Node3D = $YawPivot
@onready var pitch_pivot: Node3D = $YawPivot/PitchPivot
@onready var camera: Camera3D = $YawPivot/PitchPivot/Camera3D


func _ready() -> void:
	_target_yaw = default_yaw_degrees
	_target_pitch = default_pitch_degrees
	_target_distance = default_distance
	_apply_aspect_framing()
	_apply_rig_immediate()
	get_viewport().size_changed.connect(_on_viewport_size_changed)


func get_camera() -> Camera3D:
	return camera


func get_active_touch_count() -> int:
	return _touch_points.size()


func reset_camera() -> void:
	_target_yaw = default_yaw_degrees
	_target_pitch = default_pitch_degrees
	_target_distance = _compute_framed_default_distance()


func _process(delta: float) -> void:
	var rotate_input := 0.0
	if InputMap.has_action(&"camera_rotate_left") and Input.is_action_pressed(&"camera_rotate_left"):
		rotate_input -= 1.0
	if InputMap.has_action(&"camera_rotate_right") and Input.is_action_pressed(&"camera_rotate_right"):
		rotate_input += 1.0
	if rotate_input != 0.0:
		_target_yaw = _clamp_yaw(_target_yaw + rotate_input * rotate_speed_degrees * delta)

	var zoom_input := 0.0
	if InputMap.has_action(&"camera_zoom_in") and Input.is_action_pressed(&"camera_zoom_in"):
		zoom_input -= 1.0
	if InputMap.has_action(&"camera_zoom_out") and Input.is_action_pressed(&"camera_zoom_out"):
		zoom_input += 1.0
	if zoom_input != 0.0:
		_target_distance = clampf(_target_distance + zoom_input * zoom_step * 5.0 * delta, min_distance, max_distance)

	var weight := 1.0 - exp(-smooth_speed * delta)
	yaw_pivot.rotation_degrees.y = lerpf(yaw_pivot.rotation_degrees.y, _target_yaw, weight)
	pitch_pivot.rotation_degrees.x = lerpf(pitch_pivot.rotation_degrees.x, _target_pitch, weight)
	camera.position.z = lerpf(camera.position.z, _target_distance, weight)


func _unhandled_input(event: InputEvent) -> void:
	if InputMap.has_action(&"camera_reset") and event.is_action_pressed(&"camera_reset"):
		reset_camera()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_distance = clampf(_target_distance - zoom_step, min_distance, max_distance)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_distance = clampf(_target_distance + zoom_step, min_distance, max_distance)
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_orbit_dragging = mb.pressed
	elif event is InputEventMouseMotion and _orbit_dragging:
		var mm := event as InputEventMouseMotion
		_target_yaw = _clamp_yaw(_target_yaw - mm.relative.x * mouse_orbit_sensitivity)
		_target_pitch = clampf(_target_pitch - mm.relative.y * mouse_orbit_sensitivity, min_pitch_degrees, max_pitch_degrees)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touch_points[st.index] = st.position
		else:
			_touch_points.erase(st.index)
		if _touch_points.size() < 2:
			_last_pinch_distance = -1.0
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_touch_points[sd.index] = sd.position
		if _touch_points.size() == 2:
			var values: Array = _touch_points.values()
			var current_dist: float = (values[0] as Vector2).distance_to(values[1] as Vector2)
			if _last_pinch_distance > 0.0:
				var delta_dist := current_dist - _last_pinch_distance
				_target_distance = clampf(_target_distance - delta_dist * pinch_zoom_sensitivity, min_distance, max_distance)
			_last_pinch_distance = current_dist


func _clamp_yaw(value: float) -> float:
	if clamp_yaw:
		return clampf(value, default_yaw_degrees - max_yaw_degrees, default_yaw_degrees + max_yaw_degrees)
	return wrapf(value, -180.0, 180.0)


func _compute_framed_default_distance() -> float:
	var size := get_viewport().get_visible_rect().size
	if size.y <= 0.0 or size.x <= 0.0:
		return default_distance
	var aspect := size.x / size.y
	if aspect < 1.0:
		# Pull back gently on portrait mobile screens so all 8 files stay visible.
		return clampf(default_distance / maxf(aspect, 0.56), default_distance, max_distance)
	return default_distance


func _apply_aspect_framing() -> void:
	_target_distance = _compute_framed_default_distance()


func _apply_rig_immediate() -> void:
	yaw_pivot.rotation_degrees = Vector3(0.0, _target_yaw, 0.0)
	pitch_pivot.rotation_degrees = Vector3(_target_pitch, 0.0, 0.0)
	camera.position = Vector3(0.0, 0.0, _target_distance)


func _on_viewport_size_changed() -> void:
	_apply_aspect_framing()
