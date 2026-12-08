class_name Minimap
extends Control
## Isometric minimap (GDD §13, F8): the map as a diamond like the world view,
## terrain and resources from their defs' map_color (one pixel per cell, drawn
## once; a felled tree or a new carcass repaints only its cells, uploaded at most
## once a frame), buildings and units in team colours, the camera's
## view as a rectangle and short pings (attacks, completed buildings). Left click
## or drag moves the camera there (jump_requested, in world iso pixels).
## There is no fog of war yet: everything is shown.

signal jump_requested(world_position: Vector2)

const PING_SECONDS: float = 2.5
const PING_RADIUS: float = 9.0
const UNIT_SIZE: float = 2.5
const CAMERA_COLOUR: Color = Color(1.0, 0.95, 0.8)
const BACKGROUND: Color = Color(0.05, 0.04, 0.03)

var _world: World = null
var _camera: WorldCamera = null
var _terrain: ImageTexture = null
var _image: Image = null
var _map_size: Vector2i = Vector2i.ONE
var _transform: Transform2D = Transform2D.IDENTITY
var _camera_rect: Rect2 = Rect2()
## The terrain image changed since the texture was last uploaded.
var _dirty: bool = false
var _map: WorldMap = null
## Each ping: [logic position, colour, seconds left].
var _pings: Array[Array] = []
var _dragging: bool = false


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func set_world(world: World, camera: WorldCamera = null) -> void:
	_watch_map(world.map if world != null else null)
	_world = world
	_camera = camera
	_pings.clear()
	_map_size = world.map.get_size() if world != null else Vector2i.ONE
	_rebuild_terrain()
	_update_transform()
	queue_redraw()


## Redraws the whole terrain picture (e.g. after the map was regenerated in place).
func mark_dirty() -> void:
	_rebuild_terrain()


func ping(cell: Vector2i, colour: Color) -> void:
	_pings.append([Vector2(cell) + Vector2(0.5, 0.5), colour, PING_SECONDS])
	queue_redraw()


## Whether the terrain picture has been drawn (a world is set).
func has_terrain() -> bool:
	return _terrain != null


## Colour shown for `cell` in the terrain picture (tests).
func get_cell_colour(cell: Vector2i) -> Color:
	return _image.get_pixelv(cell) if _image != null else Color.BLACK


func ping_count() -> int:
	return _pings.size()


## Minimap-local point of a logic (cell-unit) position, and back.
func logic_to_local(logic: Vector2) -> Vector2:
	return _transform * logic


func local_to_logic(local: Vector2) -> Vector2:
	return _transform.affine_inverse() * local


func _process(delta: float) -> void:
	if _world == null:
		return
	if _dirty and _terrain != null:
		_terrain.update(_image)
		_dirty = false
	var view: Rect2 = _camera.get_visible_world_rect() if _camera != null else Rect2()
	var changed: bool = view != _camera_rect or not _pings.is_empty()
	_camera_rect = view
	for index: int in range(_pings.size() - 1, -1, -1):
		var left: float = _pings[index][2]
		_pings[index][2] = left - delta
		if left - delta <= 0.0:
			_pings.remove_at(index)
	if changed:
		queue_redraw()


## Units move: the session calls this a few times per second.
func refresh() -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	if _world == null or _terrain == null:
		return
	draw_set_transform_matrix(_transform)
	draw_texture(_terrain, Vector2.ZERO)
	for building: Building in _world.get_buildings():
		draw_rect(Rect2(building.origin, building.def.footprint), TeamColours.colour_of(building.owner))
	for entity: Entity in _world.get_entities():
		if entity.owner > 0:
			draw_rect(Rect2(entity.position - Vector2.ONE * UNIT_SIZE * 0.5, Vector2.ONE * UNIT_SIZE),
				TeamColours.colour_of(entity.owner).lightened(0.25))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	_draw_camera()
	for item: Array in _pings:
		var logic: Vector2 = item[0]
		var at: Vector2 = logic_to_local(logic)
		var colour: Color = item[1]
		var left: float = item[2]
		var grown: float = 1.0 - fmod(left, 1.0)
		draw_arc(at, 2.0 + PING_RADIUS * grown, 0.0, TAU, 16, Color(colour, minf(1.0, left)), 1.0)


