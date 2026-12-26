class_name Shop
extends Node3D
## Thin coordinator wiring Shop scene nodes and Components/*
## (ShopEconomy, ShopOfferState, ShopControlsView).

signal shop_ready(shop: Shop)
signal gold_changed(previous: int, current: int)
signal buy_slot_requested(slot_index: int, troop_def: Dictionary)
signal offer_purchased(slot_index: int, troop_def: Dictionary)
signal shop_refreshed(offers: Array[Dictionary])
signal lock_changed(is_locked: bool)
signal status_changed(message: String)
signal level_cycle_requested()

@export var starting_gold: int = 10
@export var shop_level: int = 1
@export var auto_roll_on_ready: bool = true

@export_group("Scene References")
@export var offers_root: Node3D
@export var header_label: Label3D
@export var reroll_tile: MeshInstance3D
@export var reroll_label: Label3D
@export var reroll_body: StaticBody3D
@export var lock_tile: MeshInstance3D
@export var lock_label: Label3D
@export var lock_body: StaticBody3D
@export var level_body: StaticBody3D
@export var economy: ShopEconomy
@export var offer_state: ShopOfferState
@export var controls_view: ShopControlsView

var _purchase_handler_bound: bool = false


func _ready() -> void:
	_resolve_fallback_nodes()
	if not _validate_wiring():
		return

	# Explicit init order: economy -> controls view -> offer state (so initial roll has UI & gold).
	economy.setup(starting_gold)
	controls_view.setup(
		offers_root,
		header_label,
		reroll_tile,
		reroll_label,
		reroll_body,
		lock_tile,
		lock_label,
		lock_body,
		level_body
	)
	offer_state.setup(economy, controls_view, shop_level, auto_roll_on_ready)

	_connect_signals()
	shop_ready.emit(self)


func set_external_purchase_handler_enabled(enabled: bool) -> void:
	_purchase_handler_bound = enabled


func trigger_action(action_id: StringName) -> void:
	match action_id:
		&"reroll":
			offer_state.reroll(false)
		&"lock":
			offer_state.toggle_lock()
		&"level_up":
			level_cycle_requested.emit()


func activate_slot(slot_index: int) -> void:
	_on_slot_buy_pressed(slot_index)


func commit_purchase(slot_index: int) -> bool:
	if offer_state == null:
		return false
	return offer_state.commit_purchase(slot_index)


func set_status(message: String) -> void:
	status_changed.emit(message)


func _resolve_fallback_nodes() -> void:
	if offers_root == null:
		offers_root = get_node_or_null(^"Offers") as Node3D
	if header_label == null:
		header_label = get_node_or_null(^"HeaderPlaque/HeaderLabel") as Label3D
	if level_body == null:
		level_body = get_node_or_null(^"HeaderPlaque/LevelClickBody") as StaticBody3D
	if reroll_tile == null:
		reroll_tile = get_node_or_null(^"Controls/RerollTile") as MeshInstance3D
	if reroll_label == null:
		reroll_label = get_node_or_null(^"Controls/RerollTile/Label3D") as Label3D
	if reroll_body == null:
		reroll_body = get_node_or_null(^"Controls/RerollTile/ClickBody") as StaticBody3D
	if lock_tile == null:
		lock_tile = get_node_or_null(^"Controls/LockTile") as MeshInstance3D
	if lock_label == null:
		lock_label = get_node_or_null(^"Controls/LockTile/Label3D") as Label3D
	if lock_body == null:
		lock_body = get_node_or_null(^"Controls/LockTile/ClickBody") as StaticBody3D
	if economy == null:
		economy = get_node_or_null(^"Components/ShopEconomy") as ShopEconomy
	if offer_state == null:
		offer_state = get_node_or_null(^"Components/ShopOfferState") as ShopOfferState
	if controls_view == null:
		controls_view = get_node_or_null(^"Components/ShopControlsView") as ShopControlsView


func _validate_wiring() -> bool:
	var missing: Array[String] = []
	if offers_root == null:
		missing.append("Offers")
	if economy == null:
		missing.append("Components/ShopEconomy")
	if offer_state == null:
		missing.append("Components/ShopOfferState")
	if controls_view == null:
		missing.append("Components/ShopControlsView")

	if missing.is_empty():
		return true

	var msg := "Shop missing required nodes: %s" % ", ".join(missing)
	push_error(msg)
	assert(false, msg)
	return false


func _connect_signals() -> void:
	economy.gold_changed.connect(func(prev: int, curr: int) -> void: gold_changed.emit(prev, curr))
	offer_state.lock_changed.connect(func(locked: bool) -> void: lock_changed.emit(locked))
	offer_state.shop_refreshed.connect(func(offers: Array[Dictionary]) -> void: shop_refreshed.emit(offers))
	offer_state.offer_purchased.connect(func(idx: int, def: Dictionary) -> void: offer_purchased.emit(idx, def))
	offer_state.status_reported.connect(set_status)
	controls_view.slot_buy_pressed.connect(_on_slot_buy_pressed)
	controls_view.level_cycle_requested.connect(func() -> void: level_cycle_requested.emit())


func _on_slot_buy_pressed(slot_index: int) -> void:
	var troop_def := offer_state.get_offer(slot_index)
	if troop_def.is_empty():
		return
	var cost := int(troop_def.get("cost", 1))
	if not economy.can_afford(cost):
		set_status("Not enough gold (%dg needed)." % cost)
		return
	if _purchase_handler_bound:
		buy_slot_requested.emit(slot_index, troop_def)
	else:
		offer_state.commit_purchase(slot_index)
