class_name UnitStatMath
extends RefCounted
## Pure effective stat and defense-floor computation helpers for UnitStats.


static func compute_effective_stats(
	base_max_hp: int,
	base_attack: int,
	base_defense: int,
	base_agility: int,
	modifiers: Dictionary,
	min_def: int,
	min_def_ratio: float,
	status: UnitStatusState
) -> Dictionary:
	var hp_add := float(modifiers.get("hp_add", 0.0))
	var hp_mult := float(modifiers.get("hp_mult", 1.0))
	var atk_add := float(modifiers.get("attack_add", 0.0))
	var atk_mult := float(modifiers.get("attack_mult", 1.0))
	var def_add := float(modifiers.get("defense_add", 0.0))
	var def_mult := float(modifiers.get("defense_mult", 1.0))
	var def_floor := maxi(min_def, ceili(float(base_defense) * min_def_ratio))
	return {
		"max_hp": maxi(1, roundi((float(base_max_hp) + hp_add) * hp_mult)),
		"attack": maxi(1, roundi((float(base_attack) + atk_add) * atk_mult)),
		"defense": maxi(def_floor, roundi((float(base_defense) + def_add) * def_mult)),
		"agility": compute_effective_agility(base_agility, modifiers, status),
	}


static func compute_effective_agility(base_agility: int, modifiers: Dictionary, status: UnitStatusState) -> int:
	var agi_add := float(modifiers.get("agility_add", 0.0))
	var agi_mult := float(modifiers.get("agility_mult", 1.0))
	var base_eff := maxi(1, roundi((float(base_agility) + agi_add) * agi_mult))
	return status.get_effective_agility(base_eff, 1)


static func compute_scaled_base_stats(base_stats: Dictionary, mults: Dictionary, fallback_hp: int, fallback_atk: int, fallback_def: int, fallback_agi: int) -> Dictionary:
	return {
		"hp": maxi(1, roundi(float(base_stats.get("hp", fallback_hp)) * float(mults.get("hp", 1.0)))),
		"attack": maxi(1, roundi(float(base_stats.get("attack", fallback_atk)) * float(mults.get("attack", 1.0)))),
		"defense": maxi(1, roundi(float(base_stats.get("defense", fallback_def)) * float(mults.get("defense", 1.0)))),
		"agility": maxi(1, roundi(float(base_stats.get("agility", fallback_agi)) * float(mults.get("agility", 1.0)))),
	}
