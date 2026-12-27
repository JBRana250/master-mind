class_name AbilityEffectExecutor
extends RefCounted
## Pure/stateless helpers applying data-driven ability effects, opening synergies, and board auras.


static func apply_opening_synergies(all_units: Array[BaseUnit], queue: InitiativeQueue) -> void:
	for unit in all_units:
		if not is_alive(unit):
			continue
		var mods := unit.stats_component.get_synergy_modifiers()
		var shield_base := int(round(float(mods.get("opening_shield", 0.0))))
		if shield_base > 0:
			var shield_bonus := 1.0 + float(mods.get("shield_strength", 0.0))
			unit.stats_component.add_shield(maxi(1, roundi(float(shield_base) * shield_bonus)))
		var tempo := int(round(float(mods.get("tempo_nudge", 0.0))))
		if tempo > 0 and queue != null:
			queue.advance_unit(unit, tempo)


static func refresh_board_auras(board: Board, units: Array[BaseUnit]) -> void:
	if board == null or board.occupancy == null:
		return
	var debuff_bonus := collect_team_modifier(units, "agi_debuff_bonus")
	var ray_hits := RayAuraEvaluator.evaluate_rays(
		units, board.occupancy.is_in_bounds, board.occupancy.get_unit_at,
		board.occupancy.get_unit_tile, debuff_bonus
	)
	var player_aura := AbilityRules.compute_team_damage_aura_bonus(UnitGridPosition.Team.PLAYER, units)
	var enemy_aura := AbilityRules.compute_team_damage_aura_bonus(UnitGridPosition.Team.ENEMY, units)

	for unit in units:
		if ray_hits.has(unit):
			var hit_entry: Dictionary = ray_hits[unit]
			unit.stats_component.status.set_ray_debuff(int(hit_entry["penalty"]), int(hit_entry["sources"]))
		else:
			unit.stats_component.status.clear_ray_debuff()
		unit.stats_component.status.aura_damage_bonus = player_aura if unit.is_player() else enemy_aura
		unit.stats_component.refresh_agility()


static func dispatch_active_effects(
	board: Board,
	queue: InitiativeQueue,
	action_runner: CombatActionRunner,
	caster: BaseUnit,
	ability_id: String,
	def: Dictionary,
	effects: Array[Dictionary],
	target: BaseUnit
) -> Dictionary:
	var executed := false
	var pending_death: Dictionary = {}
	var excluded: Array[BaseUnit] = []
	var summary_parts: Array[String] = []
	var details := {}
	for eff in effects:
		match str(eff.get("type", "")):
			"swap_ally":
				if apply_swap_ally(board, caster, target):
					executed = true
					summary_parts.append("%s swaps with %s" % [CombatActionRunner.format_unit(caster), CombatActionRunner.format_unit(target)])
					details["allowed_while_pinned"] = bool(def.get("allowed_while_pinned", true))
			"apply_shield":
				var amt := apply_shield(caster, target, eff)
				if amt > 0:
					executed = true
					summary_parts.append("+%d Shield" % amt)
					details["shield"] = amt
			"buff_ally_agility":
				var agi := apply_buff_ally_agility(caster, ability_id, target, eff, queue)
				if agi > 0:
					executed = true
					summary_parts.append("%s +%d AGI" % [CombatActionRunner.format_unit(target), agi])
					details["agi_bonus"] = agi
			"sacrifice_ally":
				var sac_info := apply_sacrifice_ally(board, queue, action_runner, caster, target)
				if not sac_info.is_empty():
					executed = true
					pending_death = sac_info
					excluded.append(target)
					summary_parts.append("%s sacrificed %s" % [CombatActionRunner.format_unit(caster), CombatActionRunner.format_unit(target)])
			"surge":
				var adv := apply_surge(caster, eff, queue, excluded)
				if adv > 0:
					executed = true
					summary_parts.append("allies surge +%d" % adv)
					details["surge"] = adv
	return {"executed": executed, "pending_death": pending_death, "summary_parts": summary_parts, "details": details}


