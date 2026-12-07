extends GutTest
## Contextual combat orders (COMBAT.md §8): right click on an enemy means
## Attack, on an animal Hunt (workers) or Attack (soldiers), rams only take
## buildings, and a selected production building takes a rally point.

const PLAYER: int = CombatFixture.PLAYER
const ENEMY: int = CombatFixture.ENEMY

var _sim: MatchSimulation


func before_each() -> void:
	_sim = CombatFixture.simulation()


func _resolve(units: Array[Entity], cell: Vector2i, unit_under: int = 0) -> Command:
	return OrderResolver.resolve(_sim.world, PLAYER, CombatFixture.ids(units), cell, unit_under)


func test_enemy_unit_under_the_cursor_means_attack() -> void:
	var soldiers: Array[Entity] = [CombatFixture.unit(_sim, CombatFixture.MILITIA, PLAYER, Vector2i(5, 5))]
	var enemy: Entity = CombatFixture.unit(_sim, CombatFixture.ARCHER, ENEMY, Vector2i(12, 5))
	var attack: AttackCommand = _resolve(soldiers, Vector2i(12, 5), enemy.id) as AttackCommand
	assert_not_null(attack)
	assert_eq(attack.target_unit, enemy.id)
	assert_eq(attack.target_building, 0)
	var friend: Entity = CombatFixture.unit(_sim, CombatFixture.ARCHER, PLAYER, Vector2i(8, 8))
	assert_true(_resolve(soldiers, Vector2i(8, 8), friend.id) is MoveCommand, "own unit: move")


func test_enemy_building_means_attack_and_rams_only_take_buildings() -> void:
	var rams: Array[Entity] = [CombatFixture.unit(_sim, CombatFixture.RAM, PLAYER, Vector2i(5, 5))]
	var barracks: Building = CombatFixture.building(_sim, CombatFixture.BARRACKS, ENEMY, Vector2i(20, 20))
	var attack: AttackCommand = _resolve(rams, Vector2i(21, 21)) as AttackCommand
	assert_not_null(attack)
	assert_eq(attack.target_building, barracks.id)
	var enemy: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, ENEMY, Vector2i(12, 5))
	assert_true(_resolve(rams, Vector2i(12, 5), enemy.id) is MoveCommand, "rams do not attack units")
	var own: Building = CombatFixture.building(_sim, CombatFixture.HOUSE, PLAYER, Vector2i(30, 30))
	assert_false(_resolve(rams, Vector2i(30, 30)) is AttackCommand, "never an own building")
	assert_ne(own.id, 0)


func test_animals_are_hunted_by_workers_and_attacked_by_soldiers() -> void:
	var deer: Entity = CombatFixture.unit(_sim, &"unit.deer", 0, Vector2i(25, 25))
	var villagers: Array[Entity] = [CombatFixture.unit(_sim, CombatFixture.VILLAGER, PLAYER, Vector2i(5, 5))]
	var soldiers: Array[Entity] = [CombatFixture.unit(_sim, CombatFixture.ARCHER, PLAYER, Vector2i(6, 5))]
	assert_true(_resolve(villagers, Vector2i(25, 25), deer.id) is GatherCommand, "hunt")
	var attack: AttackCommand = _resolve(soldiers, Vector2i(25, 25), deer.id) as AttackCommand
	assert_eq(attack.target_unit, deer.id, "soldiers attack")


func test_rally_point_only_for_own_complete_producers_inside_the_map() -> void:
	var barracks: Building = CombatFixture.building(_sim, CombatFixture.BARRACKS, PLAYER, Vector2i(10, 10))
	var rally: SetRallyPointCommand = OrderResolver.rally_order(_sim.world, PLAYER, barracks.id, Vector2i(20, 12)) \
		as SetRallyPointCommand
	assert_not_null(rally)
	assert_eq(rally.cell, Vector2i(20, 12))
	assert_null(OrderResolver.rally_order(_sim.world, PLAYER, barracks.id, Vector2i(-1, 3)), "outside")
	var house: Building = CombatFixture.building(_sim, CombatFixture.HOUSE, PLAYER, Vector2i(30, 30))
	assert_null(OrderResolver.rally_order(_sim.world, PLAYER, house.id, Vector2i(20, 12)), "trains nothing")
	var unfinished: Building = CombatFixture.building(_sim, CombatFixture.BARRACKS, PLAYER, Vector2i(30, 5), false)
	assert_null(OrderResolver.rally_order(_sim.world, PLAYER, unfinished.id, Vector2i(20, 12)), "not built")
	var theirs: Building = CombatFixture.building(_sim, CombatFixture.BARRACKS, ENEMY, Vector2i(5, 30))
	assert_null(OrderResolver.rally_order(_sim.world, PLAYER, theirs.id, Vector2i(20, 12)), "not ours")
