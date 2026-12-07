extends GutTest
## Projection contract (ISOMETRIC.md §2): conversions, agreement with Godot's
## TileMapLayer (spike S1), the diamond pixel mask and visible-cell queries.

const TILESET: TileSet = preload("res://assets/tilesets/terrain_tileset.tres")


func test_logic_iso_round_trip() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for _i: int in 500:
		var logic: Vector2 = Vector2(rng.randf_range(-300, 300), rng.randf_range(-300, 300))
		assert_almost_eq(IsoMath.iso_to_logic(IsoMath.logic_to_iso(logic)), logic, Vector2(1e-3, 1e-3))


func test_axes_and_origin() -> void:
	assert_eq(IsoMath.logic_to_iso(Vector2.ZERO), Vector2.ZERO, "logic origin is the top vertex")
	assert_eq(IsoMath.logic_to_iso(Vector2(1, 0)), Vector2(32, 16), "+X goes down-right")
	assert_eq(IsoMath.logic_to_iso(Vector2(0, 1)), Vector2(-32, 16), "+Y goes down-left")
	assert_eq(IsoMath.cell_to_iso(Vector2i.ZERO), Vector2(0, 16), "cell centre")


func test_cell_round_trip_and_neighbours() -> void:
	for y: int in range(-5, 40):
		for x: int in range(-5, 40):
			var cell: Vector2i = Vector2i(x, y)
			assert_eq(IsoMath.iso_to_cell(IsoMath.cell_to_iso(cell)), cell)
	# Points just inside each vertex of a cell belong to that cell.
	var corners: PackedVector2Array = IsoMath.cell_corners(Vector2i(3, 4))
	var centre: Vector2 = IsoMath.cell_to_iso(Vector2i(3, 4))
	for corner: Vector2 in corners:
		assert_eq(IsoMath.iso_to_cell(corner.lerp(centre, 0.05)), Vector2i(3, 4))


func test_matches_tilemap_layer_with_offset() -> void:
	var layer: TileMapLayer = TileMapLayer.new()
	layer.tile_set = TILESET
	add_child_autofree(layer)
	var mismatches: int = 0
	for y: int in range(0, 40):
		for x: int in range(0, 25):
			var cell: Vector2i = Vector2i(x, y)
			if layer.map_to_local(cell) + IsoMath.TILEMAP_LAYER_OFFSET != IsoMath.cell_to_iso(cell):
				mismatches += 1
			if layer.local_to_map(IsoMath.cell_to_iso(cell) - IsoMath.TILEMAP_LAYER_OFFSET) != cell:
				mismatches += 1
	assert_eq(mismatches, 0, "1000 cells agree with TileMapLayer (map_to_local and local_to_map)")


func test_tileset_layout() -> void:
	assert_eq(TILESET.tile_shape, TileSet.TILE_SHAPE_ISOMETRIC)
	assert_eq(TILESET.tile_layout, TileSet.TILE_LAYOUT_DIAMOND_DOWN)
	assert_eq(TILESET.tile_size, IsoMath.TILE_SIZE)


func test_diamond_mask_rows() -> void:
	assert_eq(IsoMath.diamond_row_span(0), Vector2i(31, 33))
	assert_eq(IsoMath.diamond_row_span(15), Vector2i(1, 63))
	assert_eq(IsoMath.diamond_row_span(16), Vector2i(1, 63))
	assert_eq(IsoMath.diamond_row_span(31), Vector2i(31, 33))


## Every screen pixel is covered by exactly one tile mask, and that tile is the
## cell iso_to_cell picks at the pixel centre (no gaps, overlaps or picking drift).
func test_diamond_mask_partitions_the_plane() -> void:
	var errors: int = 0
	for py: int in range(40, 140):
		for px: int in range(-90, 90):
			var owners: Array[Vector2i] = []
			var guess: Vector2i = IsoMath.iso_to_cell(Vector2(px + 0.5, py + 0.5))
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					var cell: Vector2i = guess + Vector2i(dx, dy)
					var top_left: Vector2 = IsoMath.cell_to_iso(cell) - Vector2(IsoMath.TILE_SIZE) * 0.5
					var row: int = py - int(top_left.y)
					if row < 0 or row >= IsoMath.TILE_SIZE.y:
						continue
					var span: Vector2i = IsoMath.diamond_row_span(row)
					var column: int = px - int(top_left.x)
					if column >= span.x and column < span.y:
						owners.append(cell)
			if owners.size() != 1 or owners[0] != guess:
				errors += 1
	assert_eq(errors, 0)


func test_footprint_corners_and_bounds() -> void:
	var corners: PackedVector2Array = IsoMath.footprint_corners(Vector2i(2, 3), Vector2i(3, 2))
	assert_eq(corners[0], IsoMath.logic_to_iso(Vector2(2, 3)))
	assert_eq(corners[2], IsoMath.logic_to_iso(Vector2(5, 5)))
	var bounds: Rect2 = IsoMath.map_bounds(Vector2i(48, 64))
	assert_eq(bounds.position, Vector2(-64 * 32, 0))
	assert_eq(bounds.end, Vector2(48 * 32, (48 + 64) * 16))


func test_cells_in_iso_rect_covers_visible_cells() -> void:
	var map_size: Vector2i = Vector2i(60, 50)
	var rect: Rect2 = Rect2(-200, 300, 640, 360)
	var cells: Rect2i = IsoMath.cells_in_iso_rect(rect, map_size)
	for y: int in map_size.y:
		for x: int in map_size.x:
			var cell: Vector2i = Vector2i(x, y)
			if rect.has_point(IsoMath.cell_to_iso(cell)):
				assert_true(cells.has_point(cell), "%s visible" % cell)
	assert_true(Rect2i(Vector2i.ZERO, map_size).encloses(cells), "clamped to the map")
	assert_eq(IsoMath.cells_in_iso_rect(Rect2(-5000, -5000, 10, 10), map_size).get_area(), 0)
