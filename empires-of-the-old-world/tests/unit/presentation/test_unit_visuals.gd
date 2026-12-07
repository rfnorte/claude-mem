extends GutTest
## UnitVisuals: 8-way facing from movement, frame layout, picking box.


func test_facing_covers_eight_directions_with_mirroring() -> void:
	var expected: Dictionary[Vector2, Vector2i] = {
		Vector2(1, 0): Vector2i(UnitVisuals.Row.W, 1),
		Vector2(1, 1): Vector2i(UnitVisuals.Row.SW, 1),
		Vector2(0, 1): Vector2i(UnitVisuals.Row.S, 0),
		Vector2(-1, 1): Vector2i(UnitVisuals.Row.SW, 0),
		Vector2(-1, 0): Vector2i(UnitVisuals.Row.W, 0),
		Vector2(-1, -1): Vector2i(UnitVisuals.Row.NW, 0),
		Vector2(0, -1): Vector2i(UnitVisuals.Row.N, 0),
		Vector2(1, -1): Vector2i(UnitVisuals.Row.NW, 1),
	}
	for direction: Vector2 in expected:
		assert_eq(UnitVisuals.facing_for(direction), expected[direction], str(direction))


func test_logical_steps_map_to_sensible_facings() -> void:
	# A logical step south-east (+x+y) goes straight down the screen.
	assert_eq(UnitVisuals.facing_for(IsoMath.logic_to_iso(Vector2(1, 1))).x, UnitVisuals.Row.S)
	assert_eq(UnitVisuals.facing_for(IsoMath.logic_to_iso(Vector2(-1, -1))).x, UnitVisuals.Row.N)
	assert_eq(UnitVisuals.facing_for(IsoMath.logic_to_iso(Vector2(1, -1))), Vector2i(UnitVisuals.Row.W, 1), "screen east")


func test_frames_and_pick_rect() -> void:
	assert_eq(UnitVisuals.frame_rect(UnitVisuals.Row.S, UnitVisuals.Anim.IDLE, 5), Rect2i(48, 0, 48, 48), "idle wraps")
	assert_eq(UnitVisuals.frame_rect(UnitVisuals.Row.N, UnitVisuals.Anim.WALK, 0), Rect2i(4 * 48, 4 * 48, 48, 48))
	var rect: Rect2 = UnitVisuals.pick_rect(Vector2(100, 100))
	assert_true(rect.has_point(Vector2(100, 90)), "body above the feet")
	assert_false(rect.has_point(Vector2(100, 60)))
