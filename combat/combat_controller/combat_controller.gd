class_name CombatController
extends Node
## Thin coordinator driving manual chess combat via CombatStateMachine,
## Agility-based InitiativeQueue, EnemyAI, and CombatActionRunner.

signal combat_started(stage_id: String)
signal combat_ended(player_won: bool, reward_gold: int)
signal turn_started(unit: BaseUnit, turn_number: int, round_number: int)
signal turn_ended(unit: BaseUnit, turn_number: int)
signal queue_updated(upcoming: Array[BaseUnit], active_unit: BaseUnit, round_number: int, turn_number: int)
signal damage_dealt(attacker: BaseUnit, defender: BaseUnit, amount: int, remaining_hp: int)
signal unit_defeated_in_combat(unit: BaseUnit, tile: Vector2i)
signal status_changed(message: String)
signal combat_state_changed(previous: StringName, current: StringName)

@export_group("Scene References")
@export var state_machine: CombatStateMachine
@export var action_runner: CombatActionRunner

# Injected by Main through setup().
var board: Board

var _stage_type: String = "regular"
var _stage_id: String = ""
var _stage_reward_gold: int = 0
var _queue := InitiativeQueue.new()
var _active_unit: BaseUnit = null
var _active_moves: Array[Vector2i] = []
var _active_captures: Array[Vector2i] = []
var _is_active: bool = false
var _auto_play_enabled: bool = false


func setup(target_board: Board) -> void:
	board = target_board
	_resolve_fallback_nodes()
	if not _validate_wiring():
		return
	action_runner.setup(board, _queue)
	_connect_signals()
	state_machine.setup(self)


func is_combat_active() -> bool:
	return _is_active


func set_auto_play_enabled(enabled: bool) -> void:
	_auto_play_enabled = enabled


func is_auto_play_enabled() -> bool:
	return _auto_play_enabled


func execute_auto_player_action() -> void:
	if state_machine.current_state_name != &"PlayerTurn" or _active_unit == null or not _active_unit.is_player():
		return
	var opponents: Array[BaseUnit] = []
	for unit in _get_alive_board_units():
		if not unit.is_player():
			opponents.append(unit)
	var origin := _get_unit_tile(_active_unit)
	var decision := EnemyAI.choose_action(
		_active_unit, origin, _stage_type, opponents,
		board.occupancy.is_in_bounds, board.occupancy.get_unit_at, board.occupancy.is_tile_reserved
	)
	var action_kind: StringName = decision.get("action", &"wait")
	var target_tile: Vector2i = decision.get("target_tile", origin)
	if action_kind == &"attack":
		action_runner.dispatch_attack(_active_unit, target_tile)
	elif action_kind == &"move":
		if not action_runner.dispatch_move(_active_unit, target_tile):
			pass_active_turn()
			return
	else:
		pass_active_turn()
		return
	state_machine.transition_to(&"ResolvingAction", {
		"action": action_kind, "unit": _active_unit, "target_tile": target_tile
	})


func start_combat(stage_def: Dictionary = {}) -> bool:
	if _is_active or board == null or state_machine == null:
		return false
	_stage_id = str(stage_def.get("id", "custom_encounter"))
	_stage_type = str(stage_def.get("type", "regular"))
	_stage_reward_gold = int(stage_def.get("gold_reward", 5))
	return state_machine.transition_to(&"Starting")


func end_and_reset() -> void:
	action_runner.clear_waiter()
	_end_player_turn_highlights()
	_active_unit = null
	_is_active = false
	_queue.clear()
	action_runner.free_defeated_nodes()
	state_machine.transition_to(&"Inactive")
	queue_updated.emit([], null, 0, 0)


func pass_active_turn() -> bool:
	if state_machine.current_state_name != &"PlayerTurn" or _active_unit == null:
		return false
	status_changed.emit("%s waits." % CombatActionRunner.format_unit(_active_unit))
	_finish_current_turn()
	return state_machine.transition_to(&"NextTurn")


func handle_tile_activation(tile: Vector2i) -> bool:
	if not _is_active:
		return false
	if state_machine.current_state_name != &"PlayerTurn" or _active_unit == null:
		return true
	if tile in _active_captures:
		action_runner.dispatch_attack(_active_unit, tile)
		state_machine.transition_to(&"ResolvingAction", {"action": &"attack", "unit": _active_unit, "target_tile": tile})
		return true
	if tile in _active_moves:
		action_runner.dispatch_move(_active_unit, tile)
		state_machine.transition_to(&"ResolvingAction", {"action": &"move", "unit": _active_unit, "target_tile": tile})
		return true
	status_changed.emit("Choose a green move tile, red capture tile, or Pass Turn for %s." % CombatActionRunner.format_unit(_active_unit))
	return true


