class_name AbilityResolver
extends Node
## Generic CombatController component orchestrating data-driven passives, auras,
## and active abilities. Delegates effect execution to AbilityEffectExecutor and
## AbilityTransformExecutor; emits local signals only.

signal ability_triggered(caster: BaseUnit, ability_id: String, target: BaseUnit, details: Dictionary)
signal damage_resolved(attacker: BaseUnit, defender: BaseUnit, amount: int, remaining_hp: int)
signal heal_resolved(healer: BaseUnit, target: BaseUnit, amount: int, remaining_hp: int)
signal unit_defeated(defender: BaseUnit, tile: Vector2i, killer: BaseUnit, is_summon: bool)
signal status_reported(message: String)
signal queue_update_requested()

var _board: Board = null
var _queue: InitiativeQueue = null
var _action_runner: CombatActionRunner = null
var _resolving_deaths: Dictionary = {} # int(instance_id) -> true


func setup(target_board: Board, queue: InitiativeQueue, action_runner: CombatActionRunner) -> void:
	_board = target_board
	_queue = queue
	_action_runner = action_runner
	_resolving_deaths.clear()


func clear_death_guards() -> void:
	_resolving_deaths.clear()


func apply_opening_synergy_effects(all_units: Array[BaseUnit]) -> void:
	AbilityEffectExecutor.apply_opening_synergies(all_units, _queue)
	refresh_board_auras()


func refresh_board_auras() -> void:
	AbilityEffectExecutor.refresh_board_auras(_board, _get_alive_units())


func execute_active_ability(caster: BaseUnit, ability_id: String, target: BaseUnit) -> bool:
	if not AbilityEffectExecutor.is_alive(caster) or not caster.stats_component.has_ability(ability_id):
		return false
	var def := caster.stats_component.get_ability(ability_id)
	var effects := AbilityRules.get_effect_list(def)
	if effects.is_empty():
		return false
	var ab_name := str(def.get("name", ability_id.capitalize()))
	var res := AbilityEffectExecutor.dispatch_active_effects(_board, _queue, _action_runner, caster, ability_id, def, effects, target)
	if not bool(res.get("executed", false)):
		return false
	var cd := int(def.get("cooldown", 0))
	if cd > 0:
		caster.stats_component.status.set_cooldown(ability_id, cd)
	var summary_parts: Array[String] = []
	summary_parts.assign(res.get("summary_parts", []))
	ability_triggered.emit(caster, ability_id, target, res["details"] as Dictionary)
	status_reported.emit("%s! %s." % [ab_name, " — ".join(summary_parts)])
	var pending_death: Dictionary = res.get("pending_death", {})
	if not pending_death.is_empty():
		var sac := pending_death["unit"] as BaseUnit
		var sac_tile: Vector2i = pending_death["tile"]
		var is_summon := bool(pending_death["is_summon"])
		unit_defeated.emit(sac, sac_tile, caster, is_summon)
		handle_unit_defeated(sac, sac_tile, caster, is_summon, false)
	refresh_board_auras()
	queue_update_requested.emit()
	return true


func find_pending_transform(unit: BaseUnit, trigger_name: String, tile: Vector2i) -> Dictionary:
	if _board == null or _board.occupancy == null or _board.units_root == null or not AbilityEffectExecutor.is_alive(unit):
		return {}
	for entry in unit.stats_component.get_abilities_by_effect("transform"):
		var ab_id := str(entry["id"])
		var t_def: Dictionary = entry["def"]
		if not AbilityRules.is_transform_trigger_met(unit, t_def, trigger_name, tile, _board.occupancy.board_size.y):
			continue
		var choices := AbilityRules.get_transform_choices(unit, t_def)
		if choices.is_empty():
			continue
		return {"ability_id": ab_id, "def": t_def, "choices": choices, "tile": tile}
	return {}


func try_transform_unit(unit: BaseUnit, trigger_name: String, tile: Vector2i, preferred_target: String = "") -> BaseUnit:
	var pending := find_pending_transform(unit, trigger_name, tile)
	if pending.is_empty():
		return null
	var result := AbilityTransformExecutor.execute_transform(
		_board, _queue, _action_runner, unit, str(pending["ability_id"]),
		pending["def"] as Dictionary, tile, preferred_target
	)
	if result.is_empty():
		return null
	var transformed := result["unit"] as BaseUnit
	refresh_board_auras()
	ability_triggered.emit(transformed, str(result["ability_id"]), transformed, result["details"] as Dictionary)
	status_reported.emit(str(result["message"]))
	queue_update_requested.emit()
	return transformed


