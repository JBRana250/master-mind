class_name DamageCalculator
extends RefCounted
## Pure, deterministic combat damage and healing calculation helper.
## Enforces DEF strictly > 0 so division-by-zero and negative DEF are impossible.

const DEF_SCALE := 4.0


static func calculate_damage(
	attacker: BaseUnit,
	defender: BaseUnit,
	options: Dictionary = {}
) -> int:
	if attacker == null or not is_instance_valid(attacker) or attacker.stats_component == null:
		return 0
	var base_atk := float(maxi(1, attacker.stats_component.attack))
	var atk_mods := attacker.stats_component.get_synergy_modifiers()
	var def_mods := defender.stats_component.get_synergy_modifiers() if defender != null and is_instance_valid(defender) and defender.stats_component != null else {}

	var outgoing_bonus := attacker.stats_component.status.aura_damage_bonus + attacker.stats_component.status.death_trigger_damage_bonus
	if attacker.stats_component.status.moved_last_turn or attacker.stats_component.status.first_strike_ready:
		outgoing_bonus += float(atk_mods.get("post_move_bonus", 0.0))
	if bool(options.get("is_multi_target", false)):
		outgoing_bonus += float(atk_mods.get("multi_target_bonus", 0.0))
	if defender != null and is_instance_valid(defender) and defender.stats_component != null:
		if defender.stats_component.status.is_debuffed():
			outgoing_bonus += float(atk_mods.get("vs_debuffed_bonus", 0.0))
		var exec_ratio := float(atk_mods.get("execute_hp_ratio", 0.0))
		if exec_ratio > 0.0:
			var hp_ratio := float(defender.stats_component.hp) / float(maxi(1, defender.stats_component.max_hp))
			if hp_ratio <= exec_ratio:
				outgoing_bonus += float(atk_mods.get("execute_bonus", 0.0))

	var ratio := float(options.get("damage_ratio", 1.0))
	var raw_damage := base_atk * (1.0 + outgoing_bonus) * ratio
	var effective_def := maxi(1, defender.stats_component.defense) if defender != null and is_instance_valid(defender) and defender.stats_component != null else 1
	var mitigation := DEF_SCALE / (DEF_SCALE + float(effective_def))
	var dr := clampf(float(def_mods.get("damage_reduction", 0.0)), 0.0, 0.75)
	return maxi(1, roundi(raw_damage * mitigation * (1.0 - dr)))


static func apply_attack(attacker: BaseUnit, defender: BaseUnit, options: Dictionary = {}) -> Dictionary:
	var amount := calculate_damage(attacker, defender, options)
	if defender == null or not is_instance_valid(defender) or defender.stats_component == null:
		return {"damage": 0, "hp_before": 0, "hp_after": 0, "shield_after": 0, "effective_def": 1, "defeated": false}

	var effective_def := maxi(1, defender.stats_component.defense)
	var hp_before := defender.stats_component.hp
	defender.stats_component.apply_damage(amount)
	var hp_after := defender.stats_component.hp
	return {
		"damage": amount,
		"hp_before": hp_before,
		"hp_after": hp_after,
		"shield_after": defender.stats_component.shield,
		"effective_def": effective_def,
		"defeated": hp_after <= 0,
	}


static func calculate_heal(healer: BaseUnit, _target: BaseUnit = null) -> int:
	if healer == null or not is_instance_valid(healer) or healer.stats_component == null:
		return 0
	var base_heal := float(maxi(1, healer.stats_component.attack))
	var mods := healer.stats_component.get_synergy_modifiers()
	var heal_bonus := float(mods.get("heal_bonus", 0.0)) + healer.stats_component.status.aura_damage_bonus * 0.25
	return maxi(1, roundi(base_heal * (1.0 + heal_bonus)))


static func apply_heal(healer: BaseUnit, target: BaseUnit) -> Dictionary:
	if target == null or not is_instance_valid(target) or target.stats_component == null or not target.stats_component.is_alive():
		return {"amount": 0, "restored": 0, "hp_before": 0, "hp_after": 0}
	var amount := calculate_heal(healer, target)
	var hp_before := target.stats_component.hp
	var restored := target.stats_component.heal(amount)
	return {
		"amount": amount,
		"restored": restored,
		"hp_before": hp_before,
		"hp_after": target.stats_component.hp,
	}
