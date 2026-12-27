class_name AbilityRules
extends RefCounted
## Pure deterministic, faction-agnostic ability value/effect parsing and rule predicates.
## Spatial target finding lives in AbilityTargetFinder.


static func resolve_star_value(raw_value: Variant, unit: BaseUnit, default_value: float = 0.0) -> float:
	var star_idx := clampi(unit.star, 1, 3) if unit != null else 1
	if raw_value is Array:
		var arr := raw_value as Array
		if arr.is_empty():
			return default_value
		return float(arr[mini(star_idx - 1, arr.size() - 1)])
	if raw_value is Dictionary:
		var dict := raw_value as Dictionary
		if dict.has(str(star_idx)):
			return float(dict[str(star_idx)])
		return default_value
	if raw_value is int or raw_value is float:
		return float(raw_value)
	return default_value


static func is_back_rank(unit: BaseUnit, tile: Vector2i, board_height: int) -> bool:
	if unit == null or board_height <= 1:
		return false
	return tile.y == (board_height - 1) if unit.is_player() else tile.y == 0


static func is_transform_trigger_met(
	unit: BaseUnit,
	transform_def: Dictionary,
	trigger_name: String,
	tile: Vector2i,
	board_height: int
) -> bool:
	var expected := str(transform_def.get("trigger", ""))
	if expected.is_empty() or expected != trigger_name:
		return false
	if expected == "reach_back_rank":
		return is_back_rank(unit, tile, board_height)
	return true


static func get_transform_choices(unit: BaseUnit, transform_def: Dictionary) -> Array[String]:
	var result: Array[String] = []
	var star_targets: Dictionary = transform_def.get("star_targets", {})
	var raw_list: Array = []
	if unit != null and not star_targets.is_empty():
		var raw_star: Variant = star_targets.get(str(clampi(unit.star, 1, 3)), [])
		if raw_star is Array:
			raw_list = raw_star
	if raw_list.is_empty():
		var raw_targets: Variant = transform_def.get("targets", [])
		if raw_targets is Array:
			raw_list = raw_targets
	if raw_list.is_empty():
		var single := str(transform_def.get("target_id", transform_def.get("default_target", "")))
		if not single.is_empty():
			result.append(single)
		return result
	for item in raw_list:
		var id := str(item)
		if not id.is_empty() and not (id in result):
			result.append(id)
	return result


static func get_transform_target_id(
	unit: BaseUnit,
	transform_def: Dictionary,
	preferred_target: String = "",
	get_troop_def: Callable = Callable()
) -> String:
	var choices := get_transform_choices(unit, transform_def)
	if choices.is_empty():
		return ""
	if not preferred_target.is_empty() and preferred_target in choices:
		return preferred_target
	var fallback := str(transform_def.get("default_target", transform_def.get("default_1star", choices[0])))
	var star_defaults: Dictionary = transform_def.get("star_default_targets", {})
	if unit != null and not star_defaults.is_empty():
		var explicit := str(star_defaults.get(str(clampi(unit.star, 1, 3)), ""))
		if not explicit.is_empty() and explicit in choices:
			return explicit
	if get_troop_def.is_valid():
		return _pick_best_choice(choices, fallback, get_troop_def)
	return fallback if fallback in choices else choices[0]


static func _pick_best_choice(choices: Array[String], tiebreak_id: String, get_troop_def: Callable) -> String:
	var best_id := tiebreak_id if tiebreak_id in choices else choices[0]
	var best_score := -1.0
	for troop_id in choices:
		var def_var: Variant = get_troop_def.call(troop_id)
		var def: Dictionary = def_var if def_var is Dictionary else {}
		var cost := float(def.get("cost", 0))
		var tie_bonus := 0.5 if troop_id == tiebreak_id else 0.0
		var stats: Dictionary = def.get("stats", {})
		var stat_sum := (float(stats.get("hp", 0)) + float(stats.get("attack", 0)) + float(stats.get("defense", 0)) + float(stats.get("agility", 0))) * 0.001
		var score := cost + tie_bonus + stat_sum
		if score > best_score:
			best_score = score
			best_id = troop_id
	return best_id


static func get_effect_list(def: Dictionary) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var raw_effects: Variant = def.get("effects", [])
	if raw_effects is Array and not (raw_effects as Array).is_empty():
		for item in raw_effects:
			if item is Dictionary and not str((item as Dictionary).get("type", "")).is_empty():
				list.append(item as Dictionary)
		return list
	var single := str(def.get("effect", ""))
	if not single.is_empty():
		var entry := def.duplicate(true)
		entry["type"] = single
		list.append(entry)
	return list


static func has_effect(def: Dictionary, effect_name: String) -> bool:
	for entry in get_effect_list(def):
		if str(entry.get("type", "")) == effect_name:
			return true
	return false


static func compute_team_damage_aura_bonus(team: int, all_units: Array[BaseUnit]) -> float:
	var total := 0.0
	for unit in all_units:
		if not _is_alive(unit) or unit.team != team:
			continue
		for entry in unit.stats_component.get_abilities_by_effect("team_damage_aura"):
			var def: Dictionary = entry["def"]
			total += resolve_star_value(def.get("damage_up_bonus", 0.2), unit, 0.2)
	return total


static func is_safe_sacrifice_target(
	candidate: BaseUnit,
	caster: BaseUnit,
	ability_def: Dictionary,
	is_blocked: bool = false
) -> bool:
	if candidate == null or caster == null or candidate == caster or not _is_alive(candidate):
		return false
	if candidate.team != caster.team or candidate.star >= 3:
		return false
	var max_star := int(ability_def.get("ai_max_sacrifice_star", 2))
	var max_cost := int(ability_def.get("ai_max_sacrifice_cost", 2))
	var low_hp_ratio := float(ability_def.get("ai_low_hp_ratio", 0.45))
	if candidate.star > max_star:
		return false
	var hp_ratio := float(candidate.stats_component.hp) / float(maxi(1, candidate.stats_component.max_hp))
	var is_low_value := candidate.stats_component.is_summon or candidate.stats_component.cost <= max_cost
	var is_low_hp := hp_ratio <= low_hp_ratio
	if bool(ability_def.get("ai_protect_death_penalty", true)) and _has_death_penalty(candidate) and not is_low_hp:
		return false
	return is_low_value or is_low_hp or is_blocked


static func _has_death_penalty(unit: BaseUnit) -> bool:
	if unit == null or unit.stats_component == null:
		return false
	for entry in unit.stats_component.get_abilities_by_effect("team_damage_aura"):
		var def: Dictionary = entry["def"]
		if bool(def.get("ai_protect_death_penalty", false)) or int(def.get("death_queue_delay", 0)) > 0 or bool(def.get("death_wipe_shield", false)):
			return true
	return false


static func _is_alive(unit: BaseUnit) -> bool:
	return unit != null and is_instance_valid(unit) and unit.stats_component != null and unit.stats_component.is_alive()
