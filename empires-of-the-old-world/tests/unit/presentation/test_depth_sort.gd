extends GutTest
## Draw order of multi-cell objects against 1x1 neighbours (ADR-008): every
## slice of a large object that overlaps a neighbour's sprite must sort behind
## neighbours in front of the footprint and in front of neighbours behind it.

const SPRITE_HALF_WIDTH: float = 32.0


func test_single_cell_sorts_at_cell_centre() -> void:
	assert_eq(DepthSort.cell_sort_y(Vector2i(4, 7)), IsoMath.cell_to_iso(Vector2i(4, 7)).y)
	assert_false(DepthSort.needs_slicing(Vector2i.ONE))
	assert_true(DepthSort.needs_slicing(Vector2i(2, 1)))


func test_slices_cover_footprint_width() -> void:
	for footprint: Vector2i in [Vector2i(2, 2), Vector2i(3, 3), Vector2i(2, 4), Vector2i(5, 1)]:
		var origin: Vector2i = Vector2i(10, 6)
		var corners: PackedVector2Array = IsoMath.footprint_corners(origin, footprint)
		var count: int = DepthSort.slice_count(footprint)
		assert_eq(count, footprint.x + footprint.y)
		assert_eq(DepthSort.slice_left_x(origin, footprint, 0), corners[3].x)
		assert_eq(DepthSort.slice_left_x(origin, footprint, count - 1) + DepthSort.SLICE_WIDTH, corners[1].x)


func test_front_edge_passes_through_vertices() -> void:
	var origin: Vector2i = Vector2i(3, 2)
	var footprint: Vector2i = Vector2i(3, 2)
	var corners: PackedVector2Array = IsoMath.footprint_corners(origin, footprint)
	for index: int in [1, 2, 3]:
		assert_almost_eq(DepthSort.front_edge_y(origin, footprint, corners[index].x), corners[index].y, 1e-4)


func test_neighbours_are_ordered_around_footprints() -> void:
	var violations: PackedStringArray = []
	for w: int in range(1, 6):
		for h: int in range(1, 6):
			var footprint: Vector2i = Vector2i(w, h)
			if not DepthSort.needs_slicing(footprint):
				continue
			violations.append_array(_check_footprint(Vector2i(20, 20), footprint))
	assert_eq(violations.size(), 0, "\n".join(violations.slice(0, 10)))


func test_two_large_objects_side_by_side() -> void:
	# A boulder directly in front (+X) of an outcrop: every overlapping slice pair
	# must keep the outcrop behind.
	var back_origin: Vector2i = Vector2i(10, 10)
	var back: Vector2i = Vector2i(3, 3)
	var front_origin: Vector2i = Vector2i(13, 11)
	var front: Vector2i = Vector2i(2, 2)
	for i: int in DepthSort.slice_count(back):
		var bx: float = DepthSort.slice_left_x(back_origin, back, i)
		for j: int in DepthSort.slice_count(front):
			var fx: float = DepthSort.slice_left_x(front_origin, front, j)
			if is_equal_approx(bx, fx):
				assert_lt(DepthSort.slice_sort_y(back_origin, back, i), DepthSort.slice_sort_y(front_origin, front, j))


func _check_footprint(origin: Vector2i, footprint: Vector2i) -> PackedStringArray:
	var violations: PackedStringArray = []
	for y: int in range(origin.y - 3, origin.y + footprint.y + 3):
		for x: int in range(origin.x - 3, origin.x + footprint.x + 3):
			var behind_side: bool = x < origin.x or y < origin.y
			var front_side: bool = x >= origin.x + footprint.x or y >= origin.y + footprint.y
			if behind_side == front_side:
				continue  # inside the footprint or at a side corner (no overlap in depth)
			var cell: Vector2i = Vector2i(x, y)
			var centre: Vector2 = IsoMath.cell_to_iso(cell)
			for index: int in DepthSort.slice_count(footprint):
				var left: float = DepthSort.slice_left_x(origin, footprint, index)
				if left >= centre.x + SPRITE_HALF_WIDTH or left + DepthSort.SLICE_WIDTH <= centre.x - SPRITE_HALF_WIDTH:
					continue
				var slice_y: float = DepthSort.slice_sort_y(origin, footprint, index)
				var ok: bool = slice_y < centre.y if front_side else slice_y > centre.y
				if not ok:
					violations.append("%s fp %s slice %d vs %s (%s)" % [origin, footprint, index, cell,
						"front" if front_side else "behind"])
	return violations
