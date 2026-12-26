class_name ShopMergeService
extends Node
## Extracted ShopPhaseCoordinator component handling troop purchases,
## overflow merges on a full bench, and cascading 3x merge resolution.

signal units_merged(troop_id: String, new_star: int, survivor: BaseUnit)
signal status_reported(message: String)
signal roster_changed()

var _board: Board = null
var _shop: Shop = null
var _bench: Bench = null
var _bench_units_root: Node3D = null

func _connect_signals() -> void:
	EventBus.grant_units.connect(place_or_merge_unit)

func setup(board: Board, shop: Shop, bench: Bench, bench_units_root: Node3D) -> void:
	_board = board
	_shop = shop
	_bench = bench
	_bench_units_root = bench_units_root
	
	_connect_signals()


func purchase_offer(slot_index: int, troop_def: Dictionary) -> void:
	var troop_id := str(troop_def.get("id", ""))
	if troop_id.is_empty():
		return
	if _board == null or _shop == null or _bench == null or _bench_units_root == null:
		push_error("ShopMergeService: missing required references.")
		return

	var has_space := _bench.occupancy.has_free_slot()
	var can_merge_on_buy := MergeResolver.would_trigger_merge(
		collect_player_units(),
		troop_id,
		1,
		_get_merge_count()
	)
	if not has_space and not can_merge_on_buy:
		status_reported.emit("Bench is full! Deploy or merge troops first.")
		return

	if not _shop.commit_purchase(slot_index):
		return

	var unit := UnitFactory.create_unit(troop_id, UnitGridPosition.Team.PLAYER, 1)
	if unit == null:
		_shop.economy.add_gold(int(troop_def.get("cost", 1)))
		return

	_bench_units_root.add_child(unit)
	unit.visible = true

	if has_space:
		var slot := _bench.occupancy.place_unit(unit)
		status_reported.emit("Bought %s → B%d." % [troop_id.capitalize(), slot + 1])
		resolve_all_merges()
	else:
		# Bench was full, but buying this copy guarantees a 3x merge.
		_merge_overflow_unit(unit)

	roster_changed.emit()


func place_or_merge_unit(troop_id: String, star: int = 1) -> bool:
	if _board == null or _bench == null or _bench_units_root == null:
		push_error("ShopMergeService: missing required references.")
		return false
	var has_space := _bench.occupancy.has_free_slot()
	var can_merge := MergeResolver.would_trigger_merge(
		collect_player_units(),
		troop_id,
		star,
		_get_merge_count()
	)
	if not has_space and not can_merge:
		status_reported.emit("Bench is full! Deploy or merge troops first.")
		return false
	var unit := UnitFactory.create_unit(troop_id, UnitGridPosition.Team.PLAYER, star)
	if unit == null:
		return false
	_bench_units_root.add_child(unit)
	unit.visible = true
	if has_space:
		_bench.occupancy.place_unit(unit)
		resolve_all_merges()
	else:
		_merge_overflow_unit(unit)
	roster_changed.emit()
	return true


func resolve_all_merges() -> int:
	if _board == null or _bench == null:
		return 0
	var merge_count := _get_merge_count()
	var merged_total := 0

	while true:
		var group := MergeResolver.find_merge_group(
			collect_player_units(),
			merge_count,
			_is_unit_on_board
		)
		if group.is_empty():
			break
		_apply_merge_group(group, null, true)
		merged_total += 1

	if merged_total > 0:
		_bench.view.refresh_all_slots()
		roster_changed.emit()
	return merged_total


func collect_player_units() -> Array[BaseUnit]:
	var all_units: Array[BaseUnit] = []
	if _board != null and _board.occupancy != null:
		for unit in _board.occupancy.get_player_units():
			all_units.append(unit)
	if _bench != null and _bench.occupancy != null:
		for unit in _bench.occupancy.get_units():
			if not (unit in all_units):
				all_units.append(unit)
	return all_units


func _merge_overflow_unit(overflow_unit: BaseUnit) -> void:
	var candidates := collect_player_units()
	candidates.append(overflow_unit)
	var group := MergeResolver.find_merge_group(candidates, _get_merge_count(), _is_unit_on_board)
	if group.is_empty():
		overflow_unit.queue_free()
		return
	_apply_merge_group(group, overflow_unit, false)
	resolve_all_merges()


func _apply_merge_group(group: Dictionary, overflow_unit: BaseUnit, include_stats_text: bool) -> void:
	var survivor := group["survivor"] as BaseUnit
	var consumed: Array = group["consumed"]
	var new_star := int(group["new_star"])
	var troop_id := str(group["troop_id"])
	var survivor_on_board := _is_unit_on_board(survivor)

	for raw in consumed:
		var copy := raw as BaseUnit
		if copy == null or not is_instance_valid(copy):
			continue
		if copy != overflow_unit:
			if _is_unit_on_board(copy):
				_board.occupancy.unregister_unit(copy)
			else:
				_bench.occupancy.remove_unit(copy)
		copy.queue_free()

	survivor.star = new_star
	if survivor_on_board:
		var tile = _board.occupancy.get_unit_tile(survivor)
		if tile is Vector2i:
			survivor.global_position = _board.occupancy.tile_to_world(tile)
	else:
		var slot := _bench.occupancy.find_unit_slot(survivor)
		if slot != -1:
			_bench.view.refresh_slot(slot)

	var message := "Merged %s → %s!" % [troop_id.capitalize(), "★".repeat(new_star)]
	if include_stats_text:
		var stats_text := ""
		if survivor.stats_component != null:
			stats_text = " (HP %d / ATK %d)" % [survivor.stats_component.max_hp, survivor.stats_component.attack]
		var loc_text := "on board" if survivor_on_board else "on bench"
		message = "Merged %s → %s %s%s" % [troop_id.capitalize(), "★".repeat(new_star), loc_text, stats_text]
	status_reported.emit(message)
	units_merged.emit(troop_id, new_star, survivor)


func _is_unit_on_board(unit: BaseUnit) -> bool:
	return _board != null and _board.occupancy != null and _board.occupancy.get_unit_tile(unit) is Vector2i


func _get_merge_count() -> int:
	var game_data := get_node_or_null(^"/root/GameData")
	if game_data != null and bool(game_data.get("is_loaded")):
		var count := int(game_data.call("get_merge_count"))
		if count >= 2:
			return count
	return 3
