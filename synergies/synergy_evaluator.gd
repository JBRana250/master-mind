class_name SynergyEvaluator
extends RefCounted
## Pure synergy evaluator counting UNIQUE non-summon deployed troop types per tag
## (unless a unit explicitly sets count_for_synergy = true) and clamping DEF strictly above 0.
## Text formatting and tooltip generation live in SynergyFormatter.

const DEFAULT_MIN_DEF := 1
const DEFAULT_MIN_DEF_RATIO := 0.25


static func evaluate(deployed_units: Array[BaseUnit], synergy_defs: Array) -> Dictionary:
	var tag_counts := _count_unique_tags(deployed_units)
	var modifiers := {
		"hp_add": 0.0,
		"hp_mult": 1.0,
		"attack_add": 0.0,
		"attack_mult": 1.0,
		"defense_add": 0.0,
		"defense_mult": 1.0,
		"agility_add": 0.0,
		"agility_mult": 1.0,
		"min_def": DEFAULT_MIN_DEF,
		"min_def_ratio": DEFAULT_MIN_DEF_RATIO,
		"opening_shield": 0.0,
		"damage_reduction": 0.0,
		"tempo_nudge": 0.0,
		"post_move_bonus": 0.0,
		"multi_target_bonus": 0.0,
		"vs_debuffed_bonus": 0.0,
		"agi_debuff_bonus": 0.0,
		"shield_strength": 0.0,
		"heal_bonus": 0.0,
		"buff_strength": 0.0,
		"buff_tempo_nudge": 0.0,
		"execute_bonus": 0.0,
		"execute_hp_ratio": 0.0,
		"takedown_cd_refund": 0.0,
		"takedown_tempo_nudge": 0.0,
	}
	var snapshot: Array[Dictionary] = []

	for raw_def in synergy_defs:
		if not (raw_def is Dictionary):
			continue
		var def := raw_def as Dictionary
		var syn_id := str(def.get("id", ""))
		if syn_id.is_empty():
			continue
		if def.has("min_def"):
			modifiers["min_def"] = maxi(1, int(def.get("min_def", DEFAULT_MIN_DEF)))
		if def.has("min_def_ratio"):
			modifiers["min_def_ratio"] = clampf(float(def.get("min_def_ratio", DEFAULT_MIN_DEF_RATIO)), 0.05, 1.0)

		var syn_name := str(def.get("name", syn_id.capitalize()))
		var count := int(tag_counts.get(syn_id, 0))
		var thresholds: Array = def.get("thresholds", [])

		var active_tier: Dictionary = {}
		var active_threshold := 0
		var next_threshold := 0
		for raw_tier in thresholds:
			if not (raw_tier is Dictionary):
				continue
			var tier := raw_tier as Dictionary
			var req := int(tier.get("count", 0))
			if count >= req and req >= active_threshold:
				active_threshold = req
				active_tier = tier
			elif req > count and (next_threshold == 0 or req < next_threshold):
				next_threshold = req

		var summary_parts: Array[String] = []
		if not active_tier.is_empty():
			for raw_effect in active_tier.get("effects", []):
				if not (raw_effect is Dictionary):
					continue
				var effect := raw_effect as Dictionary
				_apply_effect(modifiers, effect)
				var part := SynergyFormatter.format_effect(effect)
				if not part.is_empty():
					summary_parts.append(part)

		if SynergyFormatter.has_defense_floor_rule(def, active_tier) and active_threshold > 0:
			summary_parts.append("min %d DEF" % int(modifiers["min_def"]))

		var tooltip := SynergyFormatter.build_tooltip(
			syn_name, count, thresholds, str(def.get("description", "")),
			int(modifiers["min_def"]), def.has("min_def")
		)
		snapshot.append({
			"id": syn_id,
			"name": syn_name,
			"count": count,
			"active_threshold": active_threshold,
			"next_threshold": next_threshold,
			"target_threshold": active_threshold if active_threshold > 0 else next_threshold,
			"is_active": active_threshold > 0,
			"effect_summary": ", ".join(summary_parts),
			"tooltip": tooltip,
			"scope": str(def.get("scope", "all_living_allies")),
		})

	return {
		"tag_counts": tag_counts,
		"modifiers": modifiers,
		"snapshot": snapshot,
	}


static func clamp_defense(raw_defense: float, base_defense: int, modifiers: Dictionary) -> int:
	var min_def := maxi(1, int(modifiers.get("min_def", DEFAULT_MIN_DEF)))
	var min_ratio := clampf(float(modifiers.get("min_def_ratio", DEFAULT_MIN_DEF_RATIO)), 0.05, 1.0)
	var floor_val := maxi(min_def, ceili(float(maxi(1, base_defense)) * min_ratio))
	return maxi(floor_val, roundi(raw_defense))


static func _count_unique_tags(units: Array[BaseUnit]) -> Dictionary:
	var seen_troops: Dictionary = {}
	var counts: Dictionary = {}
	for unit in units:
		if unit == null or not is_instance_valid(unit) or unit.stats_component == null:
			continue
		if unit.stats_component.is_summon and not unit.stats_component.count_for_synergy:
			continue
		if seen_troops.has(unit.troop_id):
			continue
		seen_troops[unit.troop_id] = true
		for tag in unit.stats_component.tags:
			counts[tag] = int(counts.get(tag, 0)) + 1
	return counts


static func _apply_effect(modifiers: Dictionary, effect: Dictionary) -> void:
	var stat := str(effect.get("stat", ""))
	var op := str(effect.get("op", ""))
	var value := float(effect.get("value", 0.0))
	if stat in ["hp", "attack", "defense", "agility"]:
		if op == "add":
			modifiers[stat + "_add"] = float(modifiers.get(stat + "_add", 0.0)) + value
		elif op == "multiply":
			modifiers[stat + "_mult"] = float(modifiers.get(stat + "_mult", 1.0)) * value
	elif op == "add":
		modifiers[stat] = float(modifiers.get(stat, 0.0)) + value
	elif op == "multiply":
		modifiers[stat] = float(modifiers.get(stat, 1.0)) * value
