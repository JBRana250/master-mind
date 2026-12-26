class_name ShopRoller
extends RefCounted
## Pure, stateless JSON-driven shop rolling helper.
## Uses data/shop_odds.json and data/troops.json dictionaries without scene-tree access.


static func get_odds_for_level(shop_config: Dictionary, level: int) -> Dictionary:
	var levels: Array = shop_config.get("levels", [])
	if levels.is_empty():
		return {}
	var best_entry: Dictionary = levels[0]
	for raw in levels:
		if not (raw is Dictionary):
			continue
		var entry := raw as Dictionary
		if int(entry.get("level", 1)) == level:
			return (entry.get("odds", {}) as Dictionary).duplicate(true)
		if int(entry.get("level", 1)) <= level:
			best_entry = entry
	return (best_entry.get("odds", {}) as Dictionary).duplicate(true)


static func roll_cost_tier(odds: Dictionary, rng: RandomNumberGenerator) -> int:
	if odds.is_empty():
		return 1
	var keys := odds.keys()
	keys.sort_custom(func(a, b): return int(a) < int(b))
	var total := 0.0
	for k in keys:
		total += maxf(0.0, float(odds[k]))
	if total <= 0.0:
		return int(keys[0])

	var roll := rng.randf() * total
	var accum := 0.0
	for k in keys:
		accum += maxf(0.0, float(odds[k]))
		if roll <= accum:
			return int(k)
	return int(keys[-1])


static func roll_offers(
	shop_config: Dictionary,
	troops: Array,
	level: int,
	rng: RandomNumberGenerator = null
) -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	var shop_size := maxi(1, int(shop_config.get("shop_size", 5)))
	if troops.is_empty():
		return offers

	var generator := rng
	if generator == null:
		generator = RandomNumberGenerator.new()
		generator.randomize()

	var by_cost: Dictionary = {}
	for raw in troops:
		if not (raw is Dictionary):
			continue
		var def := raw as Dictionary
		var cost := int(def.get("cost", 1))
		if not by_cost.has(cost):
			by_cost[cost] = []
		(by_cost[cost] as Array).append(def)

	var odds := get_odds_for_level(shop_config, level)
	for _i in range(shop_size):
		var target_cost := roll_cost_tier(odds, generator)
		var pool: Array = by_cost.get(target_cost, [])
		if pool.is_empty():
			pool = troops
		var picked: Dictionary = pool[generator.randi_range(0, pool.size() - 1)]
		offers.append(picked.duplicate(true))
	return offers
