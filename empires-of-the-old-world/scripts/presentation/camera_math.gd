class_name CameraMath
extends RefCounted
## Pure camera rules (ISOMETRIC.md §7): integer zoom levels, screen-constant pan
## speed, edge scrolling and map limits. Used by WorldCamera; tested headless.

## Integer zoom only: pixel art stays crisp at every level (no sub-1x zoom).
const ZOOM_LEVELS: Array[int] = [1, 2, 3, 4]
## Pan speed in screen pixels per second at camera_pan_speed = 1.0.
const BASE_PAN_SPEED: float = 900.0
const EDGE_MARGIN_PX: float = 6.0
## Share of the half-view that may extend past the map tips (limits empty space).
const LIMIT_INSET_FACTOR: float = 0.5


static func zoom_index_for(zoom: int) -> int:
	var index: int = ZOOM_LEVELS.find(zoom)
	return index if index >= 0 else 0


static func step_zoom_index(index: int, steps: int) -> int:
	return clampi(index + steps, 0, ZOOM_LEVELS.size() - 1)


## -1/0/1 per axis when the mouse touches a screen edge.
static func edge_direction(mouse: Vector2, viewport_size: Vector2, margin: float = EDGE_MARGIN_PX) -> Vector2:
	var direction: Vector2 = Vector2.ZERO
	if mouse.x < margin:
		direction.x = -1.0
	elif mouse.x > viewport_size.x - margin:
		direction.x = 1.0
	if mouse.y < margin:
		direction.y = -1.0
	elif mouse.y > viewport_size.y - margin:
		direction.y = 1.0
	return direction


## World-space displacement for a pan input; constant speed on screen at any zoom.
static func pan_offset(direction: Vector2, pan_speed: float, zoom: int, delta: float) -> Vector2:
	if direction == Vector2.ZERO:
		return Vector2.ZERO
	return direction.normalized() * BASE_PAN_SPEED * pan_speed * delta / maxf(zoom, 1)


## Keeps the camera centre inside the map diamond, inset so that at most about
## half of the view extends past the map tips.
static func clamp_center(center: Vector2, map_size: Vector2i, view_size_world: Vector2) -> Vector2:
	var inset: float = minf(view_size_world.y * 0.5 / IsoMath.TILE_SIZE.y * LIMIT_INSET_FACTOR,
		minf(map_size.x, map_size.y) * 0.5)
	var logic: Vector2 = IsoMath.iso_to_logic(center)
	logic = logic.clamp(Vector2(inset, inset), Vector2(map_size) - Vector2(inset, inset))
	return IsoMath.logic_to_iso(logic)


## Rounds the camera position to whole screen pixels at the given zoom.
static func snap_to_pixel(position: Vector2, zoom: int) -> Vector2:
	return (position * zoom).round() / zoom


## New centre after zooming so that the world point under `anchor_screen`
## (offset from the screen centre, in screen pixels) stays under the cursor.
static func zoom_around(center: Vector2, anchor_from_center: Vector2, old_zoom: int, new_zoom: int) -> Vector2:
	var world_anchor: Vector2 = center + anchor_from_center / old_zoom
	return world_anchor - anchor_from_center / new_zoom
