class_name ShopPhaseCoordinator
extends Node
## Coordinates Shop (P2.1), Bench ↔ Board deployment/swapping (P2.2),
## 3x Merge resolution (P2.3), HUD readouts, and EventBus emissions.

@export_group("Scene References")
@export var board: Board
@export var shop: Shop
@export var bench: Bench
@export var hud: Hud
@export var bench_units_root: Node3D

var _selected_bench_slot: int = -1
var _reposition_mode: bool = false
var _suppress_board_event_bus: bool = false


func _ready() -> void:
	_resolve_fallback_nodes()
	if not _validate_wiring():
		return
	_connect_signals()
	shop.set_external_purchase_handler_enabled(true)
	board.selection_controller.set_tile_interceptor(_intercept_board_tile_activation)
	_sync_hud()
	_emit_phase_shop()


func set_reposition_mode(active: bool) -> void:
	_reposition_mode = active
	if hud != null:
		hud.set_reposition_active(active)
	if active:
		board.highlighter.set_deployment_visible(true)
		_set_feedback("Reposition mode ON — click player unit then deployment tile.")
	else:
		_set_feedback("Reposition mode OFF — normal move/attack preview.")


func resolve_all_merges() -> int:
	var merge_count := _get_merge_count()
	var merged_total := 0

	while true:
		var all_units := _collect_player_units()
		var group := MergeResolver.find_merge_group(
			all_units,
			merge_count,
			_is_unit_on_board
		)
		if group.is_empty():
			break

		var survivor := group["survivor"] as BaseUnit
		var consumed: Array = group["consumed"]
		var new_star := int(group["new_star"])
		var troop_id := str(group["troop_id"])
		var survivor_on_board := _is_unit_on_board(survivor)

		for raw in consumed:
			var copy := raw as BaseUnit
			if copy == null or not is_instance_valid(copy):
				continue
			if _is_unit_on_board(copy):
				board.occupancy.unregister_unit(copy)
			else:
				bench.occupancy.remove_unit(copy)
			copy.queue_free()

		survivor.star = new_star
		if survivor_on_board:
			var tile = board.occupancy.get_unit_tile(survivor)
			if tile is Vector2i:
				survivor.global_position = board.occupancy.tile_to_world(tile)
		else:
			var slot := bench.occupancy.find_unit_slot(survivor)
			if slot != -1:
				bench.view.refresh_slot(slot)

		merged_total += 1
		var stats_text := ""
		if survivor.stats_component != null:
			stats_text = " (HP %d / ATK %d)" % [survivor.stats_component.max_hp, survivor.stats_component.attack]
		var loc_text := "on board" if survivor_on_board else "on bench"
		_set_feedback("Merged %s → %s %s%s" % [
			troop_id.capitalize(),
			"★".repeat(new_star),
			loc_text,
			stats_text,
		])
		_emit_units_merged(troop_id, new_star, survivor)

	if merged_total > 0:
		bench.view.refresh_all_slots()
		_sync_hud()
	return merged_total


func _on_buy_slot_requested(slot_index: int, troop_def: Dictionary) -> void:
	var troop_id := str(troop_def.get("id", ""))
	if troop_id.is_empty():
		return

	var has_space := bench.occupancy.has_free_slot()
	var can_merge_on_buy := MergeResolver.would_trigger_merge(
		_collect_player_units(),
		troop_id,
		1,
		_get_merge_count()
	)
	if not has_space and not can_merge_on_buy:
		_set_feedback("Bench is full! Deploy or merge troops first.")
		return

	if not shop.commit_purchase(slot_index):
		return

	var unit := UnitFactory.create_unit(troop_id, UnitGridPosition.Team.PLAYER, 1)
	if unit == null:
		shop.economy.add_gold(int(troop_def.get("cost", 1)))
		return

	bench_units_root.add_child(unit)
	unit.visible = true

	if has_space:
		var slot := bench.occupancy.place_unit(unit)
		_set_feedback("Bought %s → B%d." % [troop_id.capitalize(), slot + 1])
		resolve_all_merges()
	else:
		# Bench was full, but buying this copy guarantees a 3x merge.
		_merge_overflow_unit(unit)

	_sync_hud()


func _merge_overflow_unit(overflow_unit: BaseUnit) -> void:
	var candidates := _collect_player_units()
	candidates.append(overflow_unit)
	var group := MergeResolver.find_merge_group(candidates, _get_merge_count(), _is_unit_on_board)
	if group.is_empty():
		overflow_unit.queue_free()
		return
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
				board.occupancy.unregister_unit(copy)
			else:
				bench.occupancy.remove_unit(copy)
		copy.queue_free()

	survivor.star = new_star
	if not survivor_on_board:
		var slot := bench.occupancy.find_unit_slot(survivor)
		if slot != -1:
			bench.view.refresh_slot(slot)
	_emit_units_merged(troop_id, new_star, survivor)
	_set_feedback("Merged %s → %s!" % [troop_id.capitalize(), "★".repeat(new_star)])
	resolve_all_merges()


