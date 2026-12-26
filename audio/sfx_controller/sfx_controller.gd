class_name SfxController
extends Node
## Connects placeholder SFX AudioStreamPlayers authored in sfx_controller.tscn
## to buy, merge, move, capture, stage-clear, and defeat signals.

@export var enabled: bool = true

@export_group("Scene References")
@export var shop: Shop
@export var board_occupancy: BoardOccupancy
@export var buy_player: AudioStreamPlayer
@export var merge_player: AudioStreamPlayer
@export var move_player: AudioStreamPlayer
@export var capture_player: AudioStreamPlayer
@export var stage_clear_player: AudioStreamPlayer
@export var defeat_player: AudioStreamPlayer

var _bus: Node = null


func _ready() -> void:
	_resolve_fallback_nodes()
	if not _validate_wiring():
		return
	_connect_signals()


func _exit_tree() -> void:
	_disconnect_signals()


func _play(player: AudioStreamPlayer) -> void:
	if not enabled or player == null or player.stream == null:
		return
	player.play()


func _on_offer_purchased(_slot_index: int, _troop_def: Dictionary) -> void:
	_play(buy_player)


func _on_units_merged(_troop_id: String, _new_star: int, _result_unit: Node) -> void:
	_play(merge_player)


func _on_move_committed(_unit: BaseUnit, _target_tile: Vector2i) -> void:
	_play(move_player)


func _on_damage_dealt(_attacker: Node, _defender: Node, _amount: int, _remaining_hp: int) -> void:
	_play(capture_player)


func _on_stage_cleared(_stage_id: String, _stage_type: String, _reward_gold: int) -> void:
	_play(stage_clear_player)


func _on_combat_ended(player_won: bool) -> void:
	if not player_won:
		_play(defeat_player)


func _connect_signals() -> void:
	if shop != null and not shop.offer_purchased.is_connected(_on_offer_purchased):
		shop.offer_purchased.connect(_on_offer_purchased)
	if board_occupancy != null and not board_occupancy.move_committed.is_connected(_on_move_committed):
		board_occupancy.move_committed.connect(_on_move_committed)
	_bus = get_node_or_null(^"/root/EventBus")
	if _bus == null:
		return
	if not _bus.is_connected(&"units_merged", _on_units_merged):
		_bus.connect(&"units_merged", _on_units_merged)
	if not _bus.is_connected(&"damage_dealt", _on_damage_dealt):
		_bus.connect(&"damage_dealt", _on_damage_dealt)
	if not _bus.is_connected(&"stage_cleared", _on_stage_cleared):
		_bus.connect(&"stage_cleared", _on_stage_cleared)
	if not _bus.is_connected(&"combat_ended", _on_combat_ended):
		_bus.connect(&"combat_ended", _on_combat_ended)


func _disconnect_signals() -> void:
	if shop != null and is_instance_valid(shop) and shop.offer_purchased.is_connected(_on_offer_purchased):
		shop.offer_purchased.disconnect(_on_offer_purchased)
	if board_occupancy != null and is_instance_valid(board_occupancy) and board_occupancy.move_committed.is_connected(_on_move_committed):
		board_occupancy.move_committed.disconnect(_on_move_committed)
	if _bus == null or not is_instance_valid(_bus):
		return
	if _bus.is_connected(&"units_merged", _on_units_merged):
		_bus.disconnect(&"units_merged", _on_units_merged)
	if _bus.is_connected(&"damage_dealt", _on_damage_dealt):
		_bus.disconnect(&"damage_dealt", _on_damage_dealt)
	if _bus.is_connected(&"stage_cleared", _on_stage_cleared):
		_bus.disconnect(&"stage_cleared", _on_stage_cleared)
	if _bus.is_connected(&"combat_ended", _on_combat_ended):
		_bus.disconnect(&"combat_ended", _on_combat_ended)


func _resolve_fallback_nodes() -> void:
	var board := get_parent() as Node
	if shop == null and board != null:
		shop = board.get_node_or_null(^"Shop") as Shop
	if board_occupancy == null and board != null:
		board_occupancy = board.get_node_or_null(^"Components/BoardOccupancy") as BoardOccupancy
	if buy_player == null:
		buy_player = get_node_or_null(^"BuyPlayer") as AudioStreamPlayer
	if merge_player == null:
		merge_player = get_node_or_null(^"MergePlayer") as AudioStreamPlayer
	if move_player == null:
		move_player = get_node_or_null(^"MovePlayer") as AudioStreamPlayer
	if capture_player == null:
		capture_player = get_node_or_null(^"CapturePlayer") as AudioStreamPlayer
	if stage_clear_player == null:
		stage_clear_player = get_node_or_null(^"StageClearPlayer") as AudioStreamPlayer
	if defeat_player == null:
		defeat_player = get_node_or_null(^"DefeatPlayer") as AudioStreamPlayer


func _validate_wiring() -> bool:
	var missing: Array[String] = []
	if buy_player == null:
		missing.append("BuyPlayer")
	if merge_player == null:
		missing.append("MergePlayer")
	if move_player == null:
		missing.append("MovePlayer")
	if capture_player == null:
		missing.append("CapturePlayer")
	if stage_clear_player == null:
		missing.append("StageClearPlayer")
	if defeat_player == null:
		missing.append("DefeatPlayer")
	if missing.is_empty():
		return true
	push_error("SfxController missing required AudioStreamPlayer nodes: %s" % ", ".join(missing))
	return false
