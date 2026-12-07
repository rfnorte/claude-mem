extends GutTest
## Economy state in the World (ECONOMY.md §8–9): buildings, work orders,
## resource sources and the v2 save format (with v1 migration).

var _sim: MatchSimulation


func before_each() -> void:
	_sim = EconomyFixture.simulation()


func test_building_stages_and_hit_points() -> void:
	var house: Building = EconomyFixture.place(_sim, EconomyFixture.HOUSE, Vector2i(4, 4), EconomyFixture.PLAYER, false)
	assert_eq(house.stage(), Building.Stage.FOUNDATION)
	assert_eq(house.hp(), roundi(house.def.max_hp * 0.1))
	house.progress = 0.34
	assert_eq(house.stage(), Building.Stage.FRAME)
	house.progress = 0.67
	assert_eq(house.stage(), Building.Stage.WALLS)
	assert_false(house.accepts(&"wood"))
	house.progress = 1.0
	house.complete = true
	assert_eq(house.stage(), Building.Stage.COMPLETE)
	assert_eq(house.hp(), house.def.max_hp)


func test_only_finished_drop_offs_accept_their_types() -> void:
	var camp: Building = EconomyFixture.place(_sim, EconomyFixture.LUMBER_CAMP, Vector2i(4, 4), EconomyFixture.PLAYER, false)
	assert_false(camp.accepts(&"wood"), "foundation")
	camp.complete = true
	assert_true(camp.accepts(&"wood"))
	assert_false(camp.accepts(&"gold"))
	var centre: Building = EconomyFixture.place(_sim, EconomyFixture.TOWN_CENTER, Vector2i(10, 10))
	for resource_type: StringName in ResourceStock.TYPES:
		assert_true(centre.accepts(resource_type), "town centre takes %s" % resource_type)


func test_building_round_trip() -> void:
	var house: Building = EconomyFixture.place(_sim, EconomyFixture.HOUSE, Vector2i(4, 4), EconomyFixture.OTHER, false)
	house.progress = 0.4
	var data: Dictionary = EconomyFixture.json(house.to_dict())
	var restored: Building = Building.from_dict(data, _sim.world.map.obstacle_defs)
	assert_eq(restored.to_dict(), house.to_dict())
	data["def"] = "obstacle.tree"
	assert_null(Building.from_dict(data, _sim.world.map.obstacle_defs), "not a building def")


func test_work_round_trip_and_clear_keeps_the_load() -> void:
	var work: Work = Work.new()
	work.task = Work.Task.GATHER
	work.phase = Work.Phase.TO_DROPOFF
	work.target_id = 7
	work.target_cell = Vector2i(3, 4)
	work.resource_type = &"wood"
	work.carry_type = &"wood"
	work.carry_amount = 6
	work.progress = 0.25
	var restored: Work = Work.from_dict(EconomyFixture.json(work.to_dict()))
	assert_eq(restored.to_dict(), work.to_dict())
	work.clear()
	assert_false(work.is_active())
	assert_eq(work.carry_amount, 6, "the load stays with the unit")
	assert_null(Work.from_dict({"carry_type": "iron", "carry_amount": 3}))
	assert_null(Work.from_dict({"carry_type": "wood", "carry_amount": -3}))


func test_take_resource_never_goes_below_zero_and_removes_the_source() -> void:
	var world: World = _sim.world
	var tree: int = world.map.place_obstacle(EconomyFixture.TREE, Vector2i(5, 5))
	assert_eq(world.resource_left(tree), 100)
	assert_eq(world.take_resource(tree, 40), 40)
	assert_eq(world.resource_left(tree), 60)
	assert_eq(world.take_resource(tree, -5), 0, "negative request")
	assert_eq(world.take_resource(tree, 500), 60, "only what is left")
	assert_null(world.map.get_obstacle(tree), "depleted source removed")
	assert_eq(world.take_resource(tree, 1), 0)
	assert_eq(EconomyFixture.events_of(world.drain_events(), &"resource_depleted").size(), 1)
	assert_eq(world.resource_left(world.map.place_obstacle(&"obstacle.rock", Vector2i(9, 9))), 0, "rocks are not sources")


func test_world_v2_round_trip_keeps_the_economy() -> void:
	var world: World = _sim.world
	EconomyFixture.place(_sim, EconomyFixture.TOWN_CENTER, Vector2i(10, 10))
	var house: Building = EconomyFixture.place(_sim, EconomyFixture.HOUSE, Vector2i(3, 3), EconomyFixture.PLAYER, false)
	house.progress = 0.5
	var tree: int = world.map.place_obstacle(EconomyFixture.TREE, Vector2i(20, 20))
	world.take_resource(tree, 30)
	world.get_player(EconomyFixture.PLAYER).stock.add(&"gold", 11)
	var ids: PackedInt32Array = EconomyFixture.villagers(_sim, [Vector2i(16, 16)])
	world.get_entity(ids[0]).work.carry_type = &"wood"
	world.get_entity(ids[0]).work.carry_amount = 4
	var data: Dictionary = EconomyFixture.json(world.to_dict())
	var version: int = data["version"]
	assert_eq(version, World.SAVE_VERSION)
	var restored: World = World.from_dict(data, world.map.terrains, world.map.obstacle_defs, world.unit_defs)
	assert_not_null(restored)
	assert_eq(restored.state_hash(), world.state_hash())
	assert_eq(restored.resource_left(tree), 70)
	assert_almost_eq(restored.get_building(house.id).progress, 0.5, 1e-6)
	assert_eq(restored.get_player(EconomyFixture.PLAYER).stock.amount(&"gold"), world.get_player(EconomyFixture.PLAYER).stock.amount(&"gold"))


