extends UnitState
## Default resting state with subtle breathing bob on the billboard sprite.

@export var bob_amplitude: float = 0.02
@export var bob_speed: float = 2.6

var _time: float = 0.0


func enter(_context: Dictionary = {}) -> void:
	_time = randf() * TAU
	if unit != null and unit.has_method("set_selection_ring_visible"):
		unit.call("set_selection_ring_visible", false)


func exit() -> void:
	if unit != null and unit.has_method("set_sprite_offset_y"):
		unit.call("set_sprite_offset_y", 0.0)


func update(delta: float) -> void:
	_time += delta * bob_speed
	if unit != null and unit.has_method("set_sprite_offset_y"):
		unit.call("set_sprite_offset_y", sin(_time) * bob_amplitude)
