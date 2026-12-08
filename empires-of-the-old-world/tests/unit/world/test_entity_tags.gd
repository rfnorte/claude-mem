extends GutTest
## F9 EntityTags (save v6): tags of units and buildings, what still exists,
## the round trip in the World save and the migration of a v5 save.

const V5_SAVE: String = "res://tests/fixtures/saves/world_v5.json"


func test_tags_list_what_still_exists() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(24, 24))
	var knight: Entity = CombatFixture.unit(sim, &"unit.knight", 1, Vector2i(3, 3))
	var militia: Entity = CombatFixture.unit(sim, &"unit.militia", 1, Vector2i(5, 3))
	var barracks: Building = CombatFixture.building(sim, &"building.barracks", 2, Vector2i(12, 12))
	var tags: EntityTags = sim.world.tags
	tags.tag_unit(&"guard", knight.id)
	tags.tag_unit(&"guard", militia.id)
	tags.tag_unit(&"guard", militia.id)
	tags.tag_building(&"camp", barracks.id)
	assert_eq(tags.units(sim.world, &"guard").size(), 2, "tagging twice adds once")
	assert_eq(tags.alive_count(sim.world, &"camp"), 1)
	assert_eq(tags.get_tags(), [&"camp", &"guard"] as Array[StringName])
	sim.world.remove_entity(militia.id)
	sim.world.remove_building(barracks.id)
	assert_eq(tags.units(sim.world, &"guard"), [knight] as Array[Entity])
	assert_true(tags.has_tag(&"camp"), "remembered after its members are gone")
	assert_eq(tags.alive_count(sim.world, &"camp"), 0)


func test_tags_are_saved_with_the_world() -> void:
	var sim: MatchSimulation = CombatFixture.simulation(Vector2i(24, 24))
	var knight: Entity = CombatFixture.unit(sim, &"unit.knight", 1, Vector2i(3, 3))
	sim.world.tags.tag_unit(&"hero", knight.id)
	var saved: Dictionary = EconomyFixture.json(sim.world.to_dict())
	var catalogs: World = sim.world
	var restored: World = World.from_dict(saved, catalogs.map.terrains, catalogs.map.obstacle_defs, catalogs.unit_defs)
	assert_not_null(restored)
	assert_eq(restored.tags.units(restored, &"hero").size(), 1)
	assert_eq(EconomyFixture.json(restored.to_dict()), saved)
	saved["tags"] = {"units": [["", [1]]]}
	assert_null(World.from_dict(saved, catalogs.map.terrains, catalogs.map.obstacle_defs, catalogs.unit_defs), "empty tag")
	saved["tags"] = {"units": [["x", [-4]]]}
	assert_null(World.from_dict(saved, catalogs.map.terrains, catalogs.map.obstacle_defs, catalogs.unit_defs), "bad id")


func test_a_v5_save_loads_without_tags_and_saves_as_the_current_version() -> void:
	var data: Dictionary = EconomyFixture.json_text(FileAccess.get_file_as_string(V5_SAVE))
	var version: int = data["version"]
	assert_eq(version, 5)
	var catalogs: World = CombatFixture.simulation(Vector2i(32, 32)).world
	var restored: World = World.from_dict(data, catalogs.map.terrains, catalogs.map.obstacle_defs, catalogs.unit_defs)
	assert_not_null(restored)
	assert_eq(restored.tick_count, 100)
	assert_eq(restored.match_stats.value(1, "gathered_food"), 40, "v5 statistics kept")
	assert_true(restored.tags.get_tags().is_empty())
	var saved_again: Dictionary = EconomyFixture.json(restored.to_dict())
	var saved_version: int = saved_again["version"]
	assert_eq(saved_version, World.SAVE_VERSION)
	assert_eq(World.SAVE_VERSION, 7)