func _draw_camera() -> void:
	if _camera_rect.size == Vector2.ZERO:
		return
	var corners: PackedVector2Array = []
	for point: Vector2 in [_camera_rect.position, Vector2(_camera_rect.end.x, _camera_rect.position.y),
			_camera_rect.end, Vector2(_camera_rect.position.x, _camera_rect.end.y), _camera_rect.position]:
		corners.append(logic_to_local(IsoMath.iso_to_logic(point)).round())
	draw_polyline(corners, CAMERA_COLOUR, 1.0)


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		_dragging = button.pressed
		if button.pressed:
			_jump_to(button.position)
		accept_event()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _dragging:
		_jump_to(motion.position)
		accept_event()


func _jump_to(local: Vector2) -> void:
	var logic: Vector2 = local_to_logic(local).clamp(Vector2.ZERO, Vector2(_map_size))
	jump_requested.emit(IsoMath.logic_to_iso(logic))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_transform()
		queue_redraw()


## The diamond fills the control: cell (x, y) at origin + x·(a, a/2) + y·(−a, a/2).
func _update_transform() -> void:
	var cells: float = float(_map_size.x + _map_size.y)
	var step: float = minf(size.x / cells, 2.0 * size.y / cells)
	var drawn: Vector2 = Vector2(cells * step, cells * step * 0.5)
	var origin: Vector2 = Vector2((size.x - drawn.x) * 0.5 + _map_size.y * step, (size.y - drawn.y) * 0.5)
	_transform = Transform2D(Vector2(step, step * 0.5), Vector2(-step, step * 0.5), origin.round())


func _rebuild_terrain() -> void:
	_dirty = false
	if _world == null:
		_terrain = null
		return
	var map: WorldMap = _world.map
	if _image == null or _image.get_size() != _map_size:
		_image = Image.create_empty(_map_size.x, _map_size.y, false, Image.FORMAT_RGB8)
	for y: int in _map_size.y:
		for x: int in _map_size.x:
			_image.set_pixel(x, y, map.get_terrain(Vector2i(x, y)).map_color)
	for obstacle: MapObstacle in map.get_obstacles():
		if obstacle.def is BuildingDef:  # drawn over the terrain in team colours
			continue
		for cell: Vector2i in MapObstacle.footprint_cells(obstacle.origin, obstacle.def.footprint):
			if map.in_bounds(cell):
				_image.set_pixelv(cell, obstacle.def.map_color)
	if _terrain == null or _terrain.get_size() != Vector2(_map_size):
		_terrain = ImageTexture.create_from_image(_image)
	else:
		_terrain.update(_image)


func _watch_map(map: WorldMap) -> void:
	if _map != null and _map.obstacle_removed.is_connected(_paint_obstacle):
		_map.obstacle_added.disconnect(_paint_obstacle)
		_map.obstacle_removed.disconnect(_paint_obstacle)
		_map.terrain_changed.disconnect(_paint_cell)
	_map = map
	if _map != null:
		_map.obstacle_added.connect(_paint_obstacle)
		_map.obstacle_removed.connect(_paint_obstacle)
		_map.terrain_changed.connect(_paint_cell)


## An object appeared or went away: repaint just its cells.
func _paint_obstacle(obstacle: MapObstacle) -> void:
	if obstacle.def is BuildingDef:
		return
	for cell: Vector2i in MapObstacle.footprint_cells(obstacle.origin, obstacle.def.footprint):
		_paint_cell(cell)


func _paint_cell(cell: Vector2i) -> void:
	if _image == null or not _map.in_bounds(cell) or cell.x >= _image.get_width() or cell.y >= _image.get_height():
		return
	var occupant: MapObstacle = _map.get_obstacle_at(cell)
	var shown: bool = occupant != null and not occupant.def is BuildingDef
	_image.set_pixelv(cell, occupant.def.map_color if shown else _map.get_terrain(cell).map_color)
	_dirty = true
