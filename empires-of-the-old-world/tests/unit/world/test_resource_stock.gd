extends GutTest
## ResourceStock and PlayerState (ECONOMY.md §1, §7): no negative values, atomic
## spending and refunds, stock limit, serialisation.

const FOOD: StringName = ResourceStock.FOOD
const WOOD: StringName = ResourceStock.WOOD
const STONE: StringName = ResourceStock.STONE
const GOLD: StringName = ResourceStock.GOLD


func _stock(food: int, wood: int, stone: int, gold: int) -> ResourceStock:
	var stock: ResourceStock = ResourceStock.new()
	assert_true(stock.add_all({FOOD: food, WOOD: wood, STONE: stone, GOLD: gold}))
	return stock


func test_starts_empty_with_four_types() -> void:
	var stock: ResourceStock = ResourceStock.new()
	assert_eq(ResourceStock.TYPES.size(), 4)
	for resource_type: StringName in ResourceStock.TYPES:
		assert_eq(stock.amount(resource_type), 0)
	assert_eq(stock.total(), 0)


func test_add_rejects_negative_unknown_and_overflow() -> void:
	var stock: ResourceStock = _stock(10, 0, 0, 0)
	stock.limit = 100
	assert_false(stock.add(FOOD, -1), "negative")
	assert_false(stock.add(&"iron", 5), "unknown type")
	assert_false(stock.add(FOOD, 91), "over the limit")
	assert_eq(stock.amount(FOOD), 10, "nothing changed")
	assert_true(stock.add(FOOD, 90))
	assert_eq(stock.amount(FOOD), 100)


func test_spend_is_all_or_nothing() -> void:
	var stock: ResourceStock = _stock(50, 100, 20, 0)
	assert_false(stock.spend({WOOD: 60, STONE: 30}), "stone missing")
	assert_eq(stock.amount(WOOD), 100, "wood untouched")
	assert_eq(stock.amount(STONE), 20)
	assert_true(stock.spend({WOOD: 60, STONE: 20}))
	assert_eq(stock.amount(WOOD), 40)
	assert_eq(stock.amount(STONE), 0)


func test_negative_or_unknown_costs_are_refused() -> void:
	var stock: ResourceStock = _stock(10, 10, 10, 10)
	assert_false(stock.spend({WOOD: -50}), "a negative cost would create resources")
	assert_false(stock.spend({&"iron": 1}))
	assert_false(stock.add_all({FOOD: 5, WOOD: -1}))
	assert_eq(stock.total(), 40)


func test_add_all_is_atomic_against_the_limit() -> void:
	var stock: ResourceStock = _stock(0, 95, 0, 0)
	stock.limit = 100
	assert_false(stock.add_all({FOOD: 10, WOOD: 10}))
	assert_eq(stock.amount(FOOD), 0, "food not added when wood overflows")
	assert_true(stock.add_all({FOOD: 10, WOOD: 5}))


func test_round_trip_and_invalid_data() -> void:
	var stock: ResourceStock = _stock(1, 2, 3, 4)
	var restored: ResourceStock = ResourceStock.from_dict(EconomyFixture.json(stock.to_dict()))
	assert_eq(restored.to_dict(), stock.to_dict())
	assert_null(ResourceStock.from_dict({"food": -1}))
	assert_null(ResourceStock.from_dict({"wood": 2.5}))
	assert_null(ResourceStock.from_dict({"gold": "many"}))


func test_player_state_round_trip_and_room() -> void:
	var player: PlayerState = PlayerState.new(3)
	player.stock.add(GOLD, 70)
	player.population_used = 4
	player.population_cap = 10
	assert_eq(player.population_room(), 6)
	var restored: PlayerState = PlayerState.from_dict(EconomyFixture.json(player.to_dict()))
	assert_eq(restored.id, 3)
	assert_eq(restored.stock.amount(GOLD), 70)
	assert_eq(restored.population_used, 4)
	assert_eq(restored.population_cap, 10)
	player.population_used = 12
	assert_eq(player.population_room(), 0, "never negative")
	assert_null(PlayerState.from_dict({"id": 1, "stock": {"food": -5}}))


func test_rules_start_every_player_with_the_same_stock() -> void:
	var rules: GameRules = World.load_rules()
	var world: World = World.new(WorldMap.create_default(Vector2i(16, 16)), World.load_unit_defs())
	var player: PlayerState = world.add_player(1)
	for resource_type: StringName in ResourceStock.TYPES:
		var expected: int = rules.starting_resources.get(resource_type, 0)
		assert_eq(player.stock.amount(resource_type), expected)
	assert_eq(player.stock.limit, rules.stock_limit)
	assert_same(world.add_player(1), player, "adding twice returns the same player")
