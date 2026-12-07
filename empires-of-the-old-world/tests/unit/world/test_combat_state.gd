extends GutTest
## Combat and production state (COMBAT.md, F5) and the v3 save format:
## round trips, invalid data, migration of real v2 saves.

var _sim: MatchSimulation


func before_each() -> void:
	_sim = CombatFixture.simulation(Vector2i(32, 32))


func test_combat_round_trip_and_clear() -> void:
	var combat: Combat = Combat.new()
	combat.target_unit = 7
	combat.ordered = true
	combat.anchor = Vector2i(3, 4)
	combat.cooldown = 12
	combat.windup = 3
	combat.repath = 5
	combat.chase_cell = Vector2i(9, 9)
	combat.last_attacker = 11
	var restored: Combat = Combat.from_dict(EconomyFixture.json(combat.to_dict()))
	assert_eq(restored.to_dict(), combat.to_dict())
	combat.clear()
	assert_false(combat.has_target())
	assert_eq(combat.cooldown, 12, "the cooldown survives a new order (no free hit)")
	assert_null(Combat.from_dict({"target_unit": 2, "target_building": 3}), "two targets")


func test_entity_hit_points_round_trip_and_bounds() -> void:
	var knight: Entity = CombatFixture.unit(_sim, CombatFixture.KNIGHT, 1, Vector2i(5, 5))
	assert_eq(knight.hp, 120, "starts at max_hp")
	knight.hp = 33
	knight.combat.target_unit = 4
	var data: Dictionary = EconomyFixture.json(knight.to_dict())
	var restored: Entity = Entity.from_dict(data, _sim.world.unit_defs)
	assert_eq(restored.to_dict(), knight.to_dict())
	data["hp"] = 0
	assert_null(Entity.from_dict(data, _sim.world.unit_defs), "a dead unit is never saved")
	# F6: the bound is the owner's effective max_hp (civilization and techs),
	# so the World codec checks it, not the Entity (test_world_v4).
	data["hp"] = 121
	var world_data: Dictionary = EconomyFixture.json(_sim.world.to_dict())
	var units: Array = world_data["entities"]
	for unit_data: Dictionary in units:
		var unit_id: int = unit_data["id"]
		if unit_id == knight.id:
			unit_data["hp"] = 121
	assert_null(_decode(world_data), "above the owner's effective max_hp")


func test_building_damage_queue_and_rally_round_trip() -> void:
	var barracks: Building = CombatFixture.building(_sim, CombatFixture.BARRACKS, 1, Vector2i(10, 10))
	barracks.damage = 300
	barracks.queue = [&"unit.militia", &"unit.spearman"]
	barracks.train_ticks = 42
	barracks.rally = Vector2i(20, 4)
	assert_eq(barracks.hp(), 900)
	var data: Dictionary = EconomyFixture.json(barracks.to_dict())
	var restored: Building = Building.from_dict(data, _sim.world.map.obstacle_defs)
	assert_eq(restored.to_dict(), barracks.to_dict())
	# F6: what a building may hold depends on the owner's civilization, so the
	# World codec validates the queue (test_world_v4).
	var world_data: Dictionary = EconomyFixture.json(_sim.world.to_dict())
	var buildings: Array = world_data["buildings"]
	for building_data: Dictionary in buildings:
		var building_id: int = building_data["id"]
		if building_id == barracks.id:
			building_data["queue"] = ["unit.knight"]
			building_data["paid"] = [{}]
	assert_null(_decode(world_data), "barracks do not train knights")


func test_damage_stays_when_construction_raises_hit_points() -> void:
	var house: Building = CombatFixture.building(_sim, CombatFixture.HOUSE, 1, Vector2i(4, 4), false)
	house.progress = 0.5
	house.damage = 100
	assert_eq(house.hp(), house.built_hp() - 100)
	house.progress = 1.0
	house.complete = true
	assert_eq(house.hp(), house.def.max_hp - 100)


func test_projectiles_round_trip_in_the_current_world() -> void:
	var archer: Entity = CombatFixture.unit(_sim, CombatFixture.ARCHER, 1, Vector2i(5, 5))
	var target: Entity = CombatFixture.unit(_sim, CombatFixture.SPEARMAN, 2, Vector2i(8, 5))
	_sim.combat_system.resolver.release(_sim.world, archer, target, null)
	var data: Dictionary = EconomyFixture.json(_sim.world.to_dict())
	var version: int = data["version"]
	assert_eq(version, World.SAVE_VERSION)
	var world: World = _sim.world
	var restored: World = World.from_dict(data, world.map.terrains, world.map.obstacle_defs, world.unit_defs)
	assert_eq(restored.projectiles.size(), 1)
	assert_eq(restored.state_hash(), world.state_hash())
	var added: Projectile = restored.projectiles.add(archer.def, 1, Vector2.ZERO, Vector2.ONE)
	assert_eq(added.id, 2, "the id sequence continues")
	var broken: Dictionary = data.duplicate(true)
	broken["projectiles"]["list"][0]["def"] = "unit.unknown"
	assert_null(World.from_dict(broken, world.map.terrains, world.map.obstacle_defs, world.unit_defs))


## A world saved by the F4 build (save v2, tests/fixtures/saves/world_v2.json)
## still loads: work orders, buildings and harvested sources come back; units
## get full hit points, buildings no damage, no queues, no projectiles.
func test_real_v2_save_from_the_previous_phase_loads() -> void:
	var data: Dictionary = EconomyFixture.json_text(FileAccess.get_file_as_string("res://tests/fixtures/saves/world_v2.json"))
	var version: int = data["version"]
	assert_eq(version, 2)
	var catalogs: World = _sim.world
	var restored: World = World.from_dict(data, catalogs.map.terrains, catalogs.map.obstacle_defs, catalogs.unit_defs)
	assert_not_null(restored)
	assert_eq(restored.entity_count(), 4)
	assert_eq(restored.tick_count, 240)
	assert_eq(restored.get_entity(1).work.task, Work.Task.GATHER)
	assert_eq(restored.get_entity(1).work.carry_amount, 3)
	for entity: Entity in restored.get_entities():
		assert_eq(entity.hp, entity.def.max_hp, "unit %d at full health" % entity.id)
		assert_false(entity.combat.has_target())
	var house: Building = restored.get_building(2)
	assert_almost_eq(house.progress, 0.35, 0.01)
	assert_eq(house.damage, 0)
	assert_true(house.queue.is_empty())
	assert_eq(restored.resource_left(3), 97)
	assert_eq(restored.projectiles.size(), 0)
	var sim: MatchSimulation = MatchSimulation.new(restored)
	sim.step(40)
	assert_gt(sim.world.get_building(2).progress, 0.35, "the builder keeps working after the upgrade")
	var saved_again: Dictionary = EconomyFixture.json(sim.world.to_dict())
	var new_version: int = saved_again["version"]
	assert_eq(new_version, World.SAVE_VERSION)


func _decode(data: Dictionary) -> World:
	var world: World = _sim.world
	return World.from_dict(data, world.map.terrains, world.map.obstacle_defs, world.unit_defs)
