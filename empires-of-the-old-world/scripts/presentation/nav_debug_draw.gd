class_name NavDebugDraw
extends RefCounted
## Navigation debug drawings (NAVIGATION.md §8) used by WorldDebugOverlay:
## unit paths (F5), cell reservations (F6) and connected regions (F7).

const PATH_COLOR: Color = Color(1.0, 1.0, 0.3, 0.75)
const WAITING_COLOR: Color = Color(1.0, 0.45, 0.1, 0.9)
const OCCUPIED_COLOR: Color = Color(0.2, 0.55, 1.0, 0.35)
const DESTINATION_COLOR: Color = Color(1.0, 0.85, 0.2, 0.9)
## Paths of at most this many units are drawn (readability and cost).
const MAX_PATHS: int = 400


static func draw_paths(canvas: CanvasItem, world: World) -> void:
	var drawn: int = 0
	for entity: Entity in world.get_entities():
		var loco: Locomotion = entity.locomotion
		if loco.path.is_empty() and not loco.stepping:
			continue
		var points: PackedVector2Array = [IsoMath.logic_to_iso(entity.position)]
		if loco.stepping:
			points.append(IsoMath.cell_to_iso(loco.step_to))
		for cell: Vector2i in loco.path:
			points.append(IsoMath.cell_to_iso(cell))
		var colour: Color = WAITING_COLOR if loco.status == Locomotion.Status.WAITING else PATH_COLOR
		if points.size() >= 2:
			canvas.draw_polyline(points, colour, 1.0)
		canvas.draw_circle(points[points.size() - 1], 2.0, colour)
		drawn += 1
		if drawn >= MAX_PATHS:
			return


static func draw_reservations(canvas: CanvasItem, world: World, cells: Rect2i) -> void:
	for y: int in range(cells.position.y, cells.end.y):
		for x: int in range(cells.position.x, cells.end.x):
			var cell: Vector2i = Vector2i(x, y)
			if world.occupancy.occupant(cell) != UnitOccupancy.NONE:
				canvas.draw_colored_polygon(IsoMath.cell_corners(cell), OCCUPIED_COLOR)
			if world.occupancy.destination_owner(cell) != UnitOccupancy.NONE:
				var corners: PackedVector2Array = IsoMath.cell_corners(cell)
				corners.append(corners[0])
				canvas.draw_polyline(corners, DESTINATION_COLOR, 1.0)


static func draw_regions(canvas: CanvasItem, world: World, cells: Rect2i) -> void:
	for y: int in range(cells.position.y, cells.end.y):
		for x: int in range(cells.position.x, cells.end.x):
			var region: int = world.regions.region_of(Vector2i(x, y))
			if region != RegionMap.NO_REGION:
				canvas.draw_colored_polygon(IsoMath.cell_corners(Vector2i(x, y)), region_color(region))


static func region_color(region: int) -> Color:
	return Color.from_hsv(fmod(region * 0.381966, 1.0), 0.6, 0.95, 0.28)
