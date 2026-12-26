extends RefCounted
## Pure validation of the parsed JSON data. No file or scene access.
## Usage: var errors := DataValidator.validate(data), where data maps
## "troops", "star_tiers", "synergies", "shop_odds" and "stages" to parsed roots.

const STATS: Array[String] = ["hp", "attack", "agility"]
const MOVEMENT_TYPES: Array[String] = ["step", "jump", "slide"]
const STAGE_TYPES: Array[String] = ["regular", "elite", "boss"]
const EFFECT_OPS: Array[String] = ["add", "multiply"]

var _errors: PackedStringArray = []


static func validate(data: Dictionary) -> PackedStringArray:
	var validator := new()
	validator._run(data)
	return validator._errors


func _run(data: Dictionary) -> void:
	var synergy_ids := _check_synergy_ids(data.get("synergies"))
	var troops := _check_troops(data.get("troops"), synergy_ids)
	_check_synergy_thresholds(data.get("synergies"), troops)
	var stars := _check_star_tiers(data.get("star_tiers"))
	_check_shop_odds(data.get("shop_odds"), troops)
	_check_stages(data.get("stages"), troops, stars)


# --- Generic helpers ---

func _fail(where: String, message: String) -> void:
	_errors.append("%s: %s" % [where, message])


func _is_number(value: Variant) -> bool:
	return value is float or value is int


func _is_int(value: Variant, minimum: int) -> bool:
	return _is_number(value) and value == floorf(value) and value >= minimum


func _is_positive(value: Variant) -> bool:
	return _is_number(value) and value > 0


func _dict(value: Variant, where: String) -> Dictionary:
	if value is Dictionary:
		return value
	_fail(where, "expected an object")
	return {}


func _list(value: Variant, where: String) -> Array:
	if value is Array and not value.is_empty():
		return value
	_fail(where, "expected a non-empty array")
	return []


func _text(entry: Dictionary, key: String, where: String) -> String:
	var value: Variant = entry.get(key)
	if value is String and not value.is_empty():
		return value
	_fail(where, "'%s' must be a non-empty string" % key)
	return ""


func _unique_id(entry: Dictionary, seen: Dictionary, where: String) -> String:
	var id := _text(entry, "id", where)
	if seen.has(id):
		_fail(where, "duplicate id '%s'" % id)
	return id


func _is_pair(value: Variant) -> bool:
	return (value is Array and value.size() == 2
			and _is_number(value[0]) and value[0] == floorf(value[0])
			and _is_number(value[1]) and value[1] == floorf(value[1]))


func _check_pairs(value: Variant, where: String) -> void:
	for pair: Variant in _list(value, where):
		if not _is_pair(pair) or (pair[0] == 0 and pair[1] == 0):
			_fail(where, "each entry must be a non-zero [x, y] integer pair")


# --- Files ---

func _check_synergy_ids(root: Variant) -> Dictionary:
	var ids := {}
	var file := _dict(root, "synergies")
	for raw: Variant in _list(file.get("synergies"), "synergies.synergies"):
		var entry := _dict(raw, "synergies entry")
		var id := _unique_id(entry, ids, "synergies")
		_text(entry, "name", "synergies." + id)
		ids[id] = true
	return ids


func _check_troops(root: Variant, synergy_ids: Dictionary) -> Dictionary:
	var troops := {}
	var file := _dict(root, "troops")
	for raw: Variant in _list(file.get("troops"), "troops.troops"):
		var troop := _dict(raw, "troops entry")
		var id := _unique_id(troop, troops, "troops")
		var where := "troops." + id
		_text(troop, "name", where)
		if not _is_int(troop.get("cost"), 1):
			_fail(where, "'cost' must be an integer >= 1")
		for tag: Variant in _list(troop.get("tags"), where + ".tags"):
			if not synergy_ids.has(tag):
				_fail(where, "tag '%s' has no synergy" % str(tag))
		var stats := _dict(troop.get("stats"), where + ".stats")
		for stat in STATS:
			if not _is_positive(stats.get(stat)):
				_fail(where, "stat '%s' must be a number > 0" % stat)
		_check_movement(troop.get("movement"), where + ".movement")
		troops[id] = troop
	if troops.size() < 4:
		_fail("troops", "at least 4 troop types are required")
	return troops


func _check_movement(raw: Variant, where: String) -> void:
	var movement := _dict(raw, where)
	var type := _text(movement, "type", where)
	if type not in MOVEMENT_TYPES:
		_fail(where, "unknown type '%s'" % type)
	elif type == "slide":
		_check_pairs(movement.get("directions"), where + ".directions")
		if not _is_int(movement.get("max_distance"), 1):
			_fail(where, "'max_distance' must be an integer >= 1")
	else:
		_check_pairs(movement.get("offsets"), where + ".offsets")
	if movement.has("attack_offsets"):
		_check_pairs(movement.get("attack_offsets"), where + ".attack_offsets")


