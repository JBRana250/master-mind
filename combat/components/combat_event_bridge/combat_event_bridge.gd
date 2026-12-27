class_name CombatEventBridge
extends Node
## Explicitly typed forwarding methods for the global EventBus contract.


func emit_combat_started(stage_id: String) -> void:
	EventBus.combat_started.emit(stage_id)


func emit_turn_started(unit: BaseUnit, turn_number: int) -> void:
	EventBus.turn_started.emit(unit, turn_number)


func emit_turn_ended(unit: BaseUnit, turn_number: int) -> void:
	EventBus.turn_ended.emit(unit, turn_number)


func emit_damage_dealt(attacker: BaseUnit, defender: BaseUnit, amount: int, remaining_hp: int) -> void:
	EventBus.damage_dealt.emit(attacker, defender, amount, remaining_hp)


func emit_unit_healed(healer: BaseUnit, target: BaseUnit, amount: int, remaining_hp: int) -> void:
	EventBus.unit_healed.emit(healer, target, amount, remaining_hp)


func emit_unit_defeated(unit: BaseUnit, tile: Vector2i, killer: BaseUnit = null, is_summon: bool = false) -> void:
	EventBus.unit_defeated.emit(unit, tile, killer, is_summon)


func emit_ability_triggered(caster: BaseUnit, ability_id: String, target: BaseUnit = null, details: Dictionary = {}) -> void:
	EventBus.ability_triggered.emit(caster, ability_id, target, details)


func emit_combat_ended(player_won: bool) -> void:
	EventBus.combat_ended.emit(player_won)


func emit_status(message: String) -> void:
	EventBus.combat_status_changed.emit(message)


func emit_queue_updated(upcoming: Array[BaseUnit], active_unit: BaseUnit, round_number: int, turn_number: int) -> void:
	EventBus.combat_queue_updated.emit(upcoming, active_unit, round_number, turn_number)
