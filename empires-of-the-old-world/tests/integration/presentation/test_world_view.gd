extends GutTest
## WorldView built from a real WorldMap: tiles, entity layer, depth keys,
## reaction to map changes, screen <-> cell picking, camera and debug overlay.

const VIEW_SCENE: PackedScene = preload("res://scenes/game/world_view.tscn")

var _view: WorldView
var _map: WorldMap


func before_each() -> void:
	_map = MapGenerator.new().generate(MapRequest.new(MapRequest.Template.TEST_PATTERN, Vector2i(48, 48), 1))
	_view = VIEW_SCENE.instantiate() as WorldView
	add_child_autofree(_view)
	_view.build(_map)


func test_terrain_layer_matches_map() -> void:
	var layer: TileMapLayer = _view.get_terrain_layer()
	assert_eq(layer.get_used_cells().size(), 48 * 48)
	assert_eq(layer.position, IsoMath.TILEMAP_LAYER_OFFSET)
	for cell: Vector2i in [Vector2i(0, 0), Vector2i(25, 5), Vector2i(8, 25), Vector2i(47, 47)]:
		assert_eq(layer.get_cell_atlas_coords(cell), TerrainVisuals.atlas_coords(_map.get_terrain_id(cell), cell), str(cell))
		assert_eq(layer.get_cell_source_id(cell), TerrainVisuals.SOURCE_ID)


func test_entity_layer_has_obstacles_and_peaks() -> void:
	var mountains: int = MapAnalysis.terrain_histogram(_map)[&"terrain.mountain"]
	assert_true(_view.get_entity_layer().y_sort_enabled)
	assert_eq(_view.get_entity_layer().get_child_count(), _map.obstacle_count() + mountains)


func test_multi_cell_objects_are_sliced_at_front_edge() -> void:
	for obstacle: MapObstacle in _map.get_obstacles():
		if not DepthSort.needs_slicing(obstacle.get_footprint()):
			continue
		var node: Node2D = MapObjectView.create(obstacle.def.id, obstacle.origin, _view.OBJECTS_TEXTURE)
		autofree(node)
		assert_true(node.y_sort_enabled)
		assert_eq(node.get_child_count(), DepthSort.slice_count(obstacle.get_footprint()))
		for index: int in node.get_child_count():
			var slice: Sprite2D = node.get_child(index) as Sprite2D
			assert_almost_eq(slice.position.y, DepthSort.slice_sort_y(obstacle.origin, obstacle.get_footprint(), index), 1e-3)
			assert_eq(slice.region_rect.size.x, float(DepthSort.SLICE_WIDTH))


func test_single_cell_objects_sort_at_their_feet() -> void:
	var tree: Node2D = MapObjectView.create(&"obstacle.tree", Vector2i(7, 9), _view.OBJECTS_TEXTURE)
	autofree(tree)
	assert_eq(tree.position, IsoMath.cell_to_iso(Vector2i(7, 9)))


func test_view_follows_map_changes() -> void:
	var entities: int = _view.get_entity_layer().get_child_count()
	var obstacle_id: int = _map.place_obstacle(&"obstacle.boulder", Vector2i(40, 40))
	assert_eq(_view.get_entity_layer().get_child_count(), entities + 1)
	_map.remove_obstacle(obstacle_id)
	await wait_process_frames(1)
	assert_eq(_view.get_entity_layer().get_child_count(), entities)
	_map.set_terrain(Vector2i(44, 30), &"terrain.mountain")
	assert_eq(_view.get_terrain_layer().get_cell_atlas_coords(Vector2i(44, 30)).y, TerrainVisuals.row_of(&"terrain.mountain"))
	assert_eq(_view.get_entity_layer().get_child_count(), entities + 1, "peak decoration added")
	_map.set_terrain(Vector2i(44, 30), &"terrain.grass")
	assert_eq(_view.get_entity_layer().get_child_count(), entities, "peak decoration removed")


func test_screen_to_cell_round_trip() -> void:
	var camera: WorldCamera = _view.get_camera()
	for zoom: int in CameraMath.ZOOM_LEVELS:
		camera.set_zoom_level(zoom)
		camera.center_on(IsoMath.cell_to_iso(Vector2i(20, 20)))
		await wait_process_frames(1)
		for cell: Vector2i in [Vector2i(20, 20), Vector2i(19, 21), Vector2i(22, 18)]:
			var screen: Vector2 = _view.world_to_screen(IsoMath.cell_to_iso(cell))
			assert_eq(_view.screen_to_cell(screen), cell, "zoom %d cell %s" % [zoom, cell])


func test_rebuild_replaces_everything() -> void:
	var other: WorldMap = MapGenerator.new().generate(MapRequest.new(MapRequest.Template.FLAT, Vector2i(16, 16), 1))
	_view.build(other)
	assert_eq(_view.get_terrain_layer().get_used_cells().size(), 16 * 16)
	assert_eq(_view.get_entity_layer().get_child_count(), 0)
	_map.place_obstacle(&"obstacle.rock", Vector2i(30, 30))
	assert_eq(_view.get_entity_layer().get_child_count(), 0, "old map no longer drives the view")


func test_debug_overlay_flags_and_visible_cells() -> void:
	var overlay: WorldDebugOverlay = _view.get_debug_overlay()
	watch_signals(overlay)
	assert_false(overlay.any_flag_enabled())
	overlay.set_flag(WorldDebugOverlay.Flag.GRID, true)
	assert_signal_emitted_with_parameters(overlay, "flag_changed", [WorldDebugOverlay.Flag.GRID, true])
	var event: InputEventAction = InputEventAction.new()
	event.action = &"debug_toggle_obstacles"
	event.pressed = true
	overlay._unhandled_input(event)
	assert_true(overlay.is_flag_enabled(WorldDebugOverlay.Flag.OBSTACLES), "F4 toggles obstacles")
	var cells: Rect2i = overlay.visible_cells()
	assert_gt(cells.get_area(), 0)
	assert_true(Rect2i(Vector2i.ZERO, _map.get_size()).encloses(cells))
	_view.get_camera().set_zoom_level(4)
	assert_lt(overlay.visible_cells().get_area(), cells.get_area(), "fewer cells drawn when zoomed in")


func test_camera_is_limited_to_the_map() -> void:
	var camera: WorldCamera = _view.get_camera()
	assert_almost_eq(IsoMath.iso_to_logic(camera.position), Vector2(24, 24), Vector2(0.1, 0.1), "starts centred")
	camera.move_by(Vector2(-100000, -100000))
	var logic: Vector2 = IsoMath.iso_to_logic(camera.position)
	assert_true(logic.x >= 0.0 and logic.y >= 0.0 and logic.x <= 48.0 and logic.y <= 48.0, str(logic))
	camera.set_zoom_level(3)
	assert_eq(camera.get_zoom_level(), 3)
	assert_eq(camera.zoom, Vector2(3, 3))
	camera.set_zoom_level(5)
	assert_eq(camera.get_zoom_level(), CameraMath.ZOOM_LEVELS[0], "invalid level falls back")
