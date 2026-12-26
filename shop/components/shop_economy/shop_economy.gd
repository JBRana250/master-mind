class_name ShopEconomy
extends Node
## Owns shop gold balance and reroll cost loaded from GameData.

signal gold_changed(previous: int, current: int)
signal status_reported(message: String)

var gold: int = 10
var reroll_cost: int = 2

func connect_signals() -> void:
	EventBus.grant_gold.connect(add_gold)

func setup(initial_gold: int) -> void:
	var config := load_config()
	reroll_cost = int(config.get("reroll_cost", 2))
	gold = maxi(0, initial_gold)
	connect_signals()

func load_config() -> Dictionary:
	var game_data := get_node_or_null(^"/root/GameData")
	if game_data != null and bool(game_data.get("is_loaded")):
		return game_data.call("get_shop_config") as Dictionary
	push_error("ShopEconomy: GameData autoload not loaded; using fallback shop config.")
	return {"shop_size": 5, "reroll_cost": 2, "levels": [{"level": 1, "odds": {"1": 1.0}}]}


func get_gold() -> int:
	return gold


func get_reroll_cost() -> int:
	return reroll_cost


func can_afford(amount: int) -> bool:
	return amount >= 0 and gold >= amount


func set_gold(new_gold: int) -> void:
	var clamped := maxi(0, new_gold)
	if clamped == gold:
		return
	var previous := gold
	gold = clamped
	gold_changed.emit(previous, gold)


func add_gold(amount: int) -> void:
	if amount <= 0:
		return
	set_gold(gold + amount)


func spend_gold(amount: int) -> bool:
	if amount < 0:
		return false
	if gold < amount:
		status_reported.emit("Not enough gold (%dg needed)." % amount)
		return false
	set_gold(gold - amount)
	return true
