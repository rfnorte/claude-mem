class_name WorldView
extends Node2D
## Visual representation of a WorldMap (ISOMETRIC.md §4): terrain TileMapLayer,
## ground decals (shadows, selection rings), y-sorted entity layer (obstacles,
## terrain decoration, units), debug overlay, cell highlight and the camera.
## Reacts to WorldMap / World signals; never changes the simulation.

const OBJECTS_TEXTURE: Texture2D = preload("res://assets/placeholders/objects.png")

var _world_map: WorldMap = null
var _obstacle_nodes: Dictionary[int, Node2D] = {}
var _decor_nodes: Dictionary[Vector2i, Node2D] = {}

@onready var _terrain_layer: TileMapLayer = %TerrainLayer
@onready var _decals: GroundDecals = %GroundDecals
@onready var _entities: Node2D = %Entities
@onready var _units: UnitLayer = %UnitLayer
@onready var _debug_overlay: WorldDebugOverlay = %DebugOverlay
@onready var _highlight: CellHighlight = %CellHighlight
@onready var _camera: WorldCamera = %WorldCamera


func _ready() -> void:
	_terrain_layer.position = IsoMath.TILEMAP_LAYER_OFFSET
	_camera.view_changed.connect(_debug_overlay.queue_redraw)


## (Re)builds every visual from `world_map` and frames the camera on it.
func build(world_map: WorldMap) -> void:
	_disconnect_map()
	_units.unbind()
	_decals.set_selected(PackedInt32Array())
	_world_map = world_map
	_terrain_layer.clear()
	for node: Node2D in _obstacle_nodes.values():
		node.free()
	for node: Node2D in _decor_nodes.values():
		node.free()
	_obstacle_nodes.clear()
	_decor_nodes.clear()
	var size: Vector2i = world_map.get_size()
	for y: int in size.y:
		for x: int in size.x:
			_refresh_cell(Vector2i(x, y))
	for obstacle: MapObstacle in world_map.get_obstacles():
		_on_obstacle_added(obstacle)
	world_map.obstacle_added.connect(_on_obstacle_added)
	world_map.obstacle_removed.connect(_on_obstacle_removed)
	world_map.terrain_changed.connect(_refresh_cell)
	_debug_overlay.setup(world_map, _camera)
	_highlight.setup(world_map)
	_camera.set_map_size(size)


## Shows the units of `world` (whose map must be the one built) and enables
## the navigation debug views.
func bind_world(world: World) -> void:
	_units.bind_world(world, _entities, _decals)
	_debug_overlay.set_world(world)


## Per-frame update after the simulation advanced (interpolation alpha in [0, 1]).
func refresh_units(alpha: float, delta: float) -> void:
	_units.refresh(alpha, delta)
	_debug_overlay.on_world_changed()


func get_unit_layer() -> UnitLayer:
	return _units


func get_decals() -> GroundDecals:
	return _decals


func get_world_map() -> WorldMap:
	return _world_map


func get_camera() -> WorldCamera:
	return _camera


func get_debug_overlay() -> WorldDebugOverlay:
	return _debug_overlay


func get_highlight() -> CellHighlight:
	return _highlight


func get_terrain_layer() -> TileMapLayer:
	return _terrain_layer


func get_entity_layer() -> Node2D:
	return _entities


## Map cell under a screen (viewport) position; may be outside the map.
func screen_to_cell(screen_position: Vector2) -> Vector2i:
	return IsoMath.iso_to_cell(screen_to_world(screen_position))


func screen_to_world(screen_position: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_position


func world_to_screen(world_position: Vector2) -> Vector2:
	return get_global_transform_with_canvas() * world_position


func _exit_tree() -> void:
	_disconnect_map()
	_units.unbind()


func _refresh_cell(cell: Vector2i) -> void:
	var terrain_id: StringName = _world_map.get_terrain_id(cell)
	_terrain_layer.set_cell(cell, TerrainVisuals.SOURCE_ID, TerrainVisuals.atlas_coords(terrain_id, cell))
	var decor_id: StringName = TerrainVisuals.decor_of(terrain_id)
	var existing: Node2D = _decor_nodes.get(cell, null)
	if existing != null:
		existing.free()
		_decor_nodes.erase(cell)
	if not decor_id.is_empty():
		var node: Node2D = MapObjectView.create(decor_id, cell, OBJECTS_TEXTURE)
		_entities.add_child(node)
		_decor_nodes[cell] = node


func _on_obstacle_added(obstacle: MapObstacle) -> void:
	if not ObjectVisuals.has_visual(obstacle.def.id):
		return
	var node: Node2D = MapObjectView.create(obstacle.def.id, obstacle.origin, OBJECTS_TEXTURE)
	_entities.add_child(node)
	_obstacle_nodes[obstacle.id] = node
	_debug_overlay.queue_redraw()


func _on_obstacle_removed(obstacle: MapObstacle) -> void:
	var node: Node2D = _obstacle_nodes.get(obstacle.id, null)
	if node != null:
		node.queue_free()
		_obstacle_nodes.erase(obstacle.id)
	_debug_overlay.queue_redraw()


func _disconnect_map() -> void:
	if _world_map == null:
		return
	if _world_map.obstacle_added.is_connected(_on_obstacle_added):
		_world_map.obstacle_added.disconnect(_on_obstacle_added)
		_world_map.obstacle_removed.disconnect(_on_obstacle_removed)
		_world_map.terrain_changed.disconnect(_refresh_cell)