static func apply_swap_ally(board: Board, caster: BaseUnit, ally: BaseUnit) -> bool:
	if board == null or board.occupancy == null or not is_alive(ally) or ally == caster:
		return false
	var caster_tile = board.occupancy.get_unit_tile(caster)
	var ally_tile = board.occupancy.get_unit_tile(ally)
	if not (caster_tile is Vector2i and ally_tile is Vector2i):
		return false
	board.occupancy.swap_units(caster, ally)
	return true


static func apply_shield(caster: BaseUnit, target: BaseUnit, eff: Dictionary) -> int:
	var shield_amt := AbilityRules.resolve_star_value(eff.get("amount", eff.get("shield_amount", 2)), caster, 2.0)
	var boosted := maxi(1, roundi(shield_amt * (1.0 + float(caster.stats_component.get_synergy_modifiers().get("shield_strength", 0.0)))))
	var mode := str(eff.get("targets", "both"))
	var applied := false
	if (mode == "both" or mode == "caster") and is_alive(caster):
		caster.stats_component.add_shield(boosted)
		applied = true
	if (mode == "both" or mode == "target") and is_alive(target) and (mode != "both" or target != caster):
		target.stats_component.add_shield(boosted)
		applied = true
	return boosted if applied else 0


static func apply_buff_ally_agility(
	caster: BaseUnit,
	ability_id: String,
	ally: BaseUnit,
	eff: Dictionary,
	queue: InitiativeQueue
) -> int:
	if not is_alive(ally):
		return 0
	var mods := caster.stats_component.get_synergy_modifiers()
	var scaled_agi := AbilityRules.resolve_star_value(eff.get("agility_bonus", 2), caster, 2.0)
	var bonus_agi := maxi(1, roundi(scaled_agi * (1.0 + float(mods.get("buff_strength", 0.0)))))
	var duration := maxi(1, roundi(AbilityRules.resolve_star_value(eff.get("duration_turns", 2), caster, 2.0)))
	ally.stats_component.status.add_agi_buff(bonus_agi, duration, ability_id)
	ally.stats_component.refresh_agility()
	var tempo := int(round(float(mods.get("buff_tempo_nudge", 0.0))))
	if tempo > 0 and queue != null:
		queue.advance_unit(ally, tempo)
	return bonus_agi


static func apply_sacrifice_ally(
	board: Board,
	queue: InitiativeQueue,
	action_runner: CombatActionRunner,
	caster: BaseUnit,
	sacrifice: BaseUnit
) -> Dictionary:
	if board == null or board.occupancy == null or not is_alive(sacrifice) or sacrifice == caster:
		return {}
	var sac_tile_val = board.occupancy.get_unit_tile(sacrifice)
	var sac_tile: Vector2i = sac_tile_val if sac_tile_val is Vector2i else sacrifice.grid_pos
	var is_summon := sacrifice.stats_component.is_summon
	sacrifice.stats_component.clear_shield()
	sacrifice.stats_component.apply_damage(sacrifice.stats_component.hp)
	if queue != null:
		queue.remove_unit(sacrifice)
	board.occupancy.unregister_unit(sacrifice)
	if action_runner != null:
		action_runner.track_defeated_node(sacrifice)
	return {"unit": sacrifice, "tile": sac_tile, "is_summon": is_summon}


static func apply_surge(caster: BaseUnit, eff: Dictionary, queue: InitiativeQueue, excluded: Array[BaseUnit]) -> int:
	var amount := maxi(0, roundi(AbilityRules.resolve_star_value(eff.get("amount", eff.get("queue_surge_advance", 0)), caster, 0.0)))
	if amount > 0 and queue != null:
		queue.apply_queue_surge(caster.team, amount, excluded)
	return amount


static func collect_team_modifier(units: Array[BaseUnit], key: String) -> Dictionary:
	var out: Dictionary = {UnitGridPosition.Team.PLAYER: 0.0, UnitGridPosition.Team.ENEMY: 0.0}
	for u in units:
		var val := float(u.stats_component.get_synergy_modifiers().get(key, 0.0))
		if val > float(out.get(u.team, 0.0)):
			out[u.team] = val
	return out


static func is_alive(unit: BaseUnit) -> bool:
	return unit != null and is_instance_valid(unit) and unit.stats_component != null and unit.stats_component.is_alive()