func test_v1_world_data_still_loads() -> void:
	var world: World = _sim.world
	EconomyFixture.villagers(_sim, [Vector2i(5, 5)])
	var data: Dictionary = EconomyFixture.json(world.to_dict())
	data["version"] = 1
	for key: String in ["players", "buildings", "resources"]:
		data.erase(key)
	var restored: World = World.from_dict(data, world.map.terrains, world.map.obstacle_defs, world.unit_defs)
	assert_not_null(restored, "v1 data has no economy part")
	assert_eq(restored.entity_count(), 1)
	assert_true(restored.players.is_empty())


func test_inconsistent_economy_data_is_refused() -> void:
	var world: World = _sim.world
	var tree: int = world.map.place_obstacle(EconomyFixture.TREE, Vector2i(20, 20))
	var house: Building = EconomyFixture.place(_sim, EconomyFixture.HOUSE, Vector2i(3, 3))
	var data: Dictionary = EconomyFixture.json(world.to_dict())
	var terrains: DefCatalog = world.map.terrains
	var objects: DefCatalog = world.map.obstacle_defs
	var units: DefCatalog = world.unit_defs
	var too_much: Dictionary = data.duplicate(true)
	too_much["resources"] = [[tree, 101]]
	assert_null(World.from_dict(too_much, terrains, objects, units), "more than the source holds")
	var negative: Dictionary = data.duplicate(true)
	negative["resources"] = [[tree, -1]]
	assert_null(World.from_dict(negative, terrains, objects, units), "negative amount")
	var orphan: Dictionary = data.duplicate(true)
	var building_data: Dictionary = orphan["buildings"][0]
	building_data["id"] = house.id + 100
	assert_null(World.from_dict(orphan, terrains, objects, units), "building without its map object")
	var duplicated: Dictionary = data.duplicate(true)
	var player_list: Array = duplicated["players"]
	player_list.append(player_list[0])
	assert_null(World.from_dict(duplicated, terrains, objects, units), "player twice")
	var future: Dictionary = data.duplicate(true)
	future["version"] = World.SAVE_VERSION + 1
	assert_null(World.from_dict(future, terrains, objects, units))


func test_buildings_stay_in_id_order_after_removal_and_shuffled_loading() -> void:
	var world: World = _sim.world
	var first: Building = EconomyFixture.place(_sim, EconomyFixture.HOUSE, Vector2i(2, 2))
	var second: Building = EconomyFixture.place(_sim, EconomyFixture.HOUSE, Vector2i(6, 2))
	var third: Building = EconomyFixture.place(_sim, EconomyFixture.HOUSE, Vector2i(10, 2))
	assert_eq(_ids(world), [first.id, second.id, third.id] as Array[int])
	world.remove_building(second.id)
	assert_eq(_ids(world), [first.id, third.id] as Array[int])
	var data: Dictionary = EconomyFixture.json(world.to_dict())
	var buildings: Array = data["buildings"]
	buildings.reverse()
	var restored: World = World.from_dict(data, world.map.terrains, world.map.obstacle_defs, world.unit_defs)
	assert_eq(_ids(restored), [first.id, third.id] as Array[int], "loading in any order keeps id order")


func _ids(world: World) -> Array[int]:
	var ids: Array[int] = []
	for building: Building in world.get_buildings():
		ids.append(building.id)
	return ids


## A world saved by the F1★b build (save v1, tests/fixtures/saves/world_v1.json) still loads:
## units, their walk and the map come back; the economy part starts empty.
func test_real_v1_save_from_the_previous_phase_loads() -> void:
	var text: String = FileAccess.get_file_as_string("res://tests/fixtures/saves/world_v1.json")
	var data: Dictionary = EconomyFixture.json_text(text)
	var version: int = data["version"]
	assert_eq(version, 1)
	var catalogs: World = _sim.world
	var restored: World = World.from_dict(data, catalogs.map.terrains, catalogs.map.obstacle_defs, catalogs.unit_defs)
	assert_not_null(restored)
	assert_eq(restored.entity_count(), 3)
	assert_eq(restored.tick_count, 10)
	assert_true(restored.get_entity(1).locomotion.is_active(), "still walking")
	assert_eq(restored.get_entity(1).work.task, Work.Task.NONE)
	assert_true(restored.players.is_empty())
	assert_true(restored.get_buildings().is_empty())
	var tree: MapObstacle = restored.map.get_obstacle_at(Vector2i(12, 3))
	assert_eq(restored.resource_left(tree.id), 100, "untouched sources hold their def amount")
	var saved_again: Dictionary = EconomyFixture.json(restored.to_dict())
	var new_version: int = saved_again["version"]
	assert_eq(new_version, World.SAVE_VERSION, "saved again in the current format")