func _check_synergy_thresholds(root: Variant, troops: Dictionary) -> void:
	if not (root is Dictionary and root.get("synergies") is Array):
		return
	for raw: Variant in root["synergies"]:
		if not raw is Dictionary:
			continue
		var where := "synergies." + str(raw.get("id"))
		var members := 0
		for troop: Dictionary in troops.values():
			if troop.get("tags") is Array and raw.get("id") in troop["tags"]:
				members += 1
		var previous := 0
		for tier_raw: Variant in _list(raw.get("thresholds"), where + ".thresholds"):
			var tier := _dict(tier_raw, where)
			var count: Variant = tier.get("count")
			if not _is_int(count, previous + 1):
				_fail(where, "threshold counts must be increasing positive integers")
			elif count > members:
				_fail(where, "needs %d troop types but only %d have the tag" % [count, members])
			else:
				previous = int(count)
			for effect_raw: Variant in _list(tier.get("effects"), where + ".effects"):
				var effect := _dict(effect_raw, where)
				if effect.get("stat") not in STATS:
					_fail(where, "effect 'stat' must be one of %s" % str(STATS))
				if effect.get("op") not in EFFECT_OPS:
					_fail(where, "effect 'op' must be one of %s" % str(EFFECT_OPS))
				if not _is_positive(effect.get("value")):
					_fail(where, "effect 'value' must be a number > 0")


func _check_star_tiers(root: Variant) -> Dictionary:
	var stars := {}
	var file := _dict(root, "star_tiers")
	if not _is_int(file.get("merge_count"), 2):
		_fail("star_tiers", "'merge_count' must be an integer >= 2")
	for raw: Variant in _list(file.get("tiers"), "star_tiers.tiers"):
		var tier := _dict(raw, "star_tiers entry")
		var star: Variant = tier.get("star")
		if not _is_int(star, 1) or star != stars.size() + 1:
			_fail("star_tiers", "stars must be listed in order 1, 2, 3")
			continue
		var multipliers := _dict(tier.get("multipliers"), "star_tiers.multipliers")
		for stat in STATS:
			if not _is_positive(multipliers.get(stat)):
				_fail("star_tiers.%d" % star, "multiplier '%s' must be > 0" % stat)
		stars[int(star)] = true
	if stars.size() != 3:
		_fail("star_tiers", "exactly 3 tiers are required")
	return stars


func _check_shop_odds(root: Variant, troops: Dictionary) -> void:
	var file := _dict(root, "shop_odds")
	if not _is_int(file.get("shop_size"), 1):
		_fail("shop_odds", "'shop_size' must be an integer >= 1")
	if not _is_int(file.get("reroll_cost"), 0):
		_fail("shop_odds", "'reroll_cost' must be an integer >= 0")
	var costs := {}
	for troop: Dictionary in troops.values():
		if _is_int(troop.get("cost"), 1):
			costs[str(int(troop["cost"]))] = true
	var expected_level := 1
	for raw: Variant in _list(file.get("levels"), "shop_odds.levels"):
		var entry := _dict(raw, "shop_odds entry")
		var where := "shop_odds.level %d" % expected_level
		if not _is_int(entry.get("level"), 1) or entry["level"] != expected_level:
			_fail(where, "levels must be listed in order starting at 1")
		var total := 0.0
		var odds := _dict(entry.get("odds"), where + ".odds")
		for cost: String in odds:
			var chance: Variant = odds[cost]
			if not _is_number(chance) or chance < 0 or chance > 1:
				_fail(where, "chance for cost %s must be between 0 and 1" % cost)
				continue
			total += chance
			if chance > 0 and not costs.has(cost):
				_fail(where, "no troop costs %s" % cost)
		if not is_equal_approx(total, 1.0):
			_fail(where, "odds sum to %s, expected 1.0" % str(total))
		expected_level += 1


func _check_stages(root: Variant, troops: Dictionary, stars: Dictionary) -> void:
	var file := _dict(root, "stages")
	var board := _dict(file.get("board"), "stages.board")
	if not (_is_int(board.get("width"), 1) and _is_int(board.get("height"), 2)):
		_fail("stages.board", "'width' and 'height' must be positive integers")
		return
	var ids := {}
	var types := {}
	for raw: Variant in _list(file.get("stages"), "stages.stages"):
		var stage := _dict(raw, "stages entry")
		var id := _unique_id(stage, ids, "stages")
		var where := "stages." + id
		ids[id] = true
		_text(stage, "name", where)
		var type := _text(stage, "type", where)
		if type not in STAGE_TYPES:
			_fail(where, "unknown type '%s'" % type)
		types[type] = true
		if not _is_int(stage.get("gold_reward"), 0):
			_fail(where, "'gold_reward' must be an integer >= 0")
		var used := {}
		for enemy_raw: Variant in _list(stage.get("enemies"), where + ".enemies"):
			var enemy := _dict(enemy_raw, where)
			if not troops.has(enemy.get("troop_id")):
				_fail(where, "unknown troop_id '%s'" % str(enemy.get("troop_id")))
			var star: Variant = enemy.get("star")
			if not _is_int(star, 1) or not stars.has(int(star)):
				_fail(where, "'star' must match a star tier")
			var tile: Variant = enemy.get("tile")
			if not _is_pair(tile):
				_fail(where, "'tile' must be an [x, y] integer pair")
				continue
			if (tile[0] < 0 or tile[0] >= board["width"]
					or tile[1] < floorf(board["height"] / 2.0) or tile[1] >= board["height"]):
				_fail(where, "tile %s is outside the enemy half" % str(tile))
			if used.has(str(tile)):
				_fail(where, "two enemies share tile %s" % str(tile))
			used[str(tile)] = true
	for type in STAGE_TYPES:
		if not types.has(type):
			_fail("stages", "missing a '%s' stage" % type)
