class_name BoardRaycaster
extends RefCounted
## Pure 3D physics raycasting helper translating screen coordinates into semantic board/bench/shop hits.

const TILE_COLLISION_MASK := 2
const RAY_LENGTH := 100.0


static func raycast_target(camera: Camera3D, screen_pos: Vector2) -> Dictionary:
	if camera == null or not camera.is_inside_tree():
		return {}
	var origin := camera.project_ray_origin(screen_pos)
	var direction := camera.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * RAY_LENGTH, TILE_COLLISION_MASK)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var result := camera.get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		return {}
	var collider: Object = result.get("collider")
	if collider == null:
		return {}
	if collider.has_meta(&"board_tile"):
		var tile_node := collider.get_meta(&"board_tile") as BoardTile
		if tile_node != null:
			return {"kind": "tile", "tile": tile_node.grid_pos}
	if collider.has_meta(&"bench_slot"):
		var bench_node := collider.get_meta(&"bench_slot") as BenchSlot
		if bench_node != null:
			return {"kind": "bench", "index": bench_node.slot_index}
	if collider.has_meta(&"shop_slot"):
		var shop_node := collider.get_meta(&"shop_slot") as ShopOfferSlot
		if shop_node != null:
			return {"kind": "shop", "index": shop_node.slot_index}
	if collider.has_meta(&"shop_action"):
		return {"kind": "shop_action", "action": collider.get_meta(&"shop_action")}
	return {}
