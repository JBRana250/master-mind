class_name SynergyFormatter
extends RefCounted
## Pure text formatting and HUD tooltip builders for synergy effects and tiers.


static func format_effect(effect: Dictionary) -> String:
	var stat := str(effect.get("stat", ""))
	var op := str(effect.get("op", ""))
	var value := float(effect.get("value", 0.0))
	var label := stat_label(stat)
	if op == "multiply":
		var pct := roundi((value - 1.0) * 100.0)
		var sign_char := "+" if pct >= 0 else ""
		return "%s%d%% %s" % [sign_char, pct, label]
	if stat in ["damage_reduction", "post_move_bonus", "multi_target_bonus", "vs_debuffed_bonus", "shield_strength", "heal_bonus", "buff_strength", "execute_bonus"]:
		var pct_add := roundi(value * 100.0)
		var sign_add := "+" if pct_add >= 0 else ""
		return "%s%d%% %s" % [sign_add, pct_add, label]
	if stat == "execute_hp_ratio":
		return "<%d%% HP" % roundi(value * 100.0)
	var rounded := roundi(value)
	var sign_i := "+" if rounded >= 0 else ""
	return "%s%d %s" % [sign_i, rounded, label]


static func stat_label(stat: String) -> String:
	match stat:
		"attack": return "ATK"
		"defense": return "DEF"
		"agility": return "AGI"
		"hp": return "HP"
		"opening_shield": return "Shield"
		"damage_reduction": return "DR"
		"tempo_nudge": return "Tempo"
		"post_move_bonus": return "Move DMG"
		"multi_target_bonus": return "Multi DMG"
		"vs_debuffed_bonus": return "vs Debuff"
		"agi_debuff_bonus": return "AGI Debuff"
		"shield_strength": return "Shield+"
		"heal_bonus": return "Heal"
		"buff_strength": return "Buff"
		"buff_tempo_nudge": return "Buff Tempo"
		"execute_bonus": return "Exec DMG"
		"execute_hp_ratio": return "Exec"
		"takedown_cd_refund": return "CD Refund"
		"takedown_tempo_nudge": return "Kill Tempo"
		_: return stat.capitalize()


static func has_defense_floor_rule(def: Dictionary, active_tier: Dictionary) -> bool:
	if def.has("min_def") or def.has("min_def_ratio"):
		return true
	for raw_eff in active_tier.get("effects", []):
		if is_defense_reduction(raw_eff):
			return true
	return false


static func is_defense_reduction(raw_eff: Variant) -> bool:
	if not (raw_eff is Dictionary):
		return false
	var eff := raw_eff as Dictionary
	if str(eff.get("stat", "")) != "defense":
		return false
	var op := str(eff.get("op", ""))
	var val := float(eff.get("value", 1.0))
	return (op == "multiply" and val < 1.0) or (op == "add" and val < 0.0)


static func build_tooltip(syn_name: String, count: int, thresholds: Array, description: String, min_def: int, always_show_def_floor: bool = false) -> String:
	var lines: Array[String] = ["%s (%d)" % [syn_name, count]]
	if not description.is_empty():
		lines.append(description)
	for raw_tier in thresholds:
		if not (raw_tier is Dictionary):
			continue
		var tier := raw_tier as Dictionary
		var req := int(tier.get("count", 0))
		var parts: Array[String] = []
		var tier_reduces_def := always_show_def_floor
		for raw_eff in tier.get("effects", []):
			if raw_eff is Dictionary:
				parts.append(format_effect(raw_eff as Dictionary))
				if is_defense_reduction(raw_eff):
					tier_reduces_def = true
		var marker := "★" if count >= req else "•"
		var extra := (" (DEF ≥ %d)" % min_def) if tier_reduces_def else ""
		lines.append("%s (%d) %s%s" % [marker, req, ", ".join(parts), extra])
	return "\n".join(lines)
