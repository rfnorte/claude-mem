extends GutTest
## Happy path of the Viking mission I (F9, CAMPAIGN.md §7): Harald's band goes
## through the forest to the hidden farm, then on to the Swedish border.

const MISSION: StringName = &"mission.viking.1"


func test_harald_reaches_the_border_by_the_farm() -> void:
	var play: MissionPlaythrough = MissionPlaythrough.new(MISSION)
	assert_eq(play.start.problems, PackedStringArray())
	play.move(play.army(), &"farm")
	assert_true(play.run_until(func() -> bool: return play.is_completed(&"find_farm"), 90.0), "the farm was found")
	play.run_for(2.0)
	assert_eq(play.tagged(&"guide").size(), 1, "the farmer's son guides them")
	play.move(play.army(), &"border")
	assert_true(play.run_until(func() -> bool: return play.runner.is_over(), 120.0), "the mission ended")
	assert_eq(play.runner.state.outcome, MissionState.Outcome.VICTORY)
