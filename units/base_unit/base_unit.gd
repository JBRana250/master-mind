@tool
class_name BaseUnit
extends Node3D
## Composed unit root node combining SpriteDisplay, GridPosition, StatsComponent, and StateMachine.
## Communicates exclusively via signals so board and combat systems stay decoupled.

signal selected(unit: BaseUnit)
signal deselected(unit: BaseUnit)
signal state_changed(previous: StringName, current: StringName)
signal move_completed(unit: BaseUnit, target_tile: Vector2i)
signal attack_completed(unit: BaseUnit, target_tile: Vector2i)
signal defeated(unit: BaseUnit)

@export var troop_id: String = "pawn":
	set(value):
		troop_id = value
		if is_node_ready() and stats_component != null:
			stats_component.troop_id = value

@export var team: UnitGridPosition.Team = UnitGridPosition.Team.PLAYER:
	set(value):
		team = value
		if is_node_ready():
			_sync_team_components()

@export_range(1, 3, 1) var star: int = 1:
	set(value):
		star = clampi(value, 1, 3)
		if is_node_ready():
			_sync_star_components()

@export var grid_pos: Vector2i = Vector2i.ZERO:
	set(value):
		grid_pos = value
		if is_node_ready() and grid_position != null:
			grid_position.grid_pos = value

@export var sprite_texture: Texture2D:
	set(value):
		sprite_texture = value
		if is_node_ready() and sprite_display != null:
			sprite_display.sprite_texture = value

@onready var sprite_display: UnitSpriteDisplay = $SpriteDisplay
@onready var selection_ring: MeshInstance3D = $SelectionRing
@onready var grid_position: UnitGridPosition = $GridPosition
@onready var stats_component: UnitStats = $StatsComponent
@onready var state_machine: UnitStateMachine = $StateMachine


func _ready() -> void:
	if sprite_display != null and sprite_texture != null:
		sprite_display.sprite_texture = sprite_texture

	_sync_team_components()
	_sync_star_components()

	if grid_position != null:
		grid_position.grid_pos = grid_pos
		if not grid_position.grid_pos_changed.is_connected(_on_grid_pos_changed):
			grid_position.grid_pos_changed.connect(_on_grid_pos_changed)

	if stats_component != null:
		if not stats_component.hp_changed.is_connected(_on_hp_changed):
			stats_component.hp_changed.connect(_on_hp_changed)
		stats_component.troop_id = troop_id
		stats_component.star = star
		if not stats_component.defeated.is_connected(_on_stats_defeated):
			stats_component.defeated.connect(_on_stats_defeated)
		_on_hp_changed(stats_component.hp, stats_component.max_hp)

	if Engine.is_editor_hint():
		return

	if state_machine != null:
		if not state_machine.state_changed.is_connected(_on_state_changed):
			state_machine.state_changed.connect(_on_state_changed)
		state_machine.setup(self)


func is_player() -> bool:
	return team == UnitGridPosition.Team.PLAYER


func is_enemy() -> bool:
	return team == UnitGridPosition.Team.ENEMY


func select() -> void:
	if state_machine != null:
		state_machine.transition_to(&"Selected")
	selected.emit(self)


func deselect() -> void:
	if state_machine != null and state_machine.current_state_name == &"Selected":
		state_machine.transition_to(&"Idle")
	deselected.emit(self)


func move_to_tile(target_tile: Vector2i, target_world_pos: Vector3) -> void:
	grid_pos = target_tile
	if state_machine != null:
		state_machine.transition_to(&"Moving", {
			"target_tile": target_tile,
			"target_world_pos": target_world_pos,
		})
	else:
		global_position = target_world_pos
		notify_move_completed(target_tile)


func attack_tile(target_tile: Vector2i, target_world_pos: Vector3) -> void:
	if state_machine != null:
		state_machine.transition_to(&"Attacking", {
			"target_tile": target_tile,
			"target_world_pos": target_world_pos,
		})
	else:
		notify_attack_completed(target_tile)


func play_hit_flash() -> void:
	if sprite_display != null:
		sprite_display.play_hit_flash()


func set_selection_ring_visible(_is_visible: bool) -> void:
	if selection_ring != null:
		selection_ring.visible = _is_visible


func set_sprite_offset_y(offset: float) -> void:
	if sprite_display != null:
		sprite_display.set_offset_y(offset)


func notify_move_completed(target_tile: Vector2i) -> void:
	move_completed.emit(self, target_tile)


func notify_attack_completed(target_tile: Vector2i) -> void:
	attack_completed.emit(self, target_tile)


func get_movement_def() -> Dictionary:
	if stats_component != null and not stats_component.movement.is_empty():
		return stats_component.movement
	var game_data := get_node_or_null("/root/GameData")
	if game_data != null and game_data.get("is_loaded"):
		var def: Dictionary = game_data.call("get_troop", troop_id)
		return def.get("movement", {})
	return {}


func _sync_team_components() -> void:
	if grid_position != null:
		grid_position.team = team
	if sprite_display != null:
		sprite_display.set_team_visual(team == UnitGridPosition.Team.PLAYER)


func _sync_star_components() -> void:
	if stats_component != null:
		stats_component.star = star
	if sprite_display != null:
		sprite_display.set_star_level(star)


func _on_grid_pos_changed(_previous: Vector2i, current: Vector2i) -> void:
	if grid_pos != current:
		grid_pos = current


func _on_state_changed(previous: StringName, current: StringName) -> void:
	state_changed.emit(previous, current)


func _on_hp_changed(current_hp: int, maximum_hp: int) -> void:
	if sprite_display != null:
		sprite_display.set_hp_display(current_hp, maximum_hp)


func _on_stats_defeated() -> void:
	if state_machine != null:
		state_machine.transition_to(&"Defeated")
	defeated.emit(self)
