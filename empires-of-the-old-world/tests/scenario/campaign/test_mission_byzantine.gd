extends GutTest
## Happy path of the Byzantine mission I (F9, CAMPAIGN.md §7): Nicaea holds
## until Bardas Phokas arrives, then his army and the garrison raze the rebel
## camp; the mission is won with the player's orders only.

const MISSION: StringName = &"mission.byzantine.1"


func test_nicaea_holds_and_the_rebel_camp_falls() -> void:
	var play: MissionPlaythrough = MissionPlaythrough.new(MISSION)
	assert_eq(play.start.problems, PackedStringArray())
	assert_true(play.run_until(func() -> bool: return play.is_completed(&"hold_nicaea"), 320.0), "relief arrived")
	assert_eq(play.objective(&"break_rebels"), MissionState.Objective.ACTIVE, "second objective revealed")
	play.run_for(3.0)
	assert_true(play.raze(PackedInt32Array(), &"rebel_camp", 150.0), "the camp fell")
	play.run_for(1.0)
	assert_eq(play.runner.state.outcome, MissionState.Outcome.VICTORY)
