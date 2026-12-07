extends GutTest
## Combat behaviour (COMBAT.md §3–7): acquisition, retaliation and help,
## hysteresis, chase and leash, ordered retreat, attack timing and orders.

var _sim: MatchSimulation


func before_each() -> void:
	_sim = CombatFixture.simulation()


func _step_until(condition: Callable, max_ticks: int) -> int:
	for tick: int in max_ticks:
		if condition.call():
			return tick
		_sim.step()
	return -1


func test_idle_soldiers_engage_enemies_in_sight_only() -> void:
	var militia: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(10, 10))
	var far: Entity = CombatFixture.unit(_sim, CombatFixture.SPEARMAN, 2, Vector2i(17, 10))
	_sim.step(20)
	assert_false(militia.combat.has_target(), "7 cells: out of sight (6)")
	var near: Entity = CombatFixture.unit(_sim, CombatFixture.SPEARMAN, 2, Vector2i(10, 15))
	_sim.step(5)
	assert_eq(militia.combat.target_unit, near.id, "acquired within one scan (5 Hz)")
	assert_false(militia.combat.ordered)
	assert_ne(militia.combat.target_unit, far.id)


func test_villagers_and_animals_never_engage_on_their_own() -> void:
	var villager: Entity = CombatFixture.unit(_sim, CombatFixture.VILLAGER, 1, Vector2i(10, 10))
	CombatFixture.unit(_sim, CombatFixture.VILLAGER, 2, Vector2i(12, 10))
	var militia: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(30, 30))
	var deer: int = EconomyFixture.deer(_sim, Vector2i(31, 31))
	_sim.step(20)
	assert_false(villager.combat.has_target(), "villagers only fight when ordered")
	assert_false(militia.combat.has_target(), "wild animals are not attacked automatically")
	_sim.submit(AttackCommand.new(1, PackedInt32Array([militia.id]), deer))
	var killed: int = _step_until(func() -> bool: return not _sim.world.has_entity(deer), 200)
	assert_gt(killed, 0, "an ordered attack kills the deer")
	var carcass: MapObstacle = _sim.world.map.get_obstacle_at(Vector2i(31, 31))
	assert_true(carcass != null and carcass.def.id == &"obstacle.carcass", "the meat stays for the hunters")


func test_struck_units_answer_and_allies_come_to_help() -> void:
	var catapult: Entity = CombatFixture.unit(_sim, CombatFixture.CATAPULT, 2, Vector2i(20, 10))
	var target: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(13, 10))
	var friend: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(11, 13))
	_sim.submit(AttackCommand.new(2, PackedInt32Array([catapult.id]), target.id))
	_step_until(func() -> bool: return target.hp < target.def.max_hp, 400)
	assert_lt(target.hp, target.def.max_hp, "hit from out of sight (range 7 > sight 6)")
	_sim.step(5)
	assert_eq(target.combat.target_unit, catapult.id, "retaliation")
	assert_eq(friend.combat.target_unit, catapult.id, "help: the ally's attacker becomes the target")


func test_no_target_thrashing_in_a_stable_fight() -> void:
	var swaps: Dictionary[int, int] = {}
	var last: Dictionary[int, int] = {}
	CombatFixture.army(_sim, CombatFixture.MILITIA, 1, Vector2i(10, 10), 10)
	CombatFixture.army(_sim, CombatFixture.MILITIA, 2, Vector2i(10, 14), 10, 5, true)
	for tick: int in 400:
		_sim.step()
		for entity: Entity in _sim.world.get_entities():
			var current: int = entity.combat.target_unit
			if last.get(entity.id, 0) != 0 and current != 0 and current != last[entity.id]:
				swaps[entity.id] = swaps.get(entity.id, 0) + 1
			last[entity.id] = current
	for unit_id: int in swaps:
		assert_lte(swaps[unit_id], 400 / 20, "unit %d swaps at most once per second" % unit_id)


func test_melee_cancels_but_ranged_releases_when_the_target_steps_away() -> void:
	var archer: Entity = CombatFixture.unit(_sim, CombatFixture.ARCHER, 1, Vector2i(10, 10))
	var target: Entity = CombatFixture.unit(_sim, CombatFixture.VILLAGER, 2, Vector2i(14, 10))
	_sim.submit(AttackCommand.new(1, PackedInt32Array([archer.id]), target.id))
	_step_until(func() -> bool: return archer.combat.windup > 0, 40)
	target.position = Vector2(20.5, 10.5)  # teleport out of range mid-windup (test only)
	_sim.world.rebuild_occupancy()
	_step_until(func() -> bool: return _sim.world.projectiles.size() > 0, 20)
	assert_eq(_sim.world.projectiles.size(), 1, "the arrow leaves anyway")
	var hit: int = _step_until(func() -> bool: return target.hp < target.def.max_hp, 60)
	assert_gt(hit, 0, "single-target arrows follow their target")


