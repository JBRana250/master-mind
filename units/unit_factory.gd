class_name UnitFactory
extends RefCounted
## Instantiates authored troop scenes (pawn, knight, bishop, rook, king, queen) by troop_id.

const SCENE_PATHS: Dictionary = {
	"pawn": "res://units/pawn/pawn.tscn",
	"knight": "res://units/knight/knight.tscn",
	"bishop": "res://units/bishop/bishop.tscn",
	"rook": "res://units/rook/rook.tscn",
	"king": "res://units/king/king.tscn",
	"queen": "res://units/queen/queen.tscn",
}

const SPRITE_PATHS: Dictionary = {
	"pawn": "res://assets/troops/pawn/pawn.svg",
	"knight": "res://assets/troops/knight/knight.svg",
	"bishop": "res://assets/troops/bishop/bishop.svg",
	"rook": "res://assets/troops/rook/rook.svg",
	"king": "res://assets/troops/king/king.svg",
	"queen": "res://assets/troops/queen/queen.svg",
}

static var _next_id: int = 1


static func create_unit(
	troop_id: String,
	team: UnitGridPosition.Team = UnitGridPosition.Team.PLAYER,
	star: int = 1
) -> BaseUnit:
	var scene_path: String = SCENE_PATHS.get(troop_id, "")
	if scene_path.is_empty():
		push_error("UnitFactory: unknown troop_id '%s'." % troop_id)
		return null

	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_error("UnitFactory: failed to load scene '%s'." % scene_path)
		return null

	var unit := packed.instantiate() as BaseUnit
	if unit == null:
		push_error("UnitFactory: scene '%s' root is not BaseUnit." % scene_path)
		return null

	unit.name = "%s_%s_%d" % [
		"Player" if team == UnitGridPosition.Team.PLAYER else "Enemy",
		troop_id.capitalize(),
		_next_id,
	]
	_next_id += 1
	unit.troop_id = troop_id
	unit.team = team
	unit.star = clampi(star, 1, 3)
	return unit


static func get_sprite_texture(troop_id: String) -> Texture2D:
	var path: String = SPRITE_PATHS.get(troop_id, "")
	if path.is_empty():
		return null
	return load(path) as Texture2D
