extends GutTest
## Save v4 (F6): civilization, age and researched technologies per player, the
## cost paid per queue slot, effective defs rebuilt on load, and the migration
## of a real v3 save made by the F5 build.

const V3_SAVE: String = "res://tests/fixtures/saves/world_v3.json"

var _sim: MatchSimulation


func before_each() -> void:
	_sim = CombatFixture.simulation(Vector2i(32, 32), PlayerState.FIRST_AGE)


func _decode(data: Dictionary) -> World:
	var world: World = _sim.world
	return World.from_dict(data, world.map.terrains, world.map.obstacle_defs, world.unit_defs)


func _round_trip() -> World:
	return _decode(EconomyFixture.json(_sim.world.to_dict()))


func test_player_civilization_age_and_techs_round_trip() -> void:
	assert_true(_sim.world.set_civilization(1, &"civ.viking"))
	var player: PlayerState = _sim.world.get_player(1)
	player.age = 3
	ResearchSystem.complete(_sim.world, 1, &"tech.blood_oath")
	ResearchSystem.complete(_sim.world, 1, &"tech.line_soldier")
	var data: Dictionary = EconomyFixture.json(player.to_dict())
	var restored: PlayerState = PlayerState.from_dict(data)
	assert_eq(restored.to_dict(), player.to_dict())
	assert_eq(restored.civ, &"civ.viking")
	assert_eq(restored.age, 3)
	assert_eq(restored.researched, [&"tech.blood_oath", &"tech.line_soldier"] as Array[StringName])
	data["age"] = 5
	assert_null(PlayerState.from_dict(data), "no fifth age")
	data["age"] = 3
	data["researched"] = ["tech.mail", "tech.mail"]
	assert_null(PlayerState.from_dict(data), "a technology is researched once")


func test_world_round_trip_rebuilds_the_effective_defs() -> void:
	_sim.world.set_civilization(1, &"civ.viking")
	_sim.world.get_player(1).age = 3
	ResearchSystem.complete(_sim.world, 1, &"tech.blood_oath")
	var militia: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 1, Vector2i(5, 5))
	var enemy: Entity = CombatFixture.unit(_sim, CombatFixture.MILITIA, 2, Vector2i(9, 5))
	assert_eq(militia.def.max_hp, 60, "45 + 15 (blood oath)")
	militia.hp = 55
	var restored: World = _round_trip()
	assert_not_null(restored)
	assert_eq(restored.state_hash(), _sim.world.state_hash())
	assert_eq(restored.to_dict(), _sim.world.to_dict())
	assert_eq(restored.get_entity(militia.id).def.max_hp, 60, "the owner's civilization and techs")
	assert_almost_eq(restored.get_entity(militia.id).def.speed, militia.def.speed, 0.0001)
	assert_eq(restored.get_entity(enemy.id).def.max_hp, 45, "the other player keeps the base def")
	assert_eq(restored.get_entity(militia.id).hp, 55, "above the base max, within the effective one")


func test_queue_slots_keep_what_was_paid() -> void:
	var barracks: Building = CombatFixture.building(_sim, CombatFixture.BARRACKS, 1, Vector2i(10, 10))
	EconomyFixture.set_stock(_sim, {&"food": 1000, &"wood": 1000, &"gold": 1000})
	assert_true(_sim.processor.execute(_sim.world, TrainUnitCommand.new(1, barracks.id, CombatFixture.MILITIA)).ok)
	assert_eq(barracks.paid, [{&"food": 50, &"gold": 20}] as Array[Dictionary])
	var restored: World = _round_trip()
	assert_eq(restored.get_building(barracks.id).paid, barracks.paid)
	var data: Dictionary = EconomyFixture.json(_sim.world.to_dict())
	var buildings: Array = data["buildings"]
	for building_data: Dictionary in buildings:
		building_data["paid"] = [{}, {}]
	assert_null(_decode(data), "one payment per queue slot")


func test_unknown_civilization_or_technology_is_refused() -> void:
	_sim.world.set_civilization(1, &"civ.mongol")
	var data: Dictionary = EconomyFixture.json(_sim.world.to_dict())
	var players: Array = data["players"]
	var first: Dictionary = players[0]
	first["civ"] = "civ.atlantis"
	assert_null(_decode(data), "unknown civilization")
	first["civ"] = "civ.mongol"
	first["researched"] = ["tech.steam_engine"]
	assert_null(_decode(data), "unknown technology")
	first["researched"] = ["tech.mail"]
	assert_not_null(_decode(data))


## A world saved by the F5 build (save v3, tests/fixtures/saves/world_v3.json)
## still loads: players continue in the last age with no civilization, units
## keep their hit points, queues get the def costs as what was paid, and the
## missile in flight lands.
func test_real_v3_save_from_the_previous_phase_loads() -> void:
	var data: Dictionary = EconomyFixture.json_text(FileAccess.get_file_as_string(V3_SAVE))
	var version: int = data["version"]
	assert_eq(version, 3)
	var restored: World = _decode(data)
	assert_not_null(restored)
	assert_eq(restored.tick_count, 60)
	for player_id: int in [1, 2]:
		var player: PlayerState = restored.get_player(player_id)
		assert_eq(player.civ, &"", "no civilization")
		assert_eq(player.age, PlayerState.LAST_AGE, "nothing the old build allowed is taken away")
		assert_true(player.researched.is_empty())
	assert_eq(restored.entity_count(), 5)
	assert_eq(restored.get_entity(1).hp, 45)
	assert_eq(restored.get_entity(2).hp, 39)
	var barracks: Building = restored.get_building(2)
	assert_eq(barracks.queue, [&"unit.militia", &"unit.spearman"] as Array[StringName])
	assert_eq(barracks.paid, [{&"food": 50, &"gold": 20}, {&"food": 35, &"wood": 25}] as Array[Dictionary])
	assert_eq(restored.get_building(1).paid.size(), 1, "the town centre's villager")
	assert_eq(restored.projectiles.size(), 1)
	var sim: MatchSimulation = MatchSimulation.new(restored)
	var food: int = sim.world.get_player(1).stock.amount(&"food")
	assert_true(sim.processor.execute(sim.world, CancelTrainCommand.new(1, 2, 1)).ok)
	assert_eq(sim.world.get_player(1).stock.amount(&"food"), food + 35, "refund of what the def cost")
	sim.step(5)
	for projectile: Projectile in sim.world.projectiles.get_all():
		assert_ne(projectile.id, 3, "the missile in flight lands")
	var saved_again: Dictionary = EconomyFixture.json(sim.world.to_dict())
	var new_version: int = saved_again["version"]
	assert_eq(new_version, World.SAVE_VERSION)
	assert_not_null(_decode(saved_again), "and loads again in the current format")
