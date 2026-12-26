extends UnitState
## Highlighted state while a unit is selected by the player or cursor.

@export var hover_height: float = 0.14
@export var pulse_amplitude: float = 0.03
@export var pulse_speed: float = 4.5

var _time: float = 0.0


func enter(_context: Dictionary = {}) -> void:
	_time = 0.0
	if unit != null and unit.has_method("set_selection_ring_visible"):
		unit.call("set_selection_ring_visible", true)


func exit() -> void:
	if unit != null:
		if unit.has_method("set_selection_ring_visible"):
			unit.call("set_selection_ring_visible", false)
		if unit.has_method("set_sprite_offset_y"):
			unit.call("set_sprite_offset_y", 0.0)


func update(delta: float) -> void:
	_time += delta * pulse_speed
	if unit != null and unit.has_method("set_sprite_offset_y"):
		unit.call("set_sprite_offset_y", hover_height + sin(_time) * pulse_amplitude)
