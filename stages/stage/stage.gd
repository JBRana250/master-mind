class_name StageManager
extends Node
## Loads stage definitions (regular, elite, boss) from GameData and spawns stage enemies onto Board.

signal stage_changed(stage_def: Dictionary, stage_index: int, total_stages: int)

var board: Board

var _stages: Array = []
var _current_index: int = 0

func _connect_signals() -> void:
	EventBus.jump_to_stage.connect(select_stage_by_type)

func setup(target_board: Board) -> void:
	_connect_signals()
	board = target_board
	_load_stages()
	if not _stages.is_empty():
		spawn_current_enemies()
		stage_changed.emit(get_current_stage(), _current_index, _stages.size())


func get_stage_count() -> int:
	return _stages.size()

func get_current_index() -> int:
	return _current_index


func get_current_stage() -> Dictionary:
	if _stages.is_empty():
		return {}
	return (_stages[_current_index] as Dictionary).duplicate(true)


func cycle_stage() -> Dictionary:
	if _stages.is_empty():
		return {}
	_current_index = (_current_index + 1) % _stages.size()
	var stage_def := get_current_stage()
	spawn_current_enemies()
	stage_changed.emit(stage_def, _current_index, _stages.size())
	return stage_def


func has_next_stage() -> bool:
	return _current_index + 1 < _stages.size()


func advance_stage() -> Dictionary:
	if _stages.is_empty():
		return {}
	if _current_index + 1 < _stages.size():
		_current_index += 1
	var stage_def := get_current_stage()
	spawn_current_enemies()
	stage_changed.emit(stage_def, _current_index, _stages.size())
	return stage_def


func reset_to_first_stage() -> Dictionary:
	if _stages.is_empty():
		return {}
	_current_index = 0
	var stage_def := get_current_stage()
	spawn_current_enemies()
	stage_changed.emit(stage_def, _current_index, _stages.size())
	return stage_def


func select_stage_by_type(stage_type: String) -> Dictionary:
	for i in range(_stages.size()):
		var entry := _stages[i] as Dictionary
		if str(entry.get("type", "")) == stage_type:
			_current_index = i
			var stage_def := get_current_stage()
			spawn_current_enemies()
			stage_changed.emit(stage_def, _current_index, _stages.size())
			return stage_def
	return {}


func spawn_current_enemies() -> bool:
	if board == null or board.occupancy == null or board.units_root == null:
		push_error("StageManager: missing Board/BoardOccupancy/Units references.")
		return false
	var stage_def := get_current_stage()
	if stage_def.is_empty():
		return false

	# Clear existing enemy units on board before spawning the selected encounter.
	clear_enemies()

	for raw_enemy in stage_def.get("enemies", []):
		if not (raw_enemy is Dictionary):
			continue
		var enemy_def := raw_enemy as Dictionary
		var troop_id := str(enemy_def.get("troop_id", ""))
		var star := int(enemy_def.get("star", 1))
		var tile_arr: Array = enemy_def.get("tile", [])
		if troop_id.is_empty() or tile_arr.size() != 2:
			continue
		var tile := Vector2i(int(tile_arr[0]), int(tile_arr[1]))
		var unit := UnitFactory.create_unit(troop_id, UnitGridPosition.Team.ENEMY, star)
		if unit == null:
			continue
		board.units_root.add_child(unit)
		if not board.occupancy.register_unit(unit, tile, true):
			push_warning("StageManager: failed to place %s at %s." % [troop_id, tile])
			unit.queue_free()
	return true


func clear_enemies() -> void:
	if board == null or board.occupancy == null:
		return
	for unit in board.occupancy.get_all_units():
		if unit != null and is_instance_valid(unit) and unit.is_enemy():
			board.occupancy.unregister_unit(unit)
			unit.queue_free()


func _load_stages() -> void:
	_stages.clear()
	var game_data := get_node_or_null(^"/root/GameData")
	if game_data != null and bool(game_data.get("is_loaded")):
		_stages = game_data.call("get_stages") as Array
	else:
		push_error("StageManager: GameData autoload not loaded.")
