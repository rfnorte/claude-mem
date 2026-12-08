extends GutTest
## F8 match statistics (MatchStats, save v5): counters from events and deposits,
## the population timeline, the round trip and the migration of a v4 save.

const V4_SAVE: String = "res://tests/fixtures/saves/world_v4.json"


func test_events_count_for_the_right_player() -> void:
	var stats: MatchStats = MatchStats.new()
	stats.record({"type": &"unit_trained", "player": 1})
	stats.record({"type": &"unit_died", "owner": 1, "killer": 77, "killer_owner": 2})
	stats.record({"type": &"building_completed", "player": 1})
	stats.record({"type": &"building_destroyed", "owner": 1, "destroyer": 2})
	stats.record({"type": &"tech_researched", "player": 2})
	stats.record({"type": &"age_reached", "player": 2, "age": 2, "tick": 4800})
	stats.record({"type": &"worker_idle", "unit": 3})
	assert_eq(stats.value(1, "units_trained"), 1)
	assert_eq(stats.value(1, "units_lost"), 1)
	assert_eq(stats.value(2, "units_killed"), 1)
	assert_eq(stats.value(1, "buildings_built"), 1)
	assert_eq(stats.value(1, "buildings_lost"), 1)
	assert_eq(stats.value(2, "buildings_razed"), 1)
	assert_eq(stats.value(2, "techs_researched"), 1)
	assert_eq(stats.age_tick(2, 2), 4800)
	assert_eq(stats.age_tick(2, 3), -1, "not reached")
	assert_eq(stats.age_tick(1, PlayerState.FIRST_AGE), 0)


func test_nature_is_not_counted_and_hunting_is_not_a_kill() -> void:
	var stats: MatchStats = MatchStats.new()
	stats.record({"type": &"unit_died", "owner": 0, "killer": 5, "killer_owner": 1})
	assert_eq(stats.value(1, "units_killed"), 0)
	assert_true(stats.counters.is_empty())
	stats.add(0, "gathered_food", 50)
	assert_true(stats.counters.is_empty())


func test_timeline_halves_when_full() -> void:
	var stats: MatchStats = MatchStats.new()
	for index: int in MatchStats.MAX_SAMPLES + 1:
		var sample: Dictionary[int, Vector2i] = {1: Vector2i(index, 0), 2: Vector2i(index, 1)}
		stats.sample(sample)
	var samples: Array = stats.timeline[1]
	assert_eq(samples.size(), (MatchStats.MAX_SAMPLES + 2) / 2)
	assert_eq(stats.sample_ticks, MatchStats.SAMPLE_TICKS * 2)
	var first: Array = samples[0]
	var second: Array = samples[1]
	var first_population: int = first[0]
	var second_population: int = second[0]
	assert_eq(first_population, 0)
	assert_eq(second_population, 2, "every other sample kept")


func test_round_trip_and_rejection() -> void:
	var stats: MatchStats = MatchStats.new()
	stats.add(1, "gathered_wood", 120)
	stats.add(2, "units_killed", 3)
	stats.record({"type": &"age_reached", "player": 1, "age": 2, "tick": 900})
	var sample: Dictionary[int, Vector2i] = {1: Vector2i(12, 2), 2: Vector2i(9, 0)}
	stats.sample(sample)
	var data: Dictionary = EconomyFixture.json(stats.to_dict())
	var restored: MatchStats = MatchStats.from_dict(data)
	assert_not_null(restored)
	assert_eq(restored.to_dict(), stats.to_dict())
	assert_eq(restored.age_tick(1, 2), 900)
	assert_eq(restored.gathered(1), 120)
	var broken: Dictionary = data.duplicate(true)
	broken["players"]["1"]["counters"]["gathered_wood"] = -5
	assert_null(MatchStats.from_dict(broken), "negative counter")
	broken = data.duplicate(true)
	broken["players"]["1"]["counters"]["score"] = 5
	assert_null(MatchStats.from_dict(broken), "unknown counter")
	broken = data.duplicate(true)
	broken["players"]["1"]["timeline"] = [[1]]
	assert_null(MatchStats.from_dict(broken), "bad sample")


