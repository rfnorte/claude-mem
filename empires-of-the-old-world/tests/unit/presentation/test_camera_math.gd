extends GutTest


func test_zoom_levels_are_integers() -> void:
	for level: int in CameraMath.ZOOM_LEVELS:
		assert_gt(level, 0)
	assert_eq(CameraMath.zoom_index_for(3), 2)
	assert_eq(CameraMath.zoom_index_for(7), 0, "unknown level falls back to the first")
	assert_eq(CameraMath.step_zoom_index(0, -1), 0)
	assert_eq(CameraMath.step_zoom_index(3, 5), CameraMath.ZOOM_LEVELS.size() - 1)


func test_edge_direction() -> void:
	var view: Vector2 = Vector2(1280, 720)
	assert_eq(CameraMath.edge_direction(Vector2(640, 360), view), Vector2.ZERO)
	assert_eq(CameraMath.edge_direction(Vector2(1, 360), view), Vector2(-1, 0))
	assert_eq(CameraMath.edge_direction(Vector2(1279, 719), view), Vector2(1, 1))
	assert_eq(CameraMath.edge_direction(Vector2(640, 2), view), Vector2(0, -1))


func test_pan_speed_is_constant_on_screen() -> void:
	for zoom: int in CameraMath.ZOOM_LEVELS:
		var offset: Vector2 = CameraMath.pan_offset(Vector2.RIGHT, 1.0, zoom, 0.5)
		assert_almost_eq(offset.x * zoom, CameraMath.BASE_PAN_SPEED * 0.5, 1e-3)
	var diagonal: Vector2 = CameraMath.pan_offset(Vector2(1, 1), 2.0, 1, 1.0)
	assert_almost_eq(diagonal.length(), CameraMath.BASE_PAN_SPEED * 2.0, 1e-3, "diagonal not faster")
	assert_eq(CameraMath.pan_offset(Vector2.ZERO, 1.0, 1, 1.0), Vector2.ZERO)


func test_clamp_keeps_centre_inside_map() -> void:
	var map_size: Vector2i = Vector2i(96, 96)
	var view: Vector2 = Vector2(960, 540)
	var inset: float = view.y * 0.5 / IsoMath.TILE_SIZE.y * CameraMath.LIMIT_INSET_FACTOR
	for target: Vector2 in [Vector2(-99999, -99999), Vector2(99999, 0), Vector2(0, 99999), Vector2(-500, 3000)]:
		var logic: Vector2 = IsoMath.iso_to_logic(CameraMath.clamp_center(target, map_size, view))
		assert_true(logic.x >= inset - 1e-3 and logic.x <= map_size.x - inset + 1e-3, "x %s" % logic)
		assert_true(logic.y >= inset - 1e-3 and logic.y <= map_size.y - inset + 1e-3, "y %s" % logic)
	var centre: Vector2 = IsoMath.logic_to_iso(Vector2(48, 48))
	assert_eq(CameraMath.clamp_center(centre, map_size, view), centre, "inside stays put")


func test_clamp_on_map_smaller_than_view() -> void:
	var map_size: Vector2i = Vector2i(16, 16)
	var clamped: Vector2 = CameraMath.clamp_center(Vector2(5000, 5000), map_size, Vector2(3840, 2160))
	assert_almost_eq(IsoMath.iso_to_logic(clamped), Vector2(8, 8), Vector2(1e-3, 1e-3), "centred on the map")


func test_zoom_around_keeps_anchor_under_cursor() -> void:
	var centre: Vector2 = Vector2(100, 200)
	var anchor: Vector2 = Vector2(300, -120)
	var world_before: Vector2 = centre + anchor / 1.0
	var new_centre: Vector2 = CameraMath.zoom_around(centre, anchor, 1, 3)
	assert_almost_eq(new_centre + anchor / 3.0, world_before, Vector2(1e-3, 1e-3))


func test_snap_to_pixel() -> void:
	assert_eq(CameraMath.snap_to_pixel(Vector2(10.3, 4.6), 1), Vector2(10, 5))
	assert_eq(CameraMath.snap_to_pixel(Vector2(10.3, 4.6), 2), Vector2(10.5, 4.5))
