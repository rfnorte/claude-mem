class_name CellHighlight
extends Node2D
## Outlines the hovered cell and the selected cell (or the whole footprint of
## the object occupying them).

const HOVER_COLOR: Color = Color(1, 1, 1, 0.85)
const SELECTED_COLOR: Color = Color(1.0, 0.82, 0.25, 1.0)
const NO_CELL: Vector2i = Vector2i(-1, -1)

var _world_map: WorldMap = null
var _hovered: Vector2i = NO_CELL
var _selected: Vector2i = NO_CELL


func setup(world_map: WorldMap) -> void:
	_world_map = world_map
	_hovered = NO_CELL
	_selected = NO_CELL
	queue_redraw()


func set_hovered(cell: Vector2i) -> void:
	if cell != _hovered:
		_hovered = cell
		queue_redraw()


func set_selected(cell: Vector2i) -> void:
	if cell != _selected:
		_selected = cell
		queue_redraw()


func _draw() -> void:
	if _world_map == null:
		return
	if _world_map.in_bounds(_hovered) and _hovered != _selected:
		_outline(_hovered, HOVER_COLOR, 1.0)
	if _world_map.in_bounds(_selected):
		_outline(_selected, SELECTED_COLOR, 2.0)


func _outline(cell: Vector2i, color: Color, width: float) -> void:
	var obstacle: MapObstacle = _world_map.get_obstacle_at(cell)
	var corners: PackedVector2Array = IsoMath.cell_corners(cell) if obstacle == null \
		else IsoMath.footprint_corners(obstacle.origin, obstacle.get_footprint())
	corners.append(corners[0])
	draw_polyline(corners, color, width)
