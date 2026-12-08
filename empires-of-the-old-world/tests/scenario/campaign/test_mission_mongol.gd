extends GutTest
## Happy path of the Mongol mission I (F9, CAMPAIGN.md §7): Subutai's riders
## raze the three Merkit camps in turn, then free the herders.

const MISSION: StringName = &"mission.mongol.1"


func test_the_merkit_camps_fall_in_time() -> void:
	var play: MissionPlaythrough = MissionPlaythrough.new(MISSION)
	assert_eq(play.start.problems, PackedStringArray())
	assert_true(play.destroy_units(&"pen_guard", 120.0), "the pen guards fell")
	assert_true(play.is_completed(&"free_herders") or play.run_until(func() -> bool: return play.is_completed(&"free_herders"), 2.0))
	for camp: StringName in [&"camp_a", &"camp_b", &"camp_c"]:
		play.destroy_units(StringName(String(camp).replace("camp", "guard")), 90.0)
		if camp == &"camp_c":
			play.destroy_units(&"qudu", 60.0)
		assert_true(play.raze(PackedInt32Array(), camp, 120.0), "%s fell" % camp)
	play.run_for(1.0)
	assert_eq(play.runner.state.outcome, MissionState.Outcome.VICTORY)
	assert_true(play.is_completed(&"swift"), "within the time")