## --- State callbacks invoked by CombatStateMachine child states ---

func _on_enter_inactive() -> void:
	_is_active = false
	_active_unit = null
	_end_player_turn_highlights()


func _prepare_combat_start() -> bool:
	var all_units := _get_alive_board_units()
	var has_p := false
	var has_e := false
	for u in all_units:
		if u.is_player():
			has_p = true
		else:
			has_e = true
	if not has_p or not has_e:
		status_changed.emit("Need at least 1 player and 1 enemy unit on the board to fight.")
		return false

	_is_active = true
	action_runner.clear_defeated_list()
	board.deselect_current()
	board.highlighter.set_deployment_visible(false)
	_queue.setup(all_units)
	combat_started.emit(_stage_id)
	_emit_bus("combat_started", [_stage_id])
	_emit_queue_update()
	status_changed.emit("Combat started (%s · %s)!" % [_stage_id, _stage_type.to_upper()])
	return true


func _check_combat_outcome() -> String:
	var has_p := false
	var has_e := false
	for u in _get_alive_board_units():
		if u.is_player():
			has_p = true
		else:
			has_e = true
	if not has_e:
		return "player_won"
	return "enemy_won" if not has_p else "ongoing"


func _advance_to_next_turn() -> BaseUnit:
	_active_unit = _queue.pop_next()
	if _active_unit == null:
		return null
	_emit_queue_update()
	turn_started.emit(_active_unit, _queue.get_turn_number(), _queue.get_round_number())
	_emit_bus("turn_started", [_active_unit, _queue.get_turn_number()])
	return _active_unit


func _begin_player_turn(unit: BaseUnit) -> void:
	_active_unit = unit
	var origin := _get_unit_tile(unit)
	var actions := MoveRuleEvaluator.evaluate(origin, unit.team, unit.is_player(), unit.get_movement_def(), board.occupancy.is_in_bounds, board.occupancy.get_unit_at, board.occupancy.is_tile_reserved)
	_active_moves = actions["moves"]
	_active_captures = actions["captures"]
	unit.select()
	board.highlighter.set_legal_actions(_active_moves, _active_captures, origin)
	var agi := unit.stats_component.agility if unit.stats_component != null else 0
	var msg := "is blocked — click Pass Turn." if (_active_moves.is_empty() and _active_captures.is_empty()) else "— pick move/capture or Pass Turn."
	status_changed.emit("Your turn: %s (AGI %d) %s" % [CombatActionRunner.format_unit(unit), agi, msg])


func _end_player_turn_highlights() -> void:
	_active_moves.clear()
	_active_captures.clear()
	if _active_unit != null and is_instance_valid(_active_unit):
		_active_unit.deselect()
	if board != null and board.highlighter != null:
		board.highlighter.clear_selection_highlights()


func _begin_enemy_turn(unit: BaseUnit) -> void:
	_active_unit = unit
	unit.select()
	board.highlighter.set_selected_tile(_get_unit_tile(unit))
	var agi := unit.stats_component.agility if unit.stats_component != null else 0
	status_changed.emit("Enemy turn: %s (AGI %d)..." % [CombatActionRunner.format_unit(unit), agi])


func _compute_and_execute_enemy_action(unit: BaseUnit) -> Dictionary:
	var origin := _get_unit_tile(unit)
	var players: Array[BaseUnit] = []
	for u in _get_alive_board_units():
		if u.is_player():
			players.append(u)
	var decision := EnemyAI.choose_action(unit, origin, _stage_type, players, board.occupancy.is_in_bounds, board.occupancy.get_unit_at, board.occupancy.is_tile_reserved)
	var kind: StringName = decision.get("action", &"wait")
	var target_tile: Vector2i = decision.get("target_tile", origin)
	if kind == &"attack":
		action_runner.dispatch_attack(unit, target_tile)
	elif kind == &"move":
		action_runner.dispatch_move(unit, target_tile)
	else:
		status_changed.emit("%s holds position." % CombatActionRunner.format_unit(unit))
	return decision


