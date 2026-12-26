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


func _ready() -> void:
	if not Engine.is_editor_hint():
		load_from_game_data()


func load_from_game_data() -> bool:
	var game_data := get_node_or_null("/root/GameData")
	if game_data == null or not game_data.get("is_loaded"):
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

	max_hp = roundi(float(base_stats.get("hp", max_hp)) * float(mults.get("hp", 1.0)))
	hp = max_hp
	attack = roundi(float(base_stats.get("attack", attack)) * float(mults.get("attack", 1.0)))
	agility = roundi(float(base_stats.get("agility", agility)) * float(mults.get("agility", 1.0)))

	stats_changed.emit()
	hp_changed.emit(hp, max_hp)
	return true


func apply_damage(amount: int) -> void:
	if amount <= 0 or hp <= 0:
		return
	hp = max(0, hp - amount)
	hp_changed.emit(hp, max_hp)
	if hp == 0:
		defeated.emit()


func is_alive() -> bool:
	return hp > 0
