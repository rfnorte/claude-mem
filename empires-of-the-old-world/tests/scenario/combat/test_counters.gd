extends GutTest
## Balance tests with the real data (GAME_BALANCE §4): 1v1 duels of §4.1
## (winner and number of hits) and equal-cost battles of the "✔✔" counters of
## the matrix (§4.2: the counter wins keeping ≥ 40% of its army), from both
## sides of the field. Melee mirrors of armies of the same shape stay even.

const BUDGET: int = 600
const KEEP: float = 0.4


func _duel(attacker_id: StringName, defender_id: StringName) -> Array[int]:
	var sim: MatchSimulation = CombatFixture.simulation()
	var attacker: Entity = CombatFixture.unit(sim, attacker_id, CombatFixture.PLAYER, Vector2i(10, 10))
	var defender: Entity = CombatFixture.unit(sim, defender_id, CombatFixture.ENEMY, Vector2i(15, 10))
	var events: Array[Dictionary] = CombatFixture.fight(sim)
	var hits: int = 0
	for event: Dictionary in CombatFixture.events_of(events, &"unit_damaged"):
		hits += 1 if event["attacker"] == attacker.id else 0
	return [1 if sim.world.has_entity(attacker.id) else 0, 1 if sim.world.has_entity(defender.id) else 0, hits]


func test_duels_of_the_balance_table() -> void:
	var table: Array[Array] = [
		[CombatFixture.SPEARMAN, CombatFixture.SCOUT, 4],
		[CombatFixture.SCOUT, CombatFixture.ARCHER, 4],
		[CombatFixture.ARCHER, CombatFixture.SPEARMAN, 7],
		[CombatFixture.SKIRMISHER, CombatFixture.ARCHER, 6],
		[CombatFixture.MILITIA, CombatFixture.SPEARMAN, 9],
	]
	for row: Array in table:
		var attacker: StringName = row[0]
		var defender: StringName = row[1]
		var hits: int = row[2]
		var result: Array[int] = _duel(attacker, defender)
		assert_eq(result[0], 1, "%s survives against %s" % [attacker, defender])
		assert_eq(result[1], 0, "%s dies" % defender)
		assert_eq(result[2], hits, "%s needs %d hits" % [attacker, hits])


func _battle(counter: StringName, countered: StringName, flipped: bool = false) -> Array[int]:
	var sim: MatchSimulation = CombatFixture.simulation()
	var counter_count: int = CombatFixture.count_for(sim, counter, BUDGET)
	var other_count: int = CombatFixture.count_for(sim, countered, BUDGET)
	var left: Vector2i = Vector2i(10, 15)
	var right: Vector2i = Vector2i(19, 15)
	CombatFixture.army(sim, counter, CombatFixture.PLAYER, right if flipped else left, counter_count, 5, flipped)
	CombatFixture.army(sim, countered, CombatFixture.ENEMY, left if flipped else right, other_count, 5, not flipped)
	CombatFixture.battle(sim)
	return [CombatFixture.alive(sim, CombatFixture.PLAYER), counter_count, CombatFixture.alive(sim, CombatFixture.ENEMY)]


func test_strong_counters_win_equal_cost_battles() -> void:
	var counters: Array[Array] = [
		[CombatFixture.SPEARMAN, CombatFixture.KNIGHT], [CombatFixture.SPEARMAN, CombatFixture.SCOUT],
		[CombatFixture.SCOUT, CombatFixture.ARCHER], [CombatFixture.KNIGHT, CombatFixture.ARCHER],
		[CombatFixture.ARCHER, CombatFixture.SPEARMAN], [CombatFixture.SKIRMISHER, CombatFixture.ARCHER],
		[CombatFixture.MILITIA, CombatFixture.SKIRMISHER], [CombatFixture.SCOUT, CombatFixture.CATAPULT],
		[CombatFixture.MILITIA, CombatFixture.CATAPULT],
	]
	for pair: Array in counters:
		var counter: StringName = pair[0]
		var countered: StringName = pair[1]
		for flipped: bool in [false, true]:
			var result: Array[int] = _battle(counter, countered, flipped)
			var label: String = "%s vs %s%s: %d/%d left" % [counter, countered, " (sides swapped)" if flipped else "",
				result[0], result[1]]
			assert_eq(result[2], 0, label + ", enemy wiped out")
			assert_gte(float(result[0]) / result[1], KEEP, label)


func test_melee_mirror_has_no_decisive_side() -> void:
	for unit_id: StringName in [CombatFixture.SPEARMAN, CombatFixture.MILITIA]:
		var result: Array[int] = _battle(unit_id, unit_id)
		var winner_left: int = maxi(result[0], result[2])
		assert_lte(float(winner_left) / result[1], 0.5, "%s mirror: %d vs %d left" % [unit_id, result[0], result[2]])