func test_deposits_and_battles_feed_the_stats() -> void:
	var sim: MatchSimulation = EconomyFixture.simulation()
	EconomyFixture.place(sim, EconomyFixture.TOWN_CENTER, Vector2i(4, 4))
	var tree: int = sim.world.map.place_obstacle(EconomyFixture.TREE, Vector2i(12, 6))
	var workers: PackedInt32Array = EconomyFixture.villagers(sim, [Vector2i(10, 6)] as Array[Vector2i])
	sim.submit(GatherCommand.new(EconomyFixture.PLAYER, workers, tree))
	EconomyFixture.run(sim, 1200)
	var wood: int = sim.world.match_stats.value(EconomyFixture.PLAYER, "gathered_wood")
	assert_gt(wood, 0, "deposited wood is counted")
	var diagnostic: float = sim.world.stats.get(&"deposited_wood", 0.0)
	assert_eq(wood, roundi(diagnostic), "same as the diagnostic counter")
	var battle: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32))
	CombatFixture.army(battle, CombatFixture.MILITIA, CombatFixture.PLAYER, Vector2i(8, 10), 4)
	CombatFixture.army(battle, CombatFixture.MILITIA, CombatFixture.ENEMY, Vector2i(12, 10), 1)
	CombatFixture.battle(battle)
	var stats: MatchStats = battle.world.match_stats
	assert_eq(stats.value(CombatFixture.ENEMY, "units_lost"), 1)
	assert_eq(stats.value(CombatFixture.PLAYER, "units_killed"), 1)


func test_world_samples_population_on_schedule() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32))
	CombatFixture.army(sim, CombatFixture.MILITIA, CombatFixture.PLAYER, Vector2i(4, 4), 3)
	EconomyFixture.villagers(sim, [Vector2i(20, 20)] as Array[Vector2i], CombatFixture.PLAYER)
	for _tick: int in MatchStats.SAMPLE_TICKS:
		sim.step()
	var samples: Array = sim.world.match_stats.timeline.get(CombatFixture.PLAYER, [])
	assert_eq(samples.size(), 1)
	var sample: Array = samples[0] if not samples.is_empty() else [0, 0]
	var military: int = sample[1]
	assert_eq(military, 3, "three soldiers, the villager is not military")


func test_world_round_trip_keeps_the_stats() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(32, 32))
	sim.world.match_stats.add(1, "gathered_gold", 40)
	sim.world.match_stats.record({"type": &"age_reached", "player": 1, "age": 2, "tick": 10})
	var world: World = sim.world
	var data: Dictionary = EconomyFixture.json(world.to_dict())
	var version: int = data["version"]
	assert_eq(version, World.SAVE_VERSION)
	var restored: World = World.from_dict(data, world.map.terrains, world.map.obstacle_defs, world.unit_defs)
	assert_not_null(restored)
	assert_eq(restored.match_stats.to_dict(), world.match_stats.to_dict())
	data["match_stats"] = {"players": {"1": {"counters": {"gathered_gold": -1}}}}
	assert_null(World.from_dict(data, world.map.terrains, world.map.obstacle_defs, world.unit_defs))


## A world saved by the F7 build (save v4) loads with empty statistics.
func test_real_v4_save_from_the_previous_phase_loads() -> void:
	var data: Dictionary = EconomyFixture.json_text(FileAccess.get_file_as_string(V4_SAVE))
	var version: int = data["version"]
	assert_eq(version, 4)
	var catalogs: World = CombatFixture.simulation(Vector2i(32, 32)).world
	var restored: World = World.from_dict(data, catalogs.map.terrains, catalogs.map.obstacle_defs, catalogs.unit_defs)
	assert_not_null(restored)
	assert_eq(restored.tick_count, 60)
	assert_eq(restored.get_player(1).civ, &"civ.byzantine")
	assert_true(restored.match_stats.counters.is_empty())
	var saved_again: Dictionary = EconomyFixture.json(restored.to_dict())
	var saved_version: int = saved_again["version"]
	assert_eq(saved_version, World.SAVE_VERSION)
