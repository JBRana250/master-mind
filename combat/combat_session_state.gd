class_name CombatSessionState
extends RefCounted
## Runtime-only combat match and active-turn data. No scene-tree dependencies.

var stage_id: String = ""
var stage_type: String = "regular"
var reward_gold: int = 0
var is_active: bool = false
var auto_play_enabled: bool = false
var active_unit: BaseUnit = null
var legal_moves: Array[Vector2i] = []
var legal_captures: Array[Vector2i] = []
var legal_heals: Array[Vector2i] = []
var legal_abilities: Array[Vector2i] = []
var pending_ability: StringName = &""
var action_mode: StringName = &"combined"


func configure_stage(stage_def: Dictionary) -> void:
	stage_id = str(stage_def.get("id", "custom_encounter"))
	stage_type = str(stage_def.get("type", "regular"))
	reward_gold = int(stage_def.get("gold_reward", 5))


func has_both_sides(units: Array[BaseUnit]) -> bool:
	var has_player := false
	var has_enemy := false
	for unit in units:
		if unit.is_player():
			has_player = true
		else:
			has_enemy = true
	return has_player and has_enemy


func get_combat_outcome(units: Array[BaseUnit]) -> String:
	var has_player := false
	var has_enemy := false
	for unit in units:
		if unit.is_player():
			has_player = true
		else:
			has_enemy = true
	if not has_enemy:
		return "player_won"
	return "enemy_won" if not has_player else "ongoing"


func clear_turn_actions() -> void:
	active_unit = null
	legal_moves.clear()
	legal_captures.clear()
	legal_heals.clear()
	legal_abilities.clear()
	pending_ability = &""
	action_mode = &"combined"


func reset() -> void:
	stage_id = ""
	stage_type = "regular"
	reward_gold = 0
	is_active = false
	auto_play_enabled = false
	clear_turn_actions()
