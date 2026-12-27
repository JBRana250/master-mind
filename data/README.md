# Game data

All values are placeholders for prototyping, not balanced.

- Tiles and offsets are `[x, y]`. `x` runs 0 to width-1. `y = 0` is the player's back row and enemies start in the upper half.
- Movement offsets and directions are written from the player's side (`+y` is forward). Mirror `y` for enemy units.
- Movement types: `step` (adjacent offsets), `jump` (ignores blockers), `slide` (along `directions`, up to `max_distance`, stops at blockers).
- `attack_offsets` is optional. Without it a unit attacks the same tiles it can move to.
- Troops support `rarity`, `cost`, `archetype` (`attacker` / `healer`), `is_summon`, `stats.defense`, and JSON-defined `abilities`.
- Abilities declare either a single `"effect"` string or a composable `"effects"` array of `{ "type": ... }` entries (`transform`, `multi_target_attack`, `ray_debuff_aura`, `swap_ally`, `apply_shield`, `team_damage_aura`, `buff_ally_agility`, `sacrifice_ally`, `surge`, `refund_cooldown`, `buff_attack`).
- Numeric ability/effect fields support explicit `[1★, 2★, 3★]` arrays (or `{"1": ..., "2": ..., "3": ...}` objects) resolved by `AbilityRules.resolve_star_value()`; a plain number stays flat across star levels. On `trigger: "any_ally_death"` abilities, optional per-effect `summon_scale` adjusts how temporary summons weight the trigger.
- Synergy `count` means different non-summon troop types sharing the tag, not copies (unless a troop explicitly sets `count_for_synergy: true`).
- Role/sub-trait synergies define `2 / 4` thresholds for future cross-faction expansion; `royal` is a `2`-piece court synergy (King + Queen).
- Any synergy specifying `min_def` / `min_def_ratio` or reducing `defense` automatically displays its floor and clamps `DEF` strictly above 0.
- Stages play in file order.
