extends GutTest
## UnitOccupancy: one unit and one destination owner per cell.


func test_claim_and_release() -> void:
	var occupancy: UnitOccupancy = UnitOccupancy.new(Vector2i(8, 8))
	var cell: Vector2i = Vector2i(2, 3)
	assert_true(occupancy.is_free(cell))
	occupancy.set_occupant(cell, 5)
	assert_eq(occupancy.occupant(cell), 5)
	occupancy.release_occupant(cell, 6)
	assert_eq(occupancy.occupant(cell), 5, "only the holder releases")
	occupancy.release_occupant(cell, 5)
	assert_true(occupancy.is_free(cell))
	occupancy.set_destination(cell, 7)
	occupancy.release_destination(cell, 8)
	assert_eq(occupancy.destination_owner(cell), 7)
	occupancy.release_destination(cell, 7)
	assert_eq(occupancy.destination_owner(cell), UnitOccupancy.NONE)


func test_out_of_bounds_is_safe() -> void:
	var occupancy: UnitOccupancy = UnitOccupancy.new(Vector2i(8, 8))
	assert_eq(occupancy.occupant(Vector2i(-1, 0)), UnitOccupancy.NONE)
	assert_eq(occupancy.destination_owner(Vector2i(8, 0)), UnitOccupancy.NONE)
	occupancy.release_occupant(Vector2i(99, 99), 1)
	occupancy.set_occupant(Vector2i(1, 1), 1)
	assert_eq(occupancy.occupied_count(), 1)
	occupancy.clear()
	assert_eq(occupancy.occupied_count(), 0)
