extends Node
## Autoload "EventBus". The shared signal contract between systems.
## It holds no game state: the system that owns a value emits the change,
## and listeners connect here instead of referencing each other.

enum Phase { SHOP, COMBAT, RESULT }

@warning_ignore_start("unused_signal")

# Phases (emitter: round flow state machine)
signal phase_changed(previous: Phase, current: Phase)

# Economy (emitter: whatever owns the gold total)
signal gold_changed(previous: int, current: int)

# Shop (emitter: Main)
signal offer_purchased(slot_index: int, troop_def: Dictionary)

# Committed board moves (emitter: Main)
signal move_committed(unit: Node, tile: Vector2i)

# Merging (emitter: merge system). new_star is the resulting tier.
signal units_merged(troop_id: String, new_star: int, result_unit: Node)

# Tile selection (emitter: board). Coordinates match the data files.
signal tile_selected(tile: Vector2i)
signal tile_deselected()

# Placement (emitter: board / shop-phase coordinator).
signal unit_placed(unit: Node, tile: Vector2i)
signal unit_removed(unit: Node, tile: Vector2i)

# Combat turns (emitter: combat controller). turn_number starts at 1.
signal combat_started(stage_id: String)
signal turn_started(unit: Node, turn_number: int)
signal turn_ended(unit: Node, turn_number: int)
signal combat_ended(player_won: bool)

# Synergies (emitter: synergy tracker / combat coordinator)
signal synergies_updated(active_synergies: Array[Dictionary])

# Combat resolution (emitter: combat controller)
signal damage_dealt(attacker: Node, defender: Node, amount: int, remaining_hp: int)
signal unit_healed(healer: Node, target: Node, amount: int, remaining_hp: int)
signal unit_defeated(unit: Node, tile: Vector2i, killer: Node, is_summon: bool)
signal ability_triggered(caster: Node, ability_id: String, target: Node, details: Dictionary)
signal combat_status_changed(message: String)
signal combat_queue_updated(upcoming: Array, active_unit: Node, round_number: int, turn_number: int)

# Stages (emitter: stage / combat coordinator)
signal stage_changed(stage_id: String, stage_type: String)
signal stage_cleared(stage_id: String, stage_type: String, reward_gold: int)

# Debug Commands
signal grant_gold(amount: int)
signal grant_units(troop_id: String, amount: int)
signal jump_to_stage(stage_id: String)
