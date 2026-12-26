extends CombatState
## Executes deterministic EnemyAI action after a brief readable delay.

@export var think_delay: float = 0.42

var _elapsed: float = 0.0
var _unit: BaseUnit = null
var _decided: bool = false


func enter(context: Dictionary = {}) -> void:
	_elapsed = 0.0
	_decided = false
	_unit = context.get("unit", null) as BaseUnit
	if controller == null or _unit == null or not is_instance_valid(_unit):
		transition_requested.emit(&"NextTurn", {})
		return
	controller.call("_begin_enemy_turn", _unit)


func update(delta: float) -> void:
	if _decided or controller == null:
		return
	_elapsed += delta
	if _elapsed < think_delay:
		return
	_decided = true
	var action: Dictionary = controller.call("_compute_and_execute_enemy_action", _unit)
	var action_kind: StringName = action.get("action", &"wait")
	if action_kind == &"wait":
		controller.call("_finish_current_turn")
		transition_requested.emit(&"NextTurn", {})
	else:
		action["unit"] = _unit
		transition_requested.emit(&"ResolvingAction", action)
