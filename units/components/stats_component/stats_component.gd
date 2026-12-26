@tool
class_name UnitStats
extends Node
## Component managing troop identity, star tier, tags, and combat stats.
## Reads base definitions and star multipliers from the GameData autoload at runtime.

signal stats_changed()
signal hp_changed(current: int, maximum: int)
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

@export var max_hp: int = 100
@export var hp: int = 100
@export var attack: int = 20
@export var agility: int = 4

var display_name: String = "Unit"
var cost: int = 1
var tags: Array[String] = []
var movement: Dictionary = {}

var _base_max_hp: int = 100
var _base_attack: int = 20
var _base_agility: int = 4
var _hp_add: float = 0.0
var _hp_mult: float = 1.0
var _atk_add: float = 0.0
var _atk_mult: float = 1.0
var _agi_add: float = 0.0
var _agi_mult: float = 1.0


func _ready() -> void:
	if not Engine.is_editor_hint():
		load_from_game_data()


func load_from_game_data() -> bool:
	var game_data := get_node_or_null("/root/GameData")
	if game_data == null or not game_data.get("is_loaded"):
		_base_max_hp = max_hp
		_base_attack = attack
		_base_agility = agility
		stats_changed.emit()
		hp_changed.emit(hp, max_hp)
		return false

	var def: Dictionary = game_data.call("get_troop", troop_id)
	if def.is_empty():
		return false

	display_name = str(def.get("name", troop_id.capitalize()))
	cost = int(def.get("cost", 1))
	tags.clear()
	for tag in def.get("tags", []):
		tags.append(str(tag))
	movement = (def.get("movement", {}) as Dictionary).duplicate(true)

	var base_stats: Dictionary = def.get("stats", {})
	var mults: Dictionary = {"hp": 1.0, "attack": 1.0, "agility": 1.0}
	var tier_def: Dictionary = game_data.call("get_star_tier", star)
	if not tier_def.is_empty():
		mults = tier_def.get("multipliers", mults)

	_base_max_hp = roundi(float(base_stats.get("hp", max_hp)) * float(mults.get("hp", 1.0)))
	_base_attack = roundi(float(base_stats.get("attack", attack)) * float(mults.get("attack", 1.0)))
	_base_agility = roundi(float(base_stats.get("agility", agility)) * float(mults.get("agility", 1.0)))
	_recompute_effective_stats(true)
	return true


func set_synergy_modifiers(modifiers: Dictionary, refill_hp: bool = false) -> void:
	_hp_add = float(modifiers.get("hp_add", 0.0))
	_hp_mult = float(modifiers.get("hp_mult", 1.0))
	_atk_add = float(modifiers.get("attack_add", 0.0))
	_atk_mult = float(modifiers.get("attack_mult", 1.0))
	_agi_add = float(modifiers.get("agility_add", 0.0))
	_agi_mult = float(modifiers.get("agility_mult", 1.0))
	_recompute_effective_stats(refill_hp)


func clear_synergy_modifiers(refill_hp: bool = false) -> void:
	_hp_add = 0.0
	_hp_mult = 1.0
	_atk_add = 0.0
	_atk_mult = 1.0
	_agi_add = 0.0
	_agi_mult = 1.0
	_recompute_effective_stats(refill_hp)


func reset_hp_to_max() -> void:
	hp = max_hp
	hp_changed.emit(hp, max_hp)


func apply_damage(amount: int) -> void:
	if amount <= 0 or hp <= 0:
		return
	hp = max(0, hp - amount)
	hp_changed.emit(hp, max_hp)
	if hp == 0:
		defeated.emit()


func is_alive() -> bool:
	return hp > 0


func _recompute_effective_stats(refill_hp: bool) -> void:
	var prev_max_hp := max_hp
	max_hp = maxi(1, roundi((float(_base_max_hp) + _hp_add) * _hp_mult))
	attack = maxi(1, roundi((float(_base_attack) + _atk_add) * _atk_mult))
	agility = maxi(1, roundi((float(_base_agility) + _agi_add) * _agi_mult))
	if refill_hp:
		hp = max_hp
	elif hp > 0:
		var delta := max_hp - prev_max_hp
		hp = clampi(hp + maxi(0, delta), 1, max_hp)
	stats_changed.emit()
	hp_changed.emit(hp, max_hp)

