extends GutTest
## Whole-match AI scenarios (AI.md §8): economy growth, defence against a raid,
## attacks that destroy structures, a complete match with a winner, and the
## determinism / save-load contract of a match with AIs.

const TICKS_PER_MINUTE: int = 1200


func _match(levels: Array[StringName], rng_seed: int, civs: Array[StringName] = [&"civ.byzantine", &"civ.viking"]) -> MatchSimulation:
	var request: MapRequest = MapRequest.new(MapRequest.Template.CONTINENTAL, Vector2i(96, 96), rng_seed)
	var sim: MatchSimulation = MatchStart.ai_match(request, levels, civs)
	assert_not_null(sim, "seed %d has two starts" % rng_seed)
	return sim


## AI state without its CPU timings (the only part that is not deterministic).
func _ai_state(sim: MatchSimulation) -> Array:
	var states: Array = []
	for ai: AIPlayer in sim.ais:
		var data: Dictionary = ai.to_dict()
		data.erase("metrics")
		states.append(data)
	return states


func _count(sim: MatchSimulation, player_id: int, def_id: StringName) -> int:
	var count: int = 0
	for building: Building in sim.world.get_buildings():
		if building.owner == player_id and building.def.id == def_id and building.complete:
			count += 1
	return count


func test_normal_ai_grows_its_economy_houses_and_researches() -> void:
	var sim: MatchSimulation = _match([&"normal", &"normal"], 1)
	sim.step(TICKS_PER_MINUTE * 15)
	for ai: AIPlayer in sim.ais:
		var player: PlayerState = sim.world.get_player(ai.player_id)
		var label: String = "AI %d" % ai.player_id
		assert_gte(ai.ctx.census.villagers.size(), 22, label + " villagers")
		assert_true(player.age >= 2 or ai.state() == AIStrategy.State.EXPANSION, label + " goes for the next age")
		assert_gte(_count(sim, ai.player_id, &"building.house"), 3, label + " houses")
		assert_gt(player.population_room(), 0, label + " not housed in")
		assert_false(player.researched.is_empty(), label + " researched a technology")
		var sent: float = sim.world.stats.get(CommandSystem.player_stat(&"commands", ai.player_id), 0.0)
		var rejected: float = sim.world.stats.get(CommandSystem.player_stat(&"commands_rejected", ai.player_id), 0.0)
		assert_gt(sent, 50.0, label + " acts")
		assert_lt(rejected / sent, 0.02, label + " rejected commands")
		assert_gt(ai.ctx.decisions.size(), 0, label + " logs its reasons")


## Regression (F7 soak, seed 16): a deer walled off from the base had idle
## villagers sent to hunt it again and again; the orders spent the whole action
## budget and the AI built no house for five minutes (15 villagers at 12 min).
func test_unreachable_animal_does_not_starve_the_action_budget() -> void:
	var sim: MatchSimulation = _match([&"normal", &"normal"], 16)
	sim.step(TICKS_PER_MINUTE * 12)
	var ai: AIPlayer = sim.get_ai(1)
	assert_gte(ai.ctx.census.villagers.size(), 20)
	assert_lt(ai.ctx.commands_skipped, 20, "the budget is not drained by futile orders")


func test_a_raid_is_answered_and_the_economy_resumes() -> void:
	var sim: MatchSimulation = _match([&"normal", &"normal"], 2)
	sim.step(TICKS_PER_MINUTE * 6)
	var ai: AIPlayer = sim.get_ai(1)
	var raiders: Array[Entity] = sim.spawn_units(&"unit.militia", 2, Vector2i(ai.ctx.census.base_centre()) + Vector2i(5, 5), 3)
	assert_eq(raiders.size(), 3)
	var defended: bool = false
	for _i: int in 90:
		sim.step(20)
		defended = defended or ai.state() == AIStrategy.State.DEFENSE
	assert_true(defended, "the raid put the AI in DEFENSE")
	for raider: Entity in raiders:
		assert_false(sim.world.has_entity(raider.id) and sim.world.get_entity(raider.id).hp > 0, "raider %d beaten" % raider.id)
	sim.step(TICKS_PER_MINUTE)
	assert_ne(ai.state(), AIStrategy.State.DEFENSE, "back to work once the threat is gone")
	assert_true(Array(ai.ctx.decisions).any(func(line: String) -> bool: return line.contains("-> defense")), "the switch is logged")


