extends GutTest
## Data catalogs and the passability table (ISOMETRIC.md §9).

const EXPECTED_TERRAINS: Dictionary[StringName, Array] = {
	# id: [walkable, buildable, move_cost]
	&"terrain.grass": [true, true, 1.0],
	&"terrain.dirt": [true, true, 1.0],
	&"terrain.sand": [true, true, 1.25],
	&"terrain.forest": [true, true, 1.0],
	&"terrain.water": [false, false, 1.0],
	&"terrain.mountain": [false, false, 1.0],
}
const EXPECTED_FOOTPRINTS: Dictionary[StringName, Vector2i] = {
	&"obstacle.tree": Vector2i(1, 1),
	&"obstacle.rock": Vector2i(1, 1),
	&"obstacle.boulder": Vector2i(2, 2),
	&"obstacle.outcrop": Vector2i(3, 3),
	&"obstacle.gold_mine": Vector2i(2, 2),
	&"obstacle.stone_mine": Vector2i(2, 1),
	&"obstacle.carcass": Vector2i(1, 1),
}
## Natural resource sources: id -> resource type (ECONOMY.md §2).
const EXPECTED_SOURCES: Dictionary[StringName, StringName] = {
	&"obstacle.tree": &"wood",
	&"obstacle.gold_mine": &"gold",
	&"obstacle.stone_mine": &"stone",
	&"obstacle.carcass": &"food",
}


func test_terrain_catalog_matches_rules_table() -> void:
	var catalog: DefCatalog = DefCatalog.load_directory(WorldMap.TERRAIN_DIR)
	assert_eq(catalog.size(), EXPECTED_TERRAINS.size())
	for terrain_id: StringName in EXPECTED_TERRAINS:
		var def: TerrainDef = catalog.get_by_id(terrain_id) as TerrainDef
		assert_not_null(def, String(terrain_id))
		if def == null:
			continue
		var expected: Array = EXPECTED_TERRAINS[terrain_id]
		var walkable: bool = expected[0]
		var buildable: bool = expected[1]
		var cost: float = expected[2]
		assert_eq(def.walkable, walkable, "%s walkable" % terrain_id)
		assert_eq(def.buildable, buildable, "%s buildable" % terrain_id)
		assert_almost_eq(def.move_cost, cost, 1e-4, "%s cost" % terrain_id)
		assert_false(def.name_key.is_empty())
		assert_ne(tr(def.name_key), def.name_key, "%s is translated" % def.name_key)


func test_obstacle_catalog() -> void:
	var catalog: DefCatalog = DefCatalog.load_directory(WorldMap.OBSTACLE_DIR)
	assert_eq(catalog.size(), EXPECTED_FOOTPRINTS.size())
	for obstacle_id: StringName in EXPECTED_FOOTPRINTS:
		var def: ObstacleDef = catalog.get_by_id(obstacle_id) as ObstacleDef
		assert_not_null(def, String(obstacle_id))
		if def == null:
			continue
		assert_eq(def.footprint, EXPECTED_FOOTPRINTS[obstacle_id])
		assert_true(def.blocks_movement and def.blocks_building, "%s blocks" % obstacle_id)
		assert_true(ObjectVisuals.has_visual(obstacle_id), "%s has a placeholder visual" % obstacle_id)
		assert_eq(ObjectVisuals.footprint(obstacle_id), def.footprint, "%s visual footprint" % obstacle_id)
		var expected_type: StringName = EXPECTED_SOURCES.get(obstacle_id, &"")
		assert_eq(def.resource_type, expected_type, "%s resource" % obstacle_id)
		assert_eq(def.is_resource(), EXPECTED_SOURCES.has(obstacle_id))
		assert_ne(tr(def.name_key), def.name_key, "%s is translated" % def.name_key)


func test_catalog_order_and_lookup() -> void:
	var catalog: DefCatalog = DefCatalog.load_directory(WorldMap.TERRAIN_DIR)
	var ids: Array[StringName] = catalog.ids()
	var sorted: Array[StringName] = ids.duplicate()
	sorted.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	assert_eq(ids, sorted, "ordered by id")
	assert_eq(catalog.index_of(&"terrain.none"), -1)
	assert_null(catalog.get_by_id(&"terrain.none"))
	assert_null(catalog.get_at(99))
	for terrain_id: StringName in ids:
		assert_true(TerrainVisuals.row_of(terrain_id) >= 0, "%s has a tile row" % terrain_id)
