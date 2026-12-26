class_name ShopOfferState
extends Node
## Owns shop roll offers, purchased flags, shop level, lock state, and JSON-driven rolling.
## Coordinates with injected ShopEconomy and ShopControlsView references.

signal lock_changed(is_locked: bool)
signal shop_refreshed(offers: Array[Dictionary])
signal offer_purchased(slot_index: int, troop_def: Dictionary)
signal status_reported(message: String)

var shop_level: int = 1
var is_locked: bool = false
var offers: Array[Dictionary] = []

var _economy: ShopEconomy
var _controls_view: ShopControlsView
var _purchased_flags: Array[bool] = []
var _rng := RandomNumberGenerator.new()


func setup(
	economy: ShopEconomy,
	controls_view: ShopControlsView,
	initial_level: int = 1,
	auto_roll: bool = true
) -> void:
	_economy = economy
	_controls_view = controls_view
	shop_level = maxi(1, initial_level)
	is_locked = false
	_rng.randomize()

	if _economy != null:
		if not _economy.gold_changed.is_connected(_on_gold_changed):
			_economy.gold_changed.connect(_on_gold_changed)
		if not _economy.status_reported.is_connected(_on_economy_status):
			_economy.status_reported.connect(_on_economy_status)

	if _controls_view != null and _economy != null:
		_controls_view.render_header(_economy.get_gold(), shop_level, _economy.get_reroll_cost(), is_locked)

	if auto_roll:
		reroll(true)


func get_offer(slot_index: int) -> Dictionary:
	if slot_index < 0 or slot_index >= offers.size():
		return {}
	if slot_index < _purchased_flags.size() and _purchased_flags[slot_index]:
		return {}
	return (offers[slot_index] as Dictionary).duplicate(true)


func get_shop_level() -> int:
	return shop_level


func set_shop_level(level: int) -> void:
	shop_level = maxi(1, level)
	if _controls_view != null and _economy != null:
		_controls_view.render_header(_economy.get_gold(), shop_level, _economy.get_reroll_cost(), is_locked)


func set_locked(locked: bool) -> void:
	if is_locked == locked:
		return
	is_locked = locked
	if _controls_view != null and _economy != null:
		_controls_view.render_header(_economy.get_gold(), shop_level, _economy.get_reroll_cost(), is_locked)
	lock_changed.emit(is_locked)


func toggle_lock() -> void:
	set_locked(not is_locked)
	status_reported.emit("Shop locked." if is_locked else "Shop unlocked.")


func on_new_round() -> void:
	if is_locked:
		status_reported.emit("Shop locked — keeping offers.")
		return
	reroll(true)


func reroll(free_roll: bool = false) -> bool:
	if _economy == null:
		push_error("ShopOfferState: missing ShopEconomy reference.")
		return false
	if not free_roll:
		if is_locked:
			status_reported.emit("Unlock shop to reroll.")
			return false
		if not _economy.spend_gold(_economy.get_reroll_cost()):
			return false

	var config := _economy.load_config()
	var troops := _get_troops()
	offers = ShopRoller.roll_offers(config, troops, shop_level, _rng)
	_purchased_flags.clear()

	for _i in range(offers.size()):
		_purchased_flags.append(false)

	if _controls_view != null:
		_controls_view.render_offers(offers, _purchased_flags, _economy.get_gold())
		_controls_view.render_header(_economy.get_gold(), shop_level, _economy.get_reroll_cost(), is_locked)

	if not free_roll:
		status_reported.emit("Rerolled shop (-%dg)." % _economy.get_reroll_cost())
	shop_refreshed.emit(offers.duplicate(true))
	return true


func commit_purchase(slot_index: int) -> bool:
	if _economy == null:
		return false
	var troop_def := get_offer(slot_index)
	if troop_def.is_empty():
		return false
	var cost := int(troop_def.get("cost", 1))
	if not _economy.spend_gold(cost):
		return false
	_purchased_flags[slot_index] = true
	if _controls_view != null:
		_controls_view.mark_slot_purchased(slot_index)
	offer_purchased.emit(slot_index, troop_def)
	return true


func _get_troops() -> Array:
	var game_data := get_node_or_null(^"/root/GameData")
	if game_data != null and bool(game_data.get("is_loaded")):
		return game_data.call("get_troops") as Array
	push_error("ShopOfferState: GameData autoload not loaded; no troops available.")
	return []


func _on_gold_changed(_previous: int, current: int) -> void:
	if _controls_view != null and _economy != null:
		_controls_view.update_affordability(current, shop_level, _economy.get_reroll_cost(), is_locked)


func _on_economy_status(message: String) -> void:
	status_reported.emit(message)
