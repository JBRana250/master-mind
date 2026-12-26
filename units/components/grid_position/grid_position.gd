@tool
class_name UnitGridPosition
extends Node
## Component storing a unit's board coordinates and team alignment.

enum Team { PLAYER, ENEMY }

signal grid_pos_changed(previous: Vector2i, current: Vector2i)
signal team_changed(new_team: Team)

@export var grid_pos: Vector2i = Vector2i.ZERO:
	set(value):
		if grid_pos == value:
			return
		var prev := grid_pos
		grid_pos = value
		grid_pos_changed.emit(prev, grid_pos)

@export var team: Team = Team.PLAYER:
	set(value):
		if team == value:
			return
		team = value
		team_changed.emit(team)


func is_player() -> bool:
	return team == Team.PLAYER


func is_enemy() -> bool:
	return team == Team.ENEMY
