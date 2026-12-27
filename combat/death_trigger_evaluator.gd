class_name DeathTriggerEvaluator
extends RefCounted
## Pure deterministic, faction-agnostic evaluator for unit defeat triggers:
## killer takedown bonuses, fallen-unit team death penalties, and `any_ally_death`
## abilities composed of `surge`, `refund_cooldown`, and `buff_attack` effects.
## Returns structured outcome directives without emitting signals or touching the scene tree.


static func evaluate_death(
	defender: BaseUnit,
	killer: BaseUnit,
	team_alive_units: Array[BaseUnit],
	is_summon: bool = false
) -> Dictionary:
	var result := {
		"killer_cd_refund": 0,
		"killer_tempo": 0,
		"team_wiped": false,
		"death_penalties": [],
		"trigger_events": [],
	}
	if defender == null:
		return result

	var remaining: Array[BaseUnit] = []
	for u in team_alive_units:
		if u != defender and u != null and is_instance_valid(u) and u.stats_component != null and u.stats_component.is_alive():
			remaining.append(u)

	# Generic takedown bonus for opposing killer (driven by synergy modifiers).
	if killer != null and is_instance_valid(killer) and killer.stats_component != null and killer.stats_component.is_alive() and killer.team != defender.team:
		var kmods := killer.stats_component.get_synergy_modifiers()
		result["killer_cd_refund"] = int(round(float(kmods.get("takedown_cd_refund", 0.0))))
		result["killer_tempo"] = int(round(float(kmods.get("takedown_tempo_nudge", 0.0))))

	# Short-circuit ally death triggers if total team wipe.
	if remaining.is_empty():
		result["team_wiped"] = true
		return result

	# Team death penalties from any `team_damage_aura` ability with death penalty fields.
	var penalties: Array[Dictionary] = []
	if defender.stats_component != null:
		for entry in defender.stats_component.get_abilities_by_effect("team_damage_aura"):
			var cdef: Dictionary = entry["def"]
			var wipe_shield := bool(cdef.get("death_wipe_shield", false))
			var delay := maxi(0, roundi(AbilityRules.resolve_star_value(cdef.get("death_queue_delay", 0), defender, 0.0)))
			if wipe_shield or delay > 0:
				penalties.append({
					"ability_id": str(entry["id"]),
					"ability_name": str(cdef.get("name", str(entry["id"]).capitalize())),
					"wipe_shield": wipe_shield,
					"queue_delay": delay,
					"remaining_allies": remaining,
				})
	result["death_penalties"] = penalties

	# `any_ally_death` triggers: EVERY living ally + optional self-death trigger.
	var trigger_events: Array[Dictionary] = []
	for ally in remaining:
		for entry in ally.stats_component.get_abilities_by_trigger("any_ally_death"):
			var tdef: Dictionary = entry["def"]
			if is_summon and not bool(tdef.get("include_summons", true)):
				continue
			trigger_events.append({
				"owner": ally,
				"ability_id": str(entry["id"]),
				"ability_name": str(tdef.get("name", str(entry["id"]).capitalize())),
				"def": tdef,
				"is_self_death": false,
				"is_summon": is_summon,
			})
	if defender.stats_component != null:
		for entry in defender.stats_component.get_abilities_by_trigger("any_ally_death"):
			var tdef: Dictionary = entry["def"]
			if not bool(tdef.get("trigger_on_self_death", true)):
				continue
			trigger_events.append({
				"owner": defender,
				"ability_id": str(entry["id"]),
				"ability_name": str(tdef.get("name", str(entry["id"]).capitalize())),
				"def": tdef,
				"is_self_death": true,
				"is_summon": is_summon,
			})
	result["trigger_events"] = trigger_events
	return result


