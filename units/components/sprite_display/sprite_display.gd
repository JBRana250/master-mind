@tool
class_name UnitSpriteDisplay
extends Node3D
## Billboarded 2D sprite presentation component for 3D top-down chess units.

const PLAYER_TINT := Color(0.95, 0.98, 1.0, 1.0)
const ENEMY_TINT := Color(0.86, 0.34, 0.38, 1.0)
const HIT_FLASH_COLOR := Color(1.0, 1.0, 1.0, 1.0)

@export var sprite_texture: Texture2D:
	set(value):
		sprite_texture = value
		if is_node_ready() and _sprite != null:
			_sprite.texture = sprite_texture

@export var pixel_size: float = 0.0044:
	set(value):
		pixel_size = value
		if is_node_ready() and _sprite != null:
			_sprite.pixel_size = pixel_size

@export var base_height_offset: float = 0.56:
	set(value):
		base_height_offset = value
		_update_sprite_position()

var _offset_y: float = 0.0
var _current_tint: Color = PLAYER_TINT
var _flash_tween: Tween

@onready var _sprite: Sprite3D = $Sprite3D
@onready var _star_label: Label3D = $StarLabel
@onready var _hp_label: Label3D = get_node_or_null(^"HpLabel") as Label3D
@onready var _shadow_disc: MeshInstance3D = $ShadowDisc


func _ready() -> void:
	if _sprite != null:
		_sprite.texture = sprite_texture
		_sprite.pixel_size = pixel_size
		_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		_sprite.modulate = _current_tint
	_update_sprite_position()


func set_team_visual(is_player: bool) -> void:
	_current_tint = PLAYER_TINT if is_player else ENEMY_TINT
	if _sprite != null:
		_sprite.modulate = _current_tint


func set_star_level(star: int) -> void:
	if _star_label == null:
		return
	var clamped := clampi(star, 1, 3)
	_star_label.text = "★".repeat(clamped)
	match clamped:
		2:
			_star_label.modulate = Color(0.75, 0.88, 1.0, 1.0)
		3:
			_star_label.modulate = Color(1.0, 0.84, 0.25, 1.0)
		_:
			_star_label.modulate = Color(0.95, 0.95, 0.95, 0.92)


func set_hp_display(current_hp: int, max_hp_value: int) -> void:
	if _hp_label == null:
		return
	var safe_max := maxi(1, max_hp_value)
	var ratio := clampf(float(current_hp) / float(safe_max), 0.0, 1.0)
	_hp_label.text = "%d/%d" % [current_hp, safe_max]
	if ratio > 0.6:
		_hp_label.modulate = Color(0.68, 0.98, 0.72, 0.96)
	elif ratio > 0.3:
		_hp_label.modulate = Color(0.99, 0.86, 0.38, 0.96)
	else:
		_hp_label.modulate = Color(0.98, 0.42, 0.42, 0.98)


func set_offset_y(offset: float) -> void:
	_offset_y = offset
	_update_sprite_position()


func play_hit_flash(duration: float = 0.14) -> void:
	if _sprite == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_sprite.modulate = HIT_FLASH_COLOR
	_flash_tween = create_tween()
	_flash_tween.tween_property(_sprite, "modulate", _current_tint, duration)


func _update_sprite_position() -> void:
	if _sprite != null:
		_sprite.position.y = base_height_offset + _offset_y
	if _star_label != null:
		_star_label.position.y = base_height_offset + 0.62 + _offset_y
	if _hp_label != null:
		_hp_label.position.y = base_height_offset + 0.44 + _offset_y
	if _shadow_disc != null:
		var lift: float = max(0.0, _offset_y)
		var shadow_scale: float = clampf(1.0 - lift * 1.4, 0.65, 1.0)
		_shadow_disc.scale = Vector3(shadow_scale, 1.0, shadow_scale)

