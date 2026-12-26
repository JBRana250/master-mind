class_name ShopControlsView
extends Node
## Owns 3D shop rack presentation: authored ShopOfferSlot pedestals, header plaque,
## Reroll/Lock button materials and labels, click-body metadata, and hover state.

signal slot_buy_pressed(slot_index: int)
signal level_cycle_requested()

const REROLL_COLOR_READY := Color(0.18, 0.44, 0.34, 1.0)
const REROLL_COLOR_DISABLED := Color(0.18, 0.19, 0.22, 1.0)
const LOCK_COLOR_OPEN := Color(0.24, 0.28, 0.36, 1.0)
const LOCK_COLOR_ACTIVE := Color(0.76, 0.56, 0.14, 1.0)

var _offer_slots: Array[ShopOfferSlot] = []
var _hovered_slot: int = -1
var _header_label: Label3D
var _reroll_tile: MeshInstance3D
var _reroll_label: Label3D
var _lock_tile: MeshInstance3D
var _lock_label: Label3D
var _reroll_mat: StandardMaterial3D
var _lock_mat: StandardMaterial3D


func setup(
	offers_root: Node3D,
	header_label: Label3D,
	reroll_tile: MeshInstance3D,
	reroll_label: Label3D,
	reroll_body: StaticBody3D,
	lock_tile: MeshInstance3D,
	lock_label: Label3D,
	lock_body: StaticBody3D,
	level_body: StaticBody3D
) -> void:
	_header_label = header_label
	_reroll_tile = reroll_tile
	_reroll_label = reroll_label
	_lock_tile = lock_tile
	_lock_label = lock_label

	_offer_slots.clear()
	if offers_root != null:
		var idx := 0
		for child in offers_root.get_children():
			if child is ShopOfferSlot:
				var slot := child as ShopOfferSlot
				slot.slot_index = idx
				if not slot.buy_pressed.is_connected(_on_slot_buy_pressed):
					slot.buy_pressed.connect(_on_slot_buy_pressed)
				_offer_slots.append(slot)
				idx += 1

	if reroll_body != null:
		reroll_body.set_meta(&"shop_action", &"reroll")
	if lock_body != null:
		lock_body.set_meta(&"shop_action", &"lock")
	if level_body != null:
		level_body.set_meta(&"shop_action", &"level_up")

	_ensure_button_materials()


func get_slot_count() -> int:
	return _offer_slots.size()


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


func request_level_cycle() -> void:
	level_cycle_requested.emit()


func render_header(gold: int, shop_level: int, reroll_cost: int, is_locked: bool) -> void:
	if _header_label != null:
		_header_label.text = "SHOP · %dg · Lv.%d" % [gold, shop_level]
	if _reroll_label != null:
		_reroll_label.text = "Reroll\n%dg" % reroll_cost
	if _reroll_mat != null:
		_reroll_mat.albedo_color = REROLL_COLOR_READY if (not is_locked and gold >= reroll_cost) else REROLL_COLOR_DISABLED
	if _lock_label != null:
		_lock_label.text = "LOCKED" if is_locked else "Lock"
	if _lock_mat != null:
		_lock_mat.albedo_color = LOCK_COLOR_ACTIVE if is_locked else LOCK_COLOR_OPEN


func render_offers(offers: Array[Dictionary], purchased_flags: Array[bool], current_gold: int) -> void:
	for i in range(_offer_slots.size()):
		if i < offers.size() and (i >= purchased_flags.size() or not purchased_flags[i]):
			_offer_slots[i].set_offer(offers[i], current_gold)
		elif i < offers.size() and i < purchased_flags.size() and purchased_flags[i]:
			_offer_slots[i].mark_purchased()
		else:
			_offer_slots[i].clear_offer()


func mark_slot_purchased(slot_index: int) -> void:
	if slot_index >= 0 and slot_index < _offer_slots.size():
		_offer_slots[slot_index].mark_purchased()


func update_affordability(current_gold: int, shop_level: int, reroll_cost: int, is_locked: bool) -> void:
	for slot in _offer_slots:
		slot.update_affordability(current_gold)
	render_header(current_gold, shop_level, reroll_cost, is_locked)


func _ensure_button_materials() -> void:
	if _reroll_mat == null and _reroll_tile != null:
		_reroll_mat = StandardMaterial3D.new()
		_reroll_mat.roughness = 0.62
		_reroll_tile.material_override = _reroll_mat
	if _lock_mat == null and _lock_tile != null:
		_lock_mat = StandardMaterial3D.new()
		_lock_mat.roughness = 0.62
		_lock_tile.material_override = _lock_mat


func _on_slot_buy_pressed(slot_index: int) -> void:
	slot_buy_pressed.emit(slot_index)
