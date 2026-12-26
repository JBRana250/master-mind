@tool
class_name UnitHealthRing
extends Control
## Draws one segment per maximum HP; depleted segments remain visible.

const CENTER := Vector2(128, 128)
const RADIUS := 112.0
const TRACK_COLOR := Color(0.10, 0.12, 0.16, 0.85)
const HEALTHY := Color(0.68, 0.98, 0.72, 1.0)
const WOUNDED := Color(0.99, 0.86, 0.38, 1.0)
const CRITICAL := Color(0.98, 0.42, 0.42, 1.0)

var _current_hp: int = 3
var _max_hp: int = 3


func set_health(current_hp: int, max_hp_value: int) -> void:
	_max_hp = maxi(1, max_hp_value)
	_current_hp = clampi(current_hp, 0, _max_hp)
	queue_redraw()


func _draw() -> void:
	var ratio := float(_current_hp) / float(_max_hp)
	var color := HEALTHY if ratio > 0.6 else (WOUNDED if ratio > 0.3 else CRITICAL)
	var step := TAU / float(_max_hp)
	var gap := minf(0.10, step * 0.2)
	for i in range(_max_hp):
		var start := -PI / 2.0 + float(i) * step + gap / 2.0
		var end := start + step - gap
		var points := maxi(8, ceili((end - start) * RADIUS / 3.0))
		draw_arc(CENTER, RADIUS, start, end, points, Color(0.04, 0.05, 0.07, 0.95), 26.0, true)
		draw_arc(CENTER, RADIUS, start, end, points, color if i < _current_hp else TRACK_COLOR, 20.0, true)

	# Strong radial separators make each individual HP segment easy to read.
	# Draw one at every segment boundary, spanning the full ring thickness.
	var notch_inner_radius := RADIUS - 14.0
	var notch_outer_radius := RADIUS + 14.0
	for i in range(_max_hp):
		var angle := -PI / 2.0 + float(i) * step
		var inner_point := CENTER + Vector2.from_angle(angle) * notch_inner_radius
		var outer_point := CENTER + Vector2.from_angle(angle) * notch_outer_radius
		draw_line(inner_point, outer_point, Color(0.015, 0.02, 0.025, 1.0), 4.5, true)
