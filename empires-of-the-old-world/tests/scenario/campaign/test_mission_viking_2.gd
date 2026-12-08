extends GutTest
## Happy path of the Viking mission II (F10, CAMPAIGN.md §7): the funeral
## procession reaches the gate, the "mourners" draw their axes inside it and
## Harald's Varangians take the town, the skald alive to tell it.

const MISSION: StringName = &"mission.viking.2"


func test_the_funeral_ruse_opens_the_town() -> void:
	var play: MissionPlaythrough = MissionPlaythrough.new(MISSION)
	assert_eq(play.start.problems, PackedStringArray())
	play.move(play.tagged(&"procession"), &"gate")
	assert_true(play.run_until(func() -> bool: return play.is_completed(&"ruse"), 90.0), "the procession reached the gate")
	play.run_for(2.0)
	assert_eq(play.tagged(&"coffin_guard").size(), 6, "the mourners draw their axes")
	play.destroy_units(&"town_guard", 120.0)
	assert_true(play.raze(PackedInt32Array(), &"town", 150.0), "the town fell")
	play.run_for(1.0)
	assert_eq(play.runner.state.outcome, MissionState.Outcome.VICTORY)
	assert_true(play.is_completed(&"skald_lives"), "the skald survived")
