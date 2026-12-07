class_name MapObjectView
extends RefCounted
## Builds the y-sorted nodes of a map object (obstacle, building stage or terrain decoration).
## 1x1 objects: one Sprite2D at the feet (cell centre). Multi-cell objects: a
## y-sorted Node2D with one Sprite2D per vertical slice (DepthSort, ADR-008).
## All positions are in world (iso) pixels; the caller adds the node to a
## y_sort_enabled container.


static func create(object_id: StringName, origin: Vector2i, texture: Texture2D) -> Node2D:
	return create_frame(object_id, origin, ObjectVisuals.footprint(object_id),
		ObjectVisuals.frame(object_id, ObjectVisuals.variant_for(object_id, origin)), ObjectVisuals.anchor(object_id), texture)


## Same for any atlas frame whose `anchor` pixel sits on the footprint's top vertex (buildings).
static func create_frame(object_id: StringName, origin: Vector2i, object_footprint: Vector2i, frame: Rect2i,
		anchor: Vector2i, texture: Texture2D) -> Node2D:
	var top_vertex: Vector2 = IsoMath.footprint_corners(origin, object_footprint)[0]
	var frame_top_left: Vector2 = top_vertex - Vector2(anchor)
	if not DepthSort.needs_slicing(object_footprint):
		var feet: Vector2 = IsoMath.cell_to_iso(origin)
		var sprite: Sprite2D = _sprite(texture, Rect2(frame), feet, frame_top_left - feet)
		sprite.name = "%s_%d_%d" % [object_id.get_slice(".", 1), origin.x, origin.y]
		return sprite
	var root: Node2D = Node2D.new()
	root.name = "%s_%d_%d" % [object_id.get_slice(".", 1), origin.x, origin.y]
	root.y_sort_enabled = true
	for index: int in DepthSort.slice_count(object_footprint):
		var left: float = DepthSort.slice_left_x(origin, object_footprint, index)
		var sort_y: float = DepthSort.slice_sort_y(origin, object_footprint, index)
		var region: Rect2 = Rect2(frame.position.x + index * DepthSort.SLICE_WIDTH, frame.position.y,
			DepthSort.SLICE_WIDTH, frame.size.y)
		var slice_position: Vector2 = Vector2(left, sort_y)
		root.add_child(_sprite(texture, region, slice_position, Vector2(0.0, frame_top_left.y - sort_y)))
	return root


static func _sprite(texture: Texture2D, region: Rect2, at: Vector2, draw_offset: Vector2) -> Sprite2D:
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.region_enabled = true
	sprite.region_rect = region
	sprite.position = at
	sprite.offset = draw_offset
	return sprite
