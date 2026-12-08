extends GutTest
## AIArmyComposer (AI.md §7) with the F10 roster: support units without a
## weapon are never trained by the AI, the special units with one compete on
## their counter score like any other.


func _context(civ: StringName, level: StringName) -> AIContext:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32))
	assert_true(sim.world.set_civilization(1, civ))
	sim.world.get_player(1).stock.add(&"food", 5000)
	sim.world.get_player(1).stock.add(&"wood", 5000)
	sim.world.get_player(1).stock.add(&"gold", 5000)
	var ctx: AIContext = AIContext.new(sim.world, 1, AIPlayer.load_profile(level), func(_command: Command) -> void: pass)
	ctx.census.refresh(sim.world, 1)
	return ctx


func test_the_ai_never_trains_a_skald() -> void:
	var ctx: AIContext = _context(&"civ.viking", &"hard")
	var barracks: Building = ctx.world.add_building(ctx.world.building_def_for(1, CombatFixture.BARRACKS), 1,
		Vector2i(4, 4), true)
	ctx.knowledge.enemy_mix = {&"unit.militia": 1.0, &"unit.archer": 1.0} as Dictionary[StringName, float]
	for _i: int in 5:
		assert_ne(AIArmyComposer.choose(ctx, barracks), &"unit.skald")
	assert_eq(AIArmyComposer.counter_score(ctx, &"unit.skald"), 0.0, "no weapon, no trade")


func test_special_units_with_a_weapon_are_options() -> void:
	var ctx: AIContext = _context(&"civ.chinese", &"hard")
	var workshop: Building = ctx.world.add_building(ctx.world.building_def_for(1, &"building.siege_workshop"), 1,
		Vector2i(4, 4), true)
	ctx.knowledge.enemy_mix = {&"unit.spearman": 1.0} as Dictionary[StringName, float]
	assert_gt(AIArmyComposer.counter_score(ctx, &"unit.thunderclap_bomb"), 0.0)
	assert_ne(AIArmyComposer.choose(ctx, workshop), &"", "the workshop offers something to train")