func _on_bench_slot_activated(slot_index: int) -> void:
	var clicked_unit := bench.occupancy.get_unit_at(slot_index)
	var selected_board_unit := board.selection_controller.get_selected_unit()

	# Case 1: A player unit on the board is selected → move it to bench (or swap).
	if selected_board_unit != null and selected_board_unit.is_player():
		_move_or_swap_board_to_bench(selected_board_unit, slot_index)
		return

	# Case 2: Another bench slot is already selected → move or swap within bench.
	if _selected_bench_slot != -1:
		if _selected_bench_slot == slot_index:
			_clear_bench_selection()
			return
		_move_or_swap_bench_slots(_selected_bench_slot, slot_index)
		return

	# Case 3: Select occupied bench slot.
	if clicked_unit != null:
		_select_bench_slot(slot_index)
	else:
		_set_feedback("Bench slot B%d is empty." % (slot_index + 1))


func _intercept_board_tile_activation(tile: Vector2i) -> bool:
	var tile_node := board.occupancy.get_tile_node(tile)
	if tile_node == null:
		return false

	# Bench unit selected → deploy to empty deployment tile or swap with player unit there.
	if _selected_bench_slot != -1:
		var bench_unit := bench.occupancy.get_unit_at(_selected_bench_slot)
		if bench_unit == null:
			_clear_bench_selection()
			return false
		if not tile_node.is_deployment_tile:
			_set_feedback("Deploy only on player deployment tiles (rows 0–3).")
			return true
		_deploy_or_swap_bench_to_board(_selected_bench_slot, tile)
		return true

	# Reposition mode: freely move/swap player units across deployment tiles.
	if _reposition_mode:
		var selected := board.selection_controller.get_selected_unit()
		if selected != null and selected.is_player() and tile_node.is_deployment_tile:
			var occupant := board.occupancy.get_unit_at(tile)
			if occupant == null:
				_move_board_unit_to_tile(selected, tile)
				return true
			if occupant != selected and occupant.is_player():
				_swap_board_units(selected, occupant)
				return true

	return false


func _deploy_or_swap_bench_to_board(slot_index: int, tile: Vector2i) -> void:
	var bench_unit := bench.occupancy.remove_unit_at(slot_index)
	if bench_unit == null:
		_clear_bench_selection()
		return

	var occupant := board.occupancy.get_unit_at(tile)
	if occupant != null and occupant.is_player():
		board.occupancy.unregister_unit(occupant)
		_reparent_unit(occupant, bench_units_root)
		bench.occupancy.place_unit(occupant, slot_index)
		_reparent_unit(bench_unit, board.units_root)
		board.occupancy.register_unit(bench_unit, tile, true)
		_set_feedback("Swapped %s ↔ %s at (%d,%d)." % [
			bench_unit.troop_id.capitalize(),
			occupant.troop_id.capitalize(),
			tile.x,
			tile.y,
		])
	elif occupant == null:
		_reparent_unit(bench_unit, board.units_root)
		board.occupancy.register_unit(bench_unit, tile, true)
		_set_feedback("Deployed %s to (%d,%d)." % [bench_unit.troop_id.capitalize(), tile.x, tile.y])
	else:
		# Enemy occupied tile (shouldn't happen on deployment row, recover safely).
		bench.occupancy.place_unit(bench_unit, slot_index)
		_set_feedback("Tile (%d,%d) is occupied by an enemy." % [tile.x, tile.y])

	_clear_bench_selection()
	_sync_hud()


func _move_or_swap_board_to_bench(board_unit: BaseUnit, slot_index: int) -> void:
	var tile = board.occupancy.get_unit_tile(board_unit)
	if not (tile is Vector2i):
		return
	board.deselect_current()

	var bench_unit := bench.occupancy.remove_unit_at(slot_index)
	board.occupancy.unregister_unit(board_unit)
	_reparent_unit(board_unit, bench_units_root)
	bench.occupancy.place_unit(board_unit, slot_index)

	if bench_unit != null:
		_reparent_unit(bench_unit, board.units_root)
		board.occupancy.register_unit(bench_unit, tile, true)
		_set_feedback("Swapped %s (board) ↔ %s (B%d)." % [
			board_unit.troop_id.capitalize(),
			bench_unit.troop_id.capitalize(),
			slot_index + 1,
		])
	else:
		_set_feedback("Moved %s to bench B%d." % [board_unit.troop_id.capitalize(), slot_index + 1])

	_sync_hud()


