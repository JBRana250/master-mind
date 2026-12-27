class_name UnitAbilityQueries
extends RefCounted
## Pure lookup helpers over a unit's loaded abilities Dictionary.


static func get_ability(abilities: Dictionary, ability_id: String) -> Dictionary:
	return (abilities.get(ability_id, {}) as Dictionary).duplicate(true)


static func get_ability_by_effect(abilities: Dictionary, effect: String) -> Dictionary:
	for ab_id: String in abilities:
		var raw: Variant = abilities[ab_id]
		if raw is Dictionary and ability_has_effect(raw as Dictionary, effect):
			return {"id": ab_id, "def": (raw as Dictionary).duplicate(true)}
	return {}


static func get_abilities_by_effect(abilities: Dictionary, effect: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ab_id: String in abilities:
		var raw: Variant = abilities[ab_id]
		if raw is Dictionary and ability_has_effect(raw as Dictionary, effect):
			out.append({"id": ab_id, "def": (raw as Dictionary).duplicate(true)})
	return out


static func get_abilities_by_trigger(abilities: Dictionary, trigger_name: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ab_id: String in abilities:
		var raw: Variant = abilities[ab_id]
		if raw is Dictionary and str((raw as Dictionary).get("trigger", "")) == trigger_name:
			out.append({"id": ab_id, "def": (raw as Dictionary).duplicate(true)})
	return out


static func has_ability_effect(abilities: Dictionary, effect: String) -> bool:
	for ab_id: String in abilities:
		var raw: Variant = abilities[ab_id]
		if raw is Dictionary and ability_has_effect(raw as Dictionary, effect):
			return true
	return false


static func ability_has_effect(def: Dictionary, effect: String) -> bool:
	if str(def.get("effect", "")) == effect:
		return true
	var raw_list: Variant = def.get("effects", [])
	if raw_list is Array:
		for item in raw_list:
			if item is Dictionary and str((item as Dictionary).get("type", "")) == effect:
				return true
	return false


static func get_active_abilities(abilities: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ab_id: String in abilities:
		var raw: Variant = abilities[ab_id]
		if not (raw is Dictionary):
			continue
		var def := raw as Dictionary
		if str(def.get("type", "")) == "active" and str(def.get("trigger", "")) != "replaces_basic_attack":
			out.append({"id": ab_id, "def": def.duplicate(true)})
	return out
