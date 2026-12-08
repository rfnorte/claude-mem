class_name WorldView
extends Node2D
## Visual representation of a WorldMap (ISOMETRIC.md §4): terrain TileMapLayer,
## flat ground objects (fields), ground decals (shadows, selection rings),
## y-sorted entity layer (obstacles, buildings by construction stage, terrain
## decoration, units), combat overlay (hit points, missiles, target lines; F5),
## floating feedback texts (F8), placement preview, debug overlay, cell highlight and the camera.
## Reacts to WorldMap / World signals and to the simulation events the session
## forwards (handle_event); never changes the simulation. Buildings and units
## carry their owner's team colour (TeamColours).

const OBJECTS_TEXTURE: Texture2D = preload("res://assets/placeholders/objects.png")

var _world_map: WorldMap = null
var _world: World = null
var _obstacle_nodes: Dictionary[int, Node2D] = {}
var _decor_nodes: Dictionary[Vector2i, Node2D] = {}

@onready var _terrain_layer: TileMapLayer = %TerrainLayer
@onready var _ground_objects: Node2D = %GroundObjects
@onready var _ghost: PlacementGhost = %PlacementGhost
@onready var _decals: GroundDecals = %GroundDecals
@onready var _entities: Node2D = %Entities
@onready var _units: UnitLayer = %UnitLayer
@onready var _combat: CombatOverlay = %CombatOverlay
@onready var _texts: FloatingTexts = %FloatingTexts
@onready var _debug_overlay: WorldDebugOverlay = %DebugOverlay
@onready var _highlight: CellHighlight = %CellHighlight
@onready var _camera: WorldCamera = %WorldCamera


func _ready() -> void:
	_terrain_layer.position = IsoMath.TILEMAP_LAYER_OFFSET
	_camera.view_changed.connect(_debug_overlay.queue_redraw)


## (Re)builds every visual from `world_map` and frames the camera on it.
func build(world_map: WorldMap) -> void:
	_disconnect_map()
	_unbind_world()
	_units.unbind()
	_decals.set_selected(PackedInt32Array())
	_ghost.clear()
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
func bind_world(world: World, player: int = 1) -> void:
	_unbind_world()
	_world = world
	_units.bind_world(world, _entities, _decals)
	_combat.bind_world(world, _units, player)
	world.projectiles.projectile_removed.connect(_on_projectile_removed)
	_debug_overlay.set_world(world)
	_decals.set_world(world)
	_ghost.clear()
	_ghost.texture = BuildingVisuals.texture_for(BuildingVisuals.architecture_of(world, player))
	world.building_changed.connect(_on_building_changed)
	for building: Building in world.get_buildings():
		_on_building_changed(building)


## Per-frame update after the simulation advanced (interpolation alpha in [0, 1]).
func refresh_units(alpha: float, delta: float) -> void:
	_units.refresh(alpha, delta)
	_combat.refresh(alpha, delta)
	_debug_overlay.on_world_changed()


## Visual feedback of a simulation event (hits, attacks, destruction).
func handle_event(event: Dictionary) -> void:
	_units.handle_event(event)
	_combat.handle_event(event)
	var type: StringName = event.get("type", &"")
	if type == &"building_destroyed" and _world_map != null:
		var def_id: StringName = StringName(str(event.get("def", "")))
		var def: ObstacleDef = _world_map.obstacle_defs.get_by_id(def_id) as ObstacleDef
		var origin: Vector2i = Locomotion.cell_from(event.get("origin", []))
		if def != null and origin != Locomotion.NO_CELL:
			_decals.add_rubble(origin, def.footprint)


## Selection shown by the combat overlay (bars, target lines, rally point).
func set_combat_selection(unit_ids: PackedInt32Array, building_id: int) -> void:
	_combat.set_selection(unit_ids, building_id)


func get_combat_overlay() -> CombatOverlay:
	return _combat


## Rising texts over the world (resources delivered, units trained; F8).
func get_floating_texts() -> FloatingTexts:
	return _texts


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


func get_ground_objects() -> Node2D:
	return _ground_objects


