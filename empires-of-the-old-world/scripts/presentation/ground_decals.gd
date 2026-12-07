class_name GroundDecals
extends Node2D
## Everything drawn flat on the ground under the units, in one _draw:
## unit shadows (45% alpha, ART_GUIDELINES §4.2), selection rings, the outline
## of the selected building, move-order markers and the selection drag box. Sits between the terrain and the
## y-sorted entities, so it never covers a sprite.

const SHADOW_COLOR: Color = Color(0.0, 0.0, 0.0, 0.45)
const SHADOW_RADIUS: Vector2 = Vector2(9.0, 4.5)
const RING_COLOR: Color = Color(0.45, 1.0, 0.45, 0.95)
const RING_RADIUS: Vector2 = Vector2(12.0, 6.0)
const MARKER_COLOR: Color = Color(1.0, 0.85, 0.25, 1.0)
const MARKER_SECONDS: float = 0.8
const BOX_FILL: Color = Color(0.45, 1.0, 0.45, 0.12)
const BOX_LINE: Color = Color(0.45, 1.0, 0.45, 0.9)
const ELLIPSE_POINTS: int = 16

var _feet: Dictionary[int, Vector2] = {}
var _world: World = null
var _selected_building: int = 0
var _selected: PackedInt32Array = PackedInt32Array()
## Each marker: Vector3(world x, world y, remaining seconds).
var _markers: Array[Vector3] = []
var _drag_rect: Rect2 = Rect2()
var _shadow: PackedVector2Array = _ellipse(SHADOW_RADIUS)
var _ring: PackedVector2Array = _ellipse(RING_RADIUS)


## Shared feet positions (world pixels) owned by the UnitLayer.
func set_feet_source(feet: Dictionary[int, Vector2]) -> void:
	_feet = feet
	queue_redraw()


func set_world(world: World) -> void:
	_world = world
	_selected_building = 0
	queue_redraw()


## Building whose footprint is outlined (0 = none).
func set_selected_building(building_id: int) -> void:
	_selected_building = building_id
	queue_redraw()


func get_selected_building() -> int:
	return _selected_building


func set_selected(unit_ids: PackedInt32Array) -> void:
	_selected = unit_ids
	queue_redraw()


func add_order_marker(world_position: Vector2) -> void:
	_markers.append(Vector3(world_position.x, world_position.y, MARKER_SECONDS))
	queue_redraw()


## Drag box in world pixels; an empty rect hides it.
func set_drag_rect(world_rect: Rect2) -> void:
	_drag_rect = world_rect
	queue_redraw()


func marker_count() -> int:
	return _markers.size()


## Ages the order markers; called once per frame by the UnitLayer.
func advance(delta: float) -> void:
	for index: int in range(_markers.size() - 1, -1, -1):
		var marker: Vector3 = _markers[index]
		marker.z -= delta
		if marker.z <= 0.0:
			_markers.remove_at(index)
		else:
			_markers[index] = marker
	queue_redraw()


func _draw() -> void:
	for unit_id: int in _feet:
		draw_set_transform(_feet[unit_id])
		draw_colored_polygon(_shadow, SHADOW_COLOR)
	for unit_id: int in _selected:
		if _feet.has(unit_id):
			draw_set_transform(_feet[unit_id])
			draw_polyline(_ring, RING_COLOR, 1.0)
	_draw_building_outline()
	for marker: Vector3 in _markers:
		var scale_factor: float = 0.5 + marker.z / MARKER_SECONDS
		draw_set_transform(Vector2(marker.x, marker.y), 0.0, Vector2(scale_factor, scale_factor))
		draw_polyline(_ring, Color(MARKER_COLOR, marker.z / MARKER_SECONDS), 1.5)
	draw_set_transform(Vector2.ZERO)
	if _drag_rect.has_area():
		draw_rect(_drag_rect, BOX_FILL)
		draw_rect(_drag_rect, BOX_LINE, false, 1.0)


func _draw_building_outline() -> void:
	var building: Building = _world.get_building(_selected_building) if _world != null and _selected_building != 0 else null
	if building == null:
		return
	draw_set_transform(Vector2.ZERO)
	var corners: PackedVector2Array = IsoMath.footprint_corners(building.origin, building.def.footprint)
	corners.append(corners[0])
	draw_polyline(corners, RING_COLOR, 1.0)


static func _ellipse(radius: Vector2) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in ELLIPSE_POINTS + 1:
		var angle: float = TAU * index / ELLIPSE_POINTS
		points.append(Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	return points
