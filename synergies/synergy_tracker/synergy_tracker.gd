class_name SynergyTracker
extends Node
## Counts unique tags across deployed player units and applies JSON-defined synergy buffs.
## Keeps buffs cleanly separated from base unit stats so adding/removing units never drifts stats.

signal synergies_updated(snapshot: Array[Dictionary])

var board: Board

var _latest_snapshot: Array[Dictionary] = []
var _latest_modifiers: Dictionary = {}
var _refill_hp_on_recompute: bool = true
var _locked: bool = false
var _is_bound: bool = false


func setup(target_board: Board) -> void:
	if target_board == null or target_board.occupancy == null:
		push_error("SynergyTracker: missing valid Board/BoardOccupancy reference.")
		return
	board = target_board
	if not _is_bound:
		board.occupancy.unit_placed.connect(_on_board_occupancy_changed)
		board.occupancy.unit_removed.connect(_on_board_occupancy_changed)
		_is_bound = true
	recompute(true)


func set_refill_hp_on_recompute(enabled: bool) -> void:
	_refill_hp_on_recompute = enabled


func set_locked(locked: bool) -> void:
	_locked = locked


func get_snapshot() -> Array[Dictionary]:
	return _latest_snapshot.duplicate(true)


func get_modifiers() -> Dictionary:
	return _latest_modifiers.duplicate(true)


func recompute(refill_hp: bool = _refill_hp_on_recompute) -> Array[Dictionary]:
	if board == null or board.occupancy == null:
		return []

	var deployed_player := board.occupancy.get_player_units()
	var synergy_defs := _load_synergy_defs()
	var result := SynergyCalculator.evaluate(deployed_player, synergy_defs)
	_latest_modifiers = result["modifiers"]
	_latest_snapshot = result["snapshot"]

	for unit in deployed_player:
		if unit != null and is_instance_valid(unit) and unit.stats_component != null:
			unit.stats_component.set_synergy_modifiers(_latest_modifiers, refill_hp)

	synergies_updated.emit(get_snapshot())
	return get_snapshot()


func clear_unit_buff(unit: BaseUnit) -> void:
	if unit != null and is_instance_valid(unit) and unit.stats_component != null:
		unit.stats_component.clear_synergy_modifiers(true)


func _load_synergy_defs() -> Array:
	var game_data := get_node_or_null(^"/root/GameData")
	if game_data != null and bool(game_data.get("is_loaded")):
		return game_data.call("get_synergies") as Array
	push_error("SynergyTracker: GameData autoload not loaded.")
	return []


func _on_board_occupancy_changed(unit: BaseUnit, _tile: Vector2i) -> void:
	# Units leaving the tree on shutdown still report removal; ignore it.
	if _locked or not is_inside_tree():
		return
	if unit != null and unit.is_player():
		recompute(_refill_hp_on_recompute)
