class_name CombatActionRunner
extends Node
## Extracted CombatController component executing move/attack animations,
## waiting for completion signals, applying DamageCalculator results, and cleaning up defeated units.

signal action_animation_done()
signal damage_resolved(attacker: BaseUnit, defender: BaseUnit, amount: int, remaining_hp: int)
signal unit_defeated(unit: BaseUnit, tile: Vector2i, killer: BaseUnit, is_summon: bool)
signal status_reported(message: String)

var _board: Board = null
var _queue: InitiativeQueue = null
var _waiting_unit: BaseUnit = null
var _defeated_nodes: Array[BaseUnit] = []


func setup(target_board: Board, queue: InitiativeQueue) -> void:
	_board = target_board
	_queue = queue


func dispatch_move(unit: BaseUnit, target_tile: Vector2i) -> bool:
	if _board == null or _board.occupancy == null or unit == null:
		return false
	if not _board.occupancy.reserve_move(unit, target_tile):
		return false
	unit.deselect()
	unit.move_to_tile(target_tile, _board.occupancy.tile_to_world(target_tile))
	status_reported.emit("%s moves to (%d,%d)." % [format_unit(unit), target_tile.x, target_tile.y])
	return true


func dispatch_attack(unit: BaseUnit, target_tile: Vector2i) -> void:
	if _board == null or _board.occupancy == null or unit == null:
		return
	var defender := _board.occupancy.get_unit_at(target_tile)
	unit.deselect()
	unit.attack_tile(target_tile, _board.occupancy.tile_to_world(target_tile))
	if defender != null:
		defender.play_hit_flash()


func register_waiter(unit: BaseUnit, action_type: StringName) -> void:
	clear_waiter()
	if unit == null or not is_instance_valid(unit):
		return
	_waiting_unit = unit
	if action_type == &"attack":
		if not unit.attack_completed.is_connected(_on_unit_action_done):
			unit.attack_completed.connect(_on_unit_action_done)
	else:
		if not unit.move_completed.is_connected(_on_unit_action_done):
			unit.move_completed.connect(_on_unit_action_done)


func resolve_action(attacker: BaseUnit, action_type: StringName, target_tile: Vector2i) -> void:
	clear_waiter()
	if action_type != &"attack" or _board == null or _board.occupancy == null:
		return
	var defender := _board.occupancy.get_unit_at(target_tile)
	if defender == null or not is_instance_valid(defender):
		return

	var result := DamageCalculator.apply_attack(attacker, defender)
	var dmg := int(result["damage"])
	var hp_after := int(result["hp_after"])
	damage_resolved.emit(attacker, defender, dmg, hp_after)

	if bool(result["defeated"]):
		var is_summon := defender.stats_component.is_summon if defender.stats_component != null else false
		if _queue != null:
			_queue.remove_unit(defender)
		_board.occupancy.unregister_unit(defender)
		track_defeated_node(defender)
		unit_defeated.emit(defender, target_tile, attacker, is_summon)
		status_reported.emit("%s hit %s for %d — DEFEATED!" % [format_unit(attacker), format_unit(defender), dmg])
	else:
		status_reported.emit("%s hit %s for %d (%d HP left)." % [format_unit(attacker), format_unit(defender), dmg, hp_after])


func clear_waiter() -> void:
	if _waiting_unit != null and is_instance_valid(_waiting_unit):
		if _waiting_unit.attack_completed.is_connected(_on_unit_action_done):
			_waiting_unit.attack_completed.disconnect(_on_unit_action_done)
		if _waiting_unit.move_completed.is_connected(_on_unit_action_done):
			_waiting_unit.move_completed.disconnect(_on_unit_action_done)
	_waiting_unit = null


func track_defeated_node(unit: BaseUnit) -> void:
	if unit != null and not (unit in _defeated_nodes):
		_defeated_nodes.append(unit)


func clear_defeated_list() -> void:
	_defeated_nodes.clear()


func free_defeated_nodes() -> void:
	for unit in _defeated_nodes:
		if unit != null and is_instance_valid(unit):
			unit.queue_free()
	_defeated_nodes.clear()


static func format_unit(unit: BaseUnit) -> String:
	if unit == null:
		return "Unit"
	var side := "P" if unit.is_player() else "E"
	return "%s·%s%s" % [side, unit.troop_id.capitalize(), "★".repeat(unit.star)]


func _on_unit_action_done(_unit: BaseUnit, _target_tile: Vector2i) -> void:
	action_animation_done.emit()
