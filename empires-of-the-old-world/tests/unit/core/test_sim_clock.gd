extends GutTest
## SimClock: whole ticks from real time, frame cap, interpolation alpha.


func test_accumulates_whole_ticks() -> void:
	var clock: SimClock = SimClock.new()
	assert_eq(clock.advance(0.02), 0)
	assert_almost_eq(clock.get_alpha(), 0.4, 0.001)
	assert_eq(clock.advance(0.04), 1)
	assert_almost_eq(clock.get_alpha(), 0.2, 0.001)


func test_caps_ticks_per_frame_and_drops_backlog() -> void:
	var clock: SimClock = SimClock.new()
	assert_eq(clock.advance(1.0), SimClock.MAX_TICKS_PER_FRAME)
	assert_lte(clock.get_alpha(), 1.0)
	assert_lte(clock.advance(0.0), 1, "the backlog beyond one tick was dropped")


func test_speed_and_negative_delta() -> void:
	var clock: SimClock = SimClock.new()
	clock.speed = 2.0
	assert_eq(clock.advance(0.05), 2)
	assert_eq(clock.advance(-1.0), 0)
	clock.reset()
	assert_eq(clock.get_alpha(), 0.0)
