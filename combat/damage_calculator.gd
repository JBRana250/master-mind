class_name DamageCalculator
extends RefCounted
## Pure, deterministic combat damage calculation helper.
## Centralizes attack damage math so future modifiers (armor, crits, abilities) live in one place.


static func calculate_damage(attacker: BaseUnit, _defender: BaseUnit) -> int:
	if attacker == null or not is_instance_valid(attacker) or attacker.stats_component == null:
		return 0
	return maxi(1, attacker.stats_component.attack)


static func apply_attack(attacker: BaseUnit, defender: BaseUnit) -> Dictionary:
	var amount := calculate_damage(attacker, defender)
	if defender == null or not is_instance_valid(defender) or defender.stats_component == null:
		return {"damage": 0, "hp_before": 0, "hp_after": 0, "defeated": false}

	var hp_before := defender.stats_component.hp
	defender.stats_component.apply_damage(amount)
	var hp_after := defender.stats_component.hp
	return {
		"damage": amount,
		"hp_before": hp_before,
		"hp_after": hp_after,
		"defeated": hp_after <= 0,
	}
