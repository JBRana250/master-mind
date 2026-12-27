class_name UnitStatusState
extends RefCounted
## Pure per-unit runtime status tracker for cooldowns, ray debuffs,
## AGI buffs, living-aura / death-trigger damage bonuses, and combat flags.

var cooldowns: Dictionary = {} # String(ability_id) -> int(turns remaining)
var ray_agi_penalty: int = 0
var ray_debuff_sources: int = 0
var agi_buffs: Array[Dictionary] = [] # {source, amount, remaining_turns}
var aura_damage_bonus: float = 0.0
var death_trigger_damage_bonus: float = 0.0
var moved_last_turn: bool = false
var first_strike_ready: bool = true
var was_buffed: bool = false


func reset() -> void:
	cooldowns.clear()
	ray_agi_penalty = 0
	ray_debuff_sources = 0
	agi_buffs.clear()
	aura_damage_bonus = 0.0
	death_trigger_damage_bonus = 0.0
	moved_last_turn = false
	first_strike_ready = true
	was_buffed = false


func is_pinned() -> bool:
	return ray_debuff_sources > 0 and ray_agi_penalty > 0


func is_debuffed() -> bool:
	return is_pinned() or ray_agi_penalty > 0


func get_total_agi_buff() -> int:
	var total := 0
	for buff in agi_buffs:
		total += int(buff.get("amount", 0))
	return total


func get_effective_agility(base_agility: int, min_agi: int = 1) -> int:
	return maxi(min_agi, base_agility + get_total_agi_buff() - ray_agi_penalty)


func set_ray_debuff(penalty: int, source_count: int) -> void:
	ray_agi_penalty = maxi(0, penalty)
	ray_debuff_sources = maxi(0, source_count)


func clear_ray_debuff() -> void:
	ray_agi_penalty = 0
	ray_debuff_sources = 0


func add_agi_buff(amount: int, duration_turns: int, source: String = "buff") -> void:
	if amount <= 0 or duration_turns <= 0:
		return
	agi_buffs.append({
		"source": source,
		"amount": amount,
		"remaining_turns": duration_turns,
	})
	was_buffed = true


func get_cooldown(ability_id: String) -> int:
	return maxi(0, int(cooldowns.get(ability_id, 0)))


func is_ability_ready(ability_id: String) -> bool:
	return get_cooldown(ability_id) <= 0


func set_cooldown(ability_id: String, turns: int) -> void:
	if ability_id.is_empty():
		return
	cooldowns[ability_id] = maxi(0, turns)


func refund_cooldown(ability_id: String, amount: int) -> void:
	if amount <= 0 or not cooldowns.has(ability_id):
		return
	cooldowns[ability_id] = maxi(0, int(cooldowns[ability_id]) - amount)


func refund_all_cooldowns(amount: int) -> void:
	if amount <= 0:
		return
	for key: String in cooldowns.keys():
		cooldowns[key] = maxi(0, int(cooldowns[key]) - amount)


func tick_turn() -> void:
	for key: String in cooldowns.keys():
		var rem := int(cooldowns[key])
		if rem > 0:
			cooldowns[key] = rem - 1
	var idx := agi_buffs.size() - 1
	while idx >= 0:
		var rem_turns := int(agi_buffs[idx].get("remaining_turns", 0)) - 1
		if rem_turns <= 0:
			agi_buffs.remove_at(idx)
		else:
			agi_buffs[idx]["remaining_turns"] = rem_turns
		idx -= 1