static func apply_death_plan(defender: BaseUnit, killer: BaseUnit, plan: Dictionary, queue: InitiativeQueue) -> Dictionary:
	var events: Array[Dictionary] = []
	var messages: Array[String] = []
	if int(plan.get("killer_cd_refund", 0)) > 0 and _is_alive(killer):
		killer.stats_component.status.refund_all_cooldowns(int(plan["killer_cd_refund"]))
	if int(plan.get("killer_tempo", 0)) > 0 and _is_alive(killer) and queue != null:
		queue.advance_unit(killer, int(plan["killer_tempo"]))
	if bool(plan.get("team_wiped", false)):
		return {"events": events, "messages": messages}

	for raw_pen in plan.get("death_penalties", []):
		var pen: Dictionary = raw_pen
		if bool(pen["wipe_shield"]):
			for raw_ally in pen.get("remaining_allies", []):
				var ally := raw_ally as BaseUnit
				if _is_alive(ally):
					ally.stats_component.clear_shield()
		var delay_amt := int(pen["queue_delay"])
		if delay_amt > 0 and queue != null:
			queue.apply_queue_delay(defender.team, delay_amt)
		events.append({"caster": defender, "ability_id": str(pen["ability_id"]) + "_death", "target": null, "details": {"delay": delay_amt}})
		messages.append("%s falls! Remaining allies lose Shields and are delayed +%d!" % [str(pen["ability_name"]), delay_amt])

	for raw_ev in plan.get("trigger_events", []):
		var ev: Dictionary = raw_ev
		var owner := ev["owner"] as BaseUnit
		var ab_id := str(ev["ability_id"])
		var ab_name := str(ev["ability_name"])
		var tdef: Dictionary = ev["def"]
		var is_self := bool(ev["is_self_death"])
		var is_summon := bool(ev["is_summon"])
		var parts: Array[String] = []
		var details := {"is_self_death": is_self}

		for eff in AbilityRules.get_effect_list(tdef):
			var eff_type := str(eff.get("type", ""))
			if is_self and bool(eff.get("skip_on_self_death", false)):
				continue
			var summon_weight := maxf(0.0, float(eff.get("summon_scale", 1.0))) if is_summon else 1.0
			match eff_type:
				"surge":
					var raw_amt: Variant = eff.get("self_death_amount", eff.get("amount", 1)) if is_self else eff.get("amount", 1)
					var base_amt := AbilityRules.resolve_star_value(raw_amt, owner, 1.0)
					var surge_amt := 0 if (summon_weight <= 0.0 and not is_self) else maxi(1, roundi(base_amt * (1.0 if is_self else summon_weight)))
					if surge_amt > 0 and queue != null:
						var target_mode := str(eff.get("self_death_targets", "allies") if is_self else eff.get("targets", "self"))
						if target_mode == "allies":
							queue.apply_queue_surge(defender.team, surge_amt, [defender])
							parts.append("allies surge +%d" % surge_amt)
						else:
							queue.advance_unit(owner, surge_amt)
							parts.append("surge +%d" % surge_amt)
						details["surge"] = surge_amt
				"refund_cooldown":
					var base_refund := AbilityRules.resolve_star_value(eff.get("amount", 1), owner, 1.0)
					var refund := 0 if summon_weight <= 0.0 else maxi(1, roundi(base_refund * summon_weight))
					if refund > 0 and _is_alive(owner):
						owner.stats_component.status.refund_all_cooldowns(refund)
						parts.append("-%d CD" % refund)
						details["cooldown_refund"] = refund
				"buff_attack":
					var atk_bonus := AbilityRules.resolve_star_value(eff.get("amount", 0.0), owner, 0.0) * summon_weight
					if atk_bonus > 0.0 and _is_alive(owner):
						owner.stats_component.status.death_trigger_damage_bonus += atk_bonus
						parts.append("+%.0f%% DMG" % (atk_bonus * 100.0))
						details["attack_bonus"] = atk_bonus

		if not parts.is_empty():
			var suffix := "_self" if is_self else ""
			events.append({"caster": owner, "ability_id": ab_id + suffix, "target": defender, "details": details})
			var label := ("%s (last push)" % ab_name) if is_self else ("%s! %s" % [ab_name, CombatActionRunner.format_unit(owner)])
			messages.append("%s: %s." % [label, ", ".join(parts)])

	return {"events": events, "messages": messages}


static func _is_alive(unit: BaseUnit) -> bool:
	return unit != null and is_instance_valid(unit) and unit.stats_component != null and unit.stats_component.is_alive()
