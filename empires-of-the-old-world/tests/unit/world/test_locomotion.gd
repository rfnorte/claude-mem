extends GutTest
## Locomotion persistence and helpers.


func test_round_trip() -> void:
	var loco: Locomotion = Locomotion.new()
	loco.status = Locomotion.Status.WAITING
	loco.destination = Vector2i(4, 5)
	loco.path = [Vector2i(1, 1), Vector2i(2, 2)]
	loco.stepping = true
	loco.step_from = Vector2i(0, 0)
	loco.step_to = Vector2i(1, 1)
	loco.wait_ticks = 3
	loco.blocked_ticks = 9
	loco.repaths = 2
	loco.avoid_cell = Vector2i(7, 7)
	loco.queued_targets = [Vector2i(9, 9)]
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(loco.to_dict()))
	var restored: Locomotion = Locomotion.from_dict(parsed)
	assert_eq(JSON.stringify(restored.to_dict()), JSON.stringify(loco.to_dict()))
	assert_eq(restored.planning_cell(Vector2i(0, 0)), Vector2i(1, 1))


func test_clear_order_and_invalid_cells() -> void:
	var loco: Locomotion = Locomotion.new()
	loco.status = Locomotion.Status.FOLLOWING
	loco.path = [Vector2i(1, 1)]
	assert_true(loco.is_active())
	loco.clear_order()
	assert_false(loco.is_active())
	assert_true(loco.path.is_empty())
	assert_eq(Locomotion.cell_from("bad"), Locomotion.NO_CELL)
	assert_eq(Locomotion.cell_from([1]), Locomotion.NO_CELL)
