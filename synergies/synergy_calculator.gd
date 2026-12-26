class_name SynergyCalculator
extends RefCounted
## Pure synergy tag counter and JSON effect math helper.
## Counts UNIQUE deployed troop types per tag (matching data/data_validator.gd rules).


static func evaluate(deployed_units: Array[BaseUnit], synergy_defs: Array) -> Dictionary:
	var tag_counts := _count_unique_tags(deployed_units)
	var modifiers := {
		"hp_add": 0.0,
		"hp_mult": 1.0,
		"attack_add": 0.0,
		"attack_mult": 1.0,
		"agility_add": 0.0,
		"agility_mult": 1.0,
	}
	var snapshot: Array[Dictionary] = []

	for raw_def in synergy_defs:
		if not (raw_def is Dictionary):
			continue
		var def := raw_def as Dictionary
		var syn_id := str(def.get("id", ""))
		if syn_id.is_empty():
			continue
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
				summary_parts.append(_format_effect(effect))

		snapshot.append({
			"id": syn_id,
			"name": syn_name,
			"count": count,
			"active_threshold": active_threshold,
			"next_threshold": next_threshold,
			"target_threshold": active_threshold if active_threshold > 0 else next_threshold,
			"is_active": active_threshold > 0,
			"effect_summary": ", ".join(summary_parts),
		})

	return {
		"tag_counts": tag_counts,
		"modifiers": modifiers,
		"snapshot": snapshot,
	}


static func _count_unique_tags(units: Array[BaseUnit]) -> Dictionary:
	var seen_troops: Dictionary = {} # String(troop_id) -> true
	var counts: Dictionary = {} # String(tag) -> int
	for unit in units:
		if unit == null or not is_instance_valid(unit):
			continue
		if unit.stats_component == null:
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
	if stat not in ["hp", "attack", "agility"]:
		return
	if op == "add":
		var key := stat + "_add"
		modifiers[key] = float(modifiers.get(key, 0.0)) + value
	elif op == "multiply":
		var key := stat + "_mult"
		modifiers[key] = float(modifiers.get(key, 1.0)) * value


static func _format_effect(effect: Dictionary) -> String:
	var stat := str(effect.get("stat", "")).to_upper()
	var op := str(effect.get("op", ""))
	var value := float(effect.get("value", 0.0))
	if stat == "AGILITY":
		stat = "AGI"
	elif stat == "ATTACK":
		stat = "ATK"
	if op == "add":
		return "+%d %s" % [roundi(value), stat]
	if op == "multiply":
		var pct := roundi((value - 1.0) * 100.0)
		return "+%d%% %s" % [pct, stat]
	return ""
