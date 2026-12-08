extends GutTest
## Happy path of the Byzantine mission II (F10, CAMPAIGN.md §7): the landing
## party silences the road pickets, the second wave of boats comes ashore and
## the Varangians raze the camp at Chrysopolis before dawn while Basil stays
## back on the beach.

const MISSION: StringName = &"mission.byzantine.2"


func test_the_camp_at_chrysopolis_falls_before_dawn() -> void:
	var play: MissionPlaythrough = MissionPlaythrough.new(MISSION)
	assert_eq(play.start.problems, PackedStringArray())
	assert_true(play.destroy_units(&"pickets", 90.0), "the pickets fell")
	assert_true(play.is_completed(&"pickets") or play.run_until(func() -> bool: return play.is_completed(&"pickets"), 2.0))
	assert_true(play.run_until(func() -> bool: return play.tagged(&"varangians").size() > 8, 60.0), "the second boats landed")
	play.move(play.tagged(&"basil"), &"landing")
	play.destroy_units(&"camp_guard", 120.0, &"basil")
	play.destroy_units(&"delphinas", 60.0, &"basil")
	assert_true(play.raze(play.army_except(&"basil"), &"rebel_camp", 120.0), "the camp fell")
	play.run_for(1.0)
	assert_eq(play.runner.state.outcome, MissionState.Outcome.VICTORY)
	assert_true(play.is_completed(&"basil_lives"), "Basil survived")
	assert_true(play.is_completed(&"delphinas"), "Delphinas fell")
