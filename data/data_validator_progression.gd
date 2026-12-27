class_name DataValidatorProgression
extends RefCounted
## Validates star_tiers, shop_odds, and stages schemas using a parent DataValidator's error list.

const STATS: Array[String] = ["hp", "attack", "defense", "agility"]
const STAGE_TYPES: Array[String] = ["regular", "elite", "boss"]


static func check_star_tiers(v: RefCounted, root: Variant) -> Dictionary:
	var stars := {}
	var file: Dictionary = v._dict(root, "star_tiers")
	if not v._is_int(file.get("merge_count"), 2):
		v._fail("star_tiers", "'merge_count' must be an integer >= 2")
	for raw: Variant in v._list(file.get("tiers"), "star_tiers.tiers"):
		var tier: Dictionary = v._dict(raw, "star_tiers entry")
		var star: Variant = tier.get("star")
		if not v._is_int(star, 1) or star != stars.size() + 1:
			v._fail("star_tiers", "stars must be listed in order 1, 2, 3")
			continue
		var multipliers: Dictionary = v._dict(tier.get("multipliers"), "star_tiers.multipliers")
		for stat in STATS:
			if not v._is_positive(multipliers.get(stat)):
				v._fail("star_tiers.%d" % star, "multiplier '%s' must be > 0" % stat)
		stars[int(star)] = true
	if stars.size() != 3:
		v._fail("star_tiers", "exactly 3 tiers are required")
	return stars


static func check_shop_odds(v: RefCounted, root: Variant, troops: Dictionary) -> void:
	var file: Dictionary = v._dict(root, "shop_odds")
	if not v._is_int(file.get("shop_size"), 1):
		v._fail("shop_odds", "'shop_size' must be an integer >= 1")
	if not v._is_int(file.get("reroll_cost"), 0):
		v._fail("shop_odds", "'reroll_cost' must be an integer >= 0")
	var costs := {}
	for troop: Dictionary in troops.values():
		if v._is_int(troop.get("cost"), 1):
			costs[str(int(troop["cost"]))] = true
	var expected_level := 1
	for raw: Variant in v._list(file.get("levels"), "shop_odds.levels"):
		var entry: Dictionary = v._dict(raw, "shop_odds entry")
		var where := "shop_odds.level %d" % expected_level
		if not v._is_int(entry.get("level"), 1) or entry["level"] != expected_level:
			v._fail(where, "levels must be listed in order starting at 1")
		var total := 0.0
		var odds: Dictionary = v._dict(entry.get("odds"), where + ".odds")
		for cost: String in odds:
			var chance: Variant = odds[cost]
			if not v._is_number(chance) or chance < 0 or chance > 1:
				v._fail(where, "chance for cost %s must be between 0 and 1" % cost)
				continue
			total += chance
			if chance > 0 and not costs.has(cost):
				v._fail(where, "no troop costs %s" % cost)
		if not is_equal_approx(total, 1.0):
			v._fail(where, "odds sum to %s, expected 1.0" % str(total))
		expected_level += 1


static func check_stages(v: RefCounted, root: Variant, troops: Dictionary, stars: Dictionary) -> void:
	var file: Dictionary = v._dict(root, "stages")
	var board: Dictionary = v._dict(file.get("board"), "stages.board")
	if not (v._is_int(board.get("width"), 1) and v._is_int(board.get("height"), 2)):
		v._fail("stages.board", "'width' and 'height' must be positive integers")
		return
	var ids := {}
	var types := {}
	for raw: Variant in v._list(file.get("stages"), "stages.stages"):
		var stage: Dictionary = v._dict(raw, "stages entry")
		var id: String = v._unique_id(stage, ids, "stages")
		var where := "stages." + id
		ids[id] = true
		v._text(stage, "name", where)
		var type: String = v._text(stage, "type", where)
		if type not in STAGE_TYPES:
			v._fail(where, "unknown type '%s'" % type)
		types[type] = true
		if not v._is_int(stage.get("gold_reward"), 0):
			v._fail(where, "'gold_reward' must be an integer >= 0")
		_check_stage_enemies(v, stage, where, board, troops, stars)
	for type in STAGE_TYPES:
		if not types.has(type):
			v._fail("stages", "missing a '%s' stage" % type)


static func _check_stage_enemies(v: RefCounted, stage: Dictionary, where: String, board: Dictionary, troops: Dictionary, stars: Dictionary) -> void:
	var used := {}
	for enemy_raw: Variant in v._list(stage.get("enemies"), where + ".enemies"):
		var enemy: Dictionary = v._dict(enemy_raw, where)
		if not troops.has(enemy.get("troop_id")):
			v._fail(where, "unknown troop_id '%s'" % str(enemy.get("troop_id")))
		var star: Variant = enemy.get("star")
		if not v._is_int(star, 1) or not stars.has(int(star)):
			v._fail(where, "'star' must match a star tier")
		var tile: Variant = enemy.get("tile")
		if not v._is_pair(tile):
			v._fail(where, "'tile' must be an [x, y] integer pair")
			continue
		if (tile[0] < 0 or tile[0] >= board["width"]
				or tile[1] < floorf(board["height"] / 2.0) or tile[1] >= board["height"]):
			v._fail(where, "tile %s is outside the enemy half" % str(tile))
		if used.has(str(tile)):
			v._fail(where, "two enemies share tile %s" % str(tile))
		used[str(tile)] = true
