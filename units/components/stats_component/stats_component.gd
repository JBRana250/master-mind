@tool
class_name UnitStats
extends Node
## Component managing troop identity, loaded definitions, and HP/shield/stat mutations.
## Delegates stat math to UnitStatMath and ability queries to UnitAbilityQueries.

signal stats_changed()
signal hp_changed(current: int, maximum: int)
signal shield_changed(current: int)
signal defeated()

@export var troop_id: String = "pawn":
	set(value):
		troop_id = value
		if is_node_ready() and not Engine.is_editor_hint():
			load_from_game_data()

@export_range(1, 3, 1) var star: int = 1:
	set(value):
		star = clampi(value, 1, 3)
		if is_node_ready():
			if not Engine.is_editor_hint():
				load_from_game_data()
			else:
				stats_changed.emit()

@export var max_hp: int = 4
@export var hp: int = 4
@export var attack: int = 1
@export var defense: int = 1
@export var agility: int = 4
@export var shield: int = 0

var display_name: String = "Unit"
var rarity: String = "common"
var archetype: String = "attacker"
var basic_attack_mode: String = "attack"
var cost: int = 1
var is_summon: bool = false
var count_for_synergy: bool = true
var tags: Array[String] = []
var movement: Dictionary = {}
var abilities: Dictionary = {}
var status := UnitStatusState.new()

var _base_max_hp: int = 4
var _base_attack: int = 1
var _base_defense: int = 1
var _base_agility: int = 4
var _modifiers: Dictionary = {}
var _min_def: int = 1
var _min_def_ratio: float = 0.25


func _ready() -> void:
	if not Engine.is_editor_hint():
		load_from_game_data()


func load_from_game_data() -> bool:
	var game_data := get_node_or_null("/root/GameData")
	if game_data == null or not game_data.get("is_loaded"):
		_base_max_hp = max_hp
		_base_attack = attack
		_base_defense = maxi(1, defense)
		_base_agility = agility
		stats_changed.emit()
		hp_changed.emit(hp, max_hp)
		return false

	var def: Dictionary = game_data.call("get_troop", troop_id)
	if def.is_empty():
		return false

	display_name = str(def.get("name", troop_id.capitalize()))
	rarity = str(def.get("rarity", "common"))
	archetype = str(def.get("archetype", "attacker"))
	basic_attack_mode = str(def.get("basic_attack_mode", "attack"))
	cost = int(def.get("cost", 1))
	is_summon = bool(def.get("is_summon", false))
	count_for_synergy = bool(def.get("count_for_synergy", not is_summon))
	tags.clear()
	for tag in def.get("tags", []):
		tags.append(str(tag))
	movement = (def.get("movement", {}) as Dictionary).duplicate(true)
	abilities = (def.get("abilities", {}) as Dictionary).duplicate(true)

	var tier_def: Dictionary = game_data.call("get_star_tier", star)
	var mults: Dictionary = tier_def.get("multipliers", {"hp": 1.0, "attack": 1.0, "defense": 1.0, "agility": 1.0}) if not tier_def.is_empty() else {"hp": 1.0, "attack": 1.0, "defense": 1.0, "agility": 1.0}
	var scaled := UnitStatMath.compute_scaled_base_stats(def.get("stats", {}), mults, max_hp, attack, defense, agility)
	_base_max_hp = int(scaled["hp"])
	_base_attack = int(scaled["attack"])
	_base_defense = int(scaled["defense"])
	_base_agility = int(scaled["agility"])
	_recompute_effective_stats(true)
	return true


func is_healer() -> bool: return archetype == "healer" or basic_attack_mode == "heal_ally"
func has_ability(ability_id: String) -> bool: return abilities.has(ability_id)
func get_ability(ability_id: String) -> Dictionary: return UnitAbilityQueries.get_ability(abilities, ability_id)
func get_ability_by_effect(effect: String) -> Dictionary: return UnitAbilityQueries.get_ability_by_effect(abilities, effect)
func get_abilities_by_effect(effect: String) -> Array[Dictionary]: return UnitAbilityQueries.get_abilities_by_effect(abilities, effect)
func get_abilities_by_trigger(trigger_name: String) -> Array[Dictionary]: return UnitAbilityQueries.get_abilities_by_trigger(abilities, trigger_name)
func has_ability_effect(effect: String) -> bool: return UnitAbilityQueries.has_ability_effect(abilities, effect)
func get_active_abilities() -> Array[Dictionary]: return UnitAbilityQueries.get_active_abilities(abilities)


func set_synergy_modifiers(modifiers: Dictionary, refill_hp: bool = false) -> void:
	_modifiers = modifiers.duplicate(true)
	_min_def = maxi(1, int(_modifiers.get("min_def", 1)))
	_min_def_ratio = clampf(float(_modifiers.get("min_def_ratio", 0.25)), 0.05, 1.0)
	_recompute_effective_stats(refill_hp)

func clear_synergy_modifiers(refill_hp: bool = false) -> void:
	_modifiers.clear()
	_min_def = 1
	_min_def_ratio = 0.25
	_recompute_effective_stats(refill_hp)

func get_synergy_modifiers() -> Dictionary:
	return _modifiers.duplicate(true)

func refresh_agility() -> void:
	agility = UnitStatMath.compute_effective_agility(_base_agility, _modifiers, status)
	stats_changed.emit()

func reset_hp_to_max() -> void:
	hp = max_hp
	shield = 0
	status.reset()
	hp_changed.emit(hp, max_hp)
	shield_changed.emit(shield)

func add_shield(amount: int) -> void:
	if amount <= 0 or hp <= 0:
		return
	shield += amount
	shield_changed.emit(shield)
	stats_changed.emit()

func clear_shield() -> void:
	if shield == 0:
		return
	shield = 0
	shield_changed.emit(shield)
	stats_changed.emit()

func heal(amount: int) -> int:
	if amount <= 0 or hp <= 0:
		return 0
	var before := hp
	hp = mini(max_hp, hp + amount)
	hp_changed.emit(hp, max_hp)
	return hp - before

func apply_damage(amount: int) -> void:
	if amount <= 0 or hp <= 0:
		return
	var remaining := amount
	if shield > 0:
		var absorbed := mini(shield, remaining)
		shield -= absorbed
		remaining -= absorbed
		shield_changed.emit(shield)
	if remaining > 0:
		hp = maxi(0, hp - remaining)
		hp_changed.emit(hp, max_hp)
	if hp == 0:
		defeated.emit()

func is_alive() -> bool:
	return hp > 0

func _recompute_effective_stats(refill_hp: bool) -> void:
	var prev_max_hp := max_hp
	var eff := UnitStatMath.compute_effective_stats(
		_base_max_hp, _base_attack, _base_defense, _base_agility,
		_modifiers, _min_def, _min_def_ratio, status
	)
	max_hp = int(eff["max_hp"])
	attack = int(eff["attack"])
	defense = int(eff["defense"])
	agility = int(eff["agility"])
	if refill_hp:
		hp = max_hp
	elif hp > 0:
		hp = clampi(hp + maxi(0, max_hp - prev_max_hp), 1, max_hp)
	stats_changed.emit()
	hp_changed.emit(hp, max_hp)
