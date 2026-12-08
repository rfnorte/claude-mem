extends GutTest
## Happy path of the Chinese mission II (F10, CAMPAIGN.md §7): the men in black
## slip into the Jin camp and scatter its guard, the army waits in ambush on
## the river road and cuts the plunder column off before the ferry, and Yue Fei's army destroys the camp at Jiankang while he
## stays on the hill.

const MISSION: StringName = &"mission.chinese.2"


func test_yue_fei_retakes_jiankang() -> void:
	var play: MissionPlaythrough = MissionPlaythrough.new(MISSION)
	assert_eq(play.start.problems, PackedStringArray())
	play.move(play.tagged(&"black_clad"), &"camp")
	assert_true(play.run_until(func() -> bool: return play.is_completed(&"night_raid"), 90.0), "the men in black got in")
	play.move(play.army_except(&"yuefei"), &"west_road")
	assert_true(play.run_until(func() -> bool: return play.runner.state.fired.has(&"column"), 90.0), "the column set out")
	assert_true(play.run_until(func() -> bool: return play.objective(&"column") != MissionState.Objective.ACTIVE, 60.0))
	assert_true(play.is_completed(&"column"), "the ambush on the river road cut the column off")
	play.destroy_units(&"wuzhu", 90.0, &"yuefei")
	assert_true(play.raze(play.army_except(&"yuefei"), &"jin_camp", 150.0), "the camp fell")
	play.run_for(1.0)
	assert_eq(play.runner.state.outcome, MissionState.Outcome.VICTORY)
	assert_true(play.is_completed(&"yuefei_lives"), "Yue Fei survived")