func test_hard_ai_destroys_enemy_structures_and_wins_against_easy() -> void:
	var sim: MatchSimulation = _match([&"hard", &"easy"], 1, [&"civ.viking", &"civ.mongol"])
	var buildings_lost: int = 0
	var winner: int = -1
	var limit: int = TICKS_PER_MINUTE * 45
	while sim.world.tick_count < limit and winner < 0:
		sim.step(20)
		for event: Dictionary in sim.world.drain_events():
			var type: StringName = event.get("type", &"")
			var owner_id: int = event.get("owner", 0)
			if type == &"building_destroyed" and owner_id == 2:
				buildings_lost += 1
			elif type == &"match_ended":
				winner = event.get("winner", 0)
	assert_eq(winner, 1, "Hard wins the full match")
	assert_gt(buildings_lost, 3, "by destroying the enemy's buildings")
	assert_true(sim.victory.is_defeated(2))
	var hard: AIPlayer = sim.get_ai(1)
	assert_gte(hard.metrics.attacks, 1)
	assert_lt(hard.metrics.usec_total / float(maxi(hard.metrics.updates, 1)) / 1000.0, 1.0, "under 1 ms per AI update on average")


func test_match_with_ais_is_deterministic_and_survives_save_load() -> void:
	var first: MatchSimulation = _match([&"normal", &"hard"], 3)
	var second: MatchSimulation = _match([&"normal", &"hard"], 3)
	first.step(TICKS_PER_MINUTE * 4)
	second.step(TICKS_PER_MINUTE * 4)
	assert_eq(first.world.state_hash(), second.world.state_hash(), "same seed, same match")
	assert_eq(_ai_state(first), _ai_state(second))
	var data: Dictionary = EconomyFixture.json(first.to_dict())
	var world: World = first.world
	var restored: MatchSimulation = MatchSimulation.from_dict(data, world.map.terrains, world.map.obstacle_defs, world.unit_defs)
	assert_not_null(restored)
	assert_eq(restored.ais.size(), 2)
	assert_eq(restored.world.state_hash(), first.world.state_hash())
	first.step(TICKS_PER_MINUTE * 2)
	restored.step(TICKS_PER_MINUTE * 2)
	assert_eq(restored.world.state_hash(), first.world.state_hash(), "a loaded match goes on identically")
	assert_eq(_ai_state(restored), _ai_state(first))


func test_data_without_ai_loads_as_a_match_without_opponents() -> void:
	var sim: MatchSimulation = _match([&"easy", &"easy"], 4)
	sim.step(TICKS_PER_MINUTE)
	var data: Dictionary = EconomyFixture.json(sim.to_dict())
	data.erase("ai")
	var world: World = sim.world
	var restored: MatchSimulation = MatchSimulation.from_dict(data, world.map.terrains, world.map.obstacle_defs, world.unit_defs)
	assert_not_null(restored)
	assert_eq(restored.ais.size(), 0)
	restored.step(100)
	data["ai"] = [{"player": 1, "difficulty": "impossible"}]
	assert_null(MatchSimulation.from_dict(data, world.map.terrains, world.map.obstacle_defs, world.unit_defs), "an unknown difficulty is invalid data")


## Regression (F10): the shortfall the economy reads at the next decision and the
## buildings with no room were not saved, so a loaded AI split its villagers differently.
func test_round_trip_keeps_the_decision_carry_over() -> void:
	var sim: MatchSimulation = _match([&"normal", &"normal"], 3)
	sim.step(TICKS_PER_MINUTE)
	var ai: AIPlayer = sim.get_ai(1)
	ai.ctx.shortfall[&"food"] = 74
	ai.ctx.shortfall[&"wood"] = 12
	ai.builder.no_room_until[&"building.house"] = 81.5
	var restored: AIPlayer = AIPlayer.from_dict(ai.to_dict(), sim.world, func(_command: Command) -> void: pass)
	assert_eq(restored.ctx.shortfall, ai.ctx.shortfall)
	assert_eq(restored.builder.no_room_until, ai.builder.no_room_until)