func get_placement_ghost() -> PlacementGhost:
	return _ghost


## View node of a map object or building (null when it has none).
func get_object_node(object_id: int) -> Node2D:
	return _obstacle_nodes.get(object_id, null)


## Map cell under a screen (viewport) position; may be outside the map.
func screen_to_cell(screen_position: Vector2) -> Vector2i:
	return IsoMath.iso_to_cell(screen_to_world(screen_position))


func screen_to_world(screen_position: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_position


func world_to_screen(world_position: Vector2) -> Vector2:
	return get_global_transform_with_canvas() * world_position


func _exit_tree() -> void:
	_disconnect_map()
	_unbind_world()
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
	if BuildingVisuals.has_visual(obstacle.def.id):
		var building: Building = _world.get_building(obstacle.id) if _world != null else null
		_show_building(obstacle, building.stage() if building != null else Building.Stage.FOUNDATION)
		return
	if not ObjectVisuals.has_visual(obstacle.def.id):
		return
	var node: Node2D = MapObjectView.create(obstacle.def.id, obstacle.origin, OBJECTS_TEXTURE)
	_entities.add_child(node)
	_obstacle_nodes[obstacle.id] = node
	_debug_overlay.queue_redraw()


## (Re)creates the view of a building for its construction stage.
func _show_building(obstacle: MapObstacle, stage: Building.Stage) -> void:
	var existing: Node2D = _obstacle_nodes.get(obstacle.id, null)
	if existing != null:
		existing.free()
	var building_id: StringName = obstacle.def.id
	var building: Building = _world.get_building(obstacle.id) if _world != null else null
	var texture: Texture2D = BuildingVisuals.texture_for(BuildingVisuals.architecture_of(_world, building.owner if building != null else 0))
	var node: Node2D = MapObjectView.create_frame(building_id, obstacle.origin, BuildingVisuals.footprint(building_id),
		BuildingVisuals.frame(building_id, stage), BuildingVisuals.anchor(building_id), texture)
	node.set_meta(&"stage", stage)
	if building != null:
		_apply_material(node, TeamColours.material_for(building.owner))
	(_ground_objects if BuildingVisuals.is_flat(building_id) else _entities).add_child(node)
	_obstacle_nodes[obstacle.id] = node
	_debug_overlay.queue_redraw()


func _on_building_changed(building: Building) -> void:
	var obstacle: MapObstacle = _world_map.get_obstacle(building.id)
	if obstacle != null and BuildingVisuals.has_visual(obstacle.def.id):
		_show_building(obstacle, building.stage())


static func _apply_material(node: Node2D, team_material: Material) -> void:
	node.material = team_material
	for child: Node in node.get_children():
		var sprite: Node2D = child as Node2D
		if sprite != null:
			sprite.material = team_material


func _on_projectile_removed(projectile: Projectile) -> void:
	if projectile.is_area():
		_decals.add_impact(projectile.aim, projectile.attacker_def.area_radius)


func _on_obstacle_removed(obstacle: MapObstacle) -> void:
	var node: Node2D = _obstacle_nodes.get(obstacle.id, null)
	if node != null:
		node.queue_free()
		_obstacle_nodes.erase(obstacle.id)
	_debug_overlay.queue_redraw()


func _unbind_world() -> void:
	if _world != null and _world.building_changed.is_connected(_on_building_changed):
		_world.building_changed.disconnect(_on_building_changed)
	if _world != null and _world.projectiles.projectile_removed.is_connected(_on_projectile_removed):
		_world.projectiles.projectile_removed.disconnect(_on_projectile_removed)
	if _combat != null:
		_combat.unbind()
	if _texts != null:
		_texts.clear()
	_world = null


func _disconnect_map() -> void:
	if _world_map == null:
		return
	if _world_map.obstacle_added.is_connected(_on_obstacle_added):
		_world_map.obstacle_added.disconnect(_on_obstacle_added)
		_world_map.obstacle_removed.disconnect(_on_obstacle_removed)
		_world_map.terrain_changed.disconnect(_refresh_cell)
