extends GutTest
## Happy path of the Chinese mission I (F9, CAMPAIGN.md §7): Yue Fei's company
## holds the road south of the city while every group of refugees that reaches
## the west gate is sent on to the ferry, before the last boat leaves.

const MISSION: StringName = &"mission.chinese.1"


func test_the_refugees_reach_the_ferry_with_yue_fei() -> void:
	var play: MissionPlaythrough = MissionPlaythrough.new(MISSION)
	assert_eq(play.start.problems, PackedStringArray())
	play.move(play.army(), &"road")
	assert_true(play.run_until(_send_refugees.bind(play), 400.0), "the mission ended")
	assert_eq(play.runner.state.outcome, MissionState.Outcome.VICTORY)
	assert_true(play.is_completed(&"evacuate"), "the refugees crossed")
	assert_true(play.is_completed(&"yuefei_lives"), "Yue Fei survived")
	assert_gte(play.sim.world.tags.alive_count(play.sim.world, &"refugees"), 14)


## Every 5 s the refugees on this side of the river are sent to the ferry; true when the mission ends.
func _send_refugees(play: MissionPlaythrough) -> bool:
	if play.sim.world.tick_count % 100 == 0:
		play.move(play.tagged(&"refugees"), &"ferry")
	return play.runner.is_over()
