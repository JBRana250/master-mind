extends Node
## Autoload "GameData". Loads and validates the JSON files at startup.
## Data is exposed only when every file passes; check is_loaded first.
## Getters return copies, so callers cannot change the shared definitions.

const DataValidator := preload("res://data/data_validator.gd")
const FILES: Dictionary = {
	"troops": "res://data/troops.json",
	"star_tiers": "res://data/star_tiers.json",
	"synergies": "res://data/synergies.json",
	"shop_odds": "res://data/shop_odds.json",
	"stages": "res://data/stages.json",
}

var is_loaded := false
var errors: PackedStringArray = []
var _data: Dictionary = {}


func _ready() -> void:
	load_all()

func load_all() -> bool:
	is_loaded = false
	errors = PackedStringArray()
	_data = {}
	var parsed := {}
	for key: String in FILES:
		var root: Variant = _read_json(FILES[key])
		if root != null:
			parsed[key] = root
	if errors.is_empty():
		errors = DataValidator.validate(parsed)
	if not errors.is_empty():
		for error in errors:
			push_error("GameData: " + error)
		return false
	_data = parsed
	is_loaded = true
	print("GameData: loaded and validated %d files." % FILES.size())
	return true


func get_troop(id: String) -> Dictionary:
	return _find("troops", "troops", "id", id)


func get_troops() -> Array:
	return _entries("troops", "troops")


func get_star_tier(star: int) -> Dictionary:
	return _find("star_tiers", "tiers", "star", star)


func get_merge_count() -> int:
	return int(_data.get("star_tiers", {}).get("merge_count", 0))


func get_synergy(id: String) -> Dictionary:
	return _find("synergies", "synergies", "id", id)


func get_synergies() -> Array:
	return _entries("synergies", "synergies")



func get_shop_config() -> Dictionary:
	return _data.get("shop_odds", {}).duplicate(true)


func get_board_size() -> Vector2i:
	var board: Dictionary = _data.get("stages", {}).get("board", {})
	return Vector2i(int(board.get("width", 0)), int(board.get("height", 0)))


func get_stage(id: String) -> Dictionary:
	return _find("stages", "stages", "id", id)


func get_stages() -> Array:
	return _entries("stages", "stages")


func _entries(file_key: String, list_key: String) -> Array:
	return _data.get(file_key, {}).get(list_key, []).duplicate(true)


func _find(file_key: String, list_key: String, field: String, value: Variant) -> Dictionary:
	for entry: Dictionary in _entries(file_key, list_key):
		if entry[field] == value:
			return entry
	return {}


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		errors.append("%s: file not found" % path)
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		errors.append("%s line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	return json.data