func execute_multi_target_attack(attacker: BaseUnit, ability_id: String, target_tiles: Array[Vector2i]) -> bool:
	if _board == null or _board.occupancy == null or not AbilityEffectExecutor.is_alive(attacker):
		return false
	var def := attacker.stats_component.get_ability(ability_id)
	var ratio := AbilityRules.resolve_star_value(def.get("damage_ratio", 0.9), attacker, 0.9)
	var ab_name := str(def.get("name", ability_id.capitalize()))
	var opts := {"is_multi_target": true, "damage_ratio": ratio}
	status_reported.emit("%s unleashes %s on %d targets!" % [CombatActionRunner.format_unit(attacker), ab_name.to_upper(), target_tiles.size()])
	ability_triggered.emit(attacker, ability_id, null, {"target_count": target_tiles.size()})
	for tile in target_tiles:
		var defender := _board.occupancy.get_unit_at(tile)
		if AbilityEffectExecutor.is_alive(defender) and defender.team != attacker.team:
			_apply_hit(attacker, defender, tile, opts)
	refresh_board_auras()
	queue_update_requested.emit()
	return true


func execute_heal(healer: BaseUnit, target_tile: Vector2i) -> bool:
	if _board == null or _board.occupancy == null or not AbilityEffectExecutor.is_alive(healer):
		return false
	var target := _board.occupancy.get_unit_at(target_tile)
	if not AbilityEffectExecutor.is_alive(target) or target.team != healer.team:
		return false
	var res := DamageCalculator.apply_heal(healer, target)
	heal_resolved.emit(healer, target, int(res["restored"]), int(res["hp_after"]))
	status_reported.emit("%s heals %s for +%d HP (%d/%d)." % [
		CombatActionRunner.format_unit(healer), CombatActionRunner.format_unit(target),
		int(res["restored"]), int(res["hp_after"]), target.stats_component.max_hp
	])
	return true


func handle_unit_defeated(defender: BaseUnit, _tile: Vector2i, killer: BaseUnit, is_summon: bool, emit_queue: bool = true) -> void:
	if defender == null:
		return
	var guard_id := defender.get_instance_id()
	if _resolving_deaths.has(guard_id):
		return
	_resolving_deaths[guard_id] = true

	var plan := DeathTriggerEvaluator.evaluate_death(defender, killer, _get_team_alive_units(defender.team), is_summon)
	var applied := DeathTriggerEvaluator.apply_death_plan(defender, killer, plan, _queue)
	for raw_ev in applied.get("events", []):
		var ev: Dictionary = raw_ev
		ability_triggered.emit(ev["caster"] as BaseUnit, str(ev["ability_id"]), ev["target"] as BaseUnit, ev["details"] as Dictionary)
	for raw_msg in applied.get("messages", []):
		status_reported.emit(str(raw_msg))

	refresh_board_auras()
	if emit_queue:
		queue_update_requested.emit()


func _apply_hit(attacker: BaseUnit, defender: BaseUnit, target_tile: Vector2i, opts: Dictionary) -> void:
	var result := DamageCalculator.apply_attack(attacker, defender, opts)
	damage_resolved.emit(attacker, defender, int(result["damage"]), int(result["hp_after"]))
	if bool(result["defeated"]):
		var is_summon := defender.stats_component.is_summon
		if _queue != null:
			_queue.remove_unit(defender)
		_board.occupancy.unregister_unit(defender)
		if _action_runner != null:
			_action_runner.track_defeated_node(defender)
		unit_defeated.emit(defender, target_tile, attacker, is_summon)
		handle_unit_defeated(defender, target_tile, attacker, is_summon, false)


func _get_alive_units() -> Array[BaseUnit]:
	var alive: Array[BaseUnit] = []
	if _board == null or _board.occupancy == null:
		return alive
	for unit in _board.occupancy.get_all_units():
		if AbilityEffectExecutor.is_alive(unit):
			alive.append(unit)
	return alive


func _get_team_alive_units(team: int) -> Array[BaseUnit]:
	var out: Array[BaseUnit] = []
	for u in _get_alive_units():
		if u.team == team:
			out.append(u)
	return out
