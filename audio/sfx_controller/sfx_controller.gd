class_name SfxController
extends Node
## Connects placeholder SFX AudioStreamPlayers authored in sfx_controller.tscn
## to buy, merge, move, capture, stage-clear, and defeat signals.

@export var enabled: bool = true

@export_group("Scene References")
@export var buy_player: AudioStreamPlayer
@export var merge_player: AudioStreamPlayer
@export var move_player: AudioStreamPlayer
@export var capture_player: AudioStreamPlayer
@export var stage_clear_player: AudioStreamPlayer
@export var defeat_player: AudioStreamPlayer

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


func _on_move_committed(_unit: Node, _target_tile: Vector2i) -> void:
	_play(move_player)


func _on_damage_dealt(_attacker: Node, _defender: Node, _amount: int, _remaining_hp: int) -> void:
	_play(capture_player)


func _on_stage_cleared(_stage_id: String, _stage_type: String, _reward_gold: int) -> void:
	_play(stage_clear_player)


func _on_combat_ended(player_won: bool) -> void:
	if not player_won:
		_play(defeat_player)


func _connect_signals() -> void:
	if not EventBus.offer_purchased.is_connected(_on_offer_purchased):
		EventBus.offer_purchased.connect(_on_offer_purchased)
	if not EventBus.move_committed.is_connected(_on_move_committed):
		EventBus.move_committed.connect(_on_move_committed)
	if not EventBus.units_merged.is_connected(_on_units_merged):
		EventBus.units_merged.connect(_on_units_merged)
	if not EventBus.damage_dealt.is_connected(_on_damage_dealt):
		EventBus.damage_dealt.connect(_on_damage_dealt)
	if not EventBus.stage_cleared.is_connected(_on_stage_cleared):
		EventBus.stage_cleared.connect(_on_stage_cleared)
	if not EventBus.combat_ended.is_connected(_on_combat_ended):
		EventBus.combat_ended.connect(_on_combat_ended)


func _disconnect_signals() -> void:
	if EventBus.offer_purchased.is_connected(_on_offer_purchased):
		EventBus.offer_purchased.disconnect(_on_offer_purchased)
	if EventBus.move_committed.is_connected(_on_move_committed):
		EventBus.move_committed.disconnect(_on_move_committed)
	if EventBus.units_merged.is_connected(_on_units_merged):
		EventBus.units_merged.disconnect(_on_units_merged)
	if EventBus.damage_dealt.is_connected(_on_damage_dealt):
		EventBus.damage_dealt.disconnect(_on_damage_dealt)
	if EventBus.stage_cleared.is_connected(_on_stage_cleared):
		EventBus.stage_cleared.disconnect(_on_stage_cleared)
	if EventBus.combat_ended.is_connected(_on_combat_ended):
		EventBus.combat_ended.disconnect(_on_combat_ended)


func _resolve_fallback_nodes() -> void:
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
