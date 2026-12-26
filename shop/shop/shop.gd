class_name Shop
extends Node3D
## 3D Shop rack extending from the right side (+X) of the main board.
## Owns gold balance, JSON-driven rolls, lock state, and 5 clickable 3D ShopOfferSlot pedestals.

signal shop_ready(shop: Shop)
signal gold_changed(previous: int, current: int)
signal buy_slot_requested(slot_index: int, troop_def: Dictionary)
signal offer_purchased(slot_index: int, troop_def: Dictionary)
signal shop_refreshed(offers: Array[Dictionary])
signal lock_changed(is_locked: bool)
signal status_changed(message: String)
signal level_cycle_requested()

const REROLL_COLOR_READY := Color(0.18, 0.44, 0.34, 1.0)
const REROLL_COLOR_DISABLED := Color(0.18, 0.19, 0.22, 1.0)
const LOCK_COLOR_OPEN := Color(0.24, 0.28, 0.36, 1.0)
const LOCK_COLOR_ACTIVE := Color(0.76, 0.56, 0.14, 1.0)

@export var starting_gold: int = 10
@export var shop_level: int = 1
@export var auto_roll_on_ready: bool = true

@export_group("Scene References")
@export var header_label: Label3D
@export var offers_root: Node3D
@export var reroll_tile: MeshInstance3D
@export var reroll_label: Label3D
@export var reroll_body: StaticBody3D
@export var lock_tile: MeshInstance3D
@export var lock_label: Label3D
@export var lock_body: StaticBody3D
@export var level_body: StaticBody3D

var gold: int = 10
var reroll_cost: int = 2
var is_locked: bool = false
var offers: Array[Dictionary] = []

var _offer_slots: Array[ShopOfferSlot] = []
var _purchased_flags: Array[bool] = []
var _hovered_slot: int = -1
var _rng := RandomNumberGenerator.new()
var _purchase_handler_bound: bool = false
var _reroll_mat: StandardMaterial3D
var _lock_mat: StandardMaterial3D


func _ready() -> void:
	_resolve_fallback_nodes()
	if not _validate_wiring():
		return
	_ensure_button_materials()
	_rng.randomize()
	setup()
	_connect_signals()
	shop_ready.emit(self)


func setup() -> void:
	_offer_slots.clear()
	var idx := 0
	for child in offers_root.get_children():
		if child is ShopOfferSlot:
			var slot := child as ShopOfferSlot
			slot.slot_index = idx
			_offer_slots.append(slot)
			idx += 1

	if reroll_body != null:
		reroll_body.set_meta(&"shop_action", &"reroll")
	if lock_body != null:
		lock_body.set_meta(&"shop_action", &"lock")
	if level_body != null:
		level_body.set_meta(&"shop_action", &"level_up")

	var config := _get_shop_config()
	reroll_cost = int(config.get("reroll_cost", 2))
	gold = maxi(0, starting_gold)
	is_locked = false
	_refresh_header_ui()

	if auto_roll_on_ready:
		reroll(true)


func set_external_purchase_handler_enabled(enabled: bool) -> void:
	_purchase_handler_bound = enabled


func get_offer(slot_index: int) -> Dictionary:
	if slot_index < 0 or slot_index >= offers.size():
		return {}
	if slot_index < _purchased_flags.size() and _purchased_flags[slot_index]:
		return {}
	return (offers[slot_index] as Dictionary).duplicate(true)


func set_hovered_slot(slot_index: int) -> void:
	if _hovered_slot == slot_index:
		return
	if _hovered_slot >= 0 and _hovered_slot < _offer_slots.size():
		_offer_slots[_hovered_slot].set_hovered(false)
	_hovered_slot = slot_index
	if _hovered_slot >= 0 and _hovered_slot < _offer_slots.size():
		_offer_slots[_hovered_slot].set_hovered(true)


func clear_hover() -> void:
	set_hovered_slot(-1)


func trigger_action(action_id: StringName) -> void:
	match action_id:
		&"reroll":
			reroll(false)
		&"lock":
			toggle_lock()
			set_status("Shop locked." if is_locked else "Shop unlocked.")
		&"level_up":
			level_cycle_requested.emit()


func set_gold(new_gold: int) -> void:
	var clamped := maxi(0, new_gold)
	if clamped == gold:
		_refresh_affordability()
		return
	var previous := gold
	gold = clamped
	_refresh_header_ui()
	_refresh_affordability()
	gold_changed.emit(previous, gold)


func add_gold(amount: int) -> void:
	if amount <= 0:
		return
	set_gold(gold + amount)


func spend_gold(amount: int) -> bool:
	if amount < 0:
		return false
	if gold < amount:
		set_status("Not enough gold (%dg needed)." % amount)
		return false
	set_gold(gold - amount)
	return true


func set_shop_level(level: int) -> void:
	shop_level = maxi(1, level)
	_refresh_header_ui()


