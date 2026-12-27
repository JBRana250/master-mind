extends CombatState
## Executes deterministic EnemyAI action after a brief readable delay.

@export var think_delay: float = 0.42

var _elapsed: float = 0.0
var _unit: BaseUnit = null
var _decided: bool = false


func enter(data: Dictionary = {}) -> void:
	_elapsed = 0.0
	_decided = false
	_unit = data.get("unit", null) as BaseUnit
	if ctx == null or _unit == null or not is_instance_valid(_unit):
		transition_requested.emit(&"NextTurn", {})
		return
	ctx.begin_enemy_turn(_unit)


func update(delta: float) -> void:
	if _decided or ctx == null:
		return
	_elapsed += delta
	if _elapsed < think_delay:
		return
	_decided = true
	var action := ctx.compute_enemy_action(_unit)
	var action_kind: StringName = action.get("action", &"wait")
	if action_kind == &"wait" or bool(action.get("instant", false)):
		ctx.finish_current_turn()
		transition_requested.emit(&"NextTurn", {})
	else:
		action["unit"] = _unit
		transition_requested.emit(&"ResolvingAction", action)
