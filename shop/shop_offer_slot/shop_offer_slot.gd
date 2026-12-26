class_name ShopOfferSlot
extends MeshInstance3D
## Authored 3D shop offer pedestal on the right-side merchant rack extension.
## Displays a billboarded troop sprite, name, cost, and stats, and receives raycast clicks.

signal buy_pressed(slot_index: int)

const BASE_COLOR := Color(0.22, 0.2, 0.19, 1.0)
const SOLD_COLOR := Color(0.13, 0.13, 0.14, 1.0)
const HOVER_COLOR := Color(1.0, 0.84, 0.34, 0.92)
const UNAFFORDABLE_MODULATE := Color(0.62, 0.62, 0.68, 0.82)

@export var slot_index: int = 0

@export_group("Scene References")
@export var troop_sprite: Sprite3D
@export var name_label: Label3D
@export var cost_label: Label3D
@export var stats_label: Label3D
@export var hover_frame: Node3D
@export var click_body: StaticBody3D

var _troop_def: Dictionary = {}
var _purchased: bool = false
var _is_hovered: bool = false
var _base_mat: StandardMaterial3D
var _hover_mat: StandardMaterial3D


func _ready() -> void:
	_resolve_fallback_nodes()
	_ensure_materials()
	if click_body != null:
		click_body.set_meta(&"shop_slot", self)
	if troop_sprite != null:
		troop_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	clear_offer()


func set_hovered(hovered: bool) -> void:
	_is_hovered = hovered
	if hover_frame != null:
		hover_frame.visible = hovered and not _purchased and not _troop_def.is_empty()


func activate() -> void:
	if _purchased or _troop_def.is_empty():
		return
	buy_pressed.emit(slot_index)


func set_offer(troop_def: Dictionary, current_gold: int) -> void:
	_resolve_fallback_nodes()
	_ensure_materials()
	if troop_def.is_empty():
		clear_offer()
		return
	_troop_def = troop_def.duplicate(true)
	_purchased = false

	var troop_id := str(_troop_def.get("id", ""))
	var display_name := str(_troop_def.get("name", troop_id.capitalize()))
	var cost := int(_troop_def.get("cost", 1))
	var stats: Dictionary = _troop_def.get("stats", {})

	if _base_mat != null:
		_base_mat.albedo_color = BASE_COLOR
	if troop_sprite != null:
		troop_sprite.texture = UnitFactory.get_sprite_texture(troop_id)
		troop_sprite.visible = true
	if name_label != null:
		name_label.text = display_name
	if cost_label != null:
		cost_label.text = "%dg" % cost
	if stats_label != null:
		stats_label.text = "HP%d · A%d" % [int(stats.get("hp", 0)), int(stats.get("attack", 0))]
	update_affordability(current_gold)


func mark_purchased() -> void:
	_purchased = true
	_troop_def = {}
	if _base_mat != null:
		_base_mat.albedo_color = SOLD_COLOR
	if troop_sprite != null:
		troop_sprite.visible = false
	if name_label != null:
		name_label.text = "SOLD"
		name_label.modulate = Color(0.55, 0.58, 0.65, 0.72)
	if cost_label != null:
		cost_label.text = ""
	if stats_label != null:
		stats_label.text = ""
	set_hovered(false)


func clear_offer() -> void:
	_troop_def = {}
	_purchased = false
	if _base_mat != null:
		_base_mat.albedo_color = SOLD_COLOR
	if troop_sprite != null:
		troop_sprite.texture = null
		troop_sprite.visible = false
	if name_label != null:
		name_label.text = "EMPTY"
		name_label.modulate = Color(0.55, 0.58, 0.65, 0.72)
	if cost_label != null:
		cost_label.text = ""
	if stats_label != null:
		stats_label.text = ""
	set_hovered(false)


func update_affordability(current_gold: int) -> void:
	if _purchased or _troop_def.is_empty():
		return
	var cost := int(_troop_def.get("cost", 1))
	var affordable := current_gold >= cost
	if troop_sprite != null:
		troop_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0) if affordable else UNAFFORDABLE_MODULATE
	if name_label != null:
		name_label.modulate = Color(0.95, 0.96, 0.99, 1.0) if affordable else UNAFFORDABLE_MODULATE
	if cost_label != null:
		cost_label.modulate = Color(1.0, 0.82, 0.24, 1.0) if affordable else Color(0.95, 0.42, 0.42, 0.9)
	if stats_label != null:
		stats_label.modulate = Color(0.76, 0.84, 0.94, 0.92) if affordable else UNAFFORDABLE_MODULATE


func _ensure_materials() -> void:
	if _base_mat == null:
		_base_mat = StandardMaterial3D.new()
		_base_mat.roughness = 0.68
		_base_mat.metallic = 0.1
		material_override = _base_mat
	if _hover_mat == null and hover_frame != null:
		_hover_mat = StandardMaterial3D.new()
		_hover_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_hover_mat.albedo_color = HOVER_COLOR
		for child in hover_frame.get_children():
			if child is MeshInstance3D:
				(child as MeshInstance3D).material_override = _hover_mat


func _resolve_fallback_nodes() -> void:
	if troop_sprite == null:
		troop_sprite = get_node_or_null(^"TroopSprite") as Sprite3D
	if name_label == null:
		name_label = get_node_or_null(^"NameLabel") as Label3D
	if cost_label == null:
		cost_label = get_node_or_null(^"CostLabel") as Label3D
	if stats_label == null:
		stats_label = get_node_or_null(^"StatsLabel") as Label3D
	if hover_frame == null:
		hover_frame = get_node_or_null(^"HoverFrame") as Node3D
	if click_body == null:
		click_body = get_node_or_null(^"ClickBody") as StaticBody3D