func set_locked(locked: bool) -> void:
	if is_locked == locked:
		return
	is_locked = locked
	_refresh_header_ui()
	lock_changed.emit(is_locked)


func toggle_lock() -> void:
	set_locked(not is_locked)


func on_new_round() -> void:
	if is_locked:
		set_status("Shop locked — keeping offers.")
		return
	reroll(true)


func reroll(free_roll: bool = false) -> bool:
	if not free_roll:
		if is_locked:
			set_status("Unlock shop to reroll.")
			return false
		if not spend_gold(reroll_cost):
			return false

	var config := _get_shop_config()
	var troops := _get_troops()
	offers = ShopRoller.roll_offers(config, troops, shop_level, _rng)
	_purchased_flags.clear()

	for i in range(_offer_slots.size()):
		if i < offers.size():
			_purchased_flags.append(false)
			_offer_slots[i].set_offer(offers[i], gold)
		else:
			_purchased_flags.append(true)
			_offer_slots[i].clear_offer()

	_refresh_header_ui()
	if not free_roll:
		set_status("Rerolled shop (-%dg)." % reroll_cost)
	shop_refreshed.emit(offers.duplicate(true))
	return true


func commit_purchase(slot_index: int) -> bool:
	var troop_def := get_offer(slot_index)
	if troop_def.is_empty():
		return false
	var cost := int(troop_def.get("cost", 1))
	if not spend_gold(cost):
		return false
	_purchased_flags[slot_index] = true
	if slot_index >= 0 and slot_index < _offer_slots.size():
		_offer_slots[slot_index].mark_purchased()
	offer_purchased.emit(slot_index, troop_def)
	return true


func set_status(message: String) -> void:
	status_changed.emit(message)


func activate_slot(slot_index: int) -> void:
	_on_slot_buy_pressed(slot_index)


func _get_shop_config() -> Dictionary:
	var game_data := get_node_or_null(^"/root/GameData")
	if game_data != null and bool(game_data.get("is_loaded")):
		return game_data.call("get_shop_config") as Dictionary
	push_error("Shop: GameData autoload not loaded; using fallback shop config.")
	return {"shop_size": 5, "reroll_cost": 2, "levels": [{"level": 1, "odds": {"1": 1.0}}]}


func _get_troops() -> Array:
	var game_data := get_node_or_null(^"/root/GameData")
	if game_data != null and bool(game_data.get("is_loaded")):
		return game_data.call("get_troops") as Array
	push_error("Shop: GameData autoload not loaded; no troops available.")
	return []


func _ensure_button_materials() -> void:
	if _reroll_mat == null and reroll_tile != null:
		_reroll_mat = StandardMaterial3D.new()
		_reroll_mat.roughness = 0.62
		reroll_tile.material_override = _reroll_mat
	if _lock_mat == null and lock_tile != null:
		_lock_mat = StandardMaterial3D.new()
		_lock_mat.roughness = 0.62
		lock_tile.material_override = _lock_mat


func _refresh_header_ui() -> void:
	if header_label != null:
		header_label.text = "SHOP · %dg · Lv.%d" % [gold, shop_level]
	if reroll_label != null:
		reroll_label.text = "Reroll\n%dg" % reroll_cost
	if _reroll_mat != null:
		_reroll_mat.albedo_color = REROLL_COLOR_READY if (not is_locked and gold >= reroll_cost) else REROLL_COLOR_DISABLED
	if lock_label != null:
		lock_label.text = "LOCKED" if is_locked else "Lock"
	if _lock_mat != null:
		_lock_mat.albedo_color = LOCK_COLOR_ACTIVE if is_locked else LOCK_COLOR_OPEN


func _refresh_affordability() -> void:
	for slot in _offer_slots:
		slot.update_affordability(gold)
	_refresh_header_ui()


func _resolve_fallback_nodes() -> void:
	if header_label == null:
		header_label = get_node_or_null(^"HeaderPlaque/HeaderLabel") as Label3D
	if level_body == null:
		level_body = get_node_or_null(^"HeaderPlaque/LevelClickBody") as StaticBody3D
	if offers_root == null:
		offers_root = get_node_or_null(^"Offers") as Node3D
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


func _validate_wiring() -> bool:
	if offers_root == null:
		push_error("Shop missing required node: Offers")
		return false
	return true


func _connect_signals() -> void:
	for slot in _offer_slots:
		if not slot.buy_pressed.is_connected(_on_slot_buy_pressed):
			slot.buy_pressed.connect(_on_slot_buy_pressed)


func _on_slot_buy_pressed(slot_index: int) -> void:
	var troop_def := get_offer(slot_index)
	if troop_def.is_empty():
		return
	var cost := int(troop_def.get("cost", 1))
	if gold < cost:
		set_status("Not enough gold (%dg needed)." % cost)
		return
	if _purchase_handler_bound:
		buy_slot_requested.emit(slot_index, troop_def)
	else:
		commit_purchase(slot_index)
