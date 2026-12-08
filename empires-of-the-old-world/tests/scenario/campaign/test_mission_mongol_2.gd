extends GutTest
## Happy path of the Mongol mission II (F10, CAMPAIGN.md §7): the riders show
## themselves at the mouth of the pass, fall back to the valley with the Jin
## garrison behind them, destroy it in the open, free the Khitan engineers and
## take the fort; Subutai stays back with the reserve.

const MISSION: StringName = &"mission.mongol.2"


func test_the_feigned_retreat_opens_the_juyong_pass() -> void:
	var play: MissionPlaythrough = MissionPlaythrough.new(MISSION)
	assert_eq(play.start.problems, PackedStringArray())
	play.move(play.army_except(&"subutai"), &"pass_mouth")
	assert_true(play.run_until(func() -> bool: return play.runner.state.fired.has(&"sortie"), 60.0), "the garrison sallied")
	play.move(play.army_except(&"subutai"), &"valley")
	assert_true(play.run_until(func() -> bool: return play.is_completed(&"feint"), 60.0), "the garrison followed into the valley")
	assert_true(play.destroy_units(&"garrison", 120.0, &"subutai"), "the garrison was destroyed in the open")
	assert_true(play.destroy_units(&"engineers_guard", 90.0, &"subutai"), "the engineers were freed")
	play.run_for(2.0)
	assert_eq(play.tagged(&"engineers").size(), 2, "their catapults join the army")
	play.destroy_units(&"fort_guard", 120.0, &"subutai")
	assert_true(play.raze(play.army_except(&"subutai"), &"pass_fort", 150.0), "the fort fell")
	play.run_for(1.0)
	assert_eq(play.runner.state.outcome, MissionState.Outcome.VICTORY)
	assert_eq(play.sim.world.tags.alive_count(play.sim.world, &"subutai"), 1, "Subutai survived")