func _move_or_swap_bench_slots(from_slot: int, to_slot: int) -> void:
	var from_unit := bench.occupancy.remove_unit_at(from_slot)
	if from_unit == null:
		_clear_bench_selection()
		return
	var to_unit := bench.occupancy.remove_unit_at(to_slot)
	bench.occupancy.place_unit(from_unit, to_slot)
	if to_unit != null:
		bench.occupancy.place_unit(to_unit, from_slot)
		_set_feedback("Swapped bench B%d ↔ B%d." % [from_slot + 1, to_slot + 1])
	else:
		_set_feedback("Moved %s to B%d." % [from_unit.troop_id.capitalize(), to_slot + 1])
	_clear_bench_selection()
	_sync_hud()


func _move_board_unit_to_tile(unit: BaseUnit, tile: Vector2i) -> void:
	board.deselect_current()
	board.occupancy.register_unit(unit, tile, true)
	_set_feedback("Moved %s to (%d,%d)." % [unit.troop_id.capitalize(), tile.x, tile.y])
	_sync_hud()


func _swap_board_units(a: BaseUnit, b: BaseUnit) -> void:
	var tile_a = board.occupancy.get_unit_tile(a)
	var tile_b = board.occupancy.get_unit_tile(b)
	if not (tile_a is Vector2i and tile_b is Vector2i):
		return
	board.deselect_current()
	_suppress_board_event_bus = true
	board.occupancy.unregister_unit(a)
	board.occupancy.unregister_unit(b)
	board.occupancy.register_unit(a, tile_b, true)
	board.occupancy.register_unit(b, tile_a, true)
	_suppress_board_event_bus = false
	_emit_unit_placed(a, tile_b)
	_emit_unit_placed(b, tile_a)
	_set_feedback("Swapped %s ↔ %s." % [a.troop_id.capitalize(), b.troop_id.capitalize()])
	_sync_hud()


func _select_bench_slot(slot_index: int) -> void:
	board.deselect_current()
	_selected_bench_slot = slot_index
	bench.view.set_selected_slot(slot_index)
	board.highlighter.set_deployment_visible(true)
	var unit := bench.occupancy.get_unit_at(slot_index)
	if unit != null:
		_set_feedback("Selected %s %s (B%d) — click deployment tile to place/swap." % [
			unit.troop_id.capitalize(),
			"★".repeat(unit.star),
			slot_index + 1,
		])


func _clear_bench_selection() -> void:
	_selected_bench_slot = -1
	if bench != null and bench.view != null:
		bench.view.set_selected_slot(-1)


func _reparent_unit(unit: BaseUnit, target_parent: Node3D) -> void:
	if unit == null or target_parent == null:
		return
	if unit.get_parent() != target_parent:
		if unit.get_parent() != null:
			unit.get_parent().remove_child(unit)
		target_parent.add_child(unit)


func _collect_player_units() -> Array[BaseUnit]:
	var all_units: Array[BaseUnit] = []
	for unit in board.occupancy.get_player_units():
		all_units.append(unit)
	for unit in bench.occupancy.get_units():
		if not (unit in all_units):
			all_units.append(unit)
	return all_units


func _is_unit_on_board(unit: BaseUnit) -> bool:
	return board.occupancy.get_unit_tile(unit) is Vector2i


func _get_merge_count() -> int:
	var game_data := get_node_or_null(^"/root/GameData")
	if game_data != null and bool(game_data.get("is_loaded")):
		var count := int(game_data.call("get_merge_count"))
		if count >= 2:
			return count
	return 3


func _sync_hud() -> void:
	if hud == null:
		return
	hud.set_gold(shop.economy.get_gold())
	hud.set_counts(
		board.occupancy.get_player_units().size(),
		bench.occupancy.get_occupied_count(),
		bench.occupancy.get_slot_count()
	)
	hud.set_shop_level_text(shop.offer_state.get_shop_level())
	hud.set_deployment_visible(board.highlighter.is_deployment_visible())
	hud.set_reposition_active(_reposition_mode)


func _set_feedback(message: String) -> void:
	if shop != null:
		shop.set_status(message)
	if hud != null:
		hud.set_status(message)


