extends CombatState
## Waits for an active move or attack animation to complete, applies damage/defeat cleanup,
## emits turn_ended, and routes back to NextTurn.

@export var post_action_delay: float = 0.22
@export var timeout_seconds: float = 1.6

var _action_type: StringName = &"move"
var _attacker: BaseUnit = null
var _target_tile: Vector2i = Vector2i.ZERO
var _waiting_for_animation: bool = false
var _post_delay_remaining: float = 0.0
var _safety_elapsed: float = 0.0


func enter(context: Dictionary = {}) -> void:
	_action_type = context.get("action", &"move")
	_attacker = context.get("unit", null) as BaseUnit
	_target_tile = context.get("target_tile", Vector2i.ZERO)
	_waiting_for_animation = true
	_post_delay_remaining = 0.0
	_safety_elapsed = 0.0
	if controller == null or _attacker == null or not is_instance_valid(_attacker):
		_waiting_for_animation = false
		_post_delay_remaining = 0.05
		return
	controller.call("_register_action_waiter", _attacker, _action_type, _target_tile)


func notify_animation_done() -> void:
	if not _waiting_for_animation:
		return
	_waiting_for_animation = false
	if controller != null:
		controller.call("_resolve_completed_action", _attacker, _action_type, _target_tile)
	_post_delay_remaining = post_action_delay


func update(delta: float) -> void:
	if _waiting_for_animation:
		_safety_elapsed += delta
		if _safety_elapsed >= timeout_seconds:
			push_warning("ResolvingActionState: timed out waiting for unit animation; forcing completion.")
			notify_animation_done()
		return

	_post_delay_remaining -= delta
	if _post_delay_remaining <= 0.0:
		if controller != null:
			controller.call("_finish_current_turn")
		transition_requested.emit(&"NextTurn", {})
