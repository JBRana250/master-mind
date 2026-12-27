extends RefCounted
## Pure validation of parsed JSON data (no file or scene access).
## Validates synergies and troops directly; delegates star_tiers, shop_odds, and stages
## to DataValidatorProgression.

const STATS: Array[String] = ["hp", "attack", "defense", "agility"]
const MOVEMENT_TYPES: Array[String] = ["step", "jump", "slide"]
const EFFECT_OPS: Array[String] = ["add", "multiply"]
const RARITIES: Array[String] = ["common", "uncommon", "rare", "epic", "legendary"]
const SYNERGY_EFFECT_STATS: Array[String] = [
	"hp", "attack", "defense", "agility",
	"opening_shield", "damage_reduction", "tempo_nudge",
	"post_move_bonus", "multi_target_bonus",
	"vs_debuffed_bonus", "agi_debuff_bonus",
	"shield_strength",
	"heal_bonus", "buff_strength", "buff_tempo_nudge",
	"execute_bonus", "execute_hp_ratio", "takedown_cd_refund", "takedown_tempo_nudge",
]

var _errors: PackedStringArray = []


static func validate(data: Dictionary) -> PackedStringArray:
	var validator := new()
	validator._run(data)
	return validator._errors


func _run(data: Dictionary) -> void:
	var synergy_ids := _check_synergy_ids(data.get("synergies"))
	var troops := _check_troops(data.get("troops"), synergy_ids)
	_check_synergy_thresholds(data.get("synergies"), troops)
	var stars := DataValidatorProgression.check_star_tiers(self, data.get("star_tiers"))
	DataValidatorProgression.check_shop_odds(self, data.get("shop_odds"), troops)
	DataValidatorProgression.check_stages(self, data.get("stages"), troops, stars)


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


# --- Core catalog schemas ---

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
		if troop.has("rarity") and str(troop.get("rarity")) not in RARITIES:
			_fail(where, "unknown rarity '%s'" % str(troop.get("rarity")))
		if troop.has("abilities"):
			_check_abilities(troop.get("abilities"), where + ".abilities")
		_check_movement(troop.get("movement"), where + ".movement")
		troops[id] = troop
	if troops.size() < 4:
		_fail("troops", "at least 4 troop types are required")
	return troops


func _check_abilities(raw_abilities: Variant, where: String) -> void:
	var abilities_dict := _dict(raw_abilities, where)
	for ab_id: String in abilities_dict:
		var ab_where := where + "." + ab_id
		var ab_def := _dict(abilities_dict[ab_id], ab_where)
		if ab_def.has("type") and str(ab_def.get("type")) not in ["active", "passive"]:
			_fail(ab_where, "'type' must be 'active' or 'passive'")
		if ab_def.has("effect") and (not (ab_def.get("effect") is String) or str(ab_def.get("effect")).is_empty()):
			_fail(ab_where, "'effect' must be a non-empty string")
		if ab_def.has("effects"):
			for raw_eff: Variant in _list(ab_def.get("effects"), ab_where + ".effects"):
				_text(_dict(raw_eff, ab_where + ".effects entry"), "type", ab_where + ".effects entry")
		if ab_def.has("ray_directions"):
			_check_pairs(ab_def.get("ray_directions"), ab_where + ".ray_directions")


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


func _check_synergy_thresholds(root: Variant, _troops: Dictionary) -> void:
	if not (root is Dictionary and root.get("synergies") is Array):
		return
	for raw: Variant in root["synergies"]:
		if not raw is Dictionary:
			continue
		var where := "synergies." + str(raw.get("id"))
		var previous := 0
		for tier_raw: Variant in _list(raw.get("thresholds"), where + ".thresholds"):
			var tier := _dict(tier_raw, where)
			var count: Variant = tier.get("count")
			if not _is_int(count, previous + 1):
				_fail(where, "threshold counts must be increasing positive integers")
			else:
				previous = int(count)
			for effect_raw: Variant in _list(tier.get("effects"), where + ".effects"):
				var effect := _dict(effect_raw, where)
				if effect.get("stat") not in SYNERGY_EFFECT_STATS:
					_fail(where, "effect 'stat' '%s' is not supported" % str(effect.get("stat")))
				if effect.get("op") not in EFFECT_OPS:
					_fail(where, "effect 'op' must be one of %s" % str(EFFECT_OPS))
				var val: Variant = effect.get("value")
				if not _is_number(val):
					_fail(where, "effect 'value' must be a number")
				elif effect.get("op") == "multiply" and float(val) <= 0.0:
					_fail(where, "multiply effect 'value' must be > 0")