func _register_action_waiter(unit: BaseUnit, action_type: StringName, _target_tile: Vector2i) -> void:
	action_runner.register_waiter(unit, action_type)


func _resolve_completed_action(attacker: BaseUnit, action_type: StringName, target_tile: Vector2i) -> void:
	action_runner.resolve_action(attacker, action_type, target_tile)
	_emit_queue_update()


func _finish_current_turn() -> void:
	_end_player_turn_highlights()
	if _active_unit != null:
		turn_ended.emit(_active_unit, _queue.get_turn_number())
		_emit_bus("turn_ended", [_active_unit, _queue.get_turn_number()])
		_active_unit = null
	_emit_queue_update()


func _on_enter_ended(player_won: bool) -> void:
	_is_active = false
	_end_player_turn_highlights()
	_queue.clear()
	_emit_queue_update()
	var reward := _stage_reward_gold if player_won else 0
	status_changed.emit(("Victory! Earned +%dg — click Return to Shop." % reward) if player_won else "Defeat! Click Return to Shop to reorganize and retry.")
	combat_ended.emit(player_won, reward)
	_emit_bus("combat_ended", [player_won])


func _connect_signals() -> void:
	state_machine.state_changed.connect(func(p: StringName, c: StringName) -> void: combat_state_changed.emit(p, c))
	action_runner.action_animation_done.connect(_on_action_animation_done)
	action_runner.damage_resolved.connect(_on_damage_resolved)
	action_runner.unit_defeated.connect(_on_unit_defeated)
	action_runner.status_reported.connect(func(msg: String) -> void: status_changed.emit(msg))
	if board != null and board.selection_controller != null:
		board.selection_controller.tile_deselected.connect(_on_board_tile_deselected)


func _on_board_tile_deselected() -> void:
	if state_machine.current_state_name == &"PlayerTurn" and _active_unit != null and is_instance_valid(_active_unit):
		_active_unit.select()
		board.highlighter.set_legal_actions(_active_moves, _active_captures, _get_unit_tile(_active_unit))


func _on_action_animation_done() -> void:
	if state_machine.current_state_name == &"ResolvingAction" and state_machine.current_state != null:
		state_machine.current_state.call("notify_animation_done")


func _on_damage_resolved(attacker: BaseUnit, defender: BaseUnit, dmg: int, hp_after: int) -> void:
	damage_dealt.emit(attacker, defender, dmg, hp_after)
	_emit_bus("damage_dealt", [attacker, defender, dmg, hp_after])


func _on_unit_defeated(defender: BaseUnit, tile: Vector2i) -> void:
	unit_defeated_in_combat.emit(defender, tile)
	_emit_bus("unit_defeated", [defender, tile])


func _get_alive_board_units() -> Array[BaseUnit]:
	var alive: Array[BaseUnit] = []
	for u in board.occupancy.get_all_units():
		if u != null and is_instance_valid(u) and u.stats_component != null and u.stats_component.is_alive():
			alive.append(u)
	return alive


func _get_unit_tile(unit: BaseUnit) -> Vector2i:
	var committed = board.occupancy.get_unit_tile(unit)
	return committed if committed is Vector2i else unit.grid_pos


func _emit_queue_update() -> void:
	queue_updated.emit(_queue.get_upcoming(9), _active_unit, _queue.get_round_number(), _queue.get_turn_number())


func _emit_bus(signal_name: StringName, args: Array) -> void:
	var bus := get_node_or_null(^"/root/EventBus")
	if bus == null:
		return
	match args.size():
		1: bus.emit_signal(signal_name, args[0])
		2: bus.emit_signal(signal_name, args[0], args[1])
		4: bus.emit_signal(signal_name, args[0], args[1], args[2], args[3])


func _resolve_fallback_nodes() -> void:
	if state_machine == null: state_machine = get_node_or_null(^"Components/CombatStateMachine") as CombatStateMachine
	if action_runner == null: action_runner = get_node_or_null(^"Components/CombatActionRunner") as CombatActionRunner


func _validate_wiring() -> bool:
	var missing: Array[String] = []
	if board == null: missing.append("Board")
	if state_machine == null: missing.append("Components/CombatStateMachine")
	if action_runner == null: missing.append("Components/CombatActionRunner")
	if missing.is_empty(): return true
	push_error("CombatController missing required nodes: %s" % ", ".join(missing))
	return false