func _connect_signals() -> void:
	shop.gold_changed.connect(_on_gold_changed)
	shop.buy_slot_requested.connect(_on_buy_slot_requested)
	shop.status_changed.connect(_on_shop_status_changed)
	shop.level_cycle_requested.connect(_on_cycle_shop_level)
	bench.slot_activated.connect(_on_bench_slot_activated)
	board.occupancy.unit_placed.connect(_on_board_unit_placed)
	board.occupancy.unit_removed.connect(_on_board_unit_removed)
	board.highlighter.deployment_visibility_changed.connect(_on_deployment_visibility_changed)
	if board.board_input != null:
		board.board_input.bench_slot_hovered.connect(bench.view.set_hovered_slot)
		board.board_input.bench_slot_activated.connect(_on_bench_slot_activated)
		board.board_input.shop_slot_hovered.connect(shop.controls_view.set_hovered_slot)
		board.board_input.shop_slot_activated.connect(shop.activate_slot)
		board.board_input.shop_action_activated.connect(shop.trigger_action)
		board.board_input.extension_unhovered.connect(_on_extension_unhovered)
	if hud != null:
		hud.toggle_reposition_pressed.connect(set_reposition_mode)
		hud.toggle_deployment_pressed.connect(_on_hud_toggle_deployment)
		hud.cycle_shop_level_pressed.connect(_on_cycle_shop_level)


func _on_shop_status_changed(message: String) -> void:
	if hud != null:
		hud.set_status(message)


func _on_extension_unhovered() -> void:
	if bench != null and bench.view != null:
		bench.view.clear_hover()
	if shop != null and shop.controls_view != null:
		shop.controls_view.clear_hover()


func _on_gold_changed(previous: int, current: int) -> void:
	if hud != null:
		hud.set_gold(current)
	var bus := get_node_or_null(^"/root/EventBus")
	if bus != null:
		bus.emit_signal("gold_changed", previous, current)


func _on_board_unit_placed(unit: BaseUnit, tile: Vector2i) -> void:
	if _suppress_board_event_bus:
		return
	_emit_unit_placed(unit, tile)


func _on_board_unit_removed(unit: BaseUnit, tile: Vector2i) -> void:
	if _suppress_board_event_bus:
		return
	var bus := get_node_or_null(^"/root/EventBus")
	if bus != null:
		bus.emit_signal("unit_removed", unit, tile)


func _on_deployment_visibility_changed(is_visible: bool) -> void:
	if hud != null:
		hud.set_deployment_visible(is_visible)


func _on_hud_toggle_deployment() -> void:
	board.highlighter.toggle_deployment_visible()


func _on_cycle_shop_level() -> void:
	var max_level := 5
	var game_data := get_node_or_null(^"/root/GameData")
	if game_data != null and bool(game_data.get("is_loaded")):
		var cfg := game_data.call("get_shop_config") as Dictionary
		var levels: Array = cfg.get("levels", [])
		if not levels.is_empty():
			max_level = levels.size()
	var next_level := (shop.offer_state.get_shop_level() % max_level) + 1
	shop.offer_state.set_shop_level(next_level)
	shop.offer_state.reroll(true)
	_set_feedback("Shop level set to Lv. %d (free test roll)." % next_level)
	_sync_hud()


func _emit_phase_shop() -> void:
	var bus := get_node_or_null(^"/root/EventBus")
	if bus != null:
		bus.emit_signal("phase_changed", EventBus.Phase.SHOP, EventBus.Phase.SHOP)


func _emit_unit_placed(unit: BaseUnit, tile: Vector2i) -> void:
	var bus := get_node_or_null(^"/root/EventBus")
	if bus != null:
		bus.emit_signal("unit_placed", unit, tile)


func _emit_units_merged(troop_id: String, new_star: int, survivor: BaseUnit) -> void:
	var bus := get_node_or_null(^"/root/EventBus")
	if bus != null:
		bus.emit_signal("units_merged", troop_id, new_star, survivor)


func _resolve_fallback_nodes() -> void:
	if board == null:
		board = get_parent() as Board
		if board == null:
			board = get_node_or_null(^"..") as Board
	if shop == null and board != null:
		shop = board.get_node_or_null(^"Shop") as Shop
	if bench == null and board != null:
		bench = board.get_node_or_null(^"Bench") as Bench
	if hud == null and board != null:
		hud = board.get_node_or_null(^"UILayer/Hud") as Hud
	if bench_units_root == null and board != null:
		bench_units_root = board.get_node_or_null(^"BenchUnits") as Node3D


func _validate_wiring() -> bool:
	var missing: Array[String] = []
	if board == null:
		missing.append("Board")
	if shop == null:
		missing.append("Shop")
	if bench == null:
		missing.append("Bench")
	if bench_units_root == null:
		missing.append("BenchUnits")
	if missing.is_empty():
		return true
	push_error("ShopPhaseCoordinator missing required nodes: %s" % ", ".join(missing))
	return false
