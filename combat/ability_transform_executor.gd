class_name AbilityTransformExecutor
extends RefCounted
## Executes generic unit transform effects while preserving configured star tier,
## HP ratio, synergy modifiers, and InitiativeQueue slot.


static func execute_transform(
	board: Board,
	queue: InitiativeQueue,
	action_runner: CombatActionRunner,
	unit: BaseUnit,
	ab_id: String,
	t_def: Dictionary,
	tile: Vector2i,
	preferred_target: String = ""
) -> Dictionary:
	var get_troop_def := Callable()
	var game_data := unit.get_node_or_null(^"/root/GameData") if unit != null else null
	if game_data != null and bool(game_data.get("is_loaded")):
		get_troop_def = Callable(game_data, &"get_troop")
	var target_id := AbilityRules.get_transform_target_id(unit, t_def, preferred_target, get_troop_def)
	if target_id.is_empty():
		return {}
	var preserved_star := unit.star if bool(t_def.get("preserve_star", true)) else maxi(1, int(t_def.get("target_star", 1)))
	var preserve_hp_ratio := bool(t_def.get("preserve_hp_ratio", false))
	var hp_ratio := float(unit.stats_component.hp) / float(maxi(1, unit.stats_component.max_hp))
	var surge_advance := maxi(0, roundi(AbilityRules.resolve_star_value(t_def.get("queue_surge_advance", 0), unit, 0.0)))
	var team := unit.team
	var saved_mods := unit.stats_component.get_synergy_modifiers()

	var transformed := UnitFactory.create_unit(target_id, team, preserved_star)
	if transformed == null:
		return {}

	board.occupancy.unregister_unit(unit)
	board.units_root.add_child(transformed)
	transformed.stats_component.set_synergy_modifiers(saved_mods, true)
	if preserve_hp_ratio:
		transformed.stats_component.hp = maxi(1, roundi(float(transformed.stats_component.max_hp) * hp_ratio))
		transformed.stats_component.hp_changed.emit(transformed.stats_component.hp, transformed.stats_component.max_hp)
	board.occupancy.register_unit(transformed, tile, true)
	if queue != null:
		queue.replace_unit(unit, transformed)
		if surge_advance > 0:
			queue.apply_queue_surge(team, surge_advance, [transformed])
	unit.set_selection_ring_visible(false)
	unit.visible = false
	if unit.get_parent() != null:
		unit.get_parent().remove_child(unit)
	if action_runner != null:
		action_runner.track_defeated_node(unit)
	else:
		unit.queue_free()

	var ab_name := str(t_def.get("name", ab_id.capitalize()))
	var surge_note := (" — allies surge +%d!" % surge_advance) if surge_advance > 0 else "!"
	var message := "%s! %s%s transformed into %s%s%s" % [
		ab_name, unit.troop_id.capitalize(), "★".repeat(unit.star),
		target_id.capitalize(), "★".repeat(preserved_star), surge_note
	]
	return {
		"unit": transformed,
		"ability_id": ab_id,
		"details": {"new_troop": target_id, "star": preserved_star, "surge": surge_advance},
		"message": message,
	}
