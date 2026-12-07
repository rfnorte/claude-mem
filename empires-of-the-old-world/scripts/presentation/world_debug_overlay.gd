class_name WorldDebugOverlay
extends Node2D
## Debug views of the logical map, drawn only for visible cells:
## grid (F1), cell coordinates (F2), occupied cells (F3), obstacles and
## passability (F4); navigation: unit paths (F5), cell reservations (F6) and
## connected regions (F7). Redrawn when the view, the map or a flag changes,
## and after each simulation frame while a unit-dependent flag is on.

signal flag_changed(flag: Flag, enabled: bool)

enum Flag { GRID, COORDS, OCCUPANCY, OBSTACLES, PATHS, RESERVATIONS, REGIONS }

const FLAG_ACTIONS: Dictionary[Flag, StringName] = {
	Flag.GRID: &"debug_toggle_grid",
	Flag.COORDS: &"debug_toggle_coords",
	Flag.OCCUPANCY: &"debug_toggle_occupancy",
	Flag.OBSTACLES: &"debug_toggle_obstacles",
	Flag.PATHS: &"debug_toggle_paths",
	Flag.RESERVATIONS: &"debug_toggle_reservations",
	Flag.REGIONS: &"debug_toggle_regions",
}
## Flags whose drawing changes every tick.
const DYNAMIC_FLAGS: Array[Flag] = [Flag.PATHS, Flag.RESERVATIONS]
const GRID_COLOR: Color = Color(1, 1, 1, 0.28)
const BLOCKED_TERRAIN_COLOR: Color = Color(0.85, 0.1, 0.1, 0.38)
const BLOCKED_OBJECT_COLOR: Color = Color(1.0, 0.5, 0.0, 0.42)
const UNBUILDABLE_COLOR: Color = Color(0.95, 0.85, 0.1, 0.25)
const FOOTPRINT_COLOR: Color = Color(1, 1, 1, 0.9)
## Coordinates are only drawn when few enough cells are visible to read them.
const MAX_LABELLED_CELLS: int = 2500
const LABEL_FONT_SIZE: int = 8

var _flags: Dictionary[Flag, bool] = {
	Flag.GRID: false, Flag.COORDS: false, Flag.OCCUPANCY: false, Flag.OBSTACLES: false,
	Flag.PATHS: false, Flag.RESERVATIONS: false, Flag.REGIONS: false,
}
var _world_map: WorldMap = null
var _world: World = null
var _camera: WorldCamera = null


func setup(world_map: WorldMap, camera: WorldCamera) -> void:
	_world_map = world_map
	_camera = camera
	_world = null
	queue_redraw()


## Simulation state for the navigation views (null hides them).
func set_world(world: World) -> void:
	_world = world
	queue_redraw()


## Called after the simulation advanced: redraws only if a dynamic view is on.
func on_world_changed() -> void:
	for flag: Flag in DYNAMIC_FLAGS:
		if _flags[flag]:
			queue_redraw()
			return


func _unhandled_input(event: InputEvent) -> void:
	for flag: Flag in FLAG_ACTIONS:
		if event.is_action_pressed(FLAG_ACTIONS[flag]):
			set_flag(flag, not is_flag_enabled(flag))
			get_viewport().set_input_as_handled()
			return


func set_flag(flag: Flag, enabled: bool) -> void:
	if _flags[flag] == enabled:
		return
	_flags[flag] = enabled
	queue_redraw()
	flag_changed.emit(flag, enabled)


func is_flag_enabled(flag: Flag) -> bool:
	return _flags[flag]


func any_flag_enabled() -> bool:
	return _flags.values().has(true)


## Cells drawn by the last redraw (diagnostics / tests).
func visible_cells() -> Rect2i:
	if _world_map == null or _camera == null:
		return Rect2i()
	return IsoMath.cells_in_iso_rect(_camera.get_visible_world_rect().grow(IsoMath.TILE_SIZE.x), _world_map.get_size())


func _draw() -> void:
	if _world_map == null or not any_flag_enabled():
		return
	var cells: Rect2i = visible_cells()
	if _world != null and _flags[Flag.REGIONS]:
		NavDebugDraw.draw_regions(self, _world, cells)
	if _flags[Flag.OBSTACLES]:
		_draw_passability(cells)
	if _flags[Flag.OCCUPANCY]:
		_draw_occupancy(cells)
	if _flags[Flag.GRID]:
		_draw_grid(cells)
	if _world != null and _flags[Flag.RESERVATIONS]:
		NavDebugDraw.draw_reservations(self, _world, cells)
	if _world != null and _flags[Flag.PATHS]:
		NavDebugDraw.draw_paths(self, _world)
	if _flags[Flag.COORDS] and cells.get_area() <= MAX_LABELLED_CELLS:
		_draw_coordinates(cells)


func _draw_passability(cells: Rect2i) -> void:
	for y: int in range(cells.position.y, cells.end.y):
		for x: int in range(cells.position.x, cells.end.x):
			var cell: Vector2i = Vector2i(x, y)
			if not _world_map.get_terrain(cell).walkable:
				draw_colored_polygon(IsoMath.cell_corners(cell), BLOCKED_TERRAIN_COLOR)
			elif not _world_map.is_walkable(cell):
				draw_colored_polygon(IsoMath.cell_corners(cell), BLOCKED_OBJECT_COLOR)
			elif not _world_map.is_buildable(cell):
				draw_colored_polygon(IsoMath.cell_corners(cell), UNBUILDABLE_COLOR)


func _draw_occupancy(cells: Rect2i) -> void:
	var outlined: Dictionary[int, bool] = {}
	for y: int in range(cells.position.y, cells.end.y):
		for x: int in range(cells.position.x, cells.end.x):
			var obstacle: MapObstacle = _world_map.get_obstacle_at(Vector2i(x, y))
			if obstacle == null:
				continue
			draw_colored_polygon(IsoMath.cell_corners(Vector2i(x, y)), _occupant_color(obstacle.id))
			if not outlined.has(obstacle.id):
				outlined[obstacle.id] = true
				var corners: PackedVector2Array = IsoMath.footprint_corners(obstacle.origin, obstacle.get_footprint())
				corners.append(corners[0])
				draw_polyline(corners, FOOTPRINT_COLOR, 1.0)


func _draw_grid(cells: Rect2i) -> void:
	for x: int in range(cells.position.x, cells.end.x + 1):
		draw_line(IsoMath.logic_to_iso(Vector2(x, cells.position.y)), IsoMath.logic_to_iso(Vector2(x, cells.end.y)), GRID_COLOR)
	for y: int in range(cells.position.y, cells.end.y + 1):
		draw_line(IsoMath.logic_to_iso(Vector2(cells.position.x, y)), IsoMath.logic_to_iso(Vector2(cells.end.x, y)), GRID_COLOR)


func _draw_coordinates(cells: Rect2i) -> void:
	var font: Font = ThemeDB.fallback_font
	for y: int in range(cells.position.y, cells.end.y):
		for x: int in range(cells.position.x, cells.end.x):
			var text: String = "%d,%d" % [x, y]
			var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE).x
			var at: Vector2 = IsoMath.cell_to_iso(Vector2i(x, y)) + Vector2(-width * 0.5, 3)
			draw_string(font, at + Vector2.ONE, text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, Color(0, 0, 0, 0.8))
			draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, Color.WHITE)


## Distinct, stable colour per occupant id (golden-ratio hue spacing).
static func _occupant_color(occupant_id: int) -> Color:
	return Color.from_hsv(fmod(occupant_id * 0.618034, 1.0), 0.75, 1.0, 0.5)