func test_attack_timing_follows_windup_and_cooldown() -> void:
	var militia: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(10, 10))
	var dummy: Entity = CombatFixture.unit(_sim, CombatFixture.RAM, 2, Vector2i(11, 10))
	dummy.hp = dummy.def.max_hp
	_sim.submit(AttackCommand.new(1, PackedInt32Array([militia.id]), dummy.id))
	var ticks: PackedInt32Array = PackedInt32Array()
	for tick: int in 130:
		_sim.step()
		for event: Dictionary in _sim.world.drain_events():
			if event["type"] == &"unit_damaged" and event["attacker"] == militia.id:
				ticks.append(_sim.world.tick_count)
	assert_eq(ticks.size(), 4, "a hit every 2 s: ticks 9, 49, 89, 129")
	assert_eq(ticks[1] - ticks[0], 40, "cooldown 2.0 s = 40 ticks")
	assert_eq(ticks[0], 1 + 8, "order and attack start in tick 1, hit after the windup (0.4 s = 8 ticks)")


func test_leash_brings_auto_engaged_units_back() -> void:
	var militia: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(10, 10))
	var scout: Entity = CombatFixture.unit(_sim, CombatFixture.SCOUT, 2, Vector2i(14, 10))
	scout.def = scout.def.duplicate() as UnitDef
	scout.def.auto_attack = false  # a bait that runs away
	_sim.step(6)
	assert_eq(militia.combat.target_unit, scout.id)
	_sim.submit(MoveCommand.new(2, PackedInt32Array([scout.id]), Vector2i(40, 10)))
	var returned: int = _step_until(func() -> bool: return militia.state == Entity.State.RETREATING, 300)
	assert_gt(returned, 0, "gives up the chase")
	assert_lte(militia.position.x, 10.5 + _sim.world.rules.combat_leash + 2.0, "within the leash")
	_step_until(func() -> bool: return militia.state == Entity.State.IDLE, 300)
	assert_lte(militia.get_cell().distance_to(Vector2i(10, 10)), 1.5, "back where the fight started")


func test_ordered_retreat_ignores_enemies_until_home() -> void:
	CombatFixture.building(_sim, CombatFixture.HOUSE, 1, Vector2i(2, 10))
	var militia: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(14, 10))
	var enemy: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 2, Vector2i(15, 10))
	_sim.step(10)
	assert_eq(militia.combat.target_unit, enemy.id)
	_sim.submit(RetreatCommand.new(1, PackedInt32Array([militia.id])))
	_sim.step(2)
	assert_eq(militia.state, Entity.State.RETREATING)
	assert_false(militia.combat.has_target())
	var arrived: int = _step_until(func() -> bool: return not militia.combat.retreating, 400)
	assert_gt(arrived, 0)
	assert_true(Approach.is_at(Rect2i(Vector2i(2, 10), Vector2i(2, 2)), militia.get_cell(), false), "next to the house")


func test_new_orders_replace_the_combat_order() -> void:
	var militia: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(10, 10))
	var enemy: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 2, Vector2i(12, 10))
	_sim.submit(AttackCommand.new(1, PackedInt32Array([militia.id]), enemy.id))
	_sim.step(2)
	assert_true(militia.combat.ordered)
	_sim.submit(MoveCommand.new(1, PackedInt32Array([militia.id]), Vector2i(10, 30)))
	_sim.step(1)
	assert_false(militia.combat.has_target(), "a move order drops the target")
	_sim.submit(StopCommand.new(1, PackedInt32Array([militia.id])))
	_sim.step(1)
	assert_false(militia.combat.has_target())


func test_attack_orders_are_validated() -> void:
	var ram: Entity = CombatFixture.unit(_sim, CombatFixture.RAM, 1, Vector2i(10, 10))
	var own: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(12, 10))
	var enemy: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 2, Vector2i(14, 10))
	var processor: CommandProcessor = _sim.processor
	assert_false(processor.execute(_sim.world, AttackCommand.new(1, PackedInt32Array([own.id]), own.id)).ok, "own unit")
	assert_false(processor.execute(_sim.world, AttackCommand.new(1, PackedInt32Array([ram.id]), enemy.id)).ok,
		"rams only attack buildings")
	assert_false(processor.execute(_sim.world, AttackCommand.new(2, PackedInt32Array([own.id]), enemy.id)).ok,
		"units of another player")
	assert_true(processor.execute(_sim.world, AttackCommand.new(1, PackedInt32Array([own.id, ram.id]), enemy.id)).ok)
	assert_true(own.combat.ordered)
	assert_false(ram.combat.has_target())
